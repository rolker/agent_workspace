#!/usr/bin/env bash
# Tests for .agent/scripts/generate_script_reference.sh (issue 711).
#
# Every case but the last builds a small tree under a private temp dir and
# points the generator at it with --root; the last runs --check on this
# checkout, so a script deleted while still in the pending list fails here.
# A commit that only deletes runs neither hook (pre-commit passes no deleted
# paths), so this case catches it on the next run of the suites, and CI's
# all-files run on main is the backstop.
#
# Cases:
#   (a) a good tree: --lint passes, --write writes one sorted row per file,
#       a second --write is byte-identical, --check passes
#   (b) the row shapes: `#!/bin/bash` and `#!/usr/bin/env bash` headers, an
#       extensionless script, a Python docstring (leading blank and
#       whitespace-only lines skipped), an extensionless Python script
#       (`env -S python3 -u`, `env -S -u FOO python3`, `env -S -a name
#       python3` and `python3.12` too; `env -u X bash` and a bash under
#       /opt/python-tools/ stay shell), a lib/ shell and a lib/ Python file,
#       `Sourced: yes` marked **(source)**, a `|` escaped and an already
#       escaped `\|` left alone
#   (c) excluded paths have no row: tests/test_*.sh, tests/fixtures/,
#       __pycache__, *.pyc, dot files; the two named tests/ runners do
#   (d) refused headers: no Summary, an empty Summary, a wrapped Summary,
#       two Summary lines, two Sourced lines, a non-UTF-8 file, a file name
#       with `|`, a backtick or a newline, a tab in a Summary, a control
#       escape or a lone surrogate in a docstring summary (--write refuses
#       it without a traceback), `Sourced: maybe`, a Sourced line without
#       Summary, a Python file without a docstring, an empty docstring, a
#       wrapped docstring summary, a Python syntax error, a NUL byte in a
#       Python file (ValueError before Python 3.12); each failure names the
#       file and the convention
#   (e) --check on drift: an edited reference, a missing reference and a
#       new script without a regenerated reference fail, naming the
#       regenerate command; a non-UTF-8 reference is drift, and --write
#       replaces it through its own temp file (a symlink at <ref>.tmp is not
#       followed; the mode is kept); a --write that cannot write leaves the
#       file whole; in a git checkout --check reads the staged reference,
#       not the working copy
#   (f) the pending list: a listed file without a header passes (and no
#       drift is checked); a listed file with a header, a listed missing
#       file, a listed out-of-scope file and a duplicate fail; --write is
#       refused while the list exists; an empty, comment-only or
#       non-UTF-8 list fails; in a git checkout an entry not in the
#       list at HEAD fails (the list only shrinks), a removed one passes, and
#       a list re-created after HEAD dropped it may name nothing; while a
#       merge is concluded the list at MERGE_HEAD counts too; untracked
#       files and symlinks are out of scope in a checkout; a non-UTF-8 file
#       name fails; a checkout path ending in a space is a checkout; a hook
#       on `git commit --only` reads the temporary index it is given; a list
#       removed from the index but left on disk does not count; the sandbox
#       git ignores a global hooksPath and commit signing
#   (g) usage: no mode, two modes, an unknown flag and an empty --root exit 2
#   (h) --check on this checkout passes
#
# Run: bash .agent/scripts/tests/test_generate_script_reference.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEN="${SCRIPT_DIR}/../generate_script_reference.sh"

PASS=0
FAIL=0

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# run_gen <root> <args>... -- sets RC and OUT (stdout and stderr together).
run_gen() {
    local root="$1"
    shift
    RC=0
    OUT="$(bash "$GEN" --root "$root" "$@" 2>&1)" || RC=$?
}

expect() {  # <label> <want-rc> [<grep -F text that must appear in OUT>...]
    local label="$1" want="$2" text
    shift 2
    if [[ "$RC" != "$want" ]]; then
        fail "$label: exit $RC, want $want; output: $OUT"
        return
    fi
    for text in "$@"; do
        if ! grep -qF -- "$text" <<<"$OUT"; then
            fail "$label: output lacks '$text'; output: $OUT"
            return
        fi
    done
    pass "$label"
}

