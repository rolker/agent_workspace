"""The system directory: finding it, `config.yaml`, where each part of it is, `state.yaml`, and
reading the manifest a system was set up from.

Layout (``docs/design.md``, "The system directory" and "More than one distro"): a flat system
holds one distro, or none, directly in the system directory; with ``--distro-dirs`` each distro
has a directory of its own. In either, the unnamed first layer's repos are in ``src/`` and a
named layer's in ``<layer>/src/``.

Every temporary this tool makes in a system, after ``init``'s first step, is in
``.repos-manifest/`` and is named ``.repos-manifest-tmp-<pid>-<8 characters>``.
"""

from __future__ import annotations

import fcntl
import os
import re
import shlex
import sys
import tempfile
from contextlib import contextmanager
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import yaml

from .base import load_manifest, parse_git_manifest
from .fetch import read_git_file
from .fetch_from import FetchFrom, check_prefix, manifest_location
from .gitenv import Env
from .location import GitLocation, Location, check_git_location
from .manifest import NAME, UNNAMED_LAYER, Manifest
from .yamlload import ManifestError, Refusal  # noqa: F401  (Refusal: imported from here too)

SYSTEM_DIR = ".repos-manifest"
CONFIG_FILE = "config.yaml"
STATE_FILE = "state.yaml"
RESOLVED_DIR = "resolved"
SETUP_FILE = "setup.bash"
# Written by `add-distro` while it moves a flat system into a directory per distro, removed when
# the move is finished; while it is there every other command refuses.
MOVING_FILE = "moving.yaml"
LAYOUT_FLAT = "flat"
LAYOUT_DISTRO_DIRS = "distro-dirs"
NO_DISTRO = "_unnamed"  # the state's key for a system whose manifest has no distros
STATE_FORMAT = 1

TEMP_PREFIX = ".repos-manifest-tmp-"
TEMP_NAME = re.compile(re.escape(TEMP_PREFIX) + r"(?P<pid>[0-9]+)-[a-z0-9_]{8}")

BUILT_PREFIX = "built-"  # built-<distro>.yaml: the layers `build` built for the distro
BUILD_LOCK_PREFIX = "build-"  # build-<distro>.lock: held by a `build` of the distro
BUILT_FORMAT = 1

# The first line of every `setup.bash` this tool writes starts with it; `build` replaces only
# a `setup.bash` that does (or none at all).
SETUP_MARKER = "# Written by repos-manifest."

SETUP_TEXT = (
    f"{SETUP_MARKER} Nothing is built here yet.\n"
    'echo "repos-manifest: nothing is built here yet" >&2\n'
    "return 1 2>/dev/null || exit 1\n"
)

Parts = Tuple[str, ...]


def oserror_message(exc: OSError) -> str:
    """An error on the disk as one line: the path, a second path if there was one, and why."""
    where = " -> ".join(str(name) for name in (exc.filename, exc.filename2) if name is not None)
    reason = exc.strerror or type(exc).__name__
    return f"{where}: {reason}" if where else reason


@contextmanager
def reporting_oserror():
    """An `OSError` from the disk ends the command with a message naming its path and reason."""
    try:
        yield
    except OSError as exc:
        raise ManifestError(oserror_message(exc)) from None


def warn(message: str) -> None:
    print(f"WARNING: {message}", file=sys.stderr)


def current_directory() -> Path:
    """The current directory; one that has been removed is an error with a plain message."""
    try:
        return Path(os.getcwd())
    except FileNotFoundError:
        raise ManifestError(
            "the current directory no longer exists; change to one that does and run it again"
        ) from None


def default_mode(full: int) -> int:
    """The mode a plain `mkdir` (0o777) or `open` (0o666) would give under the umask."""
    umask = os.umask(0)
    os.umask(umask)
    return full & ~umask


# --- config.yaml ----------------------------------------------------------------------------


@dataclass
class Config:
    # As given to init: a path, taken from the system directory when relative, or a file in a
    # git repo.
    manifest: Location
    role: Optional[str]
    groups: List[str]
    layout: str
    distros: Optional[List[str]]  # in order; None when the manifest has no distros
    fetch_from: Optional[FetchFrom] = None  # where every repo is fetched from, when not published

    @property
    def distro_keys(self) -> List[Optional[str]]:
        return list(self.distros) if self.distros is not None else [None]


