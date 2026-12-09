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
`--end-of-options`, which every form but grep_tree and blame_lines uses; a
model value is never in an option position; run() starts each as
`git --no-pager -C <repo> ...`):

  resolve_commit   git -C <repo> rev-parse --verify --quiet --end-of-options <value>^{commit}
                   The model's ref is resolved once; only the sha it prints
                   is used afterwards, and only when it is reachable:
  is_reachable     git -C <repo> rev-list --max-count=1 --end-of-options <sha> ^<default sha>
                   (no output: <sha> is reachable from the default ref, so a
                   stash, a reflog entry or another branch is refused)
  log_search       git -C <repo> log --no-show-signature --no-color --first-parent --no-ext-diff
                       --no-textconv --format=... --max-count=<n> [--since=<our date>]
                       --regexp-ignore-case --extended-regexp --grep=<pattern>
                       --end-of-options <default sha>
                   (git log takes a message pattern only as --grep=, attached,
                   not after -e)
  log_recent       the same without --grep
  count_since      git -C <repo> rev-list --count --first-parent [--since=<our date>]
                       --end-of-options <default sha>
  newest_time      git -C <repo> log --no-show-signature --no-color --max-count=1 --format=%ct
                       --end-of-options <sha>
                   (the default ref's newest change, or a cited commit's time)
  path_time        git -C <repo> log --no-show-signature --no-color --max-count=1 --format=%ct
                       --end-of-options <default sha> -- <path>
                   (when a cited file last changed on the default ref)
  show_commit      git -C <repo> show --no-show-signature --no-color --no-ext-diff --no-textconv
                       --diff-merges=first-parent --stat --format=...
                       --end-of-options <sha>
  show_diff        git -C <repo> show --no-show-signature --no-color --no-ext-diff --no-textconv
                       --diff-merges=first-parent --format= --patch
                       --end-of-options <sha> [-- <path>]
                   (a merge commit, as every merged pull request on the
                   first-parent line is, shows what it brought to the default
                   ref: its diff against its first parent; git show's own
                   default, the combined diff, is empty for a clean merge)
  grep_tree        git -C <repo> grep --no-color --no-textconv -z -n -I -i -E -e <pattern>
                       <default sha> --
                   (-z: each path is literal, ended by a NUL, never quoted.
                   No --end-of-options: git 2.43's grep (Ubuntu 24.04)
                   refuses it after -e, and before -e it refuses the -e
                   (issue 731). The pattern is safe after -e, and the sha, 40 hex
                   digits we resolved, comes bare, as for blame_lines; --
                   ends the revisions, so no pathspec follows)
  show_blob        git -C <repo> show --no-show-signature --no-color --no-ext-diff --no-textconv
                       --end-of-options <sha>:<path>
                   (the path sits inside the object name, not after --, so it
                   is checked textually first; a tree read prints a symlink's
                   target text and never follows it)
  object_type      git -C <repo> cat-file -t --end-of-options <sha>:<path>
  common_dir       git -C <repo> rev-parse --git-common-dir
                   (no model value: where the objects are, to see whether
                   the repo is a partial clone)
  blame_lines      git -C <repo> blame --incremental --no-textconv --no-ignore-revs-file
                       <sha> -- <path>
                   (--incremental prints no color, and blame has no
                   --no-color; it prints one record per run of lines and a
                   commit's headers once, never the lines' text, so a real
                   roadmap's blame stays far under the output limit, where
                   --line-porcelain's 400 bytes a line did not. Fixed
                   values only, never the model's: blame
                   reads the argument after --end-of-options as a revision
                   even after --, so the sha, 40 hex digits we resolved,
                   comes bare)

Rules run() enforces whatever the caller (they are checked again in each
tool before it builds argv):
- argv is `git -C <path> <subcommand> ...` with <path> one of the root's
  repos (allow_repos) and <subcommand> in ALLOWED_SUBCOMMANDS;
- refused anywhere in argv: -c, --output*, --ext-diff, --textconv,
  --exec-path*, -O*, --open-files-in-pager*, --no-index, --contents*,
  --git-dir*, --work-tree*, --config-env*, --paginate, -p as a git option,
  any abbreviation git would expand to one of those long options, and a
  bundle of short options holding O;