# new_tree <name> -- a tree with one good script; prints its path.
new_tree() {
    local t="$SANDBOX/$1"
    mkdir -p "$t/.agent/scripts/lib" "$t/.agent/scripts/tests" "$t/.agent/knowledge"
    printf '#!/bin/bash\n# Summary: Base script\n#\n# Detail.\necho hi\n' \
        > "$t/.agent/scripts/base.sh"
    echo "$t"
}

REF=.agent/knowledge/script_reference.md

echo "generate_script_reference.sh"

# --- (a), (b), (c): a good tree -------------------------------------------
T="$(new_tree good)"
S="$T/.agent/scripts"
printf '#!/usr/bin/env bash\n# .agent/scripts/env.sh\n# Summary: Env-style header\n# Sourced: yes\n#\n# Long prose.\n' \
    > "$S/env.sh"
printf '#!/bin/bash\n\n# Summary: Extensionless | with a pipe\n' > "$S/agent"
printf '#!/bin/bash\n# Summary: Already \\| escaped\n' > "$S/escaped.sh"
printf '#!/usr/bin/env python3\n"""\nPython summary line.\n\nMore text.\n"""\n' > "$S/tool.py"
printf '#!/usr/bin/env python3\n"""Extensionless Python."""\n' > "$S/pyexec"
printf '"""Not executable."""\n' > "$S/plain.py"
printf '"""\n  \n\nAfter blank-ish lines.\n"""\n' > "$S/spaced.py"
printf '#!/opt/python-tools/bin/bash\n# Summary: Bash under a python path\n' > "$S/pathy"
printf '#!/usr/bin/env -S python3 -u\n"""Env with options."""\n' > "$S/envopt"
printf '#!/usr/bin/python3.12\n"""Versioned python."""\n' > "$S/pyver"
printf '#!/usr/bin/env -S -u FOO python3\n"""Env unsetting a variable."""\n' > "$S/envunset"
printf '#!/usr/bin/env -u PYTHONPATH bash\n# Summary: Env unset then bash\n' > "$S/envbash"
printf '#!/usr/bin/env -S -a name python3\n"""Env with argv0."""\n' > "$S/envargv0"
printf '#!/bin/bash\n# Sourced: yes\n# Summary: Lib helpers\n' > "$S/lib/helpers.sh"
printf '"""\nLibrary package.\n"""\n' > "$S/lib/__init__.py"
printf '#!/bin/bash\n# Summary: Suite runner\n' > "$S/tests/run_script_tests.sh"
printf '#!/bin/bash\n# Summary: Suite chooser\n' > "$S/tests/suites_for_files.sh"
printf '#!/bin/bash\necho no header\n' > "$S/tests/test_x.sh"
mkdir -p "$S/tests/fixtures" "$S/__pycache__" "$S/lib/__pycache__"
printf '#!/bin/bash\n' > "$S/tests/fixtures/f.sh"
printf 'x' > "$S/__pycache__/x.pyc"
printf 'x' > "$S/lib/__pycache__/y.pyc"
printf 'x' > "$S/stray.pyc"
printf 'x' > "$S/.hidden.swp"

run_gen "$T" --lint
expect "(a) a good tree passes --lint" 0
run_gen "$T" --write
expect "(a) --write succeeds" 0
cp "$T/$REF" "$SANDBOX/first.md"
run_gen "$T" --write
if cmp -s "$T/$REF" "$SANDBOX/first.md"; then
    pass "(a) a second --write is byte-identical"
else
    fail "(a) a second --write differs"
fi
run_gen "$T" --check
expect "(a) --check passes after --write" 0

