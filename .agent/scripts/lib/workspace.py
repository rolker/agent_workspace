"""
Workspace Management Library

Provides common functions for discovering and managing repositories in the
general-purpose Agent Workspace through the per-machine project registry
(.agent/projects.local, issue #227). The registry is the only link to a
project: issue #265 part 4 retired the project/ symlink and its helpers.
"""

import os
import re
import subprocess
from pathlib import Path

# Mirror the validation rules in .agent/scripts/_project_registry.sh.
_REGISTRY_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
_REGISTRY_TYPE_RE = re.compile(r"^[a-z0-9][a-z0-9_]*$")
_REGISTRY_ROLE_RE = re.compile(r"^[a-z0-9][a-z0-9_-]*$")
# Same rule as ros2_colcon's _rc_distro.
_REGISTRY_DISTRO_RE = re.compile(r"^[a-z0-9_]+$")
# Pseudo-type of a parent root (issue #265): groups instances, has no adapter.
REGISTRY_PARENT_TYPE = "project"
# Trailing key=value fields accepted on a registry line (issue #265).
REGISTRY_FIELD_KEYS = (
    "parent",
    "worktrees",
    "role",
    "distro",
    "default_instance",
    "private_folder",
)
# The pointer user-facing messages give when no project is registered
# (issue #295): the registration script and its argument. Assembled from two
# literals on purpose: run_script_tests.sh's suite selection
# (suites_for_files.sh) reads every string in a .py file as a possible path,
# and this module, validate_workspace.py and single_project/sync.py are
# reached by most suites, so naming the script whole here would make every
# one of them run whenever that script changes (the hub guard in
# test_script_tests_hook_scope.sh). A message is not a read of the script.
REGISTER_PROJECT_POINTER = ".agent/scripts/register_project" + ".sh <path>"


def get_workspace_root():
    """Get the absolute path to the workspace root directory."""
    # This file is in .agent/scripts/lib/, so go up 3 levels
    lib_dir = Path(__file__).parent
    scripts_dir = lib_dir.parent
    agent_dir = scripts_dir.parent
    workspace_root = agent_dir.parent
    return str(workspace_root)


def get_main_checkout_root():
    """
    Return the main checkout of the workspace repository (issue #295).

    The main checkout holds the gitignored per-machine registry
    (.agent/projects.local) that a linked worktree does not have. Used for
    the "is a project registered?" messages. The rule, mirrored by
    registry_main_checkout in _project_registry.sh:

    - the workspace root is not the top level of its own repository (not a
      git checkout, or a plain directory inside another repository, which
      must not borrow that repository's registry): the workspace root;
    - git's --git-dir equals its --git-common-dir (a main checkout, also
      one made with `git clone --separate-git-dir`): the workspace root;
    - otherwise (a linked worktree): the first worktree that
      `git worktree list --porcelain` names, which is the main checkout,
      when that is a directory that is the top level of a checkout sharing
      this common dir; else the workspace root.

    Any git failure gives the workspace root. A linked worktree whose main
    checkout git does not name (a linked worktree of a checkout made with
    `git clone --separate-git-dir`, whose first `worktree list` entry is the
    git dir) falls back to the workspace root; get_main_checkout_status says
    when that happened.
    """
    return get_main_checkout_status()[0]


def get_main_checkout_status():
    """
    (main checkout, fell_back) where fell_back is True when the workspace
    root is a linked worktree whose main checkout could not be found, so the
    workspace root was returned instead (issue #265 part 4, PR 454's F2): a
    "none registered" message then says no registry was found from this
    linked worktree. Mirrors registry_main_checkout_fallback.
    """
    root = get_workspace_root()
    try:
        if not _is_own_toplevel(root):
            return root, False
        common = _git_common_dir(root)
        git_dir = _git_out(root, "rev-parse", "--path-format=absolute", "--git-dir")
        if _canonical(git_dir) == _canonical(common):
            return root, False
    except (OSError, subprocess.CalledProcessError):
        return root, False
    # A linked worktree: from here on, anything short of a main checkout
    # sharing this common dir is a fallback (as registry_main_checkout).
    try:
        first = _git_out(root, "worktree", "list", "--porcelain").splitlines()
        main = first[0][len("worktree ") :] if first and first[0].startswith("worktree ") else ""
        if (
            main
            and _is_own_toplevel(main)
            and _canonical(_git_common_dir(main)) == _canonical(common)
        ):
            return main, False
    except (OSError, subprocess.CalledProcessError):
        pass
    return root, True


def _git_out(where, *args):
    """stdout of `git -C <where> <args>`, stripped; raises on failure."""
    result = subprocess.run(
        ["git", "-C", str(where), *args], capture_output=True, text=True, check=True
    )
    return result.stdout.strip()


def _git_common_dir(where):
    """git's common dir for the checkout at <where>, as an absolute path."""
    return _git_out(where, "rev-parse", "--path-format=absolute", "--git-common-dir")


