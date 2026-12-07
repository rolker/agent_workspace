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
#   --write  rewrite the reference. Refused while any file in scope has no
#            header, including the files the pending list names.
#   --check  what the `script-header-check` pre-commit hook runs: every
#            header valid, the pending list honest, and, once the pending
#            list is gone, the reference identical to what --write would
#            write. Prints the regenerate command on drift.
#   --lint   the header and pending-list checks only, no drift check.
#   --root   the repository root; defaults to the checkout this script is in.
#            The test suite points it at a temporary tree.
#
# Scope: every file directly in .agent/scripts/ and in .agent/scripts/lib/,
# plus tests/run_script_tests.sh and tests/suites_for_files.sh, except
# dot files, *.pyc, __pycache__, symlinks and the pending list itself; in a git
# checkout, only files git tracks (an untracked scratch file is ignored).
#
# Pending list (issue 711 part 1 only): .agent/scripts/script_header_pending.txt
# names, one path per line, the files that do not have a header yet. A listed
# file with no header passes; a listed file that has one, is missing, is out
# of scope, is listed twice or, in a git checkout, is not in the list as
# committed at HEAD (or at MERGE_HEAD while a merge is concluded) fails, so
# the list can only shrink; a list that names no file fails too (delete it
# instead). While the list exists the reference is still hand-written and its
# drift is not checked.
#
# Exit: 0 clean (or written), 1 a header, pending-list or drift failure,
# 2 a usage error.

set -euo pipefail

usage() {
    sed -n '12,21p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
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
PENDING = SCRIPTS + "/script_header_pending.txt"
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


def tracked():
    """The paths git tracks under SCRIPTS, or None outside a git checkout."""
    if not IN_GIT:
        return None
    listed = git("ls-files", "-z", "--", SCRIPTS)
    if listed.returncode != 0:
        return None
    # fsdecode, as os.listdir does, so a non-UTF-8 name still matches.
    return set(p for p in os.fsdecode(listed.stdout).split("\0") if p)


def in_scope():
    paths = []
    for sub in (SCRIPTS, SCRIPTS + "/lib"):
        full = os.path.join(ROOT, sub)
        if not os.path.isdir(full):
            continue
        for name in os.listdir(full):
            rel = sub + "/" + name
            if name.startswith(".") or name.endswith(".pyc") or name == "__pycache__":
                continue
            if rel == PENDING:
                continue
            paths.append(rel)
    paths.extend(EXTRA)
    known = tracked()
    keep = []
    for rel in paths:
        full = os.path.join(ROOT, rel)
        # A symlink could pull in a file from outside the tree; in a checkout,
        # an untracked file (a *.orig, a scratch copy) is not part of a commit.
        if os.path.islink(full) or not os.path.isfile(full):
            continue
        if known is not None and rel not in known:
            continue
        keep.append(rel)
    return sorted(keep)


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


def read_header(rel):
    try:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
            text = handle.read()
    except UnicodeDecodeError:
        return None, False, "is not UTF-8 text"
    except OSError as exc:
        return None, False, "cannot be read (%s)" % exc.strerror
    first = text.split("\n", 1)[0]
    if is_python(rel, first):
        return read_python(text)
    return read_shell(text)


def committed_pending():
    """The pending list's entries at HEAD, plus those at MERGE_HEAD while a
    merge is being concluded (merging main into a branch cut before the list,
    or one that already removed an entry main still names), or None when ROOT
    is not the top of a git checkout with a commit (a test tree). A list absent
    at both is empty: a re-created list may not name anything."""
    if not IN_GIT or git("rev-parse", "--verify", "--quiet", "HEAD").returncode != 0:
        return None
    refs = ["HEAD"]
    if git("rev-parse", "--verify", "--quiet", "MERGE_HEAD").returncode == 0:
        refs.append("MERGE_HEAD")
    entries = set()
    for ref in refs:
        shown = git("show", ref + ":" + PENDING)
        if shown.returncode != 0:
            continue
        for raw in shown.stdout.decode("utf-8", "replace").split("\n"):
            entry = raw.strip()
            if entry and not entry.startswith("#"):
                entries.add(entry)
    return entries


def read_pending(scope, errors):
    """The pending list's paths, or None when the file does not exist (in a
    checkout: is not in the index, so a copy left on disk after
    `git rm --cached` does not count)."""
    path = os.path.join(ROOT, PENDING)
    if not os.path.exists(path):
        return None
    known = tracked()
    if known is not None and PENDING not in known:
        return None
    listed = []
    committed = committed_pending()
    try:
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().split("\n")
    except UnicodeDecodeError:
        errors.append("%s is not UTF-8 text" % PENDING)
        return set()
    except OSError as exc:
        errors.append("%s cannot be read (%s)" % (PENDING, exc.strerror))
        return set()
    if lines and lines[-1] == "":
        lines.pop()
    for number, raw in enumerate(lines, 1):
        entry = raw.strip()
        if not entry or entry.startswith("#"):
            continue
        where = "%s line %d: %s" % (PENDING, number, entry)
        if entry in listed:
            errors.append("%s is listed twice; remove the second line" % where)
        elif not os.path.exists(os.path.join(ROOT, entry)):
            errors.append("%s does not exist; remove the line" % where)
        elif entry not in scope:
            errors.append("%s is not a file the convention covers; remove the line" % where)
        elif committed is not None and entry not in committed:
            errors.append(
                "%s is not in the committed list (HEAD, or MERGE_HEAD in a merge); the list only shrinks, "
                "so give the file a header instead" % where
            )
        listed.append(entry)
    if not listed:
        # An empty list would keep the drift check off with nothing pending.
        errors.append(
            "%s names no file; delete it so the reference is generated and checked" % PENDING
        )
    return set(listed)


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
        if sourced:
            cell += " **(source)**"
        out.append("| `%s` | %s |" % (rel, cell))
    return "\n".join(out) + "\n"


def main():
    scope = in_scope()
    errors = []
    pending = read_pending(scope, errors)
    rows = []
    missing = []
    for rel in scope:
        try:
            rel.encode("utf-8")
        except UnicodeEncodeError:
            errors.append("%r: the file name is not UTF-8; rename the file" % rel)
            continue
        if "|" in rel or "`" in rel or CONTROL.search(rel):
            errors.append("%r: the file name has a `|`, a backtick or a control character "
                          "(below 0x20, or 0x7f), which the table cannot show; rename the file" % rel)
            continue
        summary, sourced, error = read_header(rel)
        listed = pending is not None and rel in pending
        if error == NO_HEADER:
            if listed:
                missing.append(rel)
            else:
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
        if listed:
            errors.append("%s has a header; remove it from %s" % (rel, PENDING))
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
        if pending is not None or missing:
            print(
                "generate_script_reference: %d file(s) in %s have no header yet; "
                "the reference is written once that list is empty and removed (%s)"
                % (len(missing), PENDING, CONVENTION),
                file=sys.stderr,
            )
            return 1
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

    # check: the drift check turns on once the pending list is gone.
    if pending is not None:
        return 0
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