ROWS="$(grep '^| `' "$T/$REF" | sed 's/^| `\([^`]*\)`.*/\1/')"
WANT_ROWS=".agent/scripts/agent
.agent/scripts/base.sh
.agent/scripts/env.sh
.agent/scripts/envargv0
.agent/scripts/envbash
.agent/scripts/envopt
.agent/scripts/envunset
.agent/scripts/escaped.sh
.agent/scripts/lib/__init__.py
.agent/scripts/lib/helpers.sh
.agent/scripts/pathy
.agent/scripts/plain.py
.agent/scripts/pyexec
.agent/scripts/pyver
.agent/scripts/spaced.py
.agent/scripts/tests/run_script_tests.sh
.agent/scripts/tests/suites_for_files.sh
.agent/scripts/tool.py"
if [[ "$ROWS" == "$WANT_ROWS" ]]; then
    pass "(a)/(c) one row per file in scope, sorted; excluded paths absent"
else
    fail "(a)/(c) rows differ; got:
$ROWS"
fi

OUT="$(cat "$T/$REF")"
RC=0
expect "(b) row shapes" 0 \
    '| `.agent/scripts/base.sh` | Base script |' \
    '| `.agent/scripts/env.sh` | Env-style header **(source)** |' \
    '| `.agent/scripts/agent` | Extensionless \| with a pipe |' \
    '| `.agent/scripts/escaped.sh` | Already \| escaped |' \
    '| `.agent/scripts/tool.py` | Python summary line. |' \
    '| `.agent/scripts/pyexec` | Extensionless Python. |' \
    '| `.agent/scripts/plain.py` | Not executable. |' \
    '| `.agent/scripts/spaced.py` | After blank-ish lines. |' \
    '| `.agent/scripts/pathy` | Bash under a python path |' \
    '| `.agent/scripts/envopt` | Env with options. |' \
    '| `.agent/scripts/pyver` | Versioned python. |' \
    '| `.agent/scripts/envunset` | Env unsetting a variable. |' \
    '| `.agent/scripts/envbash` | Env unset then bash |' \
    '| `.agent/scripts/envargv0` | Env with argv0. |' \
    '| `.agent/scripts/lib/helpers.sh` | Lib helpers **(source)** |' \
    '| `.agent/scripts/lib/__init__.py` | Library package. |' \
    'script_header_convention.md' \
    'bash .agent/scripts/generate_script_reference.sh --write'

# --- (d): refused headers ---------------------------------------------------
# refused <label> <file name> <content> <text>
refused() {
    local label="$1" name="$2" content="$3" text="$4" t
    t="$(new_tree "bad_$name")"
    printf '%b' "$content" > "$t/.agent/scripts/$name"
    run_gen "$t" --lint
    expect "(d) $label" 1 ".agent/scripts/$name" "$text" "script_header_convention.md"
}
refused "no Summary" nosum.sh '#!/bin/bash\n# Just prose.\n' "no header"
refused "a Summary outside the first block" late.sh \
    '#!/bin/bash\n# Prose.\n\n# Summary: too late\n' "no header"
refused "an empty Summary" empty.sh '#!/bin/bash\n# Summary:   \n' "is empty"
refused "a wrapped Summary" wrap.sh \
    '#!/bin/bash\n# Summary: first half\n#   second half\n' "keep the summary on one line"
refused "two Summary lines" two.sh \
    '#!/bin/bash\n# Summary: a\n#\n# Summary: b\n' "more than one"
refused "Sourced: maybe" maybe.sh \
    '#!/bin/bash\n# Summary: a\n# Sourced: maybe\n' "the only value is"
refused "Sourced without Summary" srconly.sh \
    '#!/bin/bash\n# Sourced: yes\n' "no \`Summary:\` line"
refused "a Python file without a docstring" nodoc.py 'x = 1\n' "no header"
refused "a wrapped docstring summary" wrapdoc.py \
    '"""First half\nsecond half.\n"""\n' "wraps"
