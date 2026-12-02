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
delivers the `timeout` group kill to real tests, and a real colcon-to-pytest run with the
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
3. **Layer bound (first; needs no dependency).** `timeout` (GNU coreutils or uutils,
   which Ubuntu 26.04 ships) cannot run a shell function, so the call is
   `_rc_nofd timeout -k <grace> "$limit" colcon test ...`, which keeps the git-variable
   scrub and the fake `colcon` on PATH in tests. It replaces the `_rc_colcon test` call in
   `adapter_test` when `timeout` exists and the limit is not `none` (grace 30 s,
   overridable by an environment variable so tests are fast). `timeout` runs the command
   in its own process group and, on expiry, signals that group, then SIGKILLs it after
   the grace; that is what reaches a hung test's children, and a test pins it (a child
   that outlives its parent must be gone). If `timeout` is missing, run unbounded and
   print one visible warning (the precedent falls back silently; a safeguard that fails
   silently is this issue's subject).
   **Consequence that this step must handle (step 3a):** the same new process group means
   a terminal Ctrl-C, or any caller that signals the adapter's group, no longer reaches
   colcon (reproduced in the plan review with this machine's `timeout`).
3a. **Interrupt still stops the run.** The bounded colcon runs in the background and the
   adapter `wait`s on it, so bash runs a trap at once instead of after the child ends.
   - The pid to signal is `timeout`'s own, not a subshell's (`_rc_nofd` is a subshell and
     TERM to it would leave `timeout` and colcon running). The background command is
     `_rc_nofd bash -c 'echo $$ >"$1"; shift; exec "$@"' _ <pidfile> timeout -k ...
     colcon test ...`, so the pid file holds `timeout`'s pid (`exec` keeps it). The trap
     reads it, waiting a short bounded time if it is not written yet.
   - Traps on INT, TERM and HUP are set while the bounded colcon runs and the caller's
     are put back afterwards, the build's way (`adapter.sh` ~1985-2010: `trap -p` saved,
     handlers installed per signal, restored when the run ends or when a signal arrives).
     Each sends TERM, never INT, to the `timeout` pid (verified in the review: `timeout`
     forwards a TERM to its whole group, the child is gone, exit 124; forwarding INT
     left a bash background child alive; and a background job of a non-interactive bash
     starts with INT ignored, so INT would not be passed on anyway). It then `wait`s for
     `timeout` so the grace SIGKILL still fires for a parent that ignores TERM, removes
     the pid file, sets an `interrupted` flag, and the verb stops: no further layers,
     `ERROR: interrupted in layer <X>; remaining layers not run` on stderr (not "tests
     failed", not "timed out", since `timeout` also exits 124 after a TERM, so the flag
     decides, not the status), and a non-zero status of 128 plus the signal's number.
     The caller's own handler for the signal is then re-run by re-sending the signal, as
     the build does.
   - How this relates to the build trap: the build's handler runs only after its pipeline
     ends, and its comment says "Ctrl-C and `timeout` signal the whole process group, the
     tool included". That comment is true for the build as it is (the tool is a foreground
     child in the adapter's group; `timeout` there means a `timeout` wrapped around the
     whole adapter, which signals its child's group), so it is left as is. It stays true
     only while nothing in the group moves into its own group: the test verb's `timeout`
     does, which is why the test verb cannot rely on group delivery and uses the
     background-and-wait handler. The plan adds no change to the build code or comment;
     a sentence in the test verb's own comment states the difference.
4. **Distinct report.** Exit 124 (`timeout`'s) or 137 (killed by the grace SIGKILL), with
   the `interrupted` flag clear, maps to
   `ERROR: timed out after <N> s in layer <X>` on stderr, and the layer joins a
   `timed_out` list, not `failed`. Remaining layers still run. The end summary names the
   two lists separately (`Tests failed in layers:` unchanged, plus `Tests timed out in
   layers: X (after N s)`), and the verb returns 1 if either is non-empty, so the
   exit-code contract (ADR-0011) is unchanged and only the message is new. A colcon that
   exits 124 or 137 by itself within the limit is an ordinary failure: the report counts
   a timeout only when the elapsed time reached the limit; a test covers both sides.
5. **Per-test bound.** Option precedence, read from the pytest-timeout wheels (2.3.1 in
   the first pass; the review read 2.2.0 and 2.4.0, Ubuntu 26.04's, with the same
   result): the `--timeout` option, then `PYTEST_TIMEOUT`, then the ini `timeout`; a
   `@pytest.mark.timeout` marker beats all three. So the command line, `-o timeout=` and
   the environment variable each replace a package's own ini limit, and the issue's
   `--pytest-args` / `PYTEST_ADDOPTS` routes would silently override it (and colcon's
   pytest step overwrites `PYTEST_ADDOPTS` whenever it has arguments of its own, which
   also rules that route out). To keep a package's own limit, the adapter ships a small
   pytest plugin, `.agent/project_types/ros2_colcon/pytest_default_timeout.py`: a
   `pytest_configure(config)` with `tryfirst=True` that sets
   `os.environ["PYTEST_TIMEOUT"]` to the adapter's number only when
   `config.getoption("timeout")` is None, `PYTEST_TIMEOUT` is unset and
   `config.getini("timeout")` is empty. pytest-timeout's own configure then reads the
   variable, by its documented precedence. Public interfaces only, no private
   attribute. **Cost, stated in the docs and the decisions list:** the variable is set
   in the pytest process, so it also reaches subprocesses a test starts (a test that
   runs pytest inside pytest gets the default too). The adapter enables the plugin for
   the colcon call only: `PYTEST_PLUGINS=pytest_default_timeout`, `PYTHONPATH` with the
   plugin's directory prefixed, and the number in a variable the plugin reads. Markers and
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
6. **Missing plugin.** After the underlay is sourced, detect with the python colcon will
   use: `python3 -c 'import pytest_timeout'`. Missing: `adapter test` prints a visible
   warning on stderr naming `python3-pytest-timeout` (the distribution package, never bare
   pip, ADR-0009), does not set `PYTEST_PLUGINS` (pytest never meets an option it does not
   know), runs without the per-test bound (the layer bound still applies), and does not
   fail for it. `adapter_validate` runs the same check and reports it as a finding
   (non-zero like its other findings, on both routes), so `make validate` shows it
   (`validate_workspace.py` delegates to `adapter validate`). With `pytest_timeout=none`
   neither warning nor finding applies.
7. **Documentation in the same change.** `docs/design.md#registry-and-adapters` (settings
   list at lines ~476-495: the two keys and defaults, `pytest_timeout` described as one
   pytest test; the unused-settings sentence names them for `single_project`) and a
   change-log row (the table near line 1217 is the pattern), ADR-0017.
   `.agent/knowledge/build_and_test.md`: ros2_colcon test limits, the
   `python3-pytest-timeout` requirement, the documented `PYTHONPATH`-replaced failure and
   its remedy, the variable reaching test subprocesses, and that interrupts stop the run.
   `project_setting.sh` usage comment and the `_project_registry.sh` header list the keys.
   `script_reference.md` only if a script's own description changes.
8. **Tests** (no ROS, no network), in `.agent/scripts/tests/test_ros2_colcon.sh` (it
   already puts a stub `colcon` on PATH via `make_toolchain_stubs`) and
   `test_project_file.sh` (keys). A fake's background child writes its pid to a file; the
   tests check it with `kill -0 "$(cat pidfile)"`, never `pgrep -f` (a pattern also
   matches the test's own command line):
   - keys: integer and `none` accepted; `0`, negative, `1.5`, `abc`, empty refused with
     the message; `single_project` refuses both; the known-keys text updated.
   - layer bound, exit 124: a fake `colcon` that sleeps and spawns a background child;
     with `test_layer_timeout=2` and a 1 s grace the run ends in seconds, prints
     `timed out after 2 s in layer <X>`, exits non-zero, the child pid is gone.
   - layer bound, exit 137: same, with the fake's parent running `trap '' TERM` so the
     grace SIGKILL fires; same assertions, child gone.
   - interrupt: the adapter runs under `setsid` in its own group with a hung fake; the
     test sends INT to the adapter's group (and a second case TERM, and one HUP); the
     run ends promptly, the fake's child pid is gone, a second layer's fake never runs
     (marker file absent), the exit is non-zero, the message says interrupted, not
     timed out.
   - two layers, one hangs and one fails: both reported separately, both ran, exit 1.
   - an honest fast run is unchanged (exit 0, same final line).
   - `timeout` missing from PATH: the run proceeds, one warning, no failure.
   - plugin present/absent via a scratch `pytest_timeout.py` on `PYTHONPATH`: absent gives
     the warning and no `PYTEST_PLUGINS` in the environment the fake colcon records;
     present sets it; `pytest_timeout=none` gives neither.
   - plugin file: against a stub config, no limit set (variable set to the default),
     `--timeout` given, `PYTEST_TIMEOUT` set, ini `timeout` set (each kept, variable not
     changed). If a real `pytest-timeout` is importable, one extra case runs real pytest
     on a temp test with a sleep, once with no limit (killed at the default) and once with
     an ini limit (the ini limit applies); otherwise that case prints a skipped line
     (reported as skipped).
   - `validate` finding when the plugin is missing, none when present or `none`.
   Run the two files singly with `bash`; the full pre-commit suite pass is left to CI.
9. **Plan sync.** Edit this file to match landed code (the skill's "During
   implementation" rule).

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | `adapter_test`: layer bound (background run, waited on), interrupt traps, timeout report, timed-out list, plugin detection and env; `adapter_validate`: plugin finding; default constants. The build code and its comment are not changed |
| `.agent/project_types/ros2_colcon/pytest_default_timeout.py` | New: default per-test limit only when none is set, through pytest-timeout's public interface |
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
- The build's interrupt trap (`adapter.sh` ~1985-2010): the pattern for saving and
  restoring the caller's INT/TERM/HUP handlers and re-sending the signal. Taken; the test
  verb differs by backgrounding the child and sending TERM to `timeout`.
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
