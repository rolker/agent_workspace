"""`add-distro`: a distro added to a system set up with `--distro-dirs` is recorded and synced,
and nothing of the first distro changes; each refusal changes nothing and gives its next step;
a `config.yaml` changed while it waits is refused under its lock; a run stopped or failed after
the record is finished by `sync --distro <name>`."""

import io
import os
import signal

import pytest
import yaml

from helpers import (
    git,
    make_remote,
    repo,
    rewrite_manifest,
    run,
    settled,
    snapshot,
    state_of,
    write_manifest,
)
from repos_manifest import add_distro
from repos_manifest.signals import Stopped
from repos_manifest.system import build_lock_file, hold_build_lock

INIT = ("init", "../m.manifest.yaml", "--distro-dirs", "--distro", "jazzy", "--yes")


def _manifest(tmp_path, distros=("jazzy", "rolling", "humble"), **extra):
    remote = tmp_path / "remotes" / "a"
    if not remote.exists():
        make_remote(tmp_path / "remotes", "a", branches=["jazzy", "rolling"])
    a = repo(remote, "jazzy", "core")
    a["distros"] = {"rolling": {"version": "rolling"}}
    data = {"format": 1, "distros": list(distros), "layers": ["core"], **extra}
    data["repositories"] = {"a": a}
    return write_manifest(tmp_path / "m.manifest.yaml", data)


def _system(tmp_path, *init_args, name="sys"):
    system = tmp_path / name
    system.mkdir()
    assert run(system, *(init_args or INIT)) == 0
    return system


@pytest.fixture
def one(vcs, tmp_path, capsys):
    """A system with a directory per distro, set up with jazzy only; the manifest lists jazzy,
    rolling and humble."""
    manifest = _manifest(tmp_path)
    system = _system(tmp_path)
    capsys.readouterr()
    return system, manifest


def _config(system):
    return yaml.safe_load((system / ".repos-manifest/config.yaml").read_text())


def refused(system, capsys, *argv, expect, where=None):
    """`add-distro` is refused with exit status 1 and `expect` in its message, and nothing
    below the test's directory changes."""
    top = system.parent
    before = snapshot(top)
    assert run(where or system, "add-distro", *argv) == 1
    assert snapshot(top) == before
    err = capsys.readouterr().err
    assert expect in err, err
    return err


def test_a_distro_is_added_and_the_first_is_untouched(one, capsys):
    system, _ = one
    jazzy = snapshot(system / "jazzy")
    resolved = snapshot(system / ".repos-manifest/resolved/jazzy")
    jazzy_state = state_of(system, "jazzy")
    config = _config(system)
    assert run(system, "add-distro", "rolling", "--yes") == 0
    out = capsys.readouterr().out
    assert "distro rolling\n" in out
    assert "  rolling/core/src/" in out
    assert "Layout: a directory per distro." in out
    assert out.endswith("Distro rolling is added.\n")
    assert (system / "rolling/core/src/a/.git").is_dir()
    assert (system / "rolling/core/src/a/BRANCH").read_text() == "rolling\n"
    assert (system / ".repos-manifest/resolved/rolling/core.repos").is_file()
    assert (system / "rolling/setup.bash").is_file()
    assert list(state_of(system, "rolling")) == ["a"]
    # The first distro: its directory, its resolved files and its state entry as they were.
    assert snapshot(system / "jazzy") == jazzy
    assert snapshot(system / ".repos-manifest/resolved/jazzy") == resolved
    assert state_of(system, "jazzy") == jazzy_state
    # config.yaml gains exactly the entry.
    config["distros"]["rolling"] = {}
    assert _config(system) == config
    assert list(_config(system)["distros"]) == ["jazzy", "rolling"]
    # The system now holds two distros: status at the top covers both; show and build name one.
    assert run(system, "status") == 0
    out = capsys.readouterr().out
    assert "distros set up jazzy (shown), rolling (shown)" in out
    assert "distro jazzy:" in out and "distro rolling:" in out
    for command in ("show", "build"):
        assert run(system, command) == 1
        err = capsys.readouterr().err
        assert "this system has several distros (jazzy, rolling); name one" in err, err


def test_added_from_inside_the_first_distros_directory(one, capsys):
    system, _ = one
    jazzy = snapshot(system / "jazzy")
    assert run(system / "jazzy/core/src", "add-distro", "rolling", "--yes") == 0
    assert (system / "rolling/core/src/a/.git").is_dir()
    assert snapshot(system / "jazzy") == jazzy


def test_outside_a_system_is_the_error_sync_gives(vcs, tmp_path, capsys):
    nowhere = tmp_path / "nowhere"
    nowhere.mkdir()
    refused(nowhere, capsys, "rolling", "--yes", expect=f"no system directory in {nowhere}")


