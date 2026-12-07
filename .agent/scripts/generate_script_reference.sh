#!/usr/bin/env bash
# .agent/scripts/generate_script_reference.sh
# Summary: Generate the script reference from script headers, or check headers and the file (issue 711)
#
# The rule each header follows is .agent/knowledge/script_header_convention.md;
# this script is its only reader. It writes
# .agent/knowledge/script_reference.md, one line per script, from the
# `# Summary:` line of each shell script's first comment block (`# Sourced: yes`
# marks a file that must be sourced) and the first line of each Python file's
# module docstring.
#
# Usage: generate_script_reference.sh (--write | --check | --lint) [--root <dir>]
#   --write  rewrite the reference from the working copies, new untracked
#            and intent-to-add scripts included (run it before staging).
#            Refused while any header is invalid.
#   --check  what the `script-header-check` pre-commit hook runs: every
#            header valid, and the reference identical to what the headers
#            generate. In a git checkout both are read from the index (what
#            is staged), so a direct run judges what a commit would hold.
#            On drift prints the regenerate command and names any new
#            script not yet staged.
#   --lint   the header checks only (from the index too), no drift check.
#   --root   the repository root; defaults to the checkout this script is in.
#            The test suite points it at a temporary tree.
#
# Scope: every file directly in .agent/scripts/ and in .agent/scripts/lib/,
# plus tests/run_script_tests.sh and tests/suites_for_files.sh, except
# dot files, *.pyc, __pycache__ and symlinks. In a git checkout --check and
# --lint take the regular files git's index holds (an intent-to-add entry
# left out, an unmerged path an error). --write takes every tracked path
# whose working copy is a regular file (whatever its staged mode), plus
# intent-to-add entries and the untracked files git does not ignore, so a
# new script gets its row before it is staged; a skip-worktree entry
# (sparse checkout) is read from the index.
#
# Exit: 0 clean (or written), 1 a header or drift failure, 2 a usage error.

set -euo pipefail

usage() {
    sed -n '12,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
    exit 2
}

MODE=""
ROOT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --write | --check | --lint)
            [[ -z "$MODE" ]] || usage
            MODE="${1#--}"
            shift
            ;;
        --root)
            [[ $# -ge 2 ]] || usage
            # An empty value (an unset variable) must not fall back to this
            # checkout, which --write would overwrite.
            if [[ -z "$2" ]]; then
                echo "generate_script_reference: --root needs a directory, got an empty value" >&2
                exit 2
            fi
            ROOT="$2"
            shift 2
            ;;
        -h | --help) usage ;;
        *) usage ;;
    esac
done
[[ -n "$MODE" ]] || usage

if [[ -z "$ROOT" ]]; then
    # -P: through the repo-root `scripts/` symlink, a logical `../..` would be
    # the checkout's parent (as in check_agents_md_budget.sh).
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
    ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
fi
if [[ ! -d "$ROOT/.agent/scripts" ]]; then
    echo "generate_script_reference: no .agent/scripts/ under $ROOT" >&2
    exit 2
fi

exec python3 -I - "$MODE" "$ROOT" <<'PY'
import ast
import os
import re
import subprocess
import sys
import tempfile

MODE, ROOT = sys.argv[1], sys.argv[2]
SCRIPTS = ".agent/scripts"
REFERENCE = ".agent/knowledge/script_reference.md"
CONVENTION = ".agent/knowledge/script_header_convention.md"
EXTRA = [SCRIPTS + "/tests/run_script_tests.sh", SCRIPTS + "/tests/suites_for_files.sh"]
REGEN = "bash .agent/scripts/generate_script_reference.sh --write"
TAG = re.compile(r"^#\s*(Summary|Sourced):(.*)$")

NO_HEADER = "no header"
# Below 0x20 and 0x7f: a newline or other control character in a name or a
# summary would break the rendered table row.
CONTROL = re.compile(r"[\x00-\x1f\x7f]")

# A hook runs with GIT_DIR or GIT_INDEX_FILE set; find the repo from ROOT.
GIT_ENV = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}


def git(*args):
    return subprocess.run(
        ["git", "-C", ROOT] + list(args), env=GIT_ENV,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False,
    )


def is_git_root():
    """True when ROOT is the top of a git checkout (False for a test tree)."""
    try:
        top = git("rev-parse", "--show-toplevel")
    except OSError:
        return False
    if top.returncode != 0:
        return False
    # Strip only git's newline: a checkout path may end in a space.
    return os.path.realpath(os.fsdecode(top.stdout).rstrip("\n")) == os.path.realpath(ROOT)


