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

Not verifiable from a workspace session (no ROS machine): that a real colcon event loop
delivers the helper's group kill to real tests, and a real colcon-to-pytest run with the
plugin. What the plan relies on instead is colcon-core's source as read in the plan review
(step 5) and fake-colcon tests; the open items are listed in the progress entry.

Two bounds, each catching what the other misses: the per-test limit turns a hung Python
test into a failure that names the test, in minutes; the layer limit is the backstop for
everything else (a CMake package that disabled CTest's timeout, a teardown hang, colcon).

## Approach

1. **Settings keys.** Add two keys to `_PROJECT_FILE_KEYS` in
   `.agent/scripts/_project_registry.sh`, with their value check in
   `_project_file_value_error` (the `ci_wait` case is the model) and a header entry for
   each:
   - `pytest_timeout`: seconds one pytest test may run. Positive integer, or `none`. It
     reaches pytest only (`ament_python` and `ament_cmake_pytest` tests); gtest and other
     CTest tests keep CTest's own limit. The header, `docs/design.md` and
     `build_and_test.md` all say "one pytest test", so the name is not read as covering
     every test.
   - `test_layer_timeout`: seconds one layer's `colcon test` may run. Positive integer,
     or `none`.
   `none` is a recorded "no limit", the word the command keys use for "this project has
   none". Absent means the default. The dispatcher `.agent/scripts/adapter` (the
   `ACTIVE_PROJECT_*` block, lines ~298-340) reads them into `ACTIVE_PROJECT_PYTEST_TIMEOUT`
   and `ACTIVE_PROJECT_TEST_LAYER_TIMEOUT`, as it does `install`. The defaults are two
   named constants in the ros2_colcon adapter, one place to change them. Both keys go in
   `.agent/project_types/single_project/unused_settings` with a reason (that type runs
   the project's own `test=` command, which the workspace does not bound; see the
   progress entry's decisions). `ros2_colcon/unused_settings` is unchanged.
2. **Default numbers.** `test_layer_timeout` = 14400 s (4 h); `pytest_timeout` = 1200 s
   (20 min). Basis: in the observed run every other package in the layer finished within
   13 s; ament_cmake's default CTest timeout is 60 s per test and launch tests are
   commonly 1 to 3 minutes, so 1200 s is a margin of 7x to 20x over an honest test; 4 h
   for a layer is longer than any layer I know of and still ends a stuck run in under half
   the time the observed hang took. Both err long on purpose (a default that kills an
   honest run is worse than a slow failure); a project that knows better sets a tighter
   number. These are estimates: no ROS install here to measure the slowest honest test.
3. **Layer bound (first; needs no dependency): one small Python helper** (host's binding
   direction after the second plan review, which found that Ubuntu 26.04's uutils
   `timeout` sends its grace SIGKILL to its child only where GNU's kills the group, that
   the subshell between the adapter and `timeout` made the adapter's `wait` return early
   on TERM/HUP, and a race on the planned pid file). No `timeout(1)` is used, so the GNU
   and uutils difference does not arise. The helper,
   `.agent/project_types/ros2_colcon/run_bounded.py [--status-file <file>] <limit|none> <grace> -- <command>...`,
   standard library only, run as `python3 -I` (the `python3` on PATH, as the adapter runs
   its other Python):
   - starts the command with `start_new_session=True`, stdin, stdout and stderr the
     caller's, unchanged;
   - when the limit passes: TERM to the whole process group, the grace period, then KILL
     to the group; exit 124;
   - on INT, TERM or HUP to itself (each not ignored on entry): the same TERM, grace,
     KILL, and exit 128 plus the signal's number; a second signal during the grace
     sends KILL at once;
   - when the command ends by itself: whatever is left in its group gets the same TERM,
     grace, KILL (decision: a normal exit clears the group too, so nothing a test started
     outlives the run; a test pins it); exit with the command's status (128 plus the
     number when a signal ended it);
   - `none` waits without a limit and still forwards signals.
   The adapter runs it for each layer's `colcon test` in one background subshell that
   `exec`s it (`trap - INT`, `cd`, the git-variable scrub of `_rc_nofd`, then
   `exec python3 -I ...`, stdin `/dev/null`), so the helper is the adapter's direct child
   in the adapter's process group: a Ctrl-C or a signal to
   the adapter's group reaches it (a test pins the parent and the group), and the helper
   ends colcon's session. The limit is `test_layer_timeout` (default 14400 s), the grace
   30 s, overridable by `RC_TEST_LAYER_GRACE` so tests are fast.
