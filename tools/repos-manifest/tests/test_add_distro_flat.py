"""`add-distro` on a flat system: the system's one distro is moved into a directory of its own,
without cloning again, then the new distro is added. Each refusal of the move changes nothing;
a run stopped at any step is finished by `add-distro` of the same name, from `moving.yaml`
alone, to the same end as a run that was not stopped; meanwhile every other command refuses
and names that command."""

import io
import os
import shutil
import signal
import subprocess
from pathlib import Path

import pytest
import yaml

from helpers import commit_file, git, make_remote, repo, run, settled, snapshot, write_manifest
from repos_manifest import add_distro, build
from repos_manifest.signals import Stopped
from repos_manifest.system import SETUP_TEXT, hold_build_lock

STUB = Path(__file__).parent / "fixtures" / "stub_colcon"


@pytest.fixture
def stub(vcs, monkeypatch, tmp_path):
    """The stand-in colcon first on PATH (as in test_build.py), so `build` writes real output."""
    os.chmod(STUB / "colcon", 0o755)
    monkeypatch.setenv("PATH", f"{STUB}{os.pathsep}{os.environ['PATH']}")
    monkeypatch.setenv("STUB_COLCON_LOG", str(tmp_path / "colcon.log"))
    for variable in build.PREFIX_VARIABLES + ("STUB_SOURCED", "COLCON_DEFAULTS_FILE"):
        monkeypatch.delenv(variable, raising=False)
    monkeypatch.setenv("COLCON_HOME", str(tmp_path / "colcon-home"))


def _manifest(tmp_path, distros=("jazzy", "rolling", "humble")):
    """`u` in the unnamed layer, `c` in core, each with a branch per distro."""
    remotes = tmp_path / "remotes"
    for name in ("u", "c"):
        if not (remotes / name).exists():
            make_remote(remotes, name, branches=["jazzy", "rolling", "humble"])
    data = {
        "format": 1,
        "distros": list(distros),
        "layers": ["core"],
        "repositories": {
            "u": repo(remotes / "u", "jazzy"),
            "c": repo(remotes / "c", "jazzy", "core"),
        },
    }
    for name in ("u", "c"):
        data["repositories"][name]["distros"] = {
            "rolling": {"version": "rolling"},
            "humble": {"version": "humble"},
        }
    return write_manifest(tmp_path / "m.manifest.yaml", data)


def _flat(tmp_path, name="sys", built=True):
    """A flat system for jazzy, built once by the stand-in colcon: output in each layer, the
    build record and a `setup.bash` that sources the last layer."""
    system = tmp_path / name
    system.mkdir()
    assert run(system, "init", "../m.manifest.yaml", "--distro", "jazzy", "--yes") == 0
    if built:
        assert run(system, "build") == 0
        # The stand-in writes install/ only; colcon writes build/ and log/ beside it too.
        for layer in (system, system / "core"):
            for output in ("build/c", "log/latest_build"):
                (layer / output).mkdir(parents=True)
                (layer / output / "file.txt").write_text("output\n")
    return system


@pytest.fixture
def flat(stub, tmp_path, capsys):
    _manifest(tmp_path)
    system = _flat(tmp_path)
    capsys.readouterr()
    return system


def _config(system):
    return yaml.safe_load((system / ".repos-manifest/config.yaml").read_text())


def _tree(system):
    """The paths below the system directory, without the inside of the clones' .git and the
    lock files, and config.yaml and state.yaml without the commits."""
    paths = sorted(
        path
        for path in settled(snapshot(system))
        if ".git" not in path.split("/")[:-1] and not path.endswith(".lock")
    )
    state = yaml.safe_load((system / ".repos-manifest/state.yaml").read_text())
    for entry in state["distros"].values():
        for record in entry["repos"].values():
            record.pop("commit")
    return paths, (system / ".repos-manifest/config.yaml").read_text(), state


def _unlocked(found):
    return {path: entry for path, entry in found.items() if not path.endswith(".lock")}


def refused(system, capsys, *argv, expect):
    """`add-distro` is refused with exit status 1 and `expect` in its message, and nothing
    below the test's directory changes."""
    top = system.parent
    before = snapshot(top)
    assert run(system, "add-distro", *argv) == 1
    assert snapshot(top) == before
    err = capsys.readouterr().err
    assert expect in err, err
    return err


# --- The move ------------------------------------------------------------------------------


