"""`git` on PATH, new enough, and the environment every `git` and `vcs` of a run is given; and
where a program the tool runs is found (`find_program`, `find_vcs`).

Its own module, imported by ``sync.py``, ``status.py`` and ``fetch.py``, so that reading a
manifest from a git repo gets the same environment as every other git the tool runs without
``fetch.py`` importing ``sync.py`` (which imports the module that imports ``fetch.py``).
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from typing import Dict, Optional, Sequence

from .yamlload import Refusal

Env = Dict[str, str]

# Named by `git rev-parse --local-env-vars` but carrying configuration, not a repository's place.
CONFIGURATION_VARIABLES = frozenset({"GIT_CONFIG_PARAMETERS", "GIT_CONFIG_COUNT"})


def find_program(name: str, also: Sequence[str] = ()) -> Optional[str]:
    """`name` as an absolute path, looked for in the absolute entries of PATH and then in each
    folder of `also`. Empty and relative PATH entries are passed over: they would be read
    against whatever directory the program is later run in, not the directory the tool was
    started in. A folder of `also` is one literal path, never split at `os.pathsep`: the
    folder beside Python may hold a `:`. The path is the one found, not collapsed with
    `abspath`: in an entry such as `/opt/link/../bin`, `..` is taken after `link` is followed,
    and collapsing it would name another file."""
    entries = os.environ.get("PATH", "").split(os.pathsep)
    usable = [entry for entry in entries if entry and os.path.isabs(entry)]
    found = shutil.which(name, path=os.pathsep.join(usable)) if usable else None
    if found is not None:
        return found
    for folder in also:
        if not folder or not os.path.isabs(folder):
            continue
        candidate = os.path.join(folder, name)
        if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return None


def beside_python() -> str:
    """The directory of the Python running this tool, where a program installed in the same
    environment (a virtual environment, pipx, uv tool) has its command; "" when Python does not
    know its own path. Neither `realpath` nor `abspath`: under pipx or uv tool the interpreter
    is a link into the base Python, and following it would leave the environment's own `bin/`;
    and collapsing a `..` after a link, as `abspath` does, could name another directory. A
    relative path is joined to the current directory as it is."""
    if not sys.executable:
        return ""
    executable = sys.executable
    if not os.path.isabs(executable):
        executable = os.path.join(os.getcwd(), executable)
    return os.path.dirname(executable)


def find_vcs() -> Optional[str]:
    """`vcs` on PATH, or beside the Python running this tool (vcs2l installed with the tool's
    `vcs` extra), as an absolute path; None when neither has one."""
    beside = beside_python()
    return find_program("vcs", [beside] if beside else [])


def require_git() -> Env:
    """`git` is on PATH, runs, and is new enough: the git half of `sync.require_tools`, for a
    command that runs git and never `vcs` (`status`), and for reading a manifest from a git
    repo. Returns the environment every `vcs` and `git` of the run is given: this process's,
    without the variables that point git at a particular repository or its parts, so that a run
    from a git hook or `git submodule foreach` acts on its own clones. Those are the names
    `git rev-parse --local-env-vars` prints, less `GIT_CONFIG_PARAMETERS` and
    `GIT_CONFIG_COUNT`, which carry configuration (`git -c`, `GIT_CONFIG_KEY_<n>`) and are
    kept, as git keeps them when it runs a command in another repository; and
    `GIT_NAMESPACE`, which that list does not name."""
    git = shutil.which("git")
    if git is None:
        raise Refusal("`git` is not found on PATH", "Install git")
    try:
        done = subprocess.run(
            [git, "rev-parse", "--local-env-vars"],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError:
        done = None
    if done is None or done.returncode != 0:
        raise Refusal(f"`{git} rev-parse --local-env-vars` does not run", "Repair or reinstall git")
    require_git_version(git)
    local = set(done.stdout.split()) - CONFIGURATION_VARIABLES | {"GIT_NAMESPACE"}
    return {name: value for name, value in os.environ.items() if name not in local}


# The oldest git that has every command `sync` runs: `git switch` (with `--no-overwrite-ignore`
# and `--detach`) came in 2.23. The others are older: a fetch that does not replace a tag
# without `--force` (2.20), `config --type` (2.18), `fetch --no-prune-tags` (2.17), `rev-parse
# --is-shallow-repository` (2.15), `status --porcelain=v2` (2.11), `worktree list --porcelain`
# and `for-each-ref --contains` (2.7), `fetch --refmap` (2.1).
GIT_MINIMUM = (2, 23)
_GIT_VERSION = re.compile(r"git version (\d+)\.(\d+)")


def require_git_version(git: str) -> None:
    """Stop with a plain message when `git --version` names a version older than
    `GIT_MINIMUM`. A version it does not print in the usual form is not judged."""
    try:
        printed = subprocess.run(
            [git, "--version"],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            check=False,
            env={**os.environ, "LC_ALL": "C"},
        ).stdout
    except OSError:
        raise Refusal(f"`{git} --version` does not run", "Repair or reinstall git") from None
    match = _GIT_VERSION.match(printed.strip())
    if match is None:
        return
    found = (int(match.group(1)), int(match.group(2)))
    if found < GIT_MINIMUM:
        need = ".".join(str(n) for n in GIT_MINIMUM)
        raise Refusal(
            f"git {found[0]}.{found[1]} is on PATH, and this tool needs git {need} or later"
            " (for `git switch`); nothing was changed",
            f"Install git {need} or later",
        )
