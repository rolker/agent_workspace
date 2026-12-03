"""Where `vcs` is found: on PATH, then beside the Python running the tool (a `vcs` installed with
the tool's `vcs` extra under pipx, uv tool or a virtual environment), and the one found is the
one `vcs import` runs.

The PATH of these tests holds only a temporary `bin/` with a link to git: a machine may have a
`vcs` in /usr/bin (vcstool), which would let them pass without the lookup beside the Python."""

from __future__ import annotations

import os
import shlex
import shutil
import sys
from pathlib import Path

import pytest

from helpers import make_remote, no_vcs_beside_interpreter, repo, rewrite_manifest, run
from helpers import write_manifest
from repos_manifest import build, gitenv, sync
from repos_manifest.yamlload import Refusal

# The real `vcs`, found as the tool finds it (absolute PATH entries, then beside Python), before
# a test narrows PATH or moves `sys.executable`.
REAL_VCS = gitenv.find_vcs()
# The PATH the tests were started with, which the recording stub gives back to the real `vcs`:
# under `only_git`'s PATH an `#!/usr/bin/env python3` script or a pyenv/asdf shim cannot start.
RUNNER_PATH = os.environ.get("PATH", "")


def _recording_vcs(folder: Path, log: Path, label: str) -> Path:
    """A `vcs` in `folder` that appends `label` and its arguments to `log`, then runs the real
    one under the PATH the tests were started with."""
    folder.mkdir(parents=True, exist_ok=True)
    stub = folder / "vcs"
    quote = shlex.quote
    stub.write_text(
        f'#!/bin/sh\necho {quote(label)} "$*" >> {quote(str(log))}\n'
        f"PATH={quote(RUNNER_PATH)}\nexport PATH\n"
        f'exec {quote(str(REAL_VCS))} "$@"\n'
    )
    stub.chmod(0o755)
    return stub


@pytest.fixture
def only_git(tmp_path, monkeypatch):
    """PATH holds only a temporary `bin/` with a link to git; git reads no configuration of the
    person running the tests."""
    if REAL_VCS is None:
        pytest.fail(
            "no `vcs`: install vcs2l or vcstool (pip install -e tools/repos-manifest[test])"
        )
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "git").symlink_to(shutil.which("git"))
    monkeypatch.setenv("PATH", str(bin_dir))
    monkeypatch.setenv("GIT_CONFIG_GLOBAL", os.devnull)
    monkeypatch.setenv("GIT_CONFIG_NOSYSTEM", "1")
    for who in ("AUTHOR", "COMMITTER"):
        monkeypatch.setenv(f"GIT_{who}_NAME", "Test")
        monkeypatch.setenv(f"GIT_{who}_EMAIL", "test@example.org")
    return bin_dir


def _beside(tmp_path, monkeypatch) -> Path:
    """A folder standing for the tool's environment's `bin/`, with `sys.executable` in it."""
    folder = tmp_path / "env" / "bin"
    folder.mkdir(parents=True)
    (folder / "python").write_text("")
    monkeypatch.setattr(sys, "executable", str(folder / "python"))
    return folder


# --- find_program and find_vcs ------------------------------------------------------------


def test_find_program_passes_over_empty_and_relative_path_entries(tmp_path, monkeypatch):
    rel = tmp_path / "rel"
    _recording_vcs(rel, tmp_path / "log", "rel")
    monkeypatch.chdir(tmp_path)
    monkeypatch.setenv("PATH", os.pathsep.join(["rel", ""]))
    assert gitenv.find_program("vcs") is None
    absolute = tmp_path / "abs"
    stub = _recording_vcs(absolute, tmp_path / "log", "abs")
    monkeypatch.setenv("PATH", os.pathsep.join(["rel", "", str(absolute)]))
    assert gitenv.find_program("vcs") == str(stub)
    monkeypatch.setenv("PATH", "")
    assert gitenv.find_program("vcs", [str(absolute)]) == str(stub)
    assert gitenv.find_program("vcs", ["rel"]) is None