def test_the_move_then_the_add(flat, capsys, monkeypatch):
    system = flat
    assert (system / "core/build").is_dir() and (system / "build").is_dir()
    assert (system / ".repos-manifest/built-jazzy.yaml").is_file()
    clone = system / "core/src/c"
    (clone / "left-here.txt").write_text("untracked, moves with its clone\n")
    inode = os.stat(clone).st_ino
    commit = git("rev-parse", "HEAD", cwd=clone)
    imported = []
    real_run = subprocess.run

    def watching(argv, *args, **kwargs):
        if argv and os.path.basename(str(argv[0])) == "vcs":
            imported.append(f"{' '.join(map(str, argv))} in {kwargs.get('cwd') or os.getcwd()}")
        return real_run(argv, *args, **kwargs)

    monkeypatch.setattr(subprocess, "run", watching)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    out = capsys.readouterr().out
    assert f"will move distro jazzy into {system}/jazzy/\n" in out
    assert "  core/ -> jazzy/core/\n  src/ -> jazzy/src/\n" in out
    assert "  config.yaml: layout flat -> distro-dirs\n" in out
    assert add_distro.REMOVES.format(distro="jazzy") in out
    assert f"Moved distro jazzy into {system}/jazzy/." in out
    assert out.endswith("Distro rolling is added.\n")
    assert sorted(os.listdir(system)) == [".repos-manifest", "jazzy", "rolling"]
    # The clones are the same directories, moved: nothing of jazzy was cloned again.
    moved = system / "jazzy/core/src/c"
    assert os.stat(moved).st_ino == inode
    assert (moved / "left-here.txt").is_file()
    assert git("rev-parse", "HEAD", cwd=moved) == commit
    assert (system / "jazzy/src/u/.git").is_dir()
    assert all("jazzy" not in str(where) for where in imported), imported
    # Output, the build record and the tool's setup.bash are gone; a new setup.bash is there.
    for gone in ("jazzy/core/build", "jazzy/core/install", "jazzy/core/log"):
        assert not os.path.lexists(system / gone)
    for gone in ("jazzy/build", "jazzy/install", "jazzy/log"):
        assert not os.path.lexists(system / gone)
    assert not os.path.lexists(system / ".repos-manifest/built-jazzy.yaml")
    assert (system / "jazzy/setup.bash").read_text() == SETUP_TEXT
    assert not os.path.lexists(system / ".repos-manifest/moving.yaml")
    resolved = system / ".repos-manifest/resolved"
    assert sorted(os.listdir(resolved)) == ["jazzy", "rolling"]
    assert (resolved / "jazzy/core.repos").is_file()
    assert (resolved / "jazzy/.repos-manifest-output").is_file()
    assert _config(system) == {
        "manifest": "../m.manifest.yaml",
        "layout": "distro-dirs",
        "distros": {"jazzy": {}, "rolling": {}},
    }
    assert (system / "rolling/core/src/c/BRANCH").read_text() == "rolling\n"
    # Both distros work: sync finds jazzy's clones where they are, and build builds it whole.
    assert run(system, "sync") == 0
    assert git("rev-parse", "HEAD", cwd=moved) == commit
    assert run(system, "build", "--distro", "jazzy") == 0
    assert (system / "jazzy/core/install").is_dir()
    assert run(system, "status") == 0


def test_a_setup_bash_the_tool_did_not_write_is_left(flat, capsys):
    system = flat
    (system / "setup.bash").write_text("# a person's own\n")
    assert run(system, "add-distro", "rolling", "--yes") == 0
    out = capsys.readouterr().out
    assert f"{system}/setup.bash: not written by this tool; it is left where it is" in out
    assert (system / "setup.bash").read_text() == "# a person's own\n"
    assert (system / "jazzy/setup.bash").read_text() == SETUP_TEXT


def test_the_new_distro_may_be_named_as_a_layer(stub, tmp_path, capsys):
    # `core` is a layer directory before the move and free after it.
    _manifest(tmp_path, distros=("jazzy", "core"))
    system = _flat(tmp_path, built=False)
    assert run(system, "add-distro", "core", "--yes") == 0
    assert (system / "jazzy/core/src/c/.git").is_dir()
    assert (system / "core/core/src/c/.git").is_dir()


def test_the_question_names_the_move_and_no_changes_nothing(flat, capsys, monkeypatch):
    system = flat

    class Terminal(io.StringIO):
        def isatty(self):
            return True

    monkeypatch.setattr("sys.stdin", Terminal("n\n"))
    before = snapshot(system.parent)
    assert run(system, "add-distro", "rolling") == 1
    assert snapshot(system.parent) == before
    out = capsys.readouterr().out
    assert f"Move distro jazzy into {system}/jazzy/ and add distro rolling" in out
    assert out.endswith("Nothing was changed.\n")


# --- The manifest's recorded path ------------------------------------------------------------


