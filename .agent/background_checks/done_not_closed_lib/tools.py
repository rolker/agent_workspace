"""The model-facing tool table of the done-and-never-closed check.

Five tools, all reads through EvidenceReader: none writes, reaches the
network or runs a command of the model's choosing. Each checks its
arguments before anything runs (a value starting with `-`, a path that is
not a plain relative path, a repo not of the root); a bad call returns an
error text to the model, never an exception.
"""

import json

import readonly_exec as rx
from evidence import EvidenceError


def _spec(name, desc, props, required):
    return {
        "type": "function",
        "function": {
            "name": name,
            "description": desc,
            "parameters": {"type": "object", "properties": props, "required": required},
        },
    }


_REPO = {"type": "string", "description": "a repo name from the list in the prompt"}
_REF = {"type": "string", "description": "a commit id from search_changes"}

SPECS = [
    _spec(
        "search_changes",
        "Search the messages of the changes merged since the item was written (a merged pull "
        "request's text is its merge or squash commit's message) for a regular expression, "
        "case-insensitive. Without `repo`, every repo. Returns repo, commit, date and subject.",
        {"pattern": {"type": "string"}, "repo": _REPO},
        ["pattern"],
    ),
    _spec(
        "change_text",
        "The whole message of one merged change and the files it touched.",
        {"repo": _REPO, "ref": _REF},
        ["repo", "ref"],
    ),
    _spec(
        "change_diff",
        "The code changes of one merged change. Pass `path` to see one file's changes.",
        {"repo": _REPO, "ref": _REF, "path": {"type": "string"}},
        ["repo", "ref"],
    ),
    _spec(
        "search_files",
        "Search the files as they are today on the default branch for a regular expression, "
        "case-insensitive. Without `repo`, every repo. Returns repo:file:line: text.",
        {"pattern": {"type": "string"}, "repo": _REPO},
        ["pattern"],
    ),
    _spec(
        "read_file",
        "Read 120 lines of a file as it is today on the default branch, from line `start`.",
        {"repo": _REPO, "path": {"type": "string"}, "start": {"type": "integer"}},
        ["repo", "path"],
    ),
]

NAMES = frozenset(s["function"]["name"] for s in SPECS)
MAX_LINE = 10**9


def _str(args, key, required=True):
    v = args.get(key)
    if v is None or v == "":
        if required:
            raise EvidenceError("missing argument %r" % key)
        return None
    if not isinstance(v, str):
        raise EvidenceError("argument %r must be a string" % key)
    return v


def line_number(value):
    """A start line from the model: an integer from 1 to MAX_LINE; 1 for
    anything else (a string, a list, NaN, Infinity, a bool)."""
    if isinstance(value, bool):
        return 1
    try:
        n = int(value)
    except (TypeError, ValueError, OverflowError):
        return 1
    return min(max(1, n), MAX_LINE)


def call(evidence, name, args, since=None):
    """Run one tool call; always returns text."""
    if not isinstance(name, str) or name not in NAMES:
        return "error: no such tool %s; the tools are: %s" % (
            repr(name)[:100],
            ", ".join(sorted(NAMES)),
        )
    if isinstance(args, str):
        try:
            args = json.loads(args) if args.strip() else {}
        except ValueError:
            return "error: the arguments are not JSON"
    if args is None:
        args = {}
    if not isinstance(args, dict):
        return "error: the arguments must be an object"
    try:
        return _dispatch(evidence, name, args, since)
    except rx.TimeUp:
        return "error: no time left for this item; give your answer"
    except (rx.Refused, EvidenceError) as e:
        return "error: %s" % e


def _dispatch(evidence, name, args, since):
    if name == "search_changes":
        pattern = rx.check_value(_str(args, "pattern"), "a pattern")
        return evidence.search_changes(pattern, since, _str(args, "repo", False))
    if name == "search_files":
        pattern = rx.check_value(_str(args, "pattern"), "a pattern")
        return evidence.search_files(pattern, _str(args, "repo", False))
    repo = _str(args, "repo")
    if name == "read_file":
        path = rx.check_path(_str(args, "path"))
        return evidence.read_file(repo, path, line_number(args.get("start", 1)))
    ref = rx.check_value(_str(args, "ref"), "a ref")
    if name == "change_text":
        return evidence.change_text(repo, ref)
    path = _str(args, "path", False)
    if path is not None:
        path = rx.check_path(path)
    return evidence.change_diff(repo, ref, path)