IN_GIT = is_git_root()

# `git commit <paths>` / `--only` hands its hook a temporary index through
# GIT_INDEX_FILE. When ROOT is the hook's own checkout (the hook runs at its
# top), read that index, so the check judges the files being committed.
if (
    IN_GIT
    and os.environ.get("GIT_INDEX_FILE")
    and os.path.realpath(os.getcwd()) == os.path.realpath(ROOT)
):
    GIT_ENV["GIT_INDEX_FILE"] = os.path.abspath(os.environ["GIT_INDEX_FILE"])


def wanted(rel):
    """True for a path the convention covers, judged by its name alone."""
    if rel in EXTRA:
        return True
    sub, _, name = rel.rpartition("/")
    if sub not in (SCRIPTS, SCRIPTS + "/lib"):
        return False
    return not (name.startswith(".") or name.endswith(".pyc") or name == "__pycache__")


def git_paths(*args):
    """The NUL-separated paths a git listing prints, or None when it fails."""
    listed = git(*args)
    if listed.returncode != 0:
        return None
    return [p for p in os.fsdecode(listed.stdout).split("\0") if p]


def intent_to_add():
    """Paths added with `git add -N`, or None when git cannot say. Their
    index entry is the empty blob, a placeholder, not content a commit holds."""
    status = git("--no-optional-locks", "status", "--porcelain=v2", "-z",
                 "--untracked-files=no", "--", SCRIPTS)
    if status.returncode != 0:
        return None
    found = set()
    for entry in os.fsdecode(status.stdout).split("\0"):
        # "1 .A <sub> <mH> <mI> <mW> <hH> <hI> <path>": an intent-to-add entry.
        if entry.startswith("1 .A "):
            found.add(entry.split(" ", 8)[8])
    return found


def index_entries(errors):
    """[(tag, mode, sha, rel)] for the stage-0 entries in scope in git's
    index, or None when the index cannot be read. The tag is `git ls-files
    -t`'s (`S` for a skip-worktree entry, one a sparse checkout leaves off
    the disk). An unmerged path is an error; an intent-to-add entry (`git
    add -N`) is left out, since a commit does not hold its content until it
    is added."""
    listed = git("ls-files", "-s", "-t", "-z", "--", SCRIPTS)
    placeholders = intent_to_add()
    if listed.returncode != 0 or placeholders is None:
        return None
    entries = []
    unmerged = set()
    for entry in os.fsdecode(listed.stdout).split("\0"):
        if not entry:
            continue
        meta, _, rel = entry.partition("\t")
        tag, mode, sha, stage = meta.split()
        if not wanted(rel):
            continue
        if stage != "0":
            unmerged.add(rel)
            continue
        if rel not in placeholders:
            entries.append((tag, mode, sha, rel))
    for rel in sorted(unmerged):
        errors.append("%s is unmerged in the index; resolve the conflict first" % rel)
    return entries


def is_regular(mode):
    return mode in ("100644", "100755")


def index_scope(errors):
    """{rel: blob sha} for the regular files in scope in git's index, or
    None when the index cannot be read. In a checkout the index is what a
    commit holds, so the headers are read from it, as the reference is: a
    direct run and the hook judge the same snapshot. A symlink (mode
    120000) or a submodule is left out."""
    entries = index_entries(errors)
    if entries is None:
        return None
    return dict((rel, sha) for _, mode, sha, rel in entries if is_regular(mode))


def on_disk(rel):
    """True when the working copy of rel is a regular file, not a symlink."""
    full = os.path.join(ROOT, rel)
    return os.path.isfile(full) and not os.path.islink(full)


def write_scope(errors):
    """{rel: blob sha or None} for --write, or None when git cannot say.
    --write runs before staging, so it reads the working copies (None): of
    every tracked path in scope whatever its staged mode (a symlink or
    submodule entry now a regular script counts, as it will for --check once
    staged), of intent-to-add entries and of untracked files git does not
    ignore. A skip-worktree entry (sparse checkout) is not on disk and git
    ignores its working copy, so its header is read from the index."""
    entries = index_entries(errors)
    untracked = untracked_scope()
    placeholders = intent_to_add()
    if entries is None or untracked is None or placeholders is None:
        return None
    scope = {}
    for tag, mode, sha, rel in entries:
        if tag == "S":
            if is_regular(mode):
                scope[rel] = sha
        elif on_disk(rel):
            scope[rel] = None
    for rel in list(untracked) + [p for p in placeholders if wanted(p)]:
        if on_disk(rel):
            scope[rel] = None
    return scope