def config_text(config: Config) -> str:
    manifest: object = config.manifest
    if isinstance(config.manifest, GitLocation):
        manifest = {"url": config.manifest.url}
        if config.manifest.version is not None:
            manifest["version"] = config.manifest.version
        manifest["path"] = config.manifest.path
    data: Dict[str, object] = {"manifest": manifest}
    if config.role is not None:
        data["role"] = config.role
    if config.groups:
        data["groups"] = list(config.groups)
    data["layout"] = config.layout
    if config.distros is not None:
        data["distros"] = {name: {} for name in config.distros}
    if config.fetch_from is not None:
        data["fetch_from"] = {
            "prefix": config.fetch_from.prefix,
            "fallback": config.fetch_from.fallback,
        }
    return yaml.safe_dump(data, default_flow_style=False, sort_keys=False, width=4096)


def _kind(value) -> str:
    """What a YAML value is, for a message about a file's shape."""
    if value is None:
        return "empty"
    for kind, name in ((bool, "a boolean"), (dict, "a mapping"), (list, "a list")):
        if isinstance(value, kind):
            return name
    for kind, name in ((str, "a string"), (int, "an int"), (float, "a number")):
        if isinstance(value, kind):
            return name
    return f"a {type(value).__name__}"


def _check_keys(
    value, where: str, required: Sequence[str], optional: Optional[Sequence[str]], bad
) -> None:
    """`value` is a mapping with every key of `required` and no key outside `required` and
    `optional`; `optional` None allows any other key. `where` is its dotted place in the file,
    empty for the whole file."""
    named = f"`{where}` " if where else ""
    if not isinstance(value, dict):
        raise bad(f"{named}is {_kind(value)}, not a mapping")
    for key in value:
        if optional is not None and key not in required and key not in optional:
            inside = f"{where}.{key}" if where else key
            raise bad(f"`{inside}` is not read by this version")
    for key in required:
        if key not in value:
            raise bad(f"{named}has no `{key}`")


def is_url(location: str, base: Path) -> bool:
    """A manifest location that is a URL: it has `://` and no path of that name exists."""
    return "://" in location and not os.path.lexists(base / location)


ONLY_A_PATH = (
    "a path or a file in a git repo (a mapping with `url`, an optional `version` and `path`);"
    " this version reads a manifest given in one of those two forms"
)


def moving_command(system: Path) -> str:
    """The command that finishes a stopped move of a flat system into a directory per distro:
    `repos-manifest add-distro <adding>`, with the name `moving.yaml` records, or `<name>` when
    the file cannot be read or holds no name that passes the name rule."""
    adding = "<name>"
    try:
        data = yaml.safe_load((system / SYSTEM_DIR / MOVING_FILE).read_text(encoding="utf-8"))
    except (OSError, yaml.YAMLError, UnicodeDecodeError):
        data = None
    if isinstance(data, dict) and isinstance(data.get("adding"), str):
        if NAME.fullmatch(data["adding"]):
            adding = data["adding"]
    return f"repos-manifest add-distro {adding}"


def refuse_while_moving(system: Path) -> None:
    """The refusal of every command but `add-distro` while `moving.yaml` is there."""
    path = system / SYSTEM_DIR / MOVING_FILE
    if os.path.lexists(path):
        raise Refusal(
            f"{path}: a move of this system into a directory per distro was stopped",
            f"Run `{moving_command(system)}` to finish it",
        )


def read_config(system: Path) -> Config:
    """`config.yaml`, read and checked whole: it has exactly the shape `config_text` writes, and
    each error names the file and what is wrong. While `moving.yaml` is there it is a refusal
    that names the command that finishes the move (`refuse_while_moving`)."""
    refuse_while_moving(system)
    path = system / SYSTEM_DIR / CONFIG_FILE

    def bad(why: str) -> ManifestError:
        return ManifestError(
            f"{path}: {why}; repair the file, or, to set up again, move {system} aside and run"
            " `repos-manifest init` in an empty directory"
        )

    try:
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        raise bad("not found") from None
    except OSError as exc:
        raise bad(f"cannot be read ({exc.strerror or type(exc).__name__})") from None
    except (yaml.YAMLError, UnicodeDecodeError):
        raise bad("does not read as YAML") from None
    _check_keys(data, "", ("manifest", "layout"), ("role", "groups", "distros", "fetch_from"), bad)
    manifest = data["manifest"]
    if isinstance(manifest, dict):
        manifest = _read_git_manifest(manifest, bad)
    elif not isinstance(manifest, str):
        raise bad(f"`manifest` is {_kind(manifest)}, not {ONLY_A_PATH}")
    elif is_url(manifest, system):
        raise bad(f"`manifest` is a URL, not {ONLY_A_PATH}")
    role = data.get("role")
    if "role" in data and not isinstance(role, str):
        raise bad(f"`role` is {_kind(role)}, not a name")
    groups = data.get("groups", [])
    if not isinstance(groups, list):
        raise bad(f"`groups` is {_kind(groups)}, not a list of names")
    for group in groups:
        if not isinstance(group, str):
            raise bad(f"`groups` holds {_kind(group)}, not a name")
    layout = data["layout"]
    if layout not in (LAYOUT_FLAT, LAYOUT_DISTRO_DIRS):
        raise bad(f"`layout` is {layout!r}, not {LAYOUT_FLAT} or {LAYOUT_DISTRO_DIRS}")
    distros = data.get("distros")
    if "distros" not in data:
        if layout == LAYOUT_DISTRO_DIRS:
            raise bad(f"`layout` is {LAYOUT_DISTRO_DIRS} and there is no `distros`")
    else:
        if not isinstance(distros, dict):
            raise bad(f"`distros` is {_kind(distros)}, not a mapping of each distro's settings")
        if not distros:
            raise bad("`distros` is empty; a system with distros records at least one")
        if layout == LAYOUT_FLAT and len(distros) > 1:
            raise bad(f"`layout` is {LAYOUT_FLAT} and there are {len(distros)} distros")
        for name, settings in distros.items():
            if not isinstance(name, str):
                raise bad(f"`distros` has {name!r} as a name")
            _check_keys(settings, f"distros.{name}", (), (), bad)
    return Config(
        manifest=manifest,
        role=role,
        groups=list(groups),
        layout=layout,
        distros=list(distros) if distros is not None else None,
        fetch_from=_read_fetch_from(data, bad),
    )