3a. **Interrupt still stops the run.** While the helper runs, the adapter traps INT, TERM
   and HUP and loops on `wait` (revised after the pre-push review: with the helper in the
   foreground, bash deferred the trap until the layer ended, so a signal to the adapter's
   pid alone waited for the layer). The trap records the first signal and sends the
   helper USR1 ("stop gracefully", which never shortens the grace, so a Ctrl-C reaching
   both is one graceful stop) the first time and USR2 ("KILL now") after that; a second
   INT, TERM or HUP to the helper itself also KILLs at once. The caller's traps are put
   back afterwards, the build's way. A signal the adapter recorded, or the helper's
   status file saying `signal <X>` or `stopped`, means interrupted (the exit status
   alone does not: colcon can exit 129, 130 or 143 by itself, an ordinary failure): no later layer runs,
   `ERROR: interrupted (SIG<X>) in layer <L>; remaining layers not run` on stderr, the
   caller's traps are restored and the signal is sent again to the adapter (as the build
   does), else the verb returns 128 plus the number.
4. **Distinct report.** The helper's status file saying `timeout` alone means a timeout
   (revised after the pre-push review: a colcon that exits 124 by itself was reported
   as a timeout when the exit status decided). It maps to
   `ERROR: timed out after <N> s in layer <X>` on stderr and a `timed_out` list kept apart
   from `failed`. Remaining layers still run. The end summary names the two lists
   separately (`Tests failed in layers:` unchanged, plus `Tests timed out in layers:`),
   and the verb returns 1 if either is non-empty (ADR-0011 exit-code contract unchanged).
5. **Per-test bound.** Option precedence, read from the pytest-timeout wheels (2.3.1 in
   the first pass; the review read 2.2.0 and 2.4.0, Ubuntu 26.04's, with the same
   result): the `--timeout` option, then `PYTEST_TIMEOUT`, then the ini `timeout`; a
   `@pytest.mark.timeout` marker beats all three. So the command line, `-o timeout=` and
   the environment variable each replace a package's own ini limit, and the issue's
   `--pytest-args` / `PYTEST_ADDOPTS` routes would silently override it (and colcon's
   pytest step overwrites `PYTEST_ADDOPTS` whenever it has arguments of its own, which
   also rules that route out). To keep a package's own limit, the adapter ships a small
   pytest plugin, `.agent/project_types/ros2_colcon/pytest_plugin/pytest_default_timeout.py`: a
   `pytest_configure(config)` with `tryfirst=True` that sets
   `config.option.timeout` (the value `--timeout` sets, which pytest-timeout 2.2 to 2.4
   read with `config.getvalue("timeout")`) to the adapter's number only when
   pytest-timeout is loaded in that pytest
   (`config.pluginmanager.hasplugin("timeout")`; otherwise it does nothing, since
   `getini("timeout")` would stop pytest with INTERNALERROR),
   `config.getoption("timeout", None)` is None, `PYTEST_TIMEOUT` is unset and
   `config.getini("timeout")` is empty. pytest-timeout's own configure then reads the
   option. (Revised after the pre-push review: the first version set `PYTEST_TIMEOUT`,
   which reached a pytest run inside a test and beat that run's own ini `timeout`; the
   option stays in the one process, and a nested run loads the plugin itself.) The adapter enables the plugin for
   the colcon call only: `PYTEST_PLUGINS=pytest_default_timeout`, `PYTHONPATH` with the
   plugin's own directory (`ros2_colcon/pytest_plugin/`, so nothing else of the adapter
   lands on `PYTHONPATH`) prefixed, and the number in a variable the plugin reads. Markers and
   ini limits a package sets stay in force; a test with none gets the default.
   Reaching pytest, from colcon-core's source as the review read it: the pytest step
   builds its environment from the caller's and prepends to `PYTHONPATH`
   (`task/python/build.py` keeps `env.get('PYTHONPATH')`), does not touch
   `PYTEST_PLUGINS`, and ament_cmake pytest tests inherit through CTest and
   `run_test.py`. **Documented failure:** a test whose `PYTHONPATH` is replaced (for
   example `ament_add_pytest_test(... ENV PYTHONPATH=...)`) does not get the plugin:
   pytest stops with an ImportError naming `pytest_default_timeout` and that package's
   tests fail as errors. The remedy, set `pytest_timeout=none` for the project, goes in
   `build_and_test.md` beside the failure's text.