def test_find_program_runs_the_file_found_through_a_link_and_dot_dot(tmp_path, monkeypatch):
    # PATH entry `<tmp>/link/../bin` with `link` -> `real/sub` is `real/bin`; collapsing the
    # `..` first would give `<tmp>/bin`, another file.
    real = _recording_vcs(tmp_path / "real" / "bin", tmp_path / "log", "real")
    (tmp_path / "real" / "sub").mkdir()
    (tmp_path / "link").symlink_to(tmp_path / "real" / "sub")
    _recording_vcs(tmp_path / "bin", tmp_path / "log", "decoy")
    monkeypatch.setenv("PATH", str(tmp_path / "link" / ".." / "bin"))
    found = gitenv.find_program("vcs")
    assert found is not None and os.path.samefile(found, real)


def test_a_folder_beside_python_with_a_colon_is_one_path(tmp_path, monkeypatch):
    # Split at `:`, `<tmp>/a:<tmp>/b` would be searched as `<tmp>/a` and `<tmp>/b`, and the
    # decoy in `<tmp>/b` found.
    _recording_vcs(tmp_path / "b", tmp_path / "log", "decoy")
    monkeypatch.setenv("PATH", str(tmp_path / "empty"))
    folder = f"{tmp_path / 'a'}:{tmp_path / 'b'}"
    assert gitenv.find_program("vcs", [folder]) is None
    real = _recording_vcs(Path(folder), tmp_path / "log", "real")
    assert gitenv.find_program("vcs", [folder]) == str(real)
    monkeypatch.setattr(sys, "executable", os.path.join(folder, "python"))
    assert gitenv.find_vcs() == str(real)
    # `build` looks for colcon the same way.
    with pytest.raises(Refusal, match="`colcon` is not found"):
        build.find_colcon()
    colcon = Path(folder) / "colcon"
    colcon.write_text("#!/bin/sh\n")
    colcon.chmod(0o755)
    assert build.find_colcon() == str(colcon)


def test_find_program_passes_over_a_relative_or_not_executable_folder(tmp_path, monkeypatch):
    monkeypatch.setenv("PATH", "")
    monkeypatch.chdir(tmp_path)
    stub = _recording_vcs(tmp_path / "rel", tmp_path / "log", "rel")
    assert gitenv.find_program("vcs", ["rel"]) is None
    stub.chmod(0o644)
    assert gitenv.find_program("vcs", [str(tmp_path / "rel")]) is None


def test_beside_python_keeps_a_dot_dot_after_a_link(tmp_path, monkeypatch):
    # `<tmp>/link/../bin` with `link` -> `real/sub` is `real/bin`; `abspath` would give
    # `<tmp>/bin`.
    (tmp_path / "real" / "sub").mkdir(parents=True)
    (tmp_path / "link").symlink_to(tmp_path / "real" / "sub")
    executable = os.path.join(str(tmp_path / "link"), "..", "bin", "python")
    monkeypatch.setattr(sys, "executable", executable)
    assert gitenv.beside_python() == os.path.join(str(tmp_path / "link"), "..", "bin")


def test_beside_python_is_empty_when_python_does_not_know_its_path(monkeypatch):
    monkeypatch.setattr(sys, "executable", "")
    assert gitenv.beside_python() == ""


def test_beside_python_does_not_follow_a_linked_interpreter(tmp_path, monkeypatch):
    # Under pipx or uv tool the environment's python is a link into the base Python; `vcs` is
    # in the environment's own bin/, where the link is.
    env_bin = tmp_path / "env" / "bin"
    env_bin.mkdir(parents=True)
    (env_bin / "python").symlink_to(sys.executable)
    monkeypatch.setattr(sys, "executable", str(env_bin / "python"))
    assert gitenv.beside_python() == str(env_bin)


def test_find_vcs_looks_beside_python_when_path_has_none(only_git, tmp_path, monkeypatch):
    beside = _beside(tmp_path, monkeypatch)
    assert gitenv.find_vcs() is None
    stub = _recording_vcs(beside, tmp_path / "log", "beside")
    assert gitenv.find_vcs() == str(stub)


