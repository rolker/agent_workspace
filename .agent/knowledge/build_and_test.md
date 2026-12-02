# Build & Test

Build and test configuration, moved here from `AGENTS.md` (issue #259).

Build and test commands are project-specific. A registered project's commands live in its settings
file `.agent/projects.d/<name>` (gitignored, per machine; issue #332), written with
`.agent/scripts/project_setting.sh` (or by `register_project.sh --set` at registration):

```bash
.agent/scripts/project_setting.sh set <name> build=make "test=make test"
.agent/scripts/project_setting.sh set <name> install=none   # a recorded "no install step"
.agent/scripts/project_setting.sh check <name>
```

Each value is one command, split on blanks and run without a shell from the project root; anything
that needs a shell is a script the key points at (`build=./scripts/build.sh`). A `ros2_colcon`
project's build and test come from colcon, so only `install` (and `bootstrap_url` or `source`) apply
to it. The settings file is the only source: issue #265 part 4 retired the shared
`.agent/project_config.sh` and the per-project `.agent/projects.d/<name>.sh`, which no script reads
for a value; `make validate` and `make dashboard` name any still on disk and what is left in them to
move.

Then run:

```bash
make build PROJECT=<name>    # runs the project's build setting in its root
make test PROJECT=<name>     # runs its test setting
make install PROJECT=<name>  # runs its install setting (no-op when unset or none)
make lint                    # pre-commit on all files
make validate                # check workspace config
make dashboard
```

Without `PROJECT=`, the project is the registered root the current directory is in; from the
workspace with nothing selected these refuse and list the registered projects (`make sync` alone
then syncs the workspace).

These dispatch through the project-type adapter (`.agent/scripts/adapter`), which takes the type from
the project's registry line and calls that type's implementation in
`.agent/project_types/<type>/adapter.sh`. See ADR-0011.

## ros2_colcon test limits

`make test` on a `ros2_colcon` project has two time limits (issue 643), each a settings key that
takes a positive whole number of seconds, at most 31536000 (365 days), or `none` (no limit):

```bash
.agent/scripts/project_setting.sh set <name> pytest_timeout=600 test_layer_timeout=7200
```

- `pytest_timeout` (default 1200): how long one pytest test may run. It reaches pytest tests only
  (`ament_python` packages and `ament_cmake_pytest` tests); gtest and other CTest tests keep CTest's
  own limit. It goes through pytest-timeout, from the distribution package
  `python3-pytest-timeout` (never bare pip, ADR-0009), and through a small pytest plugin the adapter
  loads for its colcon run only (`PYTEST_PLUGINS`, with its directory first on `PYTHONPATH`). The
  plugin sets pytest-timeout's `--timeout` option to the default only when pytest-timeout is loaded
  and no `--timeout` option, `PYTEST_TIMEOUT` variable or ini `timeout` is set, so a limit a package
  sets itself, or a `timeout` marker on a test, stays in force. The option belongs to that pytest
  process; a pytest run a test starts loads the plugin itself and keeps its own ini `timeout`.
- `test_layer_timeout` (default 14400): how long one layer's `colcon test` may run. The adapter runs
  colcon under `.agent/project_types/ros2_colcon/run_bounded.py`, which starts it in a session of
  its own; past the limit it sends TERM to colcon's whole process group, waits 30 s, then sends
  KILL to the group. Only colcon's own process group is ended: a process a test starts in a
  session or process group of its own (`setsid`, `os.setpgid`) escapes the limit and keeps
  running. The layer is reported as `timed out after N s in layer X`, listed apart from
  failed layers, the next layers still run, and the run exits non-zero. A colcon that exits with
  any status by itself (124 or 130 included) is an ordinary failure: the helper reports its own
  verdict in a status file the adapter reads.

When pytest-timeout is not importable by `python3` with the ROS underlay sourced, `make test` and
`make validate` print a warning that names the package to install and says whether the layer limit
still applies; neither fails because of it, so registration (which runs the same `validate`)
succeeds too. With `pytest_timeout=none` there is no warning.

A Ctrl-C, or a TERM or HUP to the adapter or to its process group, during a layer's tests ends that
layer's process group the same way (TERM, the grace, KILL), runs no later layer and reports the run
as interrupted. A second Ctrl-C, TERM or HUP during the grace sends KILL at once. A Ctrl-Z stops
the layer's colcon with the adapter, and `fg` resumes it; the time stopped does not count toward
`test_layer_timeout`. The layer's colcon reads its stdin from `/dev/null`.

A test whose `PYTHONPATH` is replaced rather than added to (for example
`ament_add_pytest_test(... ENV PYTHONPATH=...)`) does not see the plugin's directory: pytest stops
before running anything with `ImportError: Error importing plugin "pytest_default_timeout"`, so that
package's tests do not run and its layer fails. The remedy is `project_setting.sh set <name> pytest_timeout=none` (the layer limit still applies).