@pytest.mark.parametrize("name", ["1rolling", "roll.ing", "rolling/x", "ro lling"])
def test_a_name_that_fails_the_name_rule(one, capsys, name):
    system, _ = one
    refused(system, capsys, name, "--yes", expect="is not a distro name; a name is")


def test_a_name_that_differs_only_in_case_from_a_recorded_distro(one, capsys):
    system, _ = one
    err = refused(system, capsys, "Jazzy", "--yes", expect="Use another name")
    assert "'Jazzy' differs only in case from the recorded distro 'jazzy'" in err


def test_a_flat_system_with_no_distro(vcs, tmp_path, capsys):
    # A flat system with a distro is moved into a directory per distro first
    # (test_add_distro_flat.py); one whose manifest had no distros records none to move.
    remote = make_remote(tmp_path / "remotes", "a")
    write_manifest(tmp_path / "m.manifest.yaml", {"format": 1, "repositories": {"a": repo(remote)}})
    system = _system(tmp_path, "init", "../m.manifest.yaml", "--yes")
    capsys.readouterr()
    err = refused(
        system,
        capsys,
        "rolling",
        "--yes",
        expect="set up a new directory with `init --distro-dirs`",
    )
    assert "is flat and records no distro" in err


def test_a_distro_already_recorded(one, capsys):
    system, _ = one
    err = refused(
        system, capsys, "jazzy", "--yes", expect="Run `repos-manifest sync --distro jazzy`"
    )
    assert "distro jazzy is already recorded" in err
    assert "case" not in err


@pytest.mark.parametrize("what", ["file", "directory", "dangling link"])
def test_the_distros_directory_exists(one, capsys, what):
    system, _ = one
    place = system / "rolling"
    if what == "file":
        place.write_text("a person's file\n")
    elif what == "directory":
        place.mkdir()
    else:
        place.symlink_to("nowhere")
    err = refused(system, capsys, "rolling", "--yes", expect="Move it out of the way")
    assert f"{place}: exists" in err


def test_a_manifest_with_no_distros(one, capsys):
    system, manifest = one

    def no_distros(data):
        data.pop("distros")
        data["repositories"]["a"].pop("distros")

    rewrite_manifest(manifest, no_distros)
    refused(system, capsys, "rolling", "--yes", expect="There is no distro to add")


def test_a_manifest_that_does_not_list_the_distro(one, capsys):
    system, _ = one
    err = refused(
        system, capsys, "iron", "--yes", expect="Add the distro to its `distros:`, then run this"
    )
    assert "does not list distro 'iron'; its distros are jazzy, rolling, humble" in err


@pytest.fixture
def with_role(vcs, tmp_path, capsys):
    """A system set up with role dev and group extra."""
    manifest = _manifest(tmp_path, groups=["extra"], roles={"dev": [], "full": ["extra"]})
    system = _system(tmp_path, *INIT, "--role", "dev", "--with", "extra")
    capsys.readouterr()
    return system, manifest


def test_a_manifest_that_lacks_the_systems_role(with_role, capsys):
    system, manifest = with_role
    rewrite_manifest(manifest, lambda d: d["roles"].pop("dev"))
    err = refused(system, capsys, "rolling", "--yes", expect="nothing was changed")
    assert "distro rolling:" in err and "dev" in err


def test_a_manifest_that_lacks_one_of_the_systems_groups(with_role, capsys):
    system, manifest = with_role
    rewrite_manifest(manifest, lambda d: d.update(groups=[], roles={"dev": [], "full": []}))
    err = refused(system, capsys, "rolling", "--yes", expect="nothing was changed")
    assert "distro rolling:" in err and "extra" in err


def test_input_not_a_terminal_without_yes(one, capsys, monkeypatch):
    system, _ = one
    monkeypatch.setattr("sys.stdin", io.StringIO("y\n"))
    refused(system, capsys, "rolling", expect="Give --yes to add it without asking")


class _Terminal(io.StringIO):
    def isatty(self):
        return True


@pytest.mark.parametrize("reply", ["n\n", ""])
def test_the_question_answered_no(one, capsys, monkeypatch, reply):
    system, _ = one
    monkeypatch.setattr("sys.stdin", _Terminal(reply))
    before = snapshot(system.parent)
    assert run(system, "add-distro", "rolling") == 1
    assert snapshot(system.parent) == before
    out = capsys.readouterr().out
    assert f"Add distro rolling to the system in {system}? [y/N] " in out
    assert out.endswith("Nothing was changed.\n")