def unchanged_under_lock(system: Path, config: Config, then: str) -> None:
    """The check `sync` and `build` make right after they take a distro's lock: `config.yaml`
    read again is `config`, the one they planned from, and no `moving.yaml` is there (which
    `read_config` refuses, naming the command that finishes the move). `add-distro` moves a
    flat system under the distro's lock, so a run that read `config.yaml` before such a move
    and took the lock after it finds the change here. `then` says what was not done."""
    if read_config(system) != config:
        raise Refusal(
            f"{system / SYSTEM_DIR / CONFIG_FILE}: the system changed while this command"
            f" started; {then}",
            "Run it again",
        )


def _read_git_manifest(value: dict, bad) -> GitLocation:
    """`manifest` in the git form: `url`, an optional `version` and `path`, each checked by the
    rules a location's are (``location.check_git_location``)."""
    _check_keys(value, "manifest", ("url", "path"), ("version",), bad)
    try:
        return check_git_location(
            value["url"],
            value.get("version"),
            value["path"],
            "`manifest`",
            ("url", "version", "path"),
        )
    except ManifestError as exc:
        raise bad(str(exc)) from None


def _read_fetch_from(data: dict, bad) -> Optional[FetchFrom]:
    """`fetch_from`, when there is one: a `prefix` that `check_prefix` accepts and an optional
    `fallback`, false when it is missing. `fallback: true` is refused: this version fetches
    from the place named or fails, and a config must not say what the tool then does not do."""
    if "fetch_from" not in data:
        return None
    value = data["fetch_from"]
    _check_keys(value, "fetch_from", ("prefix",), ("fallback",), bad)
    fallback = value.get("fallback", False)
    if not isinstance(fallback, bool):
        raise bad(f"`fetch_from.fallback` is {_kind(fallback)}, not true or false")
    if fallback:
        raise bad(
            "`fetch_from.fallback` is true; this version fetches from the place named or fails"
            " (fallback is not built yet), so set it to false or remove it"
        )
    try:
        prefix = check_prefix(value["prefix"], "`fetch_from.prefix`")
    except ManifestError as exc:
        raise bad(str(exc)) from None
    return FetchFrom(prefix, fallback)


def find_system(start: Path) -> Optional[Path]:
    """The system directory: `start` or the nearest directory above it that holds
    `.repos-manifest`."""
    for directory in [start, *start.parents]:
        if os.path.lexists(directory / SYSTEM_DIR):
            return directory
    return None


def distros_for(
    system: Path, config: Config, named: Sequence[str], cwd: Path
) -> List[Optional[str]]:
    """The distros a command acts on ("Which distro a command uses"): those named, which must be
    recorded; else the distro whose directory `cwd` is inside; else every one, in order."""
    if named:
        recorded = config.distros or []
        for name in named:
            if name not in recorded:
                listed = ", ".join(recorded) if recorded else "none"
                raise ManifestError(
                    f"--distro {name}: this system does not record it (it records: {listed})"
                )
        return list(dict.fromkeys(named))
    if config.layout == LAYOUT_DISTRO_DIRS:
        for name in config.distros or []:
            inside = system / name
            if cwd == inside or inside in cwd.parents:
                return [name]
    return config.distro_keys