def _manifest_in_clone(system, absolute):
    """config.yaml names a copy of the manifest kept in core's clone (an untracked file)."""
    inside = system / "core/src/c/m.manifest.yaml"
    inside.write_text((system.parent / "m.manifest.yaml").read_text())
    config = _config(system)
    config["manifest"] = str(inside) if absolute else "core/src/c/m.manifest.yaml"
    (system / ".repos-manifest/config.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
    return inside


@pytest.mark.parametrize("absolute", [False, True])
def test_a_manifest_inside_a_clone_is_recorded_at_its_new_place(flat, capsys, absolute):
    system = flat
    _manifest_in_clone(system, absolute)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    out = capsys.readouterr().out
    new = (
        str(system / "jazzy/core/src/c/m.manifest.yaml")
        if absolute
        else ("jazzy/core/src/c/m.manifest.yaml")
    )
    assert _config(system)["manifest"] == new
    assert "  config.yaml: manifest " in out and f" -> {new}\n" in out
    assert run(system, "sync") == 0
    assert run(system, "show", "--distro", "rolling") == 0


def test_a_manifest_reached_through_a_link_from_outside_is_refused(flat, capsys):
    system = flat
    inside = _manifest_in_clone(system, False)
    (system / "m.link.yaml").symlink_to(inside)
    config = _config(system)
    config["manifest"] = "m.link.yaml"
    (system / ".repos-manifest/config.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect="the manifest m.link.yaml is " + str(inside),
    )


def test_a_base_that_leaves_the_moved_directories_is_refused(flat, capsys):
    system = flat
    inside = _manifest_in_clone(system, False)
    data = yaml.safe_load(inside.read_text())
    (system.parent / "common.yaml").write_text("format: 1\nrepositories: {}\n")
    data["base"] = "../../../../common.yaml"
    inside.write_text(yaml.safe_dump(data, sort_keys=False))
    assert run(system, "show") == 0  # the base is read before the move
    capsys.readouterr()
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect="../../../../common.yaml is a relative path between a directory that moves and"
        " one that does not",
    )


def test_a_local_fetch_from_inside_a_moved_directory_is_refused(flat, capsys):
    system = flat
    config = _config(system)
    config["fetch_from"] = {"prefix": f"{system}/core/src/"}
    (system / ".repos-manifest/config.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
    refused(system, capsys, "rolling", "--yes", expect="`fetch_from.prefix`")


# --- Refusals ------------------------------------------------------------------------------


def test_local_work_moves_with_its_clone(flat, capsys):
    # A changed tracked file, a commit on a local branch and a checkout of a tag whose commit is
    # on no branch of origin: the move renames the clone, and all three are there after it.
    system = flat
    clone = system / "core/src/c"
    git("checkout", "-q", "-b", "local", cwd=clone)
    local = commit_file(clone, "local.txt", "not pushed\n")
    git("checkout", "-q", "--detach", "jazzy", cwd=clone)
    tagged = commit_file(clone, "tagged.txt", "on a tag only\n")
    git("tag", "v1", cwd=clone)
    git("push", "-q", "origin", "v1", cwd=clone)
    git("checkout", "-q", "v1", cwd=clone)
    (clone / "BRANCH").write_text("changed here\n")
    assert run(system, "add-distro", "rolling", "--yes") == 0
    moved = system / "jazzy/core/src/c"
    assert git("status", "--porcelain", cwd=moved) == "M BRANCH"
    assert git("rev-parse", "local", cwd=moved) == local
    assert git("rev-parse", "HEAD", cwd=moved) == tagged
    assert git("describe", "--tags", "--exact-match", cwd=moved) == "v1"
    assert (moved / "BRANCH").read_text() == "changed here\n"


def test_a_clone_with_a_linked_work_tree(flat, capsys, tmp_path):
    system = flat
    git("worktree", "add", "-q", str(tmp_path / "wt"), "-b", "wt", cwd=system / "core/src/c")
    err = refused(system, capsys, "rolling", "--yes", expect="has linked work trees")
    assert str(tmp_path / "wt") in err


def test_a_clone_that_is_a_linked_work_tree(flat, capsys, tmp_path):
    system = flat
    git("worktree", "add", "-q", str(system / "core/src/w"), "-b", "w", cwd=tmp_path / "remotes/u")
    refused(
        system, capsys, "rolling", "--yes", expect=f"{system}/core/src/w: is a linked work tree"
    )


def test_a_nested_repo_no_manifest_names_is_checked(flat, capsys):
    system = flat
    nested = system / "core/src/c/vendor/x"
    nested.mkdir(parents=True)
    git("init", "-q", "-b", "main", cwd=nested)
    commit_file(nested, "f.txt", "one\n")
    git("worktree", "add", "-q", str(system.parent / "nested-wt"), "-b", "wt", cwd=nested)
    refused(system, capsys, "rolling", "--yes", expect=f"{nested}: has linked work trees")


@pytest.mark.parametrize("holder", ["sync", "build"])
def test_the_distros_lock_held(flat, capsys, holder):
    system = flat
    lock = hold_build_lock(system, "jazzy", holder=holder)
    try:
        refused(
            system,
            capsys,
            "rolling",
            "--yes",
            expect=f"a {holder} of distro jazzy is still running",
        )
    finally:
        os.close(lock)


def test_the_distros_directory_exists(flat, capsys):
    system = flat
    (system / "jazzy").mkdir()
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{system}/jazzy: exists, and the move would create it",
    )