- the value after -e, after --end-of-options and after --, and the part
  after --grep=, never starts with `-`;
- git runs with an environment holding only the names in env() below:
  no global or system config, no replace objects, literal pathspecs, no
  optional locks, `cat` as pager, no lazy fetch, no protocol allowed
  (GIT_ALLOW_PROTOCOL), and the values of _CONFIG set through
  GIT_CONFIG_COUNT/KEY/VALUE (command-line scope, so they win over the
  repo's own config);
- each call has a time limit (at most 60 s, less when the caller has less)
  and its output is cut at 200 KB (Result.cut; the caller shows what came
  as a partial answer); the process group is killed at the limit;
- each call runs in a session of its own, so the runner's stop of the
  check's process group does not reach it: the entry points install
  stop_calls_on_signal(), and a TERM, INT or HUP kills every call's group
  before the check exits with that signal.

The repo's own config (.git/config and what it includes) is untrusted:
whoever can write it can set keys that make a read command start a
program, write a file or reach the network. Git has no switch that ignores
a repo's own config, so each such key that the allowed subcommands (grep,
log, show, rev-parse, cat-file, rev-list, blame) read is neutralised one by
one. [T] marks the ones a unit test sets in a repo and shows doing nothing.

  starts a program
    core.pager, pager.<cmd>       `git --no-pager`, GIT_PAGER=cat, core.pager=cat
                                  forced; stdout is a pipe, so git pages
                                  nothing anyway [T]
    diff.external,                --no-ext-diff on log and show; diff.external=
      diff.<driver>.command         forced [T]
    diff.<driver>.textconv        --no-textconv on log, show, grep and blame [T]
    core.fsmonitor                core.fsmonitor=false forced (none of these
                                  commands reads the worktree anyway) [T]
    gpg.program, gpg.<fmt>.program, gpg.ssh.allowedSignersFile
      (run by log.showSignature)  --no-show-signature on log and show;
                                  log.showSignature=false forced; no format
                                  holds %G [T]
    core.sshCommand, ssh.variant, core.gitProxy, remote.<name>.url (ext::),
      remote.<name>.uploadpack, url.<base>.insteadOf, credential.helper,
      core.askPass, http.*
      (reached only by a lazy fetch of a partial clone's missing objects)
                                  GIT_NO_LAZY_FETCH=1 (git 2.44 and later);
                                  GIT_ALLOW_PROTOCOL=none, which refuses
                                  every transport whatever the repo's
                                  protocol.<name>.allow says, and holds alone
                                  where GIT_NO_LAZY_FETCH does not exist (a
                                  test runs without it) [T]; protocol.allow=
                                  never forced too, though a repo's
                                  protocol.<name>.allow=always overrides it
                                  for that one protocol [T]
    diff.submodule=diff           (runs `git diff` in the submodule)
                                  diff.submodule=short forced
    alias.<name>                  never applies: every allowed subcommand is
                                  a builtin, which no alias overrides
    core.hooksPath                no allowed subcommand runs a hook
  changes what a result looks like
    core.quotePath                core.quotePath=false forced, so a stat names
                                  a non-ASCII path as it is; grep reads -z
                                  output, so every path there is literal [T]
    color.ui, color.<cmd>         --no-color on log, show and grep (blame's
                                  --incremental has none): escape codes
                                  would defeat the `<sha>:` strip and the
                                  .agent/work-plans/ filter [T]
  writes a file
    log.showSignature             (gpg and ssh-keygen write temporary files)
                                  as above [T]
    a lazy fetch                  (writes a pack) as above [T]
    gc.auto, maintenance.auto     no allowed subcommand starts gc or
                                  maintenance
    index refresh                 GIT_OPTIONAL_LOCKS=0; no allowed subcommand
                                  writes the index
    trace2.*Target                read only from system and global config,
                                  both off; GIT_TRACE* are not in env()
  reaches the network
    protocol.*, remote.*, http.*, url.*, promisor.*
                                  as for a lazy fetch above [T]
    submodule.recurse             (grep into submodules) submodule.recurse=false
                                  forced
  reads a file outside the repo (never shown to the model; listed because
  the threat names it)
    blame.ignoreRevsFile          --no-ignore-revs-file on blame [T]
    include.path, includeIf.*,    read by git; what they set is still
      core.attributesFile,          overridden by _CONFIG; none of the
      mailmap.file, diff.orderFile  formats prints a mailmap name, and the
                                    attributes they read pick only drivers
                                    that the flags above switch off
    objects/info/alternates       (a file, not config: a shared clone reads
                                  objects from another repo) not neutralised

GIT_CONFIG_PARAMETERS, GIT_CONFIG and every other variable of the caller
are not in env(); `-c` and `--config-env` are refused in argv.

Which git: tested on the machine's git (2.53). Written for git 2.43
(Ubuntu 24.04) and later: everything used exists there but
GIT_NO_LAZY_FETCH (2.44), so on 2.43 a read of an object a partial clone
lacks tries a lazy fetch, which GIT_ALLOW_PROTOCOL refuses before any
transport starts: nothing is fetched, run or written, and the read fails
(a search of that repo is reported as failed rather than "may be short").
GIT_CONFIG_COUNT/KEY/VALUE and --diff-merges arrived in git 2.31: an older
git ignores the first, so the repo's own config is not overridden, and
refuses the second. Below 2.31 none of the guarantees above holds.

Fixed argument lists with no model input (the readers' `gh issue list`) are
started by run_fixed_gh_issue_list(), the only gh call in the library.

The shim reads the roadmap through this module too, so that read has the
same environment and forced config (no lazy fetch, no protocol, no pager):
`python3 -I -B readonly_exec.py resolve <repo> <ref>` prints the commit
<ref> names (resolve_fixed_ref), resolved once there, and
`python3 -I -B readonly_exec.py read-file <repo> <ref> <path>` prints the
file at <ref> (the shim passes that sha) when it is a regular file (mode
100644 or 100755, never a symlink); each exits 1 otherwise. Their values
are the shim's own (a repo of BG_REPOS, its default ref, the roadmap's
path), never the model's; read-file's ls-tree is the one git subcommand
outside ALLOWED_SUBCOMMANDS, and no tool reaches it.
"""

import os
import re
import selectors
import signal
import subprocess
import sys
import time

# The subcommands the builders below use, and no other.
ALLOWED_SUBCOMMANDS = frozenset("grep log show rev-parse cat-file rev-list blame".split())
CALL_TIMEOUT = 60
OUTPUT_LIMIT = 200 * 1024
SHA_RE = re.compile(r"^[0-9a-f]{40}([0-9a-f]{24})?$")
SLUG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*$")

# GIT_ALLOW_PROTOCOL is a colon-separated list; when it is set, every
# protocol not on it is refused, whatever protocol.<name>.allow says. git's
# documentation does not say what an empty value means, so the list names
# one protocol that does not exist: no real one is allowed.
ALLOW_NO_PROTOCOL = "none"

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
# Long options refused also when abbreviated: git expands an unambiguous
# prefix (`--outp=x` is `--output=x`), so any prefix of one is refused.
_REFUSED_LONG = tuple(sorted({o for o in _REFUSED_EXACT | set(_REFUSED_PREFIX) if o[:2] == "--"}))

# Forced over the repo's own config (the module text says why each).
_CONFIG = (
    ("core.fsmonitor", "false"),
    ("diff.external", ""),
    ("core.pager", "cat"),
    ("log.showSignature", "false"),
    ("diff.submodule", "short"),
    ("submodule.recurse", "false"),
    ("protocol.allow", "never"),
    ("core.quotePath", "false"),
)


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
# Every process started, as the argv lists run (tests read it).
STARTED = []
# The process group of each call still running, and the signal that came
# while a call was being started (handled once its group is recorded).
_LIVE = set()
_starting = False
_pending = None


def stop_calls_on_signal():
    """Make a TERM, INT or HUP kill the group of every call still running,
    then end the process with that signal (the entry points call this)."""
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, _on_stop)


def _on_stop(signum, _frame):
    global _pending  # pylint: disable=global-statement
    if _starting:
        _pending = signum
        return
    for pgid in list(_LIVE):
        try:
            os.killpg(pgid, signal.SIGKILL)
        except OSError:
            pass
    signal.signal(signum, signal.SIG_DFL)
    os.kill(os.getpid(), signum)
    os._exit(128 + signum)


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
        "GIT_NO_LAZY_FETCH": "1",
        "GIT_ALLOW_PROTOCOL": ALLOW_NO_PROTOCOL,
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
        elif _abbreviates_refused(a):
            raise Refused("argument refused (an abbreviation): %s" % a)
        elif a[:1] == "-" and a[:2] != "--" and "O" in a[1:]:
            raise Refused("argument refused (a bundle holding -O): %s" % a)
        elif a.startswith("--grep=") and a[len("--grep=") :].startswith("-"):
            raise Refused("a pattern may not start with '-'")
        if a in ("--end-of-options", "--") and prev != "-e":
            after_end = True
        prev = a
    return list(argv)


def _abbreviates_refused(arg):
    """True when arg is a long option git could expand to a refused one."""
    if arg[:2] != "--" or len(arg) <= 2:
        return False
    name = arg.split("=", 1)[0]
    return any(long.startswith(name) for long in _REFUSED_LONG)


def run(argv, timeout=CALL_TIMEOUT):
    """Run one allowed git command; returns a Result. Raises Refused or TimeUp."""
    argv = check_argv(argv)
    timeout = min(CALL_TIMEOUT, timeout)
    if timeout <= 0:
        raise TimeUp("no time left for git %s" % argv[3])
    return _spawn(["git", "--no-pager"] + argv[1:], timeout, env())


FIXED_FILE_LIMIT = 8 * 1024 * 1024
_REGULAR_FILE = re.compile(r"^100[0-7]{3} blob [0-9a-f]+\t")


def _fixed_git(repo, ref, end, what):
    """A git runner for the shim's fixed reads in repo, each call with env()
    and capped at the time left before `end`."""
    if not os.path.isabs(repo) or not isinstance(ref, str) or not ref or ref[0] == "-":
        raise Refused("not a fixed read: %r %r" % (repo, ref))

    def git(*args):
        left = end - time.monotonic()
        if left <= 0:
            raise TimeUp("no time left to read %s" % what)
        return _spawn(
            ["git", "--no-pager", "-C", repo] + list(args),
            left,
            env(),
            limit_bytes=FIXED_FILE_LIMIT,
        )

    return git


def _fixed_sha(git, ref):
    res = git("rev-parse", "--verify", "--quiet", "--end-of-options", ref + "^{commit}")
    sha = res.out.strip()
    return sha if res.rc == 0 and SHA_RE.match(sha) else None


def resolve_fixed_ref(repo, ref, timeout=CALL_TIMEOUT):
    """The commit sha ref names in repo (the shim's one resolution of the
    roadmap repo's default ref), or None."""
    return _fixed_sha(_fixed_git(repo, ref, time.monotonic() + timeout, ref), ref)


def read_fixed_file(repo, ref, path, timeout=CALL_TIMEOUT):
    """The text of a regular file at ref in repo (the shim's roadmap read,
    fixed values only), or None. Each git call runs with env()."""
    git = _fixed_git(repo, ref, time.monotonic() + timeout, path)
    path = check_path(path)
    sha = _fixed_sha(git, ref)
    if sha is None:
        return None
    res = git("ls-tree", "--end-of-options", sha, "--", path)
    if res.rc != 0 or not _REGULAR_FILE.match(res.out):
        return None
    res = git("cat-file", "blob", "%s:%s" % (sha, path))
    if res.rc != 0 or res.cut or res.timed_out:
        return None
    return res.out


def run_fixed_gh_issue_list(slug, limit, timeout=CALL_TIMEOUT):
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
    global _starting  # pylint: disable=global-statement
    STARTED.append(list(argv))
    end = time.monotonic() + timeout
    _starting = True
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
        _LIVE.add(proc.pid)
    except OSError as e:
        return Result(127, "", str(e))
    finally:
        _starting = False
        if _pending is not None:
            _on_stop(_pending, None)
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
    _LIVE.discard(proc.pid)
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
    args = [
        "--no-show-signature",
        "--no-color",
        "--first-parent",
        "--no-ext-diff",
        "--no-textconv",
        LOG_FORMAT,
    ]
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
    """The commit time of a resolved sha (the default ref's: its newest change)."""
    return _git(
        repo,
        "log",
        "--no-show-signature",
        "--no-color",
        "--max-count=1",
        "--format=%ct",
        "--end-of-options",
        _sha(default_sha),
    )


def argv_path_time(repo, default_sha, path):
    """The commit time of the last change to a path on the default ref."""
    return _git(
        repo,
        "log",
        "--no-show-signature",
        "--no-color",
        "--max-count=1",
        "--format=%ct",
        "--end-of-options",
        _sha(default_sha),
        "--",
        check_path(path),
    )


def argv_show_commit(repo, sha):
    """A change's message and the files it touched."""
    return _git(
        repo,
        "show",
        "--no-show-signature",
        "--no-color",
        "--no-ext-diff",
        "--no-textconv",
        "--diff-merges=first-parent",
        "--stat",
        # The message indented four spaces (%w), so no line of it can pass
        # for a --stat line, which git indents one space.
        "--format=commit %H%ndate %cs%n%n%w(0,4,4)%B",
        "--end-of-options",
        _sha(sha),
    )


def argv_show_diff(repo, sha, path=None):
    """A change's diff, optionally of one path."""
    args = [
        "--no-show-signature",
        "--no-color",
        "--no-ext-diff",
        "--no-textconv",
        "--diff-merges=first-parent",
        "--format=",
        "--patch",
        "--end-of-options",
        _sha(sha),
    ]
    if path is not None:
        args += ["--", check_path(path)]
    return _git(repo, "show", *args)


def argv_grep(repo, default_sha, pattern):
    """A search of the files at the default ref."""
    check_value(pattern, "a pattern")
    return _git(
        repo,
        "grep",
        "--no-color",
        "--no-textconv",
        "-z",
        "-n",
        "-I",
        "-i",
        "-E",
        "-e",
        pattern,
        _sha(default_sha),
        "--",
    )


def argv_show_blob(repo, sha, path):
    """A file's text at a sha."""
    return _git(
        repo,
        "show",
        "--no-show-signature",
        "--no-color",
        "--no-ext-diff",
        "--no-textconv",
        "--end-of-options",
        "%s:%s" % (_sha(sha), check_path(path)),
    )


def argv_object_type(repo, sha, path):
    """The type of the object at <sha>:<path> (blob, tree, ...)."""
    return _git(repo, "cat-file", "-t", "--end-of-options", "%s:%s" % (_sha(sha), check_path(path)))


def argv_common_dir(repo):
    """The repo's common git directory (its objects live under it)."""
    return _git(repo, "rev-parse", "--git-common-dir")


def argv_blame(repo, sha, path):
    """Blame of a fixed file (the roadmap) at a resolved sha."""
    return _git(
        repo,
        "blame",
        "--incremental",
        "--no-textconv",
        "--no-ignore-revs-file",
        _sha(sha),
        "--",
        check_path(path),
    )


_SINCE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")


def _check_since(since):
    if not _SINCE_RE.match(since):
        raise Refused("not a date the check wrote: %r" % since)
    return since


def _main(argv):
    """`resolve <repo> <ref>` (resolve_fixed_ref) and `read-file <repo>
    <ref> <path>` (read_fixed_file), for the shim."""
    if not (len(argv) == 4 and argv[1] == "resolve" or len(argv) == 5 and argv[1] == "read-file"):
        print(
            "usage: readonly_exec.py resolve <repo> <ref> | read-file <repo> <ref> <path>",
            file=sys.stderr,
        )
        return 64
    stop_calls_on_signal()
    try:
        if argv[1] == "resolve":
            text = resolve_fixed_ref(argv[2], argv[3])
            text = text + "\n" if text else None
        else:
            text = read_fixed_file(argv[2], argv[3], argv[4])
    except (Refused, TimeUp) as e:
        print("readonly_exec: %s" % e, file=sys.stderr)
        return 1
    if text is None:
        return 1
    sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(_main(sys.argv))