def one_distro_for(system: Path, config: Config, named: Sequence[str], cwd: Path) -> Optional[str]:
    """The one distro a command that acts on one distro uses (`show`, `resolve`, `build`,
    `freeze` in "Which distro a command uses"): as `distros_for`, and at the top of a system
    with several distros, an error that lists them."""
    distros = distros_for(system, config, named, cwd)
    if len(distros) > 1:
        raise ManifestError(
            f"this system has several distros ({', '.join(str(d) for d in distros)}); name one"
            " with --distro, or run the command from inside that distro's directory"
        )
    return distros[0]


# --- Where each part is ---------------------------------------------------------------------


def distro_parts(layout: str, distro: Optional[str]) -> Parts:
    """The distro's directory below the system directory: none in a flat system."""
    return (distro,) if layout == LAYOUT_DISTRO_DIRS else ()


def layer_src_parts(layout: str, distro: Optional[str], layer: str) -> Parts:
    layer_dir = () if layer == UNNAMED_LAYER else (layer,)
    return distro_parts(layout, distro) + layer_dir + ("src",)


def resolved_parts(layout: str, distro: Optional[str]) -> Parts:
    return (SYSTEM_DIR, RESOLVED_DIR) + distro_parts(layout, distro)


def setup_parts(layout: str, distro: Optional[str]) -> Parts:
    return distro_parts(layout, distro) + (SETUP_FILE,)


def paths_init_creates(layout: str, distro: Optional[str], layers: Sequence[str]) -> List[Parts]:
    """The paths directly below the system directory, or the distro's directory, that `init`
    creates for one distro, other than `.repos-manifest`."""
    if layout == LAYOUT_DISTRO_DIRS:
        return [distro_parts(layout, distro)]
    tops = [layer_src_parts(layout, distro, layer)[:1] for layer in layers]
    return list(dict.fromkeys(tops + [setup_parts(layout, distro)]))


# What `place_problem_kind` finds on the way to a place.
BLOCKED_PLACE = "blocked-place"  # a link on the way leads somewhere else
NOT_A_DIRECTORY = "not-a-directory"  # something on the way is not a directory


def place_problem(system: Path, parts: Parts) -> Optional[str]:
    """The check on the real destination, before a clone and again before its rename: why
    `parts` cannot be put in place, or None (`place_problem_kind`, without the kind)."""
    return place_problem_kind(system, parts)[1]


def place_problem_kind(system: Path, parts: Parts) -> Tuple[Optional[str], Optional[str]]:
    """The check on the real destination: what kind of problem stops `parts` from being put
    in place, and why, or (None, None). The directory that will hold it must be, with every
    link resolved, the system directory's real path joined with the parts above it, so a link
    on the way, a layer directory or a directory of a repo's key, fails it (BLOCKED_PLACE);
    and the nearest of those directories that exists must be a directory, not a file
    (NOT_A_DIRECTORY)."""
    target = system.joinpath(*parts)
    expected = os.path.join(os.path.realpath(system), *parts[:-1])
    if os.path.realpath(target.parent) != expected:
        return BLOCKED_PLACE, "a link on the way leads outside its place"
    for depth in range(len(parts) - 1, 0, -1):
        above = system.joinpath(*parts[:depth])
        if os.path.lexists(above):
            if not above.is_dir():
                where = "/".join(parts[:depth])
                return NOT_A_DIRECTORY, f"{where} is on the way and is not a directory"
            break
    return None, None


# --- Files in .repos-manifest/ --------------------------------------------------------------


def replace_file(system: Path, path: Path, text: str) -> None:
    """Write `path` whole: a temporary file in `.repos-manifest/`, then one rename."""
    handle, temporary = tempfile.mkstemp(
        prefix=f"{TEMP_PREFIX}{os.getpid()}-", dir=system / SYSTEM_DIR
    )
    try:
        with os.fdopen(handle, "w", encoding="utf-8", newline="\n") as file:
            file.write(text)
        os.chmod(temporary, default_mode(0o666))
        os.replace(temporary, path)
    finally:
        if os.path.lexists(temporary):
            os.unlink(temporary)


@dataclass
class RepoRecord:
    layer: str
    version: Optional[str]
    commit: str
    url: Optional[str] = None  # the manifest's url when the repo was recorded
    moving: Optional[Tuple[str, str]] = None  # (from, to) while `sync` moves it


@dataclass
class DistroState:
    repos: Dict[str, RepoRecord] = field(default_factory=dict)


def state_key(distro: Optional[str]) -> str:
    return distro if distro is not None else NO_DISTRO