def test_a_name_that_is_an_entry_that_does_not_move(flat, capsys, tmp_path):
    system = flat
    (system / "worktrees").mkdir()
    _manifest(tmp_path, distros=("jazzy", "worktrees"))
    refused(
        system,
        capsys,
        "worktrees",
        "--yes",
        expect=f"{system}/worktrees: exists, does not move, and add-distro would create it",
    )


def test_an_entry_on_another_filesystem(flat, capsys, monkeypatch):
    system = flat
    device = add_distro._device

    def other(path):
        return device(path) + 1 if Path(path).name == "core" else device(path)

    monkeypatch.setattr(add_distro, "_device", other)
    refused(system, capsys, "rolling", "--yes", expect=f"{system}/core: is on another filesystem")


@pytest.mark.parametrize("where", ["core/build", "build"])
def test_a_link_named_build_is_refused_and_not_followed(flat, capsys, tmp_path, where):
    # Refused before the question: the move never removes through a link.
    system = flat
    outside = tmp_path / "outside"
    outside.mkdir()
    (outside / "keep.txt").write_text("not the system's\n")
    shutil.rmtree(system / where)
    (system / where).symlink_to(outside)
    refused(system, capsys, "rolling", "--yes", expect=f"{system}/{where}: is a link")
    assert (outside / "keep.txt").is_file()


def test_a_link_that_appears_at_build_during_a_stopped_move_is_not_followed(
    flat, capsys, tmp_path, monkeypatch
):
    system = flat
    stop = _stop_after(monkeypatch, "_move_resolved")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    outside = tmp_path / "outside"
    outside.mkdir()
    (outside / "keep.txt").write_text("not the system's\n")
    shutil.rmtree(system / "jazzy/core/build")
    (system / "jazzy/core/build").symlink_to(outside)
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    err = capsys.readouterr().err
    assert f"{system}/jazzy/core/build: is a link" in err
    assert "run `repos-manifest add-distro rolling` to finish it" in err
    assert (outside / "keep.txt").is_file()


# --- Stops and their resume ----------------------------------------------------------------


def _stop_after(monkeypatch, step, calls=1):
    """Stop the run with SIGINT once `step` of add_distro has returned `calls` times; `undo()`
    on what is returned puts the step back, and nothing of the test's other patches."""
    original = getattr(add_distro, step)
    done = []

    def stopping(*args, **kwargs):
        result = original(*args, **kwargs)
        done.append(True)
        if len(done) == calls:
            raise Stopped(signal.SIGINT)
        return result

    monkeypatch.setattr(add_distro, step, stopping)
    return _Undo(monkeypatch, step, original)


class _Undo:
    """Puts one patched step back, through the test's monkeypatch, so a failing test leaves
    nothing patched for the next."""

    def __init__(self, monkeypatch, step, original):
        self.args = (monkeypatch, step, original)

    def undo(self):
        monkeypatch, step, original = self.args
        monkeypatch.setattr(add_distro, step, original)


def _uninterrupted(tmp_path, capsys):
    whole = _flat(tmp_path, name="whole")
    assert run(whole, "add-distro", "rolling", "--yes") == 0
    capsys.readouterr()
    return whole


COMMANDS = [
    ("sync",),
    ("build",),
    ("status",),
    ("show",),
    ("init", "../m.manifest.yaml", "--distro", "jazzy", "--yes"),
    ("add-distro", "humble", "--yes"),
]


def _every_command_refuses(system, capsys):
    for argv in COMMANDS:
        before = _unlocked(snapshot(system.parent))
        assert run(system, *argv) == 1, argv
        assert _unlocked(snapshot(system.parent)) == before, argv
        err = capsys.readouterr().err
        assert "a move of this system into a directory per distro was stopped" in err, (argv, err)
        assert "`repos-manifest add-distro rolling` to finish it" in err, (argv, err)


STEPS = [
    "_write_marker",  # 2
    "_remove_record_and_setup",  # 3
    "_move_entries",  # 4
    "_move_resolved",  # 5
    "_remove_output",  # 6
    "_write_config",  # 7
]


@pytest.mark.parametrize("step", STEPS)
def test_a_stop_after_a_step_is_finished_by_add_distro(flat, tmp_path, capsys, monkeypatch, step):
    system = flat
    stop = _stop_after(monkeypatch, step)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    err = capsys.readouterr().err
    assert (
        "stopped by SIGINT; a move of this system into a directory per distro was stopped; run"
        " `repos-manifest add-distro rolling` to finish it"
    ) in err
    stop.undo()
    assert (system / ".repos-manifest/moving.yaml").is_file()
    _every_command_refuses(system, capsys)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    whole = _uninterrupted(tmp_path, capsys)
    assert _tree(system) == _tree(whole)