refused "a Python syntax error" broken.py 'def (:\n' "cannot be parsed"
refused "a NUL byte in Python" nul.py '"""Doc."""\nx = 1\0\n' "cannot be parsed"
refused "two Sourced lines" twosrc.sh \
    '#!/bin/bash\n# Summary: a\n# Sourced: yes\n# Sourced: yes\n' "more than one \`Sourced:\`"
refused "a file that is not UTF-8" latin.sh '#!/bin/bash\n# Summary: caf\xe9\n' "is not UTF-8 text"
refused "a file name with a pipe" 'pi|pe.sh' '#!/bin/bash\n# Summary: a\n' "cannot show"
refused "a file name with a backtick" 'back`tick.sh' '#!/bin/bash\n# Summary: a\n' "cannot show"
T="$(new_tree bad_newline_name)"
printf '#!/bin/bash\n# Summary: a\n' > "$T/.agent/scripts/new
line.sh"
run_gen "$T" --lint
expect "(d) a file name with a newline" 1 "control character (below 0x20, or 0x7f)" \
    "script_header_convention.md"
refused "a tab in a Summary" tab.sh '#!/bin/bash\n# Summary: a\tb\n' \
    "control character (below 0x20, or 0x7f)"
refused "a control escape in a docstring summary" ctl.py '"""a\\x0cb"""\n' \
    "control character (below 0x20, or 0x7f)"
refused "a lone surrogate in a docstring summary" sur.py '"""a\\ud800b"""\n' \
    "the summary is not valid UTF-8"
T="$(new_tree surrogate_write)"
printf '"""a\\ud800b"""\n' > "$T/.agent/scripts/sur.py"
run_gen "$T" --write
if [[ "$RC" == 1 ]] && ! grep -q Traceback <<<"$OUT" && [[ ! -e "$T/$REF" ]]; then
    pass "(d) --write refuses a lone-surrogate summary without crashing"
else
    fail "(d) --write on a lone-surrogate summary: exit $RC; output: $OUT"
fi
refused "an empty docstring" emptydoc.py '"""   """\n' "docstring is empty"

# --- (e): drift --------------------------------------------------------------
T="$(new_tree drift)"
run_gen "$T" --write
echo "edit" >> "$T/$REF"
run_gen "$T" --check
expect "(e) an edited reference fails --check" 1 \
    "is not what the script headers generate" \
    "bash .agent/scripts/generate_script_reference.sh --write"
rm "$T/$REF"
run_gen "$T" --check
expect "(e) a missing reference fails --check" 1 "generate_script_reference.sh --write"
run_gen "$T" --write
printf '#!/bin/bash\n# Summary: New one\n' > "$T/.agent/scripts/new.sh"
run_gen "$T" --check
expect "(e) a new script without regenerating fails --check" 1 "--write"
run_gen "$T" --lint
expect "(e) --lint does not check drift" 0
run_gen "$T" --write
printf '\xff\xfe not utf-8\n' > "$T/$REF"
run_gen "$T" --check
expect "(e) a reference that is not UTF-8 fails as drift" 1 "is not what the script headers generate"
run_gen "$T" --write
expect "(e) --write replaces a reference that is not UTF-8" 0
echo "outside" > "$SANDBOX/outside.txt"
ln -s "$SANDBOX/outside.txt" "$T/$REF.tmp"
chmod 644 "$T/$REF"
run_gen "$T" --write
if [[ "$RC" == 0 && "$(cat "$SANDBOX/outside.txt")" == "outside" ]] \
    && [[ "$(ls -l "$T/$REF" | cut -c1-10)" == "-rw-r--r--" ]] \
    && [[ -z "$(find "$T/.agent/knowledge" -name '.script_reference.*')" ]]; then
    pass "(e) --write uses its own temp file, keeps the mode and leaves none behind"
else
    fail "(e) --write followed a .tmp symlink, changed the mode or left a temp file"