def _read_state_data(system: Path) -> dict:
    """`state.yaml`, read and checked whole: it has exactly the shape `put_distro_state`
    writes, and each error names the file and what is wrong."""
    path = system / SYSTEM_DIR / STATE_FILE

    def bad(why: str) -> ManifestError:
        return ManifestError(f"{path}: {why}; repair or remove it")

    try:
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {"format": STATE_FORMAT, "distros": {}}
    except (yaml.YAMLError, UnicodeDecodeError):
        raise bad("does not read as YAML") from None
    _check_keys(data, "", ("format", "distros"), (), bad)
    if data["format"] != STATE_FORMAT or isinstance(data["format"], bool):
        raise bad(
            f"`format` is {data['format']!r}, not {STATE_FORMAT}, the one this version writes"
        )
    _check_keys(data["distros"], "distros", (), None, bad)
    for distro, entry in data["distros"].items():
        where = f"distros.{distro}"
        _check_keys(entry, where, ("repos",), (), bad)
        _check_keys(entry["repos"], f"{where}.repos", (), None, bad)
        for key, record in entry["repos"].items():
            at = f"{where}.repos.{key}"
            _check_keys(record, at, ("layer", "version", "commit"), ("url", "moving"), bad)
            for name in ("layer", "version", "commit", "url"):
                value = record.get(name)
                if name == "url" and name not in record:
                    continue
                if not isinstance(value, str) and not (name == "version" and value is None):
                    what = "a string or empty" if name == "version" else "a string"
                    raise bad(f"`{at}.{name}` is {_kind(value)}, not {what}")
            if "moving" in record:
                moving = record["moving"]
                _check_keys(moving, f"{at}.moving", ("from", "to"), (), bad)
                for name in ("from", "to"):
                    if not isinstance(moving[name], str):
                        raise bad(f"`{at}.moving.{name}` is {_kind(moving[name])}, not a string")
    return data


def read_state(system: Path, distro: Optional[str]) -> DistroState:
    entry = _read_state_data(system)["distros"].get(state_key(distro)) or {}
    repos = {}
    for key, record in (entry.get("repos") or {}).items():
        moving = record.get("moving")
        repos[key] = RepoRecord(
            record.get("layer"),
            record.get("version"),
            record.get("commit"),
            record.get("url"),
            (moving["from"], moving["to"]) if moving is not None else None,
        )
    return DistroState(repos)


def _record_data(record: RepoRecord) -> dict:
    data: Dict[str, object] = {
        "layer": record.layer,
        "version": record.version,
        "commit": record.commit,
    }
    if record.url is not None:
        data["url"] = record.url
    if record.moving is not None:
        data["moving"] = {"from": record.moving[0], "to": record.moving[1]}
    return data


def put_distro_state(system: Path, distro: Optional[str], state: DistroState) -> None:
    """Replace one distro's entry; every other distro's is written back as it was read. The
    read, the change and the replace are done under the state lock (`hold_state_lock`), so two
    syncs of different distros never lose each other's entry."""
    with hold_state_lock(system):
        data = _read_state_data(system)
        data["distros"][state_key(distro)] = {
            "repos": {key: _record_data(record) for key, record in state.repos.items()}
        }
        text = yaml.safe_dump(data, default_flow_style=False, sort_keys=False, width=4096)
        replace_file(system, system / SYSTEM_DIR / STATE_FILE, text)


# --- The build record and its lock ---------------------------------------------------------


def built_file(system: Path, distro: Optional[str]) -> Path:
    """The record of one distro's layers that `build` built: `built-<distro>.yaml`."""
    return system / SYSTEM_DIR / f"{BUILT_PREFIX}{state_key(distro)}.yaml"


def build_lock_file(system: Path, distro: Optional[str]) -> Path:
    """The file a `build` of one distro holds a lock on while it runs."""
    return system / SYSTEM_DIR / f"{BUILD_LOCK_PREFIX}{state_key(distro)}.lock"


