"""Give a pytest test a default time limit when nothing else sets one.

Loaded by the ros2_colcon adapter's `test` verb (issue 643) for its
`colcon test` run only: PYTEST_PLUGINS names this module, PYTHONPATH holds
this directory, and RC_PYTEST_DEFAULT_TIMEOUT holds the limit in seconds.

pytest-timeout reads its limit, in its own configure hook, from the
--timeout option, else the PYTEST_TIMEOUT environment variable, else the
ini value `timeout`; a test's `timeout` marker beats all three. This hook
runs before it (tryfirst) and sets PYTEST_TIMEOUT only when none of the
three is set, so a limit the package sets in its ini file, or a marker,
stays in force. Public interfaces only. The cost: the variable is set in
the pytest process, so it also reaches the subprocesses a test starts.

When pytest-timeout is not loaded in this pytest (not installed for this
python, or disabled with `-p no:timeout`) the hook does nothing: reading
the ini value `timeout` would then stop pytest with an error.
"""

import os

import pytest

LIMIT_VARIABLE = "RC_PYTEST_DEFAULT_TIMEOUT"


@pytest.hookimpl(tryfirst=True)
def pytest_configure(config):
    limit = os.environ.get(LIMIT_VARIABLE, "")
    if not limit:
        return
    plugins = config.pluginmanager
    if not (plugins.hasplugin("timeout") or plugins.hasplugin("pytest_timeout")):
        return
    if config.getoption("timeout", None) is not None:
        return
    if "PYTEST_TIMEOUT" in os.environ:
        return
    if config.getini("timeout"):
        return
    os.environ["PYTEST_TIMEOUT"] = limit