def test_a_stop_after_the_last_step_leaves_a_system_add_distro_adds_to(
    flat, tmp_path, capsys, monkeypatch
):
    system = flat
    stop = _stop_after(monkeypatch, "_finish_move")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    assert not os.path.lexists(system / ".repos-manifest/moving.yaml")
    assert _config(system)["layout"] == "distro-dirs"
    assert run(system, "status") == 0
    assert run(system, "add-distro", "rolling", "--yes") == 0
    whole = _uninterrupted(tmp_path, capsys)
    assert _tree(system) == _tree(whole)


def test_a_stop_between_two_renames(flat, tmp_path, capsys, monkeypatch):
    system = flat
    stop = _stop_after(monkeypatch, "_rename", calls=1)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    assert (system / "jazzy/core").is_dir() and (system / "src").is_dir()
    _every_command_refuses(system, capsys)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    whole = _uninterrupted(tmp_path, capsys)
    assert _tree(system) == _tree(whole)


def test_a_stop_partway_through_the_removal(flat, tmp_path, capsys, monkeypatch):
    system = flat
    original = add_distro._remove_output_dir

    def partly(path, mounts):
        # One file of the first directory there is removed, then the run is stopped.
        files = sorted(p for p in Path(path).rglob("*") if p.is_file())
        if not files:
            return original(path, mounts)
        files[0].unlink()
        raise Stopped(signal.SIGINT)

    monkeypatch.setattr(add_distro, "_remove_output_dir", partly)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    monkeypatch.setattr(add_distro, "_remove_output_dir", original)
    assert (system / "jazzy/core/build").is_dir()
    _every_command_refuses(system, capsys)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    whole = _uninterrupted(tmp_path, capsys)
    assert _tree(system) == _tree(whole)


def test_both_a_source_and_its_target_stop_the_resume(flat, capsys, monkeypatch):
    system = flat
    stop = _stop_after(monkeypatch, "_rename", calls=1)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    (system / "jazzy/src").mkdir()
    capsys.readouterr()
    before = _unlocked(snapshot(system.parent))
    assert run(system, "add-distro", "rolling", "--yes") == 1
    assert _unlocked(snapshot(system.parent)) == before
    err = capsys.readouterr().err
    assert f"{system}/src and {system}/jazzy/src are both there" in err
    assert "run `repos-manifest add-distro rolling` to finish it" in err


def test_a_resume_reads_no_manifest_before_the_move_is_finished(
    flat, tmp_path, capsys, monkeypatch
):
    system = flat
    stop = _stop_after(monkeypatch, "_move_entries")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    (tmp_path / "m.manifest.yaml").rename(tmp_path / "away.yaml")
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    captured = capsys.readouterr()
    assert f"Moved distro jazzy into {system}/jazzy/." in captured.out
    assert "the manifest is what failed; distro jazzy is moved into" in captured.err
    assert not os.path.lexists(system / ".repos-manifest/moving.yaml")
    assert _config(system) == {
        "manifest": "../m.manifest.yaml",
        "layout": "distro-dirs",
        "distros": {"jazzy": {}},
    }
    assert (system / "jazzy/core/src/c/.git").is_dir()
    (tmp_path / "away.yaml").rename(tmp_path / "m.manifest.yaml")
    assert run(system, "add-distro", "rolling", "--yes") == 0


def test_a_resume_of_another_name_is_refused(flat, capsys, monkeypatch):
    system = flat
    stop = _stop_after(monkeypatch, "_write_marker")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    capsys.readouterr()
    before = _unlocked(snapshot(system.parent))
    assert run(system, "add-distro", "humble", "--yes") == 1
    assert _unlocked(snapshot(system.parent)) == before
    assert "Run `repos-manifest add-distro rolling` to finish it" in capsys.readouterr().err


class _Terminal(io.StringIO):
    def isatty(self):
        return True


def test_a_resume_then_no_says_the_move_was_done(flat, capsys, monkeypatch):
    # The resume finished the move in this run, so declining the add does not say that
    # nothing was changed.
    system = flat
    stop = _stop_after(monkeypatch, "_move_entries")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    capsys.readouterr()
    monkeypatch.setattr("sys.stdin", _Terminal("n\n"))
    assert run(system, "add-distro", "rolling") == 1
    out = capsys.readouterr().out
    assert f"Moved distro jazzy into {system}/jazzy/." in out
    assert "Nothing was changed." not in out
    assert out.endswith(
        f"Distro jazzy is moved into {system}/jazzy/, and nothing more was changed.\n"
    )
    assert not os.path.lexists(system / ".repos-manifest/moving.yaml")
    assert _config(system)["distros"] == {"jazzy": {}}


