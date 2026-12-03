"""repos_manifest: reads a manifest of the repos of a ROS 2 project made of many repos, writes
what it comes to for a machine, and sets up, syncs and builds a system directory from it.

Its interface is the ``repos-manifest`` command; the modules of this package are not an
interface for other code.
"""

from importlib import metadata

try:
    # One source: the version in pyproject.toml, as the installed package records it.
    __version__ = metadata.version("repos-manifest")
except metadata.PackageNotFoundError:  # a source tree that is not installed
    __version__ = "0+unknown"