def hold_build_lock(system: Path, distro: Optional[str], holder: str = "build") -> int:
    """Take the lock of one distro's `build` (`flock`): held while the returned descriptor is
    open in this process or in a colcon or git it was passed to, and gone when they have all
    ended, however they end. A second `build` of the same distro is refused; one of another
    distro takes another lock and reads and writes another record. `sync` takes the same lock
    for a distro (`holder` "sync"), so a build and a sync of one distro never run at once, and
    `add-distro` takes it (`holder` "add-distro") while it moves a flat system's distro into a
    directory of its own; the refusal names which holds it, from the lock file."""
    path = build_lock_file(system, distro)
    flags = os.O_RDWR | os.O_CREAT | getattr(os, "O_CLOEXEC", 0) | getattr(os, "O_NOFOLLOW", 0)
    try:
        fd = os.open(path, flags, 0o666)
    except OSError as exc:
        raise ManifestError(f"{path}: cannot be opened: {exc.strerror or type(exc).__name__}")
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        try:
            holders = os.pread(fd, 64, 0).decode("ascii", "replace").split()
        except OSError:
            holders = []
        os.close(fd)
        of = f"of distro {distro} " if distro is not None else ""
        fuser = f"fuser -v {shlex.quote(str(path))}"  # quoted for the shell, as it is shown
        known = ("build", "sync", "add-distro")
        held_by = holders[0] if holders and holders[0] in known else "build"
        pids = [int(each) for each in holders if each.isdigit()]
        tool, colcon = (pids + [None, None])[:2]
        tool_holds = _holds(tool, path)
        colcon_holds = _holds(colcon, path)
        if tool_holds:
            who = f" (process {tool})"
        elif held_by != "build":  # a sync notes no second process
            who = f"; `{fuser}` names the process that holds its lock"
        elif colcon_holds and tool_holds is None:
            who = f": its colcon (process {colcon}) still runs"
        elif colcon_holds:
            who = (
                f": its colcon (process {colcon}) still runs, though the `repos-manifest build`"
                f" that started it (process {tool}) has ended"
            )
        elif tool_holds is None or colcon_holds is None:
            # Which processes have the file open cannot be seen here: the numbers are only
            # what the lock file says, and a process of that number may be another one.
            named = [
                str(pid)
                for pid, holds in ((tool, tool_holds), (colcon, colcon_holds))
                if holds is None
            ]
            who = (
                f"; its lock file names process {' and '.join(named)}, which this tool cannot"
                f" check; `{fuser}` names the process that holds its lock"
            )
        else:
            who = f"; `{fuser}` names the process that holds its lock"
        then = "nothing was run" if holder == "build" else "nothing was changed for it"
        if held_by == "sync" and tool_holds is None:
            # The process runs, but its open files cannot be read (no /proc, or another user's
            # process): whether it is the sync, or what holds the lock, cannot be told here.
            raise Refusal(
                f"a sync {of}holds its lock; its lock file names process {tool}, which runs but"
                " whose open files this tool cannot read (no /proc here, or a process of"
                f" another user), so whether it is that sync cannot be told; {then}",
                f"`ps -p {tool} -o user,args` shows what that process is, and `{fuser}`"
                " names what holds the lock; when the sync has ended, run this again",
            ) from None
        if held_by == "sync" and not tool_holds:
            # The sync itself is gone: a git it started, a fetch that outlived a killed sync,
            # holds the lock.
            named = f" (process {tool})" if tool is not None else ""
            raise Refusal(
                f"a sync {of}has ended{named}, and a git it started, such as a fetch, may still"
                f" hold its lock: a fetch goes on after the sync that started it is killed;"
                f" `{fuser}` names it; {then}",
                "The fetch ends on its own, or, when it waits at a password prompt, only when"
                " it is killed (`kill <pid>` with the pid `fuser` names); then run this again",
            ) from None
        raise Refusal(
            f"a {held_by} {of}is still running in this system{who}; {then}",
            f"It holds the lock on {path}. Wait for it to end, or stop it, then run this again",
        ) from None
    except OSError as exc:
        os.close(fd)
        raise ManifestError(f"{path}: cannot be locked: {exc.strerror or type(exc).__name__}")
    note_lock_holders(fd, [os.getpid()], holder)
    return fd


CONFIG_LOCK_FILE = "config.lock"
STATE_LOCK_FILE = "state.lock"


@contextmanager
def _hold_flock(path: Path):
    """Hold an exclusive `flock` on `path` (created if missing) for the block, waiting for it as
    long as another process holds it. The lock goes with the descriptor, which is closed when
    the block ends, however it ends."""
    flags = os.O_RDWR | os.O_CREAT | getattr(os, "O_CLOEXEC", 0) | getattr(os, "O_NOFOLLOW", 0)
    try:
        fd = os.open(path, flags, 0o666)
    except OSError as exc:
        raise ManifestError(f"{path}: cannot be opened: {exc.strerror or type(exc).__name__}")
    try:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX)
        except OSError as exc:
            raise ManifestError(f"{path}: cannot be locked: {exc.strerror or type(exc).__name__}")
        yield
    finally:
        os.close(fd)


@contextmanager
def hold_config_lock(system: Path):
    """Hold the lock on `config.yaml`'s changes (`flock` on `.repos-manifest/config.lock`) for
    the block: a command that replaces `config.yaml` re-reads it inside the block and writes
    what it read plus its change, so two runs never lose each other's change. The wait is
    blocking: the lock is held only for the read and the rename. One holder takes it inside a
    distro's lock: `add-distro`, when it writes the `config.yaml` of a flat system it has moved
    into a directory per distro, holds that distro's lock. No holder of this lock takes another
    lock while holding it, so the two are never waited for the other way round."""
    with _hold_flock(system / SYSTEM_DIR / CONFIG_LOCK_FILE):
        yield


