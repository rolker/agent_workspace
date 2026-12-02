"""The one place the done-and-never-closed check starts a process.

Threat: anyone can file an issue, so an item's text is untrusted; it steers
the model, and every pattern, ref and path the model supplies reaches a git
command on this machine. What the model's tools must never do: write (to a
repo, its index, a file, or the forge), use the network, run a command, or
read outside the root's repos. Every process the model's tool calls can
cause is started by run() below, which allows only read-only git
subcommands, in a repo of the root, with a cleared environment; each argv
is built by one of the builders below, which put model values only in
fixed positions. No gh command and no shell is ever started for the model.

How each git command is built (options always come before
`--end-of-options`; a model value is never in an option position):

  resolve_commit   git -C <repo> rev-parse --verify --quiet --end-of-options <value>^{commit}
                   The model's ref is resolved once; only the sha it prints
                   is used afterwards, and only when it is reachable:
  is_reachable     git -C <repo> rev-list --max-count=1 --end-of-options <sha> ^<default sha>
                   (no output: <sha> is reachable from the default ref, so a
                   stash, a reflog entry or another branch is refused)
  log_search       git -C <repo> log --first-parent --no-ext-diff --no-textconv
                       --format=... --max-count=<n> [--since=<our date>]
                       --regexp-ignore-case --extended-regexp --grep=<pattern>
                       --end-of-options <default sha>
                   (git log takes a message pattern only as --grep=, attached,
                   not after -e)
  log_recent       the same without --grep
  count_since      git -C <repo> rev-list --count --first-parent [--since=<our date>]
                       --end-of-options <default sha>
  newest_time      git -C <repo> log --max-count=1 --format=%ct --end-of-options <default sha>
  show_commit      git -C <repo> show --no-ext-diff --no-textconv --stat --format=...
                       --end-of-options <sha>
  show_diff        git -C <repo> show --no-ext-diff --no-textconv --format= --patch
                       --end-of-options <sha> [-- <path>]
  grep_tree        git -C <repo> grep --no-textconv -n -I -i -E -e <pattern>
                       --end-of-options <default sha>
  show_blob        git -C <repo> show --no-ext-diff --no-textconv --end-of-options <sha>:<path>
                   (the path sits inside the object name, not after --, so it
                   is checked textually first; a tree read prints a symlink's
                   target text and never follows it)
  object_type      git -C <repo> cat-file -t --end-of-options <sha>:<path>
  blame_lines      git -C <repo> blame --line-porcelain --no-textconv <sha> -- <path>
                   (fixed values only, never the model's: blame reads the
                   argument after --end-of-options as a revision even after
                   --, so the sha, 40 hex digits we resolved, comes bare)

Rules run() enforces whatever the caller (they are checked again in each
tool before it builds argv):
- argv is `git -C <path> <subcommand> ...` with <path> one of the root's
  repos (allow_repos) and <subcommand> in ALLOWED_SUBCOMMANDS;
- refused anywhere in argv: -c, --output*, --ext-diff, --textconv,
  --exec-path*, -O*, --open-files-in-pager*, --no-index, --contents*,
  --git-dir*, --work-tree*, --paginate, -p as a git option;
- the value after -e, after --end-of-options and after --, and the part
  after --grep=, never starts with `-`;
- git runs with an environment holding only the names in the env() below:
  no global or system config, no replace objects, literal pathspecs, no
  optional locks, `cat` as pager, and core.fsmonitor=false, diff.external=
  and core.pager=cat set through GIT_CONFIG_COUNT/KEY/VALUE;
- each call has a time limit (at most 60 s, less when the caller has less)
  and its output is cut at 200 KB; the process group is killed at the limit.

Fixed argument lists with no model input (the readers' `gh issue list`) are
started by run_fixed_gh_issue_list(), the only gh call in the library.
"""

import os
import re
import selectors
import signal
import subprocess
import time

ALLOWED_SUBCOMMANDS = frozenset(
    "grep log show diff rev-parse cat-file ls-tree rev-list for-each-ref blame".split()
)
CALL_TIMEOUT = 60
OUTPUT_LIMIT = 200 * 1024
SHA_RE = re.compile(r"^[0-9a-f]{40}([0-9a-f]{24})?$")
SLUG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*$")

# Arguments refused wherever they stand (exact, or as a prefix).
_REFUSED_EXACT = frozenset(["-c", "--no-index", "--paginate", "-p", "--ext-diff", "--textconv"])
_REFUSED_PREFIX = (
    "--output",
    "--exec-path",
    "-O",
    "--open-files-in-pager",
    "--contents",
    "--git-dir",
    "--work-tree",
    "--config-env",
)

_CONFIG = (("core.fsmonitor", "false"), ("diff.external", ""), ("core.pager", "cat"))


class Refused(Exception):
    """A command the wrapper does not run."""


class TimeUp(Exception):
    """No time left to start a call."""


class Result:  # pylint: disable=too-few-public-methods
    """What a call printed and how it ended."""

    def __init__(self, rc, out, err, cut=False, timed_out=False):
        self.rc = rc
        self.out = out
        self.err = err
        self.cut = cut
        self.timed_out = timed_out