def test_a_marker_read_before_another_run_finished_the_move_is_not_replayed(
    flat, capsys, monkeypatch
):
    # Two runs ordered by hand: the second reads moving.yaml, the first then finishes the move
    # and adds the distro, then the second takes the lock. It acts on the disk as it is then.
    system = flat
    stop = _stop_after(monkeypatch, "_write_marker")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    real_lock = add_distro.hold_build_lock
    finished = []

    def first_finishes_then_lock(*args, **kwargs):
        if not finished:
            finished.append(True)
            assert run(system, "add-distro", "rolling", "--yes") == 0
            finished.append(_unlocked(snapshot(system.parent)))
        return real_lock(*args, **kwargs)

    monkeypatch.setattr(add_distro, "hold_build_lock", first_finishes_then_lock)
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    assert _unlocked(snapshot(system.parent)) == finished[1]
    err = capsys.readouterr().err
    assert "distro rolling is already recorded in this system" in err
    assert sorted(os.listdir(system / ".repos-manifest/resolved")) == ["jazzy", "rolling"]


def test_a_manifest_reached_through_a_link_inside_a_moved_directory_is_refused(flat, capsys):
    # An absolute link inside core's clone to a file beside it would name nothing after the move.
    system = flat
    inside = _manifest_in_clone(system, False)
    (system / "core/src/c/m.link.yaml").symlink_to(inside)
    config = _config(system)
    config["manifest"] = "core/src/c/m.link.yaml"
    (system / ".repos-manifest/config.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect="the manifest core/src/c/m.link.yaml is reached through a link",
    )


@pytest.mark.parametrize("where", ["core/build", "build", "core/install/share"])
def test_a_manifest_below_output_the_move_removes_is_refused(flat, capsys, where):
    system = flat
    (system / where).mkdir(parents=True, exist_ok=True)
    (system / where / "m.yaml").write_text((system.parent / "m.manifest.yaml").read_text())
    config = _config(system)
    config["manifest"] = f"{where}/m.yaml"
    (system / ".repos-manifest/config.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
    removed = "/".join(where.split("/")[: 1 if where == "build" else 2])
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"the manifest {where}/m.yaml is below {system}/{removed}, which the move removes",
    )


def test_a_layer_that_is_not_a_directory_is_refused(flat, capsys, tmp_path):
    system = flat
    (system / "core").rename(tmp_path / "core-away")
    (system / "core").write_text("a file at a layer's place\n")
    refused(system, capsys, "rolling", "--yes", expect=f"{system}/core: is not a directory")


@pytest.mark.parametrize(
    "step, where, expect",
    [
        ("_move_resolved", "jazzy/core", "is not a directory, so the move cannot remove"),
        ("_write_marker", "jazzy", "is there and is not a directory"),
    ],
)
def test_a_file_at_a_place_the_resume_needs_is_named_and_then_finished(
    flat, capsys, monkeypatch, step, where, expect
):
    # A stop the rerun alone cannot finish says what to do first; done, the rerun finishes.
    system = flat
    stop = _stop_after(monkeypatch, step)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    if os.path.isdir(system / where):
        shutil.rmtree(system / where)
    (system / where).write_text("in the way\n")
    capsys.readouterr()
    for _ in range(2):
        assert run(system, "add-distro", "rolling", "--yes") == 1
        err = capsys.readouterr().err
        assert f"{system}/{where}: {expect}" in err, err
        assert "Move it out of the way; a move of this system" in err, err
        assert "run `repos-manifest add-distro rolling` to finish it" in err, err
    (system / where).unlink()
    assert run(system, "add-distro", "rolling", "--yes") == 0


def _other_device_below_build(monkeypatch):
    """`_device` says each `build/c` is on another filesystem (a mount, say)."""
    device = add_distro._device

    def other(path):
        path = Path(path)
        moved = path.name == "c" and path.parent.name == "build"
        return device(path) + 1 if moved else device(path)

    monkeypatch.setattr(add_distro, "_device", other)


def test_a_mount_below_output_the_move_removes_is_refused(flat, capsys, monkeypatch):
    system = flat
    _other_device_below_build(monkeypatch)
    err = refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{system}/core/build/c: is on another filesystem than {system}, below"
        f" {system}/core/build, which the move removes",
    )
    assert f"{system}/build/c: is on another filesystem" in err


def test_the_removal_does_not_cross_into_another_filesystem(flat, capsys, monkeypatch):
    # A mount that appears below build/ while the move is stopped is not emptied.
    system = flat
    stop = _stop_after(monkeypatch, "_move_resolved")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    _other_device_below_build(monkeypatch)
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    err = capsys.readouterr().err
    assert f"{system}/jazzy/core/build/c: is on another filesystem" in err, err
    assert "run `repos-manifest add-distro rolling` to finish it" in err, err
    assert (system / "jazzy/core/build/c/file.txt").is_file()
    monkeypatch.setattr(add_distro, "_device", lambda path: os.lstat(path).st_dev)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert not os.path.lexists(system / "jazzy/core/build")


def test_a_link_inside_build_is_removed_not_followed(flat, capsys, tmp_path):
    system = flat
    outside = tmp_path / "outside"
    outside.mkdir()
    (outside / "keep.txt").write_text("not the system's\n")
    (system / "core/build/c/out").symlink_to(outside)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert (outside / "keep.txt").is_file()
    assert not os.path.lexists(system / "jazzy/core/build")