fi
rm "$T/$REF.tmp"
if [[ "$(id -u)" -ne 0 ]]; then
    cp "$T/$REF" "$SANDBOX/before.md"
    printf '#!/bin/bash\n# Summary: Another\n' > "$T/.agent/scripts/another.sh"
    chmod a-w "$T/.agent/knowledge"
    run_gen "$T" --write
    chmod u+w "$T/.agent/knowledge"
    expect "(e) a --write that cannot write fails with a message" 1 "cannot write"
    if cmp -s "$T/$REF" "$SANDBOX/before.md" \
        && [[ -z "$(find "$T/.agent/knowledge" -name '*.tmp')" ]]; then
        pass "(e) the failed --write leaves the reference whole and no temp file"
    else
        fail "(e) the failed --write changed the reference or left a temp file"
    fi
fi

# --- (f): the pending list -----------------------------------------------------
T="$(new_tree pending)"
S="$T/.agent/scripts"
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '#!/bin/bash\necho old\n' > "$S/old2.sh"
printf '# comment\n\n.agent/scripts/old.sh\n.agent/scripts/old2.sh\n' \
    > "$S/script_header_pending.txt"
echo "hand-written" > "$T/$REF"
run_gen "$T" --check
expect "(f) listed files without headers pass; no drift check while the list exists" 0
run_gen "$T" --write
expect "(f) --write is refused while the list exists" 1 "script_header_pending.txt"
if [[ "$(cat "$T/$REF")" == "hand-written" ]]; then
    pass "(f) the refused --write leaves the reference alone"
else
    fail "(f) the refused --write changed the reference"
fi

printf '#!/bin/bash\n# Summary: Now has one\necho old\n' > "$S/old2.sh"
run_gen "$T" --check
expect "(f) a listed file with a header fails" 1 \
    ".agent/scripts/old2.sh has a header; remove it from"

rm "$S/old2.sh"
run_gen "$T" --check
expect "(f) a listed missing file fails" 1 ".agent/scripts/old2.sh does not exist"

printf '.agent/scripts/old.sh\n.agent/scripts/tests/fixtures/f.sh\n' \
    > "$S/script_header_pending.txt"
mkdir -p "$S/tests/fixtures"
printf '#!/bin/bash\n' > "$S/tests/fixtures/f.sh"
run_gen "$T" --check
expect "(f) a listed out-of-scope file fails" 1 "is not a file the convention covers"

printf '.agent/scripts/old.sh\n.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
run_gen "$T" --check
expect "(f) a duplicate entry fails" 1 "listed twice"

printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
printf '#!/bin/bash\necho unlisted\n' > "$S/unlisted.sh"
run_gen "$T" --check
expect "(f) an unlisted file without a header still fails" 1 \
    ".agent/scripts/unlisted.sh: no header"

printf '# only a comment\n\n' > "$S/script_header_pending.txt"
run_gen "$T" --check
expect "(f) a list that names no file fails" 1 "names no file; delete it"
: > "$S/script_header_pending.txt"
run_gen "$T" --check
expect "(f) an empty list file fails" 1 "names no file; delete it"

printf '\xff\xfe\n' > "$S/script_header_pending.txt"
run_gen "$T" --check
expect "(f) a pending list that is not UTF-8 fails" 1 "script_header_pending.txt is not UTF-8 text"

# A git checkout: the list may only shrink against HEAD. The GIT_* variables
# a hook sets are dropped so git finds the sandbox repo.
T="$(new_tree pending_git)"
S="$T/.agent/scripts"
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '#!/bin/bash\necho old\n' > "$S/old2.sh"
printf '.agent/scripts/old.sh\n.agent/scripts/old2.sh\n' > "$S/script_header_pending.txt"
sgit() {
    (
        while read -r var; do unset "$var"; done < <(compgen -e | grep '^GIT_' || true)
        # The host's global and system config (a hooksPath, commit signing)
        # must not reach the sandbox repo.
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
            git -C "$T" -c user.name=t -c user.email=t@example.invalid "$@" >/dev/null
    )
}
sgit init -q
sgit add -A
sgit commit -q -m base
run_gen "$T" --check
expect "(f) git: the committed list passes" 0
printf '#!/bin/bash\necho new\n' > "$S/new.sh"
printf '.agent/scripts/old.sh\n.agent/scripts/old2.sh\n.agent/scripts/new.sh\n' \
    > "$S/script_header_pending.txt"