_ALLOWED_REPOS = set()
# Every process started, as argv lists (tests read it).
STARTED = []


def allow_repos(paths):
    """Set the repo paths `git -C` may name."""
    _ALLOWED_REPOS.clear()
    _ALLOWED_REPOS.update(paths)


def env():
    """The whole environment git runs with."""
    e = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "LC_ALL": "C",
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_ATTR_NOSYSTEM": "1",
        "GIT_OPTIONAL_LOCKS": "0",
        "GIT_PAGER": "cat",
        "PAGER": "cat",
        "GIT_TERMINAL_PROMPT": "0",
        "GIT_NO_REPLACE_OBJECTS": "1",
        "GIT_LITERAL_PATHSPECS": "1",
        "GIT_CONFIG_COUNT": str(len(_CONFIG)),
    }
    for i, (key, value) in enumerate(_CONFIG):
        e["GIT_CONFIG_KEY_%d" % i] = key
        e["GIT_CONFIG_VALUE_%d" % i] = value
    return e


def check_value(value, what):
    """A model value: a non-empty string not starting with `-`, no NUL or newline."""
    if not isinstance(value, str) or not value:
        raise Refused("%s must be a non-empty string" % what)
    if value.startswith("-"):
        raise Refused("%s may not start with '-'" % what)
    if "\0" in value or "\n" in value or "\r" in value:
        raise Refused("%s may not hold a NUL or a line break" % what)
    if len(value) > 1000:
        raise Refused("%s is too long" % what)
    return value


def check_path(path):
    """A path inside a repo, checked as text only (never against the files on
    disk: reads come from git trees at the resolved sha)."""
    check_value(path, "a path")
    if path.startswith("/") or path.startswith(":") or path.startswith("\\"):
        raise Refused("a path must be relative to the repo")
    parts = path.split("/")
    if any(p == ".." for p in parts):
        raise Refused("a path may not hold '..'")
    if any(ord(c) < 32 or ord(c) == 127 for c in path):
        raise Refused("a path may not hold control characters")
    path = "/".join(p for p in parts if p not in ("", "."))
    if not path:
        raise Refused("a path must name a file")
    return path


def check_argv(argv):
    """Refuse an argv the wrapper must not run (see the module text)."""
    if not isinstance(argv, (list, tuple)) or len(argv) < 4:
        raise Refused("not a git command")
    if not all(isinstance(a, str) for a in argv):
        raise Refused("every argument must be a string")
    if argv[0] != "git" or argv[1] != "-C":
        raise Refused("only `git -C <repo>` is run")
    if argv[2] not in _ALLOWED_REPOS:
        raise Refused("not a repo of this root: %s" % argv[2])
    if argv[3] not in ALLOWED_SUBCOMMANDS:
        raise Refused("git %s is not allowed" % argv[3])
    after_end = False
    prev = ""
    for a in argv[4:]:
        if "\0" in a:
            raise Refused("an argument holds a NUL")
        if prev == "-e" or after_end:
            if a.startswith("-") and not (a == "--" and prev != "-e"):
                raise Refused("a value may not start with '-': %s" % a)
        elif a in _REFUSED_EXACT or any(a.startswith(p) for p in _REFUSED_PREFIX):
            raise Refused("argument refused: %s" % a)
        elif a.startswith("--grep=") and a[len("--grep=") :].startswith("-"):
            raise Refused("a pattern may not start with '-'")
        if a in ("--end-of-options", "--") and prev != "-e":
            after_end = True
        prev = a
    return list(argv)


def run(argv, timeout=CALL_TIMEOUT):
    """Run one allowed git command; returns a Result. Raises Refused or TimeUp."""
    argv = check_argv(argv)
    timeout = min(CALL_TIMEOUT, timeout)
    if timeout <= 0:
        raise TimeUp("no time left for git %s" % argv[3])
    return _spawn(argv, timeout, env())


def run_fixed_gh_issue_list(slug, limit, timeout=60):
    """`gh issue list` for a slug, a fixed argument list with no model input."""
    if not SLUG_RE.match(slug or ""):
        raise Refused("not a repository slug: %r" % slug)
    argv = [
        "gh",
        "issue",
        "list",
        "-R",
        "github.com/" + slug,
        "--state",
        "open",
        "--limit",
        str(int(limit)),
        "--json",
        "number,title,body,url,createdAt,comments",
    ]
    e = dict(os.environ)
    for name in ("GH_PAGER", "PAGER"):
        e[name] = "cat"
    e["GH_PROMPT_DISABLED"] = "1"
    return _spawn(argv, timeout, e, limit_bytes=64 * 1024 * 1024)


