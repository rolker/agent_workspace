"""`add-distro`: add a distro to a system set up with `--distro-dirs`, then sync that distro.

Every refusal is checked before anything is changed, in the order of the design's table, and the
new distro is resolved and the text of its resolved files built then too, so a manifest that
lacks the system's role or a group for it is refused with nothing changed. The distro is then
recorded in `config.yaml`, replaced whole under the config lock, and its directory made; a
`config.yaml` that changed while this run waited is refused there, with nothing changed. From
there on, `sync --distro <name>` finishes what this began.
"""

from __future__ import annotations

import os
import sys
from dataclasses import replace
from pathlib import Path
from typing import List

from .fetch_from import FetchFromError
from .init import ask, summary
from .location import GitLocation
from .location import label as location_label
from .manifest import NAME, NAME_RULE
from .output import signals_held
from .show import shown_path
from .signals import Stopped, signal_name, signals_end_the_run, stop_exit
from .sync import (
    closing,
    fetch_from_named,
    plan_distros,
    recorded_manifest,
    require_tools,
    resolve_for,
    sync_distros,
)
from .system import (
    CONFIG_FILE,
    LAYOUT_FLAT,
    SYSTEM_DIR,
    Config,
    Refusal,
    config_text,
    current_directory,
    find_system,
    hold_config_lock,
    read_config,
    read_recorded_manifest,
    replace_file,
    reporting_oserror,
)
from .yamlload import ManifestError


def finish(name: str) -> str:
    """The next step once the distro is recorded: its own sync, not every distro's. `name` has
    passed the name rule, so it needs no quoting for a shell."""
    return f"run `repos-manifest sync --distro {name}` to finish"


def check_system(system: Path, config: Config, name: str) -> None:
    """The design's first four `add-distro` rows, in its order, on `config` as read."""
    recorded = config.distros or []
    if not NAME.fullmatch(name):
        raise Refusal(f"{name!r} is not a distro name; a name is {NAME_RULE}", "Use another name")
    for other in recorded:
        if other != name and other.casefold() == name.casefold():
            raise Refusal(
                f"{name!r} differs only in case from the recorded distro {other!r}, and each"
                " distro is a directory",
                "Use another name",
            )
    if config.layout == LAYOUT_FLAT:
        raise Refusal(
            f"the system in {system} is flat: it was set up without --distro-dirs and holds one"
            " distro, or none",
            "To hold more than one distro, set up a new directory with `init --distro-dirs`",
        )
    if name in recorded:
        raise Refusal(
            f"distro {name} is already recorded in this system",
            f"Run `repos-manifest sync --distro {name}` to bring it in line with its manifest",
        )
    if os.path.lexists(system / name):
        raise Refusal(
            f"{system / name}: exists, and add-distro would create it",
            "Move it out of the way",
        )


def run_add_distro(name: str, yes: bool) -> int:
    """A stop signal at any point ends the run with one line, which says whether the distro was
    recorded."""
    recorded: List[bool] = []
    try:
        with signals_end_the_run():
            return _add_distro(name, yes, recorded)
    except Stopped as exc:
        then = finish(name) if recorded else "nothing was changed"
        return stop_exit(exc, f"stopped by {signal_name(exc)}; {then}")


def _add_distro(name: str, yes: bool, recorded: List[bool]) -> int:
    cwd = current_directory()
    with reporting_oserror():
        system = find_system(cwd)
        if system is None:
            raise ManifestError(
                f"no system directory in {cwd} or above it (no {SYSTEM_DIR}/ found); set one up"
                " with `repos-manifest init`"
            )
        config = read_config(system)
        check_system(system, config, name)
        env = None
        if isinstance(config.manifest, GitLocation):
            # git reads the manifest, so the tools are checked before the read.
            env = require_tools()
        try:
            manifest = read_recorded_manifest(system, config, env)
        except ManifestError as exc:
            said = recorded_manifest(system, config)
            raise ManifestError(
                f"the manifest is what failed; nothing was changed: {exc} {said}"
            ) from None
        label = location_label(config.manifest)
        if manifest.distros is None:
            raise Refusal(
                f"{label}: the manifest has no `distros:` {recorded_manifest(system, config)}",
                "There is no distro to add",
            )
        if name not in manifest.distros:
            raise Refusal(
                f"{label}: does not list distro {name!r}; its distros are"
                f" {', '.join(manifest.distros)} {recorded_manifest(system, config)}",
                "Add the distro to its `distros:`, then run this again",
            )
        wanted = replace(config, distros=[*(config.distros or []), name])
        try:
            resolved = resolve_for(manifest, wanted, name, fetch_from_named(system))
            plan = plan_distros([resolved])
        except (FetchFromError, ManifestError) as exc:
            raise ManifestError(
                f"distro {name}: {exc}; nothing was changed {recorded_manifest(system, config)}"
            ) from None
        if env is None:
            env = require_tools()
        if not yes and not sys.stdin.isatty():
            raise Refusal(
                "the input is not a terminal, so add-distro cannot ask before it adds the distro",
                "Give --yes to add it without asking",
            )
        print(summary(wanted, plan), flush=True)
        question = f"Add distro {name} to the system in {shown_path(str(system))}? [y/N] "
        if not yes and not ask(question):
            print("Nothing was changed.")
            return 1
        with hold_config_lock(system):
            # The distro was resolved and planned from `config`; a config changed meanwhile,
            # such as a distro another run recorded, could make that resolve wrong, so it is
            # refused rather than resolved again.
            now = read_config(system)
            check_system(system, now, name)
            if now != config:
                raise Refusal(
                    f"{system / SYSTEM_DIR / CONFIG_FILE}: the system's configuration changed"
                    " while this command was waiting; nothing was changed",
                    f"Run `repos-manifest add-distro {name}` again",
                )
            config = wanted
            with signals_held():
                replace_file(system, system / SYSTEM_DIR / CONFIG_FILE, config_text(config))
                recorded.append(True)
            try:
                os.mkdir(system / name)
            except OSError as exc:
                raise ManifestError(
                    f"{system / name}: cannot be created ({exc.strerror or type(exc).__name__});"
                    f" distro {name} is recorded: {finish(name)}"
                ) from None
        try:
            with reporting_oserror():
                results = sync_distros(system, config, plan, env)
        except ManifestError as exc:
            raise ManifestError(f"{exc}; distro {name} is recorded: {finish(name)}") from None
    code = closing(results, finish(name))
    if code == 0:
        print(f"Distro {name} is added.")
    else:
        print(
            f"Distro {name} is recorded, and its first sync did not finish; once the ERROR lines"
            f" above are dealt with, {finish(name)}."
        )
    return code