sgit add .agent/scripts/new.sh
run_gen "$T" --check
expect "(f) git: a grown list fails" 1 \
    ".agent/scripts/new.sh is not in the committed list"
sgit rm -q --cached .agent/scripts/new.sh
rm "$S/new.sh"
printf '#!/bin/bash\n# Summary: Now has one\n' > "$S/old2.sh"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
run_gen "$T" --check
expect "(f) git: a shrunk list passes" 0
# Scope in a git checkout: untracked files and symlinks are left out.
printf '#!/bin/bash\necho scratch\n' > "$S/scratch.sh.orig"
ln -s /etc/hostname "$S/outside"
run_gen "$T" --lint
expect "(f) git: an untracked file and a symlink are out of scope" 0
sgit add .agent/scripts/scratch.sh.orig .agent/scripts/outside
run_gen "$T" --lint
expect "(f) git: the same file once tracked is checked" 1 \
    ".agent/scripts/scratch.sh.orig: no header"
if grep -qF "scripts/outside" <<<"$OUT"; then
    fail "(f) git: a tracked symlink was checked; output: $OUT"
else
    pass "(f) git: a tracked symlink stays out of scope"
fi
sgit rm -q --cached .agent/scripts/scratch.sh.orig .agent/scripts/outside
name="$(printf 'caf\xe9.sh')"
printf '#!/bin/bash\n# Summary: Latin-1 name\n' > "$S/$name"
sgit add -- ".agent/scripts/$name"
run_gen "$T" --lint
expect "(f) git: a tracked file with a non-UTF-8 name is refused" 1 "the file name is not UTF-8"
sgit rm -q --cached -- ".agent/scripts/$name"
rm -- "$S/$name"
rm "$S/scratch.sh.orig" "$S/outside"
rm "$S/script_header_pending.txt"
sgit add -A
sgit commit -q -m "drop the list"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
sgit add .agent/scripts/script_header_pending.txt
run_gen "$T" --check
expect "(f) git: a list re-created after HEAD dropped it fails" 1 \
    ".agent/scripts/old.sh is not in the committed list"

# A list removed from the index but left on disk no longer exempts anything.
T="$(new_tree untracked_list)"
S="$T/.agent/scripts"
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
sgit init -q
sgit add -A
sgit commit -q -m base
sgit rm -q --cached .agent/scripts/script_header_pending.txt
run_gen "$T" --lint
expect "(f) git: a list removed from the index but left on disk does not count" 1 \
    ".agent/scripts/old.sh: no header"

# A hook on `git commit --only <path>` reads the temporary index it is given:
# a headerless script staged but left out of the commit does not count. This
# case runs under a HOME whose global git config sets a hooksPath and commit
# signing; sgit must ignore both, or the commits fail or skip the hook.
HOSTILE="$SANDBOX/hostile_home"
mkdir -p "$HOSTILE/.config/git"
printf '[core]\n\thooksPath = /nonexistent\n[commit]\n\tgpgsign = true\n' > "$HOSTILE/.gitconfig"
cp "$HOSTILE/.gitconfig" "$HOSTILE/.config/git/config"
SAVED_HOME="$HOME"
SAVED_XDG="${XDG_CONFIG_HOME-}"
export HOME="$HOSTILE" XDG_CONFIG_HOME="$HOSTILE/.config"
T="$(new_tree only)"
S="$T/.agent/scripts"
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
sgit init -q
sgit add -A
if sgit commit -q -m base 2>/dev/null; then
    pass "(f) git: the sandbox commit ignores a global hooksPath and gpgsign"
else
    fail "(f) git: the sandbox commit read the global git config"