def _spawn(argv, timeout, environment, limit_bytes=OUTPUT_LIMIT):
    STARTED.append(list(argv))
    end = time.monotonic() + timeout
    try:
        proc = subprocess.Popen(  # pylint: disable=consider-using-with
            argv,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=environment,
            start_new_session=True,
            cwd="/",
        )
    except OSError as e:
        return Result(127, "", str(e))
    out, err = bytearray(), bytearray()
    cut = timed_out = False
    sel = selectors.DefaultSelector()
    sel.register(proc.stdout, selectors.EVENT_READ, out)
    sel.register(proc.stderr, selectors.EVENT_READ, err)
    open_pipes = 2
    while open_pipes:
        left = end - time.monotonic()
        if left <= 0:
            timed_out = True
            break
        for key, _ in sel.select(timeout=left):
            chunk = os.read(key.fileobj.fileno(), 65536)
            if not chunk:
                sel.unregister(key.fileobj)
                open_pipes -= 1
                continue
            buf = key.data
            room = (limit_bytes if buf is out else 64 * 1024) - len(buf)
            if room > 0:
                buf.extend(chunk[:room])
            if buf is out and len(chunk) > room:
                cut = True
        if cut:
            break
    sel.close()
    if timed_out or cut:
        _kill(proc)
    try:
        rc = proc.wait(timeout=max(0.1, end - time.monotonic()) if not (timed_out or cut) else 5)
    except subprocess.TimeoutExpired:
        _kill(proc)
        rc = proc.wait()
        timed_out = True
    proc.stdout.close()
    proc.stderr.close()
    return Result(
        rc,
        out.decode("utf-8", "replace"),
        err.decode("utf-8", "replace"),
        cut=cut,
        timed_out=timed_out,
    )


def _kill(proc):
    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except OSError:
        pass


# ---- builders ----


def _git(repo, sub, *args):
    return ["git", "-C", repo, sub] + list(args)


def _sha(value):
    if not SHA_RE.match(value or ""):
        raise Refused("not a resolved sha: %r" % value)
    return value


def argv_resolve_commit(repo, value):
    """rev-parse of a model ref (its leading `-` refused first)."""
    check_value(value, "a ref")
    return _git(repo, "rev-parse", "--verify", "--quiet", "--end-of-options", value + "^{commit}")


def argv_is_reachable(repo, sha, default_sha):
    """rev-list printing nothing when sha is reachable from default_sha."""
    return _git(
        repo,
        "rev-list",
        "--max-count=1",
        "--end-of-options",
        _sha(sha),
        "^" + _sha(default_sha),
    )


LOG_FORMAT = "--format=%H%x09%cs%x09%s"


def argv_log(repo, default_sha, max_count, since=None, pattern=None):
    """log of the default ref's first-parent line, optionally a message search."""
    args = ["--first-parent", "--no-ext-diff", "--no-textconv", LOG_FORMAT]
    args.append("--max-count=%d" % int(max_count))
    if since:
        args.append("--since=" + _check_since(since))
    if pattern is not None:
        check_value(pattern, "a pattern")
        args += ["--regexp-ignore-case", "--extended-regexp", "--grep=" + pattern]
    args += ["--end-of-options", _sha(default_sha)]
    return _git(repo, "log", *args)


def argv_count_since(repo, default_sha, since=None):
    """rev-list --count of the default ref's first-parent changes since a date."""
    args = ["--count", "--first-parent"]
    if since:
        args.append("--since=" + _check_since(since))
    args += ["--end-of-options", _sha(default_sha)]
    return _git(repo, "rev-list", *args)


def argv_newest_time(repo, default_sha):
    """The commit time of the default ref's newest change."""
    return _git(repo, "log", "--max-count=1", "--format=%ct", "--end-of-options", _sha(default_sha))


def argv_show_commit(repo, sha):
    """A change's message and the files it touched."""
    return _git(
        repo,
        "show",
        "--no-ext-diff",
        "--no-textconv",
        "--stat",
        "--format=commit %H%ndate %cs%n%n%B",
        "--end-of-options",
        _sha(sha),
    )


def argv_show_diff(repo, sha, path=None):
    """A change's diff, optionally of one path."""
    args = ["--no-ext-diff", "--no-textconv", "--format=", "--patch", "--end-of-options", _sha(sha)]
    if path is not None:
        args += ["--", check_path(path)]
    return _git(repo, "show", *args)


def argv_grep(repo, default_sha, pattern):
    """A search of the files at the default ref."""
    check_value(pattern, "a pattern")
    return _git(
        repo,
        "grep",
        "--no-textconv",
        "-n",
        "-I",
        "-i",
        "-E",
        "-e",
        pattern,
        "--end-of-options",
        _sha(default_sha),
    )


def argv_show_blob(repo, sha, path):
    """A file's text at a sha."""
    return _git(
        repo,
        "show",
        "--no-ext-diff",
        "--no-textconv",
        "--end-of-options",
        "%s:%s" % (_sha(sha), check_path(path)),
    )


def argv_object_type(repo, sha, path):
    """The type of the object at <sha>:<path> (blob, tree, ...)."""
    return _git(repo, "cat-file", "-t", "--end-of-options", "%s:%s" % (_sha(sha), check_path(path)))


def argv_blame(repo, sha, path):
    """Blame of a fixed file (the roadmap) at a resolved sha."""
    return _git(
        repo, "blame", "--line-porcelain", "--no-textconv", _sha(sha), "--", check_path(path)
    )


_SINCE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")


def _check_since(since):
    if not _SINCE_RE.match(since):
        raise Refused("not a date the check wrote: %r" % since)
    return since