def test_the_question_answered_yes_adds(one, monkeypatch):
    system, _ = one
    monkeypatch.setattr("sys.stdin", _Terminal("y\n"))
    assert run(system, "add-distro", "rolling") == 0
    assert (system / "rolling/core/src/a/.git").is_dir()


@pytest.mark.parametrize("extra", [["--manifest-ref", "rolling"], ["--", "--recursive"]])
def test_options_not_built_are_usage_errors(one, capsys, extra):
    system, _ = one
    before = snapshot(system.parent)
    with pytest.raises(SystemExit) as raised:
        run(system, "add-distro", "rolling", "--yes", *extra)
    assert raised.value.code == 2
    assert snapshot(system.parent) == before
    assert "unrecognized arguments" in capsys.readouterr().err


class _Meanwhile(_Terminal):
    """A terminal whose reply comes after `change` has run: what another run does while this
    one asks."""

    def __init__(self, change):
        super().__init__("y\n")
        self.change = change

    def readline(self, *args):
        self.change()
        return super().readline(*args)


class _Then(_Meanwhile):
    """A `_Meanwhile` that keeps a snapshot of `top` taken just after `change`: what this run
    must leave as it is."""

    def __init__(self, change, top):
        super().__init__(change)
        self.top = top
        self.after = None

    def readline(self, *args):
        line = super().readline(*args)
        self.after = snapshot(self.top)
        return line


CHANGED = "the system's configuration changed while this command was waiting; nothing was changed"


def test_a_distro_recorded_meanwhile_refuses_this_one(one, capsys, monkeypatch):
    system, _ = one
    # Another add-distro records humble while this one asks.
    stdin = _Then(lambda: run(system, "add-distro", "humble", "--yes"), system.parent)
    monkeypatch.setattr("sys.stdin", stdin)
    assert run(system, "add-distro", "rolling") == 1
    err = capsys.readouterr().err
    assert CHANGED in err and "Run `repos-manifest add-distro rolling` again" in err, err
    assert err.count("ERROR:") == 1
    assert list(_config(system)["distros"]) == ["jazzy", "humble"]
    assert (system / "humble/core/src/a/.git").is_dir()
    assert not (system / "rolling").exists()
    assert snapshot(system.parent) == stdin.after


def test_a_shared_setting_edited_meanwhile_refuses_this_one(one, capsys, monkeypatch):
    system, _ = one
    config = system / ".repos-manifest/config.yaml"

    def edit():
        data = yaml.safe_load(config.read_text())
        data["groups"] = ["extra"]
        config.write_text(yaml.safe_dump(data, sort_keys=False))

    stdin = _Then(edit, system.parent)
    monkeypatch.setattr("sys.stdin", stdin)
    assert run(system, "add-distro", "rolling") == 1
    assert CHANGED in capsys.readouterr().err
    # The lock file the refusal was made under is left, as a refusal under it leaves it.
    after = snapshot(system.parent)
    assert after.pop("sys/.repos-manifest/config.lock")[0] == "file"
    assert after == stdin.after


def test_a_conflicting_distro_recorded_meanwhile_with_fetch_from(
    vcs, tmp_path, capsys, monkeypatch
):
    """With `fetch_from`, distro two selects `x/tools` and distro three `y/tools`: two repos
    of one name, which `fetch_from` refuses across the system's distros. Two is recorded by
    another add-distro while this one, for three, asks; three was resolved before two was
    recorded, so it is refused, not recorded beside two."""
    a = make_remote(tmp_path / "remotes", "a")
    x = make_remote(tmp_path / "x", "tools")
    y = make_remote(tmp_path / "y", "tools")
    data = {
        "format": 1,
        "distros": ["one", "two", "three"],
        "repositories": {
            "a": repo(a, "main"),
            "b": {
                **repo(x, "main"),
                "distros": {"one": {"absent": True}, "three": {"absent": True}},
            },
            "c": {**repo(y, "main"), "distros": {"one": {"absent": True}, "two": {"absent": True}}},
        },
    }
    write_manifest(tmp_path / "m.manifest.yaml", data)
    place = tmp_path / "place"
    place.mkdir()
    for remote in (a, x):
        git("clone", "-q", "--bare", str(remote), str(place / f"{remote.name}.git"))
    system = _system(
        tmp_path,
        "init",
        "../m.manifest.yaml",
        "--distro-dirs",
        "--distro",
        "one",
        "--fetch-from",
        f"{place}/",
        "--yes",
    )
    capsys.readouterr()
    stdin = _Then(lambda: run(system, "add-distro", "two", "--yes"), tmp_path)
    monkeypatch.setattr("sys.stdin", stdin)
    assert run(system, "add-distro", "three") == 1
    err = capsys.readouterr().err
    assert CHANGED in err and "Run `repos-manifest add-distro three` again" in err, err
    assert list(_config(system)["distros"]) == ["one", "two"]
    assert (system / "two/src/b/.git").is_dir()
    assert not (system / "three").exists()
    assert snapshot(tmp_path) == stdin.after
    # Run again, three is refused for what two selects, with nothing changed.
    monkeypatch.setattr("sys.stdin", io.StringIO(""))
    err = refused(system, capsys, "three", "--yes", expect="nothing was changed")
    assert "both named tools" in err, err