def _is_own_toplevel(path):
    """True when <path> is a directory that is the top level of its own
    repository (not a plain directory inside another one); raises on a git
    failure."""
    if not Path(path).is_dir():
        return False
    top = _git_out(path, "rev-parse", "--show-toplevel")
    return bool(top) and _canonical(top) == _canonical(path)


def _path_under(path, base):
    """True when path equals base or lies beneath it (both absolute, normalized
    lexically first so '..' segments cannot escape the check)."""
    p = os.path.normpath(str(path))
    b = os.path.normpath(str(base))
    return p == b or p.startswith(b.rstrip("/") + "/")


def _canonical(path):
    """Physical path when it exists (resolves symlinks), else the path as given."""
    p = Path(path)
    try:
        if p.is_dir():
            return str(p.resolve())
    except OSError:
        pass
    return str(p)


def get_projects_registry_path(root=None):
    """Return the Path of the per-machine project registry (issue #227)."""
    if root is None:
        root = get_workspace_root()
    return Path(root) / ".agent" / "projects.local"


def read_projects_registry(root=None):
    """
    Parse .agent/projects.local (issue #227; trailing fields and parent
    roots: issue #265).

    Returns (entries, errors) where entries is a list of dicts with keys
    'name', 'type', 'path' (absolute Path), and 'fields' (dict of the
    trailing key=value fields, with 'worktrees' made absolute), and errors
    is a list of human-readable strings for malformed lines. A missing
    registry file yields ([], []) — the registry is optional. Cross-line
    rules (parent must be a registered REGISTRY_PARENT_TYPE entry;
    default_instance must be an instance of that parent) are reported as
    errors and drop the offending line, matching _project_registry.sh.
    """
    if root is None:
        root = get_workspace_root()
    root = Path(root)
    registry = get_projects_registry_path(root)
    parsed = []
    errors = []
    if not registry.is_file():
        return [], errors
    for lineno, raw in enumerate(registry.read_text().splitlines(), start=1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        tokens = line.split()
        name = tokens[0]
        ptype = tokens[1] if len(tokens) > 1 else ""
        rest = tokens[2:]
        path = ""
        if rest and "=" not in rest[0]:
            path = rest[0]
            rest = rest[1:]
        if not _REGISTRY_NAME_RE.match(name) or ".." in name:
            errors.append(f"{registry}:{lineno}: invalid project name '{name}'")
            continue
        # Project 'x.sh' would own the file .agent/projects.d/x.sh, which is
        # project 'x''s legacy command config (issue #332). Any letter case:
        # on a case-insensitive filesystem (macOS by default) x.SH is x.sh.
        if name.lower().endswith(".sh"):
            errors.append(
                f"{registry}:{lineno}: invalid project name '{name}': a name may not end in "
                f"'.sh', in any letter case (its settings file would collide with the legacy "
                f".agent/projects.d/<name>.sh of project '{name[:-3]}')"
            )
            continue
        if not _REGISTRY_TYPE_RE.match(ptype):
            errors.append(f"{registry}:{lineno}: invalid or missing project type for '{name}'")
            continue
        fields = {}
        bad = None
        for tok in rest:
            key, sep, value = tok.partition("=")
            if not sep or not key or not value:
                bad = (
                    f"{registry}:{lineno}: expected key=value, got '{tok}' "
                    "(paths must not contain spaces)"
                )
                break
            if key not in REGISTRY_FIELD_KEYS:
                known = " ".join(REGISTRY_FIELD_KEYS)
                bad = f"{registry}:{lineno}: unknown field '{key}' for '{name}' (known: {known})"
                break
            if key in fields:
                bad = f"{registry}:{lineno}: duplicate field '{key}' for '{name}'"
                break
            if key in ("parent", "default_instance") and (
                not _REGISTRY_NAME_RE.match(value) or ".." in value
            ):
                bad = f"{registry}:{lineno}: invalid {key} '{value}' for '{name}'"
                break
            if key == "role" and not _REGISTRY_ROLE_RE.match(value):
                bad = f"{registry}:{lineno}: invalid {key} '{value}' for '{name}'"
                break
            if key == "distro" and not _REGISTRY_DISTRO_RE.match(value):
                bad = f"{registry}:{lineno}: invalid {key} '{value}' for '{name}'"
                break
            if key == "worktrees":
                if not Path(value).is_absolute():
                    value = str(root / value)
                value = os.path.normpath(value)
            if key == "private_folder" and not (value.startswith("/") or value.startswith("~/")):
                bad = (
                    f"{registry}:{lineno}: private_folder '{value}' for '{name}' must be "
                    "an absolute path or start with ~/"
                )
                break
            fields[key] = value
        if bad:
            errors.append(bad)
            continue
        if not path:
            # Issue #265 part 4: no projects/<name> default; same text as the
            # shell parser.
            errors.append(
                f"{registry}:{lineno}: '{name}' has no path: a registry entry needs its "
                f"hosting directory (register it with {REGISTER_PROJECT_POINTER})"
            )
            continue
        abs_path = Path(path)
        if not abs_path.is_absolute():
            abs_path = root / path
        abs_path = Path(os.path.normpath(str(abs_path)))
        wt = fields.get("worktrees")
        if wt is not None and not (_path_under(wt, abs_path) or _path_under(wt, root)):
            errors.append(
                f"{registry}:{lineno}: worktrees '{wt}' for '{name}' must lie under "
                f"{abs_path} or under the workspace root {root}"
            )
            continue
        # Same rule and text as the shell parser: a worktrees= that is or
        # holds the workspace root, or is, holds or lies in its
        # worktrees/workspace, would make a workspace worktree (or the
        # workspace itself) count as the project's, or the reverse.
        ws_worktrees = root / "worktrees" / "workspace"
        if wt is not None and (
            _path_under(root, wt) or _path_under(ws_worktrees, wt) or _path_under(wt, ws_worktrees)
        ):
            errors.append(
                f"{registry}:{lineno}: worktrees '{wt}' for '{name}' is or holds the "
                "workspace root, or is, holds or lies in its worktrees/workspace; a "
                "project's worktrees go in a folder of their own"
            )
            continue
        parsed.append((lineno, {"name": name, "type": ptype, "path": abs_path, "fields": fields}))

    # First definition wins for lookups; a repeated name is an error.
    by_name = {}
    for _, e in parsed:
        by_name.setdefault(e["name"], e)
    entries = []
    seen = set()
    seen_paths = set()
    for lineno, entry in parsed:
        name, ptype, fields = entry["name"], entry["type"], entry["fields"]
        if name in seen:
            errors.append(f"{registry}:{lineno}: duplicate project name '{name}'")
            continue
        seen.add(name)
        # Two entries must never resolve to one directory (literal duplicate
        # or symlink alias): cwd discovery would be ambiguous.
        canon = _canonical(entry["path"])
        if canon in seen_paths:
            errors.append(
                f"{registry}:{lineno}: '{name}' resolves to {canon}, "
                "already registered by another entry"
            )
            continue
        seen_paths.add(canon)
        parent = fields.get("parent")
        if parent is not None:
            if ptype == REGISTRY_PARENT_TYPE:
                errors.append(
                    f"{registry}:{lineno}: parent root '{name}' may not itself have a parent "
                    "(no nesting)"
                )
                continue
            ref = by_name.get(parent)
            if ref is None:
                errors.append(
                    f"{registry}:{lineno}: parent '{parent}' of '{name}' is not registered"
                )
                continue
            if ref["type"] != REGISTRY_PARENT_TYPE:
                errors.append(
                    f"{registry}:{lineno}: parent '{parent}' of '{name}' is type "
                    f"'{ref['type']}', not '{REGISTRY_PARENT_TYPE}'"
                )
                continue
        if "private_folder" in fields and ptype != REGISTRY_PARENT_TYPE:
            errors.append(
                f"{registry}:{lineno}: private_folder is only valid on a "
                f"'{REGISTRY_PARENT_TYPE}' line ('{name}' is '{ptype}'; set it with: "
                f"project_setting.sh set {name} private_folder=<path>)"
            )
            continue
        dflt = fields.get("default_instance")
        if dflt is not None:
            if ptype != REGISTRY_PARENT_TYPE:
                errors.append(
                    f"{registry}:{lineno}: default_instance is only valid on a "
                    f"'{REGISTRY_PARENT_TYPE}' line ('{name}' is '{ptype}')"
                )
                continue
            ref = by_name.get(dflt)
            if ref is None or ref["fields"].get("parent") != name:
                errors.append(
                    f"{registry}:{lineno}: default_instance '{dflt}' is not an instance of '{name}'"
                )
                continue
        entries.append(entry)
    return entries, errors


def extract_github_owner_repo(url):
    """
    Extract owner and repo name from a GitHub URL.

    Args:
        url (str): GitHub URL (https or git format)

    Returns:
        tuple: (owner, repo_name) or (None, None) if not a valid GitHub URL
    """
    if not url:
        return None, None

    # Handle https URLs
    if url.startswith("https://github.com/"):
        path = url.replace("https://github.com/", "").rstrip("/")
        if path.endswith(".git"):
            path = path[:-4]
        parts = path.split("/")
        if len(parts) >= 2:
            return parts[0], parts[1]

    # Handle git@ URLs
    if url.startswith("git@github.com:"):
        path = url.replace("git@github.com:", "")
        if path.endswith(".git"):
            path = path[:-4]
        parts = path.split("/")
        if len(parts) >= 2:
            return parts[0], parts[1]

    return None, None