def unstaged_new():
    """In-scope files --write counts but --check does not yet: untracked
    files git does not ignore and intent-to-add entries whose working copy
    is a regular file, as write_scope takes them (an untracked symlink gets
    no row, so it is not named)."""
    found = set(untracked_scope() or ())
    found.update(p for p in (intent_to_add() or ()) if wanted(p))
    return sorted(rel for rel in found if on_disk(rel))


def read_blobs(blobs):
    """{sha: bytes} for the given blob shas, in one `git cat-file --batch`.
    A blob git cannot give (missing from the object store, or output cut
    short) is absent from the result; the caller names the file."""
    shas = sorted(set(sha for sha in blobs.values() if sha))
    if not shas:
        return {}
    try:
        out = subprocess.run(
            ["git", "-C", ROOT, "cat-file", "--batch"], env=GIT_ENV,
            input=("\n".join(shas) + "\n").encode(),
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False,
        ).stdout
    except OSError:
        return {}
    data, pos = {}, 0
    for _ in shas:
        nl = out.find(b"\n", pos)
        if nl < 0:
            break
        fields = out[pos:nl].decode("ascii", "replace").split()
        pos = nl + 1
        # "<sha> missing" (or another answer with no size): no content follows.
        if len(fields) != 3 or fields[1] != "blob" or not fields[2].isdigit():
            continue
        size = int(fields[2])
        if pos + size > len(out):
            break
        data[fields[0]] = out[pos:pos + size]
        pos += size + 1
    return data


def untracked_scope():
    """{rel: None} for in-scope files git does not track and does not ignore,
    or None when git cannot list them. --write includes them, so a new
    script gets its row before it is staged."""
    paths = git_paths("ls-files", "-z", "--others", "--exclude-standard", "--", SCRIPTS)
    if paths is None:
        return None
    return dict((rel, None) for rel in paths if wanted(rel))


def disk_scope():
    """{rel: None} for the regular files in scope on disk (not a checkout)."""
    paths = []
    for sub in (SCRIPTS, SCRIPTS + "/lib"):
        full = os.path.join(ROOT, sub)
        if not os.path.isdir(full):
            continue
        for name in os.listdir(full):
            paths.append(sub + "/" + name)
    paths.extend(EXTRA)
    keep = {}
    for rel in paths:
        full = os.path.join(ROOT, rel)
        # A symlink could pull in a file from outside the tree.
        if not wanted(rel) or os.path.islink(full) or not os.path.isfile(full):
            continue
        keep[rel] = None
    return keep


PYTHON = re.compile(r"^python[0-9.]*$")
# env options whose argument is the next word (-S takes the rest of the line,
# which is the command itself, so it is not here).
ENV_TAKES_ARG = (
    "-u", "--unset", "-C", "--chdir", "-P", "-a", "--argv0", "-f", "--file",
)


def is_python(rel, first_line):
    """A `.py` name, or a `#!` line whose interpreter (after `env` and its
    options) is python, python3 or pythonX.Y; `/opt/python/bin/bash` is not."""
    if rel.endswith(".py"):
        return True
    if not first_line.startswith("#!"):
        return False
    words = first_line[2:].split()
    if words and os.path.basename(words[0]) == "env":
        rest, words = words[1:], []
        while rest:
            word = rest.pop(0)
            if word in ENV_TAKES_ARG:
                rest = rest[1:]
            elif not word.startswith("-") and "=" not in word:
                words = [word]
                break
    return bool(words) and bool(PYTHON.match(os.path.basename(words[0])))


def read_python(text):
    """(summary, sourced, error) from a Python file's module docstring."""
    try:
        tree = ast.parse(text)
    except SyntaxError as exc:
        return None, False, "cannot be parsed as Python (line %s)" % exc.lineno
    except ValueError:
        # Python before 3.12 raises ValueError, not SyntaxError, on a NUL byte.
        return None, False, "cannot be parsed as Python (it has a NUL byte)"
    doc = ast.get_docstring(tree, clean=True)
    if doc is None:
        return None, False, NO_HEADER
    if not doc.strip():
        return None, False, "the module docstring is empty"
    # clean=True can keep a leading line of only spaces; skip those.
    lines = doc.split("\n")
    while not lines[0].strip():
        lines.pop(0)
    summary = lines[0].strip()
    if len(lines) > 1 and lines[1].strip():
        return None, False, "the docstring's summary wraps onto a second line"
    return summary, False, None