def test_the_same_distro_recorded_meanwhile_is_refused(one, capsys, monkeypatch):
    system, _ = one
    monkeypatch.setattr(
        "sys.stdin", _Meanwhile(lambda: run(system, "add-distro", "rolling", "--yes"))
    )
    assert run(system, "add-distro", "rolling") == 1
    assert "distro rolling is already recorded" in capsys.readouterr().err
    assert list(_config(system)["distros"]) == ["jazzy", "rolling"]


def test_the_distros_directory_made_meanwhile_is_refused(one, capsys, monkeypatch):
    system, _ = one
    monkeypatch.setattr("sys.stdin", _Meanwhile(lambda: (system / "rolling").mkdir()))
    config = (system / ".repos-manifest/config.yaml").read_text()
    assert run(system, "add-distro", "rolling") == 1
    assert "Move it out of the way" in capsys.readouterr().err
    assert (system / ".repos-manifest/config.yaml").read_text() == config
    assert os.listdir(system / "rolling") == []


def test_a_lock_held_on_the_new_distro_leaves_it_recorded(one, capsys):
    system, _ = one
    fd = hold_build_lock(system, "rolling")  # as a running build of it would
    try:
        assert run(system, "add-distro", "rolling", "--yes") == 1
    finally:
        os.close(fd)
    out = capsys.readouterr().out
    assert "a build of distro rolling is still running" in out
    assert f"It holds the lock on {build_lock_file(system, 'rolling')}" in out
    assert out.endswith(
        "Distro rolling is recorded, and its first sync did not finish; once the ERROR lines"
        " above are dealt with, run `repos-manifest sync --distro rolling` to finish.\n"
    )
    assert list(_config(system)["distros"]) == ["jazzy", "rolling"]
    assert run(system, "sync", "--distro", "rolling") == 0
    assert (system / "rolling/core/src/a/.git").is_dir()


def test_a_clone_that_fails_leaves_the_distro_recorded(one, capsys, tmp_path):
    system, _ = one
    (tmp_path / "remotes/a").rename(tmp_path / "remotes/gone")
    assert run(system, "add-distro", "rolling", "--yes") == 1
    out = capsys.readouterr().out
    assert (
        "Some repos failed; run `repos-manifest sync --distro rolling` to finish once they can"
        " be fetched." in out
    )
    assert "run `repos-manifest sync` to" not in out
    assert list(_config(system)["distros"]) == ["jazzy", "rolling"]
    assert not os.path.lexists(system / "rolling/core/src/a")
    (tmp_path / "remotes/gone").rename(tmp_path / "remotes/a")
    assert run(system, "sync", "--distro", "rolling") == 0
    assert (system / "rolling/core/src/a/.git").is_dir()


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


def test_stopped_after_the_record_sync_finishes(one, tmp_path, capsys, monkeypatch):
    system, _ = one

    def stop(*args):
        raise Stopped(signal.SIGINT)

    monkeypatch.setattr(add_distro, "sync_distros", stop)
    assert run(system, "add-distro", "rolling", "--yes") == 128 + signal.SIGINT
    err = capsys.readouterr().err
    assert "stopped by SIGINT; run `repos-manifest sync --distro rolling` to finish" in err
    assert os.listdir(system / "rolling") == []
    assert (
        "rolling"
        not in yaml.safe_load((system / ".repos-manifest/state.yaml").read_text())["distros"]
    )
    monkeypatch.undo()
    assert run(system, "add-distro", "rolling", "--yes") == 1  # recorded: refused
    assert run(system, "sync", "--distro", "rolling") == 0
    whole = _system(tmp_path, name="whole")
    assert run(whole, "add-distro", "rolling", "--yes") == 0
    assert _tree(system) == _tree(whole)


def test_stopped_before_the_record_nothing_is_changed(one, capsys, monkeypatch):
    system, _ = one

    class StoppedTerminal(_Terminal):
        def readline(self, *args):
            raise Stopped(signal.SIGINT)

    monkeypatch.setattr("sys.stdin", StoppedTerminal())
    before = snapshot(system.parent)
    assert run(system, "add-distro", "rolling") == 128 + signal.SIGINT
    assert snapshot(system.parent) == before
    assert "stopped by SIGINT; nothing was changed" in capsys.readouterr().err