@contextmanager
def hold_state_lock(system: Path):
    """Hold the lock on `state.yaml`'s changes (`flock` on `.repos-manifest/state.lock`) for
    the block: `put_distro_state` reads the file, changes one distro's entry and replaces it
    inside the block, so two syncs of different distros never lose each other's entry. It is
    held only for that read, change and rename, and no other lock is taken while it is held;
    it is taken inside a distro's lock, never the other way round. The wait is blocking, and
    every caller of `put_distro_state` runs it inside `signals_held()`, so the wait happens with
    SIGINT, SIGTERM and SIGHUP held: Ctrl-C does not end a waiting sync until the lock is
    free."""
    with _hold_flock(system / SYSTEM_DIR / STATE_LOCK_FILE):
        yield


def note_lock_holders(fd: int, pids: Sequence[int], holder: str = "build") -> None:
    """Write the pids of the processes that hold a build lock into its file: the tool's, and
    colcon's while one runs. A `sync` writes its name first and only its own pid, never a
    git's. Only the refusal of a second `build` or `sync` reads them."""
    words = [str(pid) for pid in pids]
    if holder != "build":
        words.insert(0, holder)
    text = (" ".join(words) + "\n").encode("ascii")
    try:  # written first, then cut to length: a reader never finds the file empty
        os.pwrite(fd, text, 0)
        os.ftruncate(fd, len(text))
    except OSError:
        pass


def _holds(pid: Optional[int], path: Path) -> Optional[bool]:
    """Whether process `pid` has the lock file `path` open: True or False when its open files
    can be read (`/proc/<pid>/fd`), None when they cannot. A number from the lock file is not
    trusted alone: the process may have ended and its number been given to another one."""
    if pid is None or pid <= 0:
        return False
    fds = Path(f"/proc/{pid}/fd")
    try:
        entries = list(fds.iterdir())
    except FileNotFoundError:
        # No such process, or no /proc at all.
        return False if Path("/proc/self/fd").is_dir() else (None if _alive(pid) else False)
    except OSError:
        return None if _alive(pid) else False
    target = os.path.realpath(path)
    for entry in entries:
        try:
            if os.path.realpath(os.readlink(entry)) == target:
                return True
        except OSError:
            continue
    return False


def _alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    try:  # a zombie has ended
        stat = Path(f"/proc/{pid}/stat").read_text()
        return stat.rsplit(")", 1)[1].split()[0] not in ("Z", "X")
    except (OSError, IndexError):
        return True


@dataclass
class LayerRecord:
    """A layer `build` built with colcon exiting 0: when, from which repos, and the chain it was
    built on: the built run below it at the time, its layers with repos from the bottom up
    (empty when nothing was sourced). Its last layer is the one that was sourced."""

    time: str
    repos: List[str]
    below: List[str]
    # The skip and ignore options (`LEFT_OUT`) given after `--` to the layer's colcon when it
    # was last built, each in full with its values as colcon read them (a regex as text),
    # whether or not the layer has packages they name; empty when none was given.
    without: Dict[str, List[str]] = field(default_factory=dict)


# The options of `colcon build` that leave the packages their values name out of a whole
# layer: the only keys of a record's `without`.
LEFT_OUT = (
    "--packages-skip", "--packages-skip-regex", "--packages-ignore", "--packages-ignore-regex",
)  # fmt: skip


# The keys of a layer's record in an unreleased draft that held only the layer sourced when it
# was built (`base`), not the whole chain below it. Such a record is read as not built.
_SINGLE_BASE_KEYS = ("time", "repos", "base")

# A newline or another control character in a record's value: a record this tool wrote has
# none, and its values go into `setup.bash`'s text.
_CONTROL = re.compile(r"[\x00-\x1f\x7f]")