def read_shell(text):
    """(summary, sourced, error) from the first comment block's tag lines."""
    lines = text.split("\n")
    i = 1 if lines and lines[0].startswith("#!") else 0
    while i < len(lines) and not lines[i].strip():
        i += 1
    block = []
    while i < len(lines) and lines[i].startswith("#"):
        block.append(lines[i].rstrip())
        i += 1
    summary = None
    sourced = False
    seen = set()
    for n, line in enumerate(block):
        match = TAG.match(line)
        if not match:
            continue
        tag, value = match.group(1), match.group(2).strip()
        if tag in seen:
            return None, False, "more than one `%s:` line" % tag
        seen.add(tag)
        if tag == "Sourced":
            if value != "yes":
                return None, False, "`Sourced:` is %r; the only value is `yes`" % value
            sourced = True
            continue
        if not value:
            return None, False, "the `Summary:` line is empty"
        nxt = block[n + 1] if n + 1 < len(block) else "#"
        if nxt.strip() != "#" and not TAG.match(nxt):
            return None, False, (
                "the `Summary:` line is followed by %r; keep the summary on one line "
                "and put a bare `#` after it" % nxt
            )
        summary = value
    if summary is None:
        if seen:
            return None, False, "no `Summary:` line in the first comment block"
        return None, False, NO_HEADER
    return summary, sourced, None


def read_header(rel, raw):
    """raw: the file's bytes from the index, or None to read it from disk."""
    try:
        if raw is None:
            with open(os.path.join(ROOT, rel), "rb") as handle:
                raw = handle.read()
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        return None, False, "is not UTF-8 text"
    except OSError as exc:
        return None, False, "cannot be read (%s)" % exc.strerror
    first = text.split("\n", 1)[0]
    if is_python(rel, first):
        return read_python(text)
    return read_shell(text)


def escape_outside_code(text):
    """Write each `<` outside a code span as `&lt;`. A code span opens with a
    run of backticks and closes at the next run of exactly the same length
    (CommonMark), so a ``double`` span holding a single ` is one span; a run
    that never closes is literal text, and a backslash-escaped backtick
    (\\`) opens no span."""
    out, pos = [], 0
    while pos < len(text):
        tick = text.find("`", pos)
        if tick < 0:
            out.append(text[pos:].replace("<", "&lt;"))
            break
        out.append(text[pos:tick].replace("<", "&lt;"))
        # A backslash escapes the next backtick outside a code span (an
        # odd run of backslashes before it), so that backtick is text and
        # any rest of its run starts the next backtick run.
        slashes = (tick - pos) - len(text[pos:tick].rstrip("\\"))
        if slashes % 2:
            out.append("`")
            pos = tick + 1
            continue
        run = len(text[tick:]) - len(text[tick:].lstrip("`"))
        fence = "`" * run
        search = tick + run
        close = -1
        while True:
            found = text.find(fence, search)
            if found < 0:
                break
            end = found + run
            if (end < len(text) and text[end] == "`"):
                # A longer run is not the closer; skip past it.
                search = end + len(text[end:]) - len(text[end:].lstrip("`"))
                continue
            close = found
            break
        if close < 0:
            out.append(fence)
            pos = tick + run
            continue
        out.append(text[tick:close + run])
        pos = close + run
    return "".join(out)


def render(rows):
    out = [
        "# Script Reference",
        "",
        "<!-- Generated by .agent/scripts/generate_script_reference.sh; do not edit. -->",
        "",
        "Generated from the script headers; do not edit this file. To change a line, edit the",
        "script's header as [the script header convention](script_header_convention.md) says,",
        "then run `%s`. A merge conflict here is resolved the same way." % REGEN,
        "The longer description of each script is in its header.",
        "",
        "`scripts/` at the repo root is a symlink to `.agent/scripts/`.",
        "Scripts marked **(source)** must be sourced; the others are run.",
        "",
        "| Script | Summary |",
        "|--------|---------|",
    ]
    for rel, summary, sourced in rows:
        # Escape each bare `|`; one already written `\|` stays as it is.
        cell = re.sub(r"(?<!\\)\|", r"\\|", summary)
        # A bare `<word>` outside a code span is an HTML tag to a Markdown
        # renderer and vanishes; write the `<` as an entity there.
        cell = escape_outside_code(cell)
        if sourced:
            cell += " **(source)**"
        out.append("| `%s` | %s |" % (rel, cell))
    return "\n".join(out) + "\n"