def test_vcs_import_runs_the_vcs_it_is_given_not_one_looked_up_again(only_git, tmp_path):
    log = tmp_path / "log"
    _recording_vcs(only_git, log, "path")
    given = _recording_vcs(tmp_path / "checked", log, "given")
    (tmp_path / "into").mkdir()
    status, printed = sync.vcs_import(
        str(given), tmp_path / "into", "repositories: {}\n", dict(os.environ)
    )
    assert status == 0, printed
    assert [line.split()[:2] for line in log.read_text().splitlines()] == [["given", "import"]]


def test_require_tools_refuses_when_no_vcs_is_found(only_git, tmp_path, monkeypatch):
    no_vcs_beside_interpreter(monkeypatch, tmp_path)
    with pytest.raises(Refusal, match="`vcs` is not found on PATH or in"):
        sync.require_tools()


def test_the_refusal_names_only_path_when_python_does_not_know_its_path(only_git, monkeypatch):
    monkeypatch.setattr(sys, "executable", "")
    with pytest.raises(Refusal) as refused:
        sync.require_tools()
    assert str(refused.value) == (
        "`vcs` is not found on PATH (empty and relative PATH entries are not searched). "
        + sync.VCS_HINT
    )


# --- init and sync ------------------------------------------------------------------------


def test_init_and_sync_clone_with_the_vcs_beside_python(only_git, tmp_path, monkeypatch, capsys):
    log = tmp_path / "log"
    beside = _beside(tmp_path, monkeypatch)
    _recording_vcs(beside, log, "beside")
    remotes = tmp_path / "remotes"
    a, b = make_remote(remotes, "a"), make_remote(remotes, "b")
    manifest = write_manifest(
        tmp_path / "m.manifest.yaml",
        {"format": 1, "repositories": {"a": repo(a, "main")}},
    )
    system = tmp_path / "sys"
    system.mkdir()
    assert run(system, "init", "../m.manifest.yaml", "--yes") == 0, capsys.readouterr().err
    assert (system / "src" / "a" / "README").is_file()
    rewrite_manifest(manifest, lambda data: data["repositories"].update(b=repo(b, "main")))
    assert run(system, "sync") == 0, capsys.readouterr().err
    assert (system / "src" / "b" / "README").is_file()
    lines = log.read_text().splitlines()
    assert [line.split()[:2] for line in lines if " import " in f"{line} "] == [
        ["beside", "import"],
        ["beside", "import"],
    ], lines


def test_add_distro_clones_with_the_vcs_beside_python(only_git, tmp_path, monkeypatch, capsys):
    log = tmp_path / "log"
    _recording_vcs(_beside(tmp_path, monkeypatch), log, "beside")
    remote = make_remote(tmp_path / "remotes", "a")
    write_manifest(
        tmp_path / "m.manifest.yaml",
        {
            "format": 1,
            "distros": ["jazzy", "rolling"],
            "layers": ["core"],
            "repositories": {"a": repo(remote, "main", "core")},
        },
    )
    system = tmp_path / "sys"
    system.mkdir()
    init = ("init", "../m.manifest.yaml", "--distro-dirs", "--distro", "jazzy", "--yes")
    assert run(system, *init) == 0, capsys.readouterr().err
    assert run(system, "add-distro", "rolling", "--yes") == 0, capsys.readouterr().err
    assert (system / "rolling" / "core" / "src" / "a" / "README").is_file()
    lines = log.read_text().splitlines()
    assert [line.split()[:2] for line in lines if " import " in f"{line} "] == [
        ["beside", "import"],
        ["beside", "import"],
    ], lines


def test_a_vcs_on_path_comes_before_the_one_beside_python(only_git, tmp_path, monkeypatch, capsys):
    log = tmp_path / "log"
    _recording_vcs(only_git, log, "path")
    _recording_vcs(_beside(tmp_path, monkeypatch), log, "beside")
    remote = make_remote(tmp_path / "remotes", "a")
    write_manifest(
        tmp_path / "m.manifest.yaml", {"format": 1, "repositories": {"a": repo(remote, "main")}}
    )
    system = tmp_path / "sys"
    system.mkdir()
    assert run(system, "init", "../m.manifest.yaml", "--yes") == 0, capsys.readouterr().err
    labels = {line.split()[0] for line in log.read_text().splitlines()}
    assert labels == {"path"}, log.read_text()