def read_built(system: Path, distro: Optional[str]) -> Dict[str, LayerRecord]:
    """The layers of one distro that its record has as built; none when there is no record.
    The file is read and checked whole: it has exactly the shape `put_built_layers` writes,
    and each error names the file and what is wrong."""
    path = built_file(system, distro)

    def bad(why: str) -> ManifestError:
        return ManifestError(f"{path}: {why}; repair or remove it")

    try:
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}
    except (yaml.YAMLError, UnicodeDecodeError):
        raise bad("does not read as YAML") from None
    _check_keys(data, "", ("format", "layers"), (), bad)
    if data["format"] != BUILT_FORMAT or isinstance(data["format"], bool):
        raise bad(
            f"`format` is {data['format']!r}, not {BUILT_FORMAT}, the one this version writes"
        )
    _check_keys(data["layers"], "layers", (), None, bad)
    records = {}
    for layer, record in data["layers"].items():
        at = f"layers.{layer}"
        if not isinstance(layer, str) or _CONTROL.search(layer):
            raise bad(f"layer {layer!r} is not a layer name")
        if isinstance(record, dict) and set(record) == set(_SINGLE_BASE_KEYS):
            continue  # the single-base form of an unreleased draft: read as not built
        _check_keys(record, at, ("time", "repos", "below"), ("without",), bad)
        if not isinstance(record["time"], str):
            raise bad(f"`{at}.time` is {_kind(record['time'])}, not a string")
        for key in ("repos", "below"):
            if not isinstance(record[key], list) or not all(
                isinstance(each, str) for each in record[key]
            ):
                what = "repo keys" if key == "repos" else "layer names"
                raise bad(f"`{at}.{key}` is not a list of {what}")
        without = _read_without(record, at, bad)
        texts = [record["time"], *record["repos"], *record["below"]]
        texts += [text for option, values in without.items() for text in (option, *values)]
        if any(_CONTROL.search(text) for text in texts):
            raise bad(f"`{at}` holds a control character")
        records[str(layer)] = LayerRecord(
            record["time"], list(record["repos"]), list(record["below"]), without
        )
    return records


def _read_without(record: dict, at: str, bad) -> Dict[str, List[str]]:
    """A record's optional `without`, checked to the shape `put_built_layers` writes: absent
    (no skip or ignore option given), or a mapping of some of `LEFT_OUT` to non-empty lists of
    strings."""
    if "without" not in record:
        return {}
    without = record["without"]
    where = f"{at}.without"
    if not isinstance(without, dict):
        raise bad(f"`{where}` is {_kind(without)}, not a mapping")
    if not without:
        raise bad(f"`{where}` is empty; a record with no skip or ignore option has no `without`")
    for option, values in without.items():
        if option not in LEFT_OUT:
            raise bad(f"`{where}` has {option!r}, which is not one of {', '.join(LEFT_OUT)}")
        if (
            not isinstance(values, list)
            or not values
            or not all(isinstance(each, str) for each in values)
        ):
            raise bad(f"`{where}.{option}` is not a list of one or more strings")
    return {option: list(values) for option, values in without.items()}


def put_built_layers(system: Path, distro: Optional[str], layers: Dict[str, LayerRecord]) -> None:
    """Write one distro's record whole, by one rename."""
    data = {"format": BUILT_FORMAT, "layers": {}}
    for layer, record in layers.items():
        entry = {"time": record.time, "repos": list(record.repos), "below": list(record.below)}
        if record.without:  # only when a run left packages out: an older version refuses it
            entry["without"] = {option: list(values) for option, values in record.without.items()}
        data["layers"][layer] = entry
    text = yaml.safe_dump(data, default_flow_style=False, sort_keys=False, width=4096)
    replace_file(system, built_file(system, distro), text)


# --- The manifest ---------------------------------------------------------------------------


def read_manifest(
    location: Location, base: Path, shown: Optional[str] = None, env: Optional[Env] = None
) -> Manifest:
    """Read the manifest at `location` and the manifests it builds on through its own `base`
    key (``base.py``); the one place a command reads a manifest. A path is taken from `base`
    when relative, and named `shown` in messages and output, `location` by default. A file in
    a git repo is read afresh (``fetch.py``), with the git environment `env` when the caller has
    it, and named by its label, its url masked. Its warnings go to stderr."""
    if isinstance(location, GitLocation):
        loaded = parse_git_manifest(read_git_file(location, env), location.label())
        for warning in loaded.warnings:
            warn(warning)
        return loaded
    path = base / location
    if "://" in location and not os.path.lexists(path):
        raise ManifestError(
            f"{location}: only a manifest given as a file path is read in this version"
        )
    loaded = load_manifest(path, source=location if shown is None else shown)
    for warning in loaded.warnings:
        warn(warning)
    return loaded


def read_recorded_manifest(system: Path, config: Config, env: Optional[Env] = None) -> Manifest:
    """The manifest `config.yaml` records, read as every distro of the system reads it: a path
    taken from the system directory, or a file in a git repo, read afresh, from the repo of its
    name at `fetch_from`'s place when the system sets one. `env` is the run's git environment,
    when the caller has it."""
    location = config.manifest
    if isinstance(location, GitLocation) and config.fetch_from is not None:
        named = f"`fetch_from` in {system / SYSTEM_DIR / CONFIG_FILE}"
        location = manifest_location(location, config.fetch_from.prefix, named)
    return read_manifest(location, system, env=env)