@pytest.mark.parametrize("step", ["_write_marker", "_move_resolved"])
def test_a_resume_moves_only_recorded_layers_and_reserved_entries(flat, capsys, monkeypatch, step):
    # A name added to moving.yaml by hand is refused: nothing of it is moved or removed.
    system = flat
    stop = _stop_after(monkeypatch, step)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    (system / "extra/build").mkdir(parents=True)
    (system / "extra/build/keep.txt").write_text("a person's\n")
    marker = system / ".repos-manifest/moving.yaml"
    data = yaml.safe_load(marker.read_text())
    data["move"].append("extra")
    marker.write_text(yaml.safe_dump(data, sort_keys=False))
    capsys.readouterr()
    err = refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect="`move` names extra, which is neither a layer recorded for distro jazzy nor one"
        " of src, build, install, log",
    )
    assert "Take it out of `move`, then run `repos-manifest add-distro rolling` again" in err
    data["move"].remove("extra")
    marker.write_text(yaml.safe_dump(data, sort_keys=False))
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert (system / "extra/build/keep.txt").is_file()


def test_a_layers_build_on_another_filesystem_is_refused(flat, capsys, monkeypatch):
    system = flat
    device = add_distro._device

    def other(path):
        path = Path(path)
        mounted = path.name == "build" and path.parent.name == "core"
        return device(path) + 1 if mounted else device(path)

    monkeypatch.setattr(add_distro, "_device", other)
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{system}/core/build: is on another filesystem than {system}, and the move"
        " removes it",
    )


def test_mount_points_are_field_5_of_mountinfo_with_escapes_decoded():
    text = (
        b"22 1 8:1 / / rw,relatime shared:1 - ext4 /dev/sda1 rw\n"
        b"97 22 8:1 /home/me/data /home/me/sys/core/build/my\\040data rw,relatime shared:1"
        b" - ext4 /dev/sda1 rw\n"
        b"98 22 0:50 / /home/me/tab\\011and\\134back rw - tmpfs tmpfs rw\n"
    )
    assert add_distro.mount_points(text) == {
        "/",
        "/home/me/sys/core/build/my data",
        "/home/me/tab\tand\\back",
    }


def test_mount_points_keep_a_carriage_return_in_a_mount_point():
    text = b"22 1 8:1 / /s/build/x\ry rw - ext4 /dev/x rw\n"
    assert add_distro.mount_points(text) == {"/s/build/x\ry"}


def test_mount_points_of_this_process_include_the_root():
    found = add_distro.mount_points()
    if found is None:
        pytest.skip("/proc/self/mountinfo cannot be read here")
    assert "/" in found


def _bind_mounts_below_build(monkeypatch, system, *below):
    """`mount_points` names `<layer>/build/<below>` of each layer, at its place now and after
    the move: a bind mount of a directory of the system's own filesystem, which neither the
    device comparison nor `os.path.ismount` sees."""
    real = add_distro.mount_points()
    if real is None:
        pytest.skip("/proc/self/mountinfo cannot be read here")
    points = set(real)
    for top in (system, system / "jazzy"):
        for layer in (top, top / "core"):
            for each in below:
                points.add(os.path.realpath(layer / "build" / each))
    monkeypatch.setattr(add_distro, "mount_points", lambda: frozenset(points))


@pytest.mark.parametrize("below", ["c", "c/file.txt"])
def test_a_bind_mount_below_output_is_refused(flat, capsys, monkeypatch, below):
    # c/file.txt: a mount of a file, which no walk of the directories below build/ meets.
    system = flat
    _bind_mounts_below_build(monkeypatch, system, below)
    real = os.path.realpath(system)
    err = refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{real}/core/build/{below}: is a mount point, below {system}/core/build, which"
        " the move removes",
    )
    assert f"{real}/build/{below}: is a mount point" in err


def test_the_pre_walk_reads_the_mount_points_it_is_given(flat):
    system = flat
    mounts = frozenset({os.path.realpath(system / "core/build/c/file.txt")})
    problems = add_distro.output_device_problems(
        system, ["core", "build"], os.lstat(system).st_dev, mounts
    )
    assert problems == [
        f"{os.path.realpath(system)}/core/build/c/file.txt: is a mount point, below"
        f" {system}/core/build, which the move removes; it does not remove a mount point or what"
        " is in it"
    ]
    mounts = frozenset({os.path.realpath(system / "build")})
    problems = add_distro.output_device_problems(
        system, ["core", "build"], os.lstat(system).st_dev, mounts
    )
    assert problems == [
        f"{system}/build: is a mount point, and the move removes it; it does not remove a mount"
        " point or what is in it"
    ]