fi
mkdir -p "$T/.git/hooks"
printf '#!/bin/bash\nexec bash "%s" --check --root "$PWD"\n' "$GEN" > "$T/.git/hooks/pre-commit"
chmod +x "$T/.git/hooks/pre-commit"
printf '#!/bin/bash\necho staged, no header\n' > "$S/staged.sh"
sgit add .agent/scripts/staged.sh
printf '#!/bin/bash\n# Summary: Base script, edited\n' > "$S/base.sh"
RC=0
OUT="$(sgit commit -q --only -m edit .agent/scripts/base.sh 2>&1)" || RC=$?
expect "(f) git: a --only commit is checked against the index being committed" 0
RC=0
OUT="$(sgit commit -q -m all 2>&1)" || RC=$?
expect "(f) git: a plain commit with the headerless script is refused" 1 \
    ".agent/scripts/staged.sh: no header"
export HOME="$SAVED_HOME"
if [[ -n "$SAVED_XDG" ]]; then export XDG_CONFIG_HOME="$SAVED_XDG"; else unset XDG_CONFIG_HOME; fi

# In a checkout --check compares the staged reference, which is what the
# hook commits, not the working copy.
T="$(new_tree staged_ref)"
sgit init -q
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
echo "stale" >> "$T/$REF"
sgit add .agent/knowledge/script_reference.md
run_gen "$T" --write
run_gen "$T" --check
expect "(e) git: a stale staged reference fails though the working copy matches" 1 \
    "is not what the script headers generate"
sgit add .agent/knowledge/script_reference.md
echo "edit" >> "$T/$REF"
run_gen "$T" --check
expect "(e) git: a matching staged reference passes though the working copy differs" 0

# A checkout whose path ends in a space is still a checkout.
T="$(new_tree "trailing ")"
S="$T/.agent/scripts"
sgit init -q
sgit add -A
sgit commit -q -m base
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
sgit add -A
run_gen "$T" --check
expect "(f) git: a checkout path ending in a space is still checked as one" 1 \
    ".agent/scripts/old.sh is not in the committed list"

# A merge: a branch cut before the list merges a side that has it. While the
# merge is being concluded the list at MERGE_HEAD counts too.
T="$(new_tree pending_merge)"
S="$T/.agent/scripts"
sgit init -q -b main
sgit add -A
sgit commit -q -m base
sgit checkout -q -b old-branch
printf '#!/bin/bash\n# Summary: Branch work\n' > "$S/branch.sh"
sgit add -A
sgit commit -q -m "branch work"
sgit checkout -q main
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
sgit add -A
sgit commit -q -m "add the list"
sgit checkout -q old-branch
sgit merge -q --no-commit --no-ff main 2>/dev/null
run_gen "$T" --check
expect "(f) git: concluding a merge accepts entries in the list at MERGE_HEAD" 0
sgit merge --abort
printf '.agent/scripts/old.sh\n' > "$S/script_header_pending.txt"
printf '#!/bin/bash\necho old\n' > "$S/old.sh"
sgit add -A
run_gen "$T" --check
expect "(f) git: without a merge the same entries are refused" 1 \
    ".agent/scripts/old.sh is not in the committed list"

# --- (g): usage ------------------------------------------------------------------
T="$(new_tree usage)"
run_gen "$T"
expect "(g) no mode is a usage error" 2 "Usage:"
run_gen "$T" --check --lint
expect "(g) two modes is a usage error" 2 "Usage:"
run_gen "$T" --bogus
expect "(g) an unknown flag is a usage error" 2 "Usage:"
RC=0
OUT="$(bash "$GEN" --root "" --check 2>&1)" || RC=$?
expect "(g) an empty --root is refused" 2 "--root needs a directory"

# --- (h): this checkout ------------------------------------------------------------
RC=0
OUT="$(bash "$GEN" --check 2>&1)" || RC=$?
expect "(h) --check on this checkout passes" 0

echo
echo "Results: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