6. **Missing plugin.** After the underlay is sourced, detect with the python on PATH: `python3 -c 'import pytest_timeout'`. Missing: `adapter test` prints a visible
   warning on stderr naming `python3-pytest-timeout` (the distribution package, never bare
   pip, ADR-0009), does not set `PYTEST_PLUGINS` (pytest never meets an option it does not
   know), runs without the per-test bound (the layer bound still applies), and does not
   fail for it. `adapter_validate` runs the same check, sourcing the underlay in a
   subshell, and prints the same warning without counting it (the host's decision after
   the pre-push review: registration runs `validate`, and a missing package must not
   fail it), on both routes. The warning says whether the layer limit still applies
   (`test_layer_timeout=none` reads as "no time limit either"). With
   `pytest_timeout=none` there is no warning.
7. **Documentation in the same change.** `docs/design.md#registry-and-adapters` (settings
   list at lines ~476-495: the two keys and defaults, `pytest_timeout` described as one
   pytest test; the unused-settings sentence names them for `single_project`) and a
   change-log row (the table near line 1217 is the pattern), ADR-0017.
   `.agent/knowledge/build_and_test.md`: ros2_colcon test limits, the
   `python3-pytest-timeout` requirement, the documented `PYTHONPATH`-replaced failure and
   its remedy, and that interrupts stop the run.
   `project_setting.sh` usage comment and the `_project_registry.sh` header list the keys.
   `script_reference.md` only if a script's own description changes.
8. **Tests** (no ROS, no network, a fake `colcon` on PATH). Keys in `test_project_file.sh`;
   the helper and the verb in a new suite `.agent/scripts/tests/test_ros2_colcon_test_limits.sh`
   (the 5700-line `test_ros2_colcon.sh` keeps its one test-verb case). A fake's background
   child writes its pid to a file; checked with `kill -0`, never `pgrep -f`. Limits 1 to
   3 s, grace 1 s, every wait in the suite bounded, and a check for stray processes at the
   end:
   - keys: integer and `none` accepted; `0`, negative, `1.5`, `abc`, empty refused;
     above 31536000 (365 days) refused, naming the cap (added after the second
     pre-push review: a value of hundreds of digits passed `set`, then the helper
     refused it and the plugin read it as infinity);
     `single_project` refuses both; the known-keys text updated.
   - helper: a hang that obeys TERM; one whose fake sets `trap '' TERM` before starting
     its child (KILL path, group kill); `none`; exit status passed through (and 128+n for
     a signal); a child left behind by a command that exits normally is gone; INT, TERM,
     HUP to the helper; a second signal during the grace.
   - verb: a layer that times out, then a layer that passes: both reported, exit 1; an
     ordinary failing layer reported as a failure, not a timeout; `test_layer_timeout=none`;
     the helper's parent and group are the adapter's.
   - interrupt: INT, TERM and HUP to the adapter's group (launched with
     `env --default-signal=INT setsid`, since a non-interactive bash starts `&` jobs with
     INT ignored), each with an obedient fake and one that ignores TERM: the run ends,
     the child is gone, the second layer's marker is absent, exit non-zero, the message
     says interrupted.
   - plugin present/absent via a stub `pytest_timeout` module on `PYTHONPATH`: warning and
     no `PYTEST_PLUGINS` when absent, set when present, neither with `pytest_timeout=none`;
     `validate` warning (exit 0) when absent.
   - plugin file: stub config (no limit set, `--timeout`, `PYTEST_TIMEOUT`, ini set, not
     loaded); a real pytest run with the plugin and no pytest-timeout must not stop with
     INTERNALERROR; a real pytest-timeout case runs only when it is importable, else it is
     reported as skipped.
   Each suite run singly with `bash`; the full pre-commit pass is left to the host and CI.