def main():
    errors = []
    if not IN_GIT:
        scope = disk_scope()
        blobs = {}
    else:
        scope = write_scope(errors) if MODE == "write" else index_scope(errors)
        if scope is None:
            # Never fall back to the disk: that would judge files no commit
            # holds (an untracked scratch copy) and pass what the hook refuses.
            print("generate_script_reference: cannot read git's index in %s" % ROOT,
                  file=sys.stderr)
            return 1
        # --write reads the working copies (and the index for skip-worktree
        # entries); --check and --lint read the index, what a commit holds.
        blobs = read_blobs(scope)
    rows = []
    for rel in sorted(scope):
        try:
            rel.encode("utf-8")
        except UnicodeEncodeError:
            errors.append("%r: the file name is not UTF-8; rename the file" % rel)
            continue
        if "|" in rel or "`" in rel or CONTROL.search(rel):
            errors.append("%r: the file name has a `|`, a backtick or a control character "
                          "(below 0x20, or 0x7f), which the table cannot show; rename the file" % rel)
            continue
        sha = scope[rel]
        if sha and sha not in blobs:
            errors.append("%s: git cannot read its staged content (blob %s); "
                          "run `git fsck`, or stage the file again" % (rel, sha))
            continue
        summary, sourced, error = read_header(rel, blobs[sha] if sha else None)
        if error == NO_HEADER:
            errors.append(
                "%s: no header (no `# Summary:` line, or no Python docstring)" % rel
            )
            continue
        if error:
            errors.append("%s: %s" % (rel, error))
            continue
        if CONTROL.search(summary):
            errors.append("%s: the summary has a control character (below 0x20, or 0x7f), "
                          "which would split the table row" % rel)
            continue
        try:
            # A docstring escape such as "\ud800" gives a lone surrogate, which
            # cannot be written to the reference.
            summary.encode("utf-8")
        except UnicodeEncodeError:
            errors.append("%s: the summary is not valid UTF-8" % rel)
            continue
        rows.append((rel, summary, sourced))

    if errors:
        print("Script header check failed:", file=sys.stderr)
        for line in errors:
            print("  " + line, file=sys.stderr)
        print("The header rule: %s" % CONVENTION, file=sys.stderr)
        return 1

    if MODE == "lint":
        return 0

    if MODE == "write":
        # Render first and swap the file in whole, so a failure never leaves
        # a truncated reference.
        # A unique temp file (mkstemp creates it, never through a symlink),
        # given the reference's mode, or the default one for a new file.
        text = render(rows)
        target = os.path.join(ROOT, REFERENCE)
        temp = None
        try:
            if os.path.exists(target):
                mode = os.stat(target).st_mode & 0o7777
            else:
                umask = os.umask(0)
                os.umask(umask)
                mode = 0o666 & ~umask
            fd, temp = tempfile.mkstemp(
                prefix=".script_reference.", suffix=".tmp", dir=os.path.dirname(target)
            )
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                handle.write(text)
            os.chmod(temp, mode)
            os.replace(temp, target)
        except OSError as exc:
            if temp is not None:
                try:
                    os.remove(temp)
                except OSError:
                    pass
            print("generate_script_reference: cannot write %s (%s)" % (REFERENCE, exc.strerror),
                  file=sys.stderr)
            return 1
        return 0

    # check: the reference must be what --write would write.
    want = render(rows)
    have = None
    if IN_GIT:
        # The hook judges what is being committed: the staged reference, not
        # the working copy.
        shown = git("show", ":" + REFERENCE)
        if shown.returncode == 0:
            try:
                have = shown.stdout.decode("utf-8")
            except UnicodeDecodeError:
                have = None
    else:
        try:
            with open(os.path.join(ROOT, REFERENCE), encoding="utf-8") as handle:
                have = handle.read()
        except (OSError, UnicodeDecodeError):
            have = None
    if have != want:
        print(
            "%s is not what the script headers generate. Run:\n  %s\n"
            "and stage the result, with any new script." % (REFERENCE, REGEN),
            file=sys.stderr,
        )
        pending = unstaged_new() if IN_GIT else []
        if pending:
            # --write gives these a row, but --check reads the index, where
            # they are not yet: staging only the reference keeps failing.
            print("Not staged yet (--write counts them, --check does not until "
                  "they are added):", file=sys.stderr)
            for rel in pending:
                print("  " + rel, file=sys.stderr)
        return 1
    return 0


sys.exit(main())
PY
