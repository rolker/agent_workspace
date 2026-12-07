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
#   --write  rewrite the reference from the working copies (run it before
#            staging). Refused while any header is invalid.
#   --check  what the `script-header-check` pre-commit hook runs: every
#            header valid, and the reference identical to what the headers
#            generate. In a git checkout both are read from the index (what
#            is staged), so a direct run judges what a commit would hold.
#            Prints the regenerate command on drift.
#   --lint   the header checks only (from the index too), no drift check.
#   --root   the repository root; defaults to the checkout this script is in.
#            The test suite points it at a temporary tree.
#
# Scope: every file directly in .agent/scripts/ and in .agent/scripts/lib/,
# plus tests/run_script_tests.sh and tests/suites_for_files.sh, except
# dot files, *.pyc, __pycache__ and symlinks; in a git checkout, only files
# git tracks (an untracked scratch file is ignored), and an unmerged path is
# an error.
#
# Exit: 0 clean (or written), 1 a header or drift failure, 2 a usage error.

set -euo pipefail

usage() {
    sed -n '12,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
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


def index_scope(errors):
    """{rel: blob sha} for the regular files in scope in git's index, or
    None when the index cannot be read. In a checkout the index is what a
    commit holds, so the headers are read from it, as the reference is: a
    direct run and the hook judge the same snapshot. A symlink (mode
    120000) or a submodule is left out; an unmerged path is an error."""
    listed = git("ls-files", "-s", "-z", "--", SCRIPTS)
    if listed.returncode != 0:
        return None
    blobs = {}
    unmerged = set()
    for entry in os.fsdecode(listed.stdout).split("\0"):
        if not entry:
            continue
        meta, _, rel = entry.partition("\t")
        mode, sha, stage = meta.split()
        if not wanted(rel):
            continue
        if stage != "0":
            unmerged.add(rel)
            continue
        if mode in ("100644", "100755"):
            blobs[rel] = sha
    for rel in sorted(unmerged):
        errors.append("%s is unmerged in the index; resolve the conflict first" % rel)
    return blobs


def read_blobs(blobs):
    """{sha: bytes} for the given blob shas, in one `git cat-file --batch`."""
    shas = sorted(set(blobs.values()))
    if not shas:
        return {}
    out = subprocess.run(
        ["git", "-C", ROOT, "cat-file", "--batch"], env=GIT_ENV,
        input=("\n".join(shas) + "\n").encode(),
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False,
    ).stdout
    data, pos = {}, 0
    for _ in shas:
        nl = out.index(b"\n", pos)
        sha, kind, size = out[pos:nl].decode().split()
        size = int(size)
        data[sha] = out[nl + 1:nl + 1 + size]
        pos = nl + 1 + size + 1
    return data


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
        cell = "".join(
            part if part.startswith("`") else part.replace("<", "&lt;")
            for part in re.split(r"(`[^`]*`)", cell)
        )
        if sourced:
            cell += " **(source)**"
        out.append("| `%s` | %s |" % (rel, cell))
    return "\n".join(out) + "\n"


def main():
    errors = []
    scope = index_scope(errors) if IN_GIT else None
    if scope is None:
        scope = disk_scope()
        blobs = {}
    elif MODE == "write":
        # --write runs before staging (edit a header, --write, stage both),
        # so it reads the working copy of each file git tracks; --check and
        # --lint read the index, what a commit holds.
        scope = dict(
            (rel, None) for rel in scope
            if os.path.isfile(os.path.join(ROOT, rel))
            and not os.path.islink(os.path.join(ROOT, rel))
        )
        blobs = {}
    else:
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
            "%s is not what the script headers generate. Run:\n  %s\nand stage the result."
            % (REFERENCE, REGEN),
            file=sys.stderr,
        )
        return 1
    return 0


sys.exit(main())
PY