9. **Plan sync.** Edit this file to match landed code (the skill's "During
   implementation" rule).

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | `adapter_test`: layer bound through the helper, interrupt traps, timeout report, timed-out list, plugin detection and env; `adapter_validate` (both routes): plugin warning; default constants. The build code and its comment are not changed |
| `.agent/project_types/ros2_colcon/run_bounded.py` | New: the layer bound (own session, TERM, grace, KILL to the group; 124; 128+n on interrupt; USR1/USR2 from the adapter; TSTP/CONT passed to the group; the verdict in a status file) |
| `.agent/project_types/ros2_colcon/pytest_plugin/pytest_default_timeout.py` | New: default per-test limit only when none is set and pytest-timeout is loaded, through its public interface |
| `.agent/scripts/_project_registry.sh` | Two keys in `_PROJECT_FILE_KEYS`, value check, header text |
| `.agent/scripts/adapter` | Read the two keys into `ACTIVE_PROJECT_*` |
| `.agent/project_types/single_project/unused_settings` | List both keys with a reason |
| `.agent/scripts/project_setting.sh` | Usage comment names the keys |
| `docs/design.md` | `#registry-and-adapters` settings list, unused-settings sentence, change-log row |
| `.agent/knowledge/build_and_test.md` | ros2_colcon test limits and the plugin requirement |
| `.agent/scripts/tests/test_ros2_colcon_test_limits.sh` (new), `test_project_file.sh` | Step 8 cases |
| `.agent/knowledge/script_reference.md` | The `project_setting.sh` row: the two keys and `single_project`'s unused list (it lists no file outside `.agent/scripts/`) |
| `.agent/projects.local.example` | The two keys |
| `test_script_tests_hook_scope.sh` | A `ROOT_READERS` entry for the new suite. (The first version also stubbed `pytest_timeout` in `test_ros2_colcon.sh`, `test_project_registry.sh`, `test_register_project.sh` and `test_register_session_root.sh`; removed once the missing package became a warning) |

## Prior Art

- `check_branch_updates.sh` `fetch_limit` / `bounded_git`: `timeout -k`, value check,
  `command -v timeout` guard. Value check taken; `timeout(1)` itself not used (step 3).
- `validate_workspace.py` `kill_process_group`: confirms the group is the right unit; not
  reused (Python, other caller).
- `ci_wait` key: how a per-project setting is declared, validated, read. Taken.
- The build's interrupt trap (`adapter.sh` ~1985-2010): the pattern for saving and
  restoring the caller's INT/TERM/HUP handlers and re-sending the signal. Taken; in the
  test verb the helper, not the adapter, ends the colcon's process group.
- pytest-timeout source: precedence (step 5). Its `thread` method ends with
  `os._exit(1)` and would leave children, so the layer bound's group kill stays the
  backstop; the method is left at pytest-timeout's default.
- Rejected: `--pytest-args`, `PYTEST_ADDOPTS`, `-o timeout=` (override a package's own
  limit); bounding `single_project` (its `test=` is the owner's own command).

## Serves

README goal section "Quality of the work" (its bullet "A safeguard has to earn its
cost"); design section `docs/design.md#registry-and-adapters`.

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
| Verify before claiming | The issue's `timeout -k` claim corrected; precedence read from pytest-timeout source; group kill and interrupt pinned by tests |
| Test what you build | Step 8, including the interrupt the bound would otherwise break |
| Ask about what matters | Owner-visible choices listed for veto in the progress entry |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011 adapter contract | Yes | Timeout stays a non-zero exit with a stable message; `validate_adapter.sh` checks the unused-settings entries |
| 0003 project-agnostic | Yes | No project named in scripts, tests, docs or the plugin |
| 0009 python packages | Yes | Plugin comes from `python3-pytest-timeout`; wheels were only downloaded to a scratchpad to read, never installed; tests use a stub module |
| 0017 design is current | Yes | Step 7 |
| 0004/0005 enforcement | Yes | Missing plugin is a visible `validate` warning, not a doc line alone (not a failure: the host's decision) |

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