@pytest.mark.parametrize("below", ["c", "c/file.txt"])
def test_the_removal_reads_the_mount_points_it_is_given(flat, below):
    system = flat
    top = system / "core/build"
    mounts = frozenset({os.path.realpath(top / below)})
    with pytest.raises(add_distro.ManifestError, match="is a mount point"):
        add_distro._remove_output_dir(top, mounts)
    assert (top / "c/file.txt").is_file()


def test_the_removal_does_not_descend_into_a_bind_mount(flat, capsys, monkeypatch):
    # A bind mount that appears below build/ while the move is stopped is not emptied.
    system = flat
    stop = _stop_after(monkeypatch, "_move_resolved")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    real = add_distro.mount_points
    _bind_mounts_below_build(monkeypatch, system, "c")
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    err = capsys.readouterr().err
    assert f"{os.path.realpath(system)}/jazzy/core/build/c: is a mount point" in err, err
    assert "Unmount it; a move of this system" in err, err
    assert "run `repos-manifest add-distro rolling` to finish it" in err, err
    assert (system / "jazzy/core/build/c/file.txt").is_file()
    monkeypatch.setattr(add_distro, "mount_points", real)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert not os.path.lexists(system / "jazzy/core/build")


def _mount_point_below_build(monkeypatch):
    """Where the mount points cannot be read, `os.path.ismount` says each `build/c` is a mount
    point."""
    monkeypatch.setattr(add_distro, "mount_points", lambda: None)
    real = os.path.ismount

    def ismount(path):
        path = Path(path)
        return (path.name == "c" and path.parent.name == "build") or real(path)

    monkeypatch.setattr(os.path, "ismount", ismount)


def test_without_mountinfo_a_mount_point_below_output_is_refused(flat, capsys, monkeypatch):
    system = flat
    _mount_point_below_build(monkeypatch)
    err = refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{system}/core/build/c: is a mount point, below {system}/core/build, which the"
        " move removes",
    )
    assert f"{system}/build/c: is a mount point" in err


def test_without_mountinfo_the_removal_does_not_descend_into_a_mount_point(
    flat, capsys, monkeypatch
):
    system = flat
    stop = _stop_after(monkeypatch, "_move_resolved")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    real = os.path.ismount
    _mount_point_below_build(monkeypatch)
    capsys.readouterr()
    assert run(system, "add-distro", "rolling", "--yes") == 1
    err = capsys.readouterr().err
    assert f"{system}/jazzy/core/build/c: is a mount point" in err, err
    assert (system / "jazzy/core/build/c/file.txt").is_file()
    monkeypatch.setattr(os.path, "ismount", real)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert not os.path.lexists(system / "jazzy/core/build")


needs_permissions = pytest.mark.skipif(
    os.geteuid() == 0, reason="root reads, writes and searches every directory"
)


@needs_permissions
def test_a_directory_below_output_the_user_cannot_empty_is_refused(flat, capsys):
    system = flat
    below = system / "core/build/c"
    below.chmod(0o555)
    try:
        refused(
            system,
            capsys,
            "rolling",
            "--yes",
            expect=f"{below}: is not readable, writable and searchable by you, so the move cannot"
            " remove what is in it; give yourself that permission on it with `chmod u+rwx`",
        )
    finally:
        below.chmod(0o755)
    assert run(system, "add-distro", "rolling", "--yes") == 0


@needs_permissions
def test_a_permission_denied_during_the_removal_names_the_directory(flat, capsys, monkeypatch):
    # A directory made read-only while the move is stopped: the stop names it and the chmod,
    # and once that is done the same command finishes the move.
    system = flat
    stop = _stop_after(monkeypatch, "_move_resolved")
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    stop.undo()
    below = system / "jazzy/core/build/c"
    below.chmod(0o555)
    try:
        capsys.readouterr()
        assert run(system, "add-distro", "rolling", "--yes") == 1
        err = capsys.readouterr().err
        assert (
            f"{below}: permission denied, so the move cannot remove what is in it. Give yourself"
            " read, write and search permission on it with `chmod u+rwx`; a move of this system"
        ) in err, err
        assert "run `repos-manifest add-distro rolling` to finish it" in err, err
    finally:
        below.chmod(0o755)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    assert not os.path.lexists(system / "jazzy/core/build")


@pytest.mark.parametrize(
    "base, removed",
    [("../../build/base.yaml", "core/build"), ("../../../build/base.yaml", "build")],
)
def test_a_base_below_output_the_move_removes_is_refused(flat, capsys, base, removed):
    # Both places move together, so the relative path still leads there; but the move removes
    # the file, and the manifest would no longer read.
    system = flat
    inside = _manifest_in_clone(system, False)
    (system / removed / "base.yaml").write_text("format: 1\nrepositories: {}\n")
    data = yaml.safe_load(inside.read_text())
    data["base"] = base
    inside.write_text(yaml.safe_dump(data, sort_keys=False))
    assert run(system, "show") == 0  # the base is read before the move
    capsys.readouterr()
    refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect=f"{base} is below {system}/{removed}, which the move removes",
    )
