#!/usr/bin/env bash
# Tests for .agent/scripts/generate_script_reference.sh (issue 711).
#
# Every case but the last builds a small tree under a private temp dir and
# points the generator at it with --root; the last runs --check on this
# checkout. The script-header-check hook runs on every commit (always_run),
# so a commit that only deletes a script is checked there too; (f) tests
# that with a sandbox hook and pins always_run in the real config.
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
#       escaped `\|` left alone, a `<` outside a code span written `&lt;`
#       (a ``double`` span holding a backtick is one span; an unclosed
#       backtick is text; a backslash-escaped backtick opens no span, an
#       escaped backslash before one does)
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
#   (f) a file named like the deleted pending list is in scope and fails
#       without a header; in a git checkout untracked files and symlinks
#       are out of scope, a non-UTF-8 file name fails, a checkout path
#       ending in a space is a checkout, a hook on `git commit --only` reads
#       the temporary index it is given, the sandbox git ignores a global
#       hooksPath and commit signing, the headers are read from the index
#       (not the working copy), a commit that only deletes a script is
#       refused while its row is stale, the real hook is always_run, --write
#       gives an untracked new script its row (an ignored file none), an
#       intent-to-add entry is left out of --check, a missing staged blob is
#       named, an unreadable index stops the run, --write reads a regular
#       working copy staged as a symlink or submodule and a skip-worktree
#       entry's header from the index, and --check agrees with both
#   (e) drift after --write picked up a new script says to stage it too and
#       names each untracked or intent-to-add script (an untracked symlink,
#       which --write gives no row, is not named)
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
printf '#!/bin/bash\n# Summary: Takes <name>, or `run <name>`\n' > "$S/angle.sh"
printf '#!/bin/bash\n# Summary: Doubled ``a ` <b>`` and <c>, `unclosed <d>\n' > "$S/doubled.sh"
cat > "$S/backtick.sh" <<'EOF'
#!/bin/bash
# Summary: Escaped \` <e> then `<f>`, and \\`<g>` end
EOF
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
.agent/scripts/angle.sh
.agent/scripts/backtick.sh
.agent/scripts/base.sh
.agent/scripts/doubled.sh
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
    '| `.agent/scripts/angle.sh` | Takes &lt;name>, or `run <name>` |' \
    '| `.agent/scripts/doubled.sh` | Doubled ``a ` <b>`` and &lt;c>, `unclosed &lt;d> |' \
    '| `.agent/scripts/backtick.sh` | Escaped \` &lt;e> then `<f>`, and \\`<g>` end |' \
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

# --- (f): a git checkout ----------------------------------------------------------
# A file named like the old pending list is an ordinary file in scope: once
# that list was deleted (issue 711 part 2), re-creating it fails loudly.
T="$(new_tree old_list)"
printf '.agent/scripts/base.sh\n' > "$T/.agent/scripts/script_header_pending.txt"
run_gen "$T" --lint
expect "(f) a re-created script_header_pending.txt is a file without a header" 1 \
    ".agent/scripts/script_header_pending.txt: no header"

# The GIT_* variables a hook sets are dropped so git finds the sandbox repo,
# and the host's global and system config (a hooksPath, commit signing)
# must not reach it.
sgit() {
    (
        while read -r var; do unset "$var"; done < <(compgen -e | grep '^GIT_' || true)
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
            git -C "$T" -c user.name=t -c user.email=t@example.invalid "$@" >/dev/null
    )
}

# Scope in a git checkout: untracked files and symlinks are left out.
T="$(new_tree git_scope)"
S="$T/.agent/scripts"
sgit init -q
sgit add -A
sgit commit -q -m base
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
rm "$S/scratch.sh.orig" "$S/outside"
name="$(printf 'caf\xe9.sh')"
printf '#!/bin/bash\n# Summary: Latin-1 name\n' > "$S/$name"
sgit add -- ".agent/scripts/$name"
run_gen "$T" --lint
expect "(f) git: a tracked file with a non-UTF-8 name is refused" 1 "the file name is not UTF-8"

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
sgit init -q
sgit add -A
if sgit commit -q -m base 2>/dev/null; then
    pass "(f) git: the sandbox commit ignores a global hooksPath and gpgsign"
else
    fail "(f) git: the sandbox commit read the global git config"
fi
mkdir -p "$T/.git/hooks"
printf '#!/bin/bash\nexec bash "%s" --lint --root "$PWD"\n' "$GEN" > "$T/.git/hooks/pre-commit"
chmod +x "$T/.git/hooks/pre-commit"
printf '#!/bin/bash\necho staged, no header\n' > "$S/staged.sh"
sgit add .agent/scripts/staged.sh
printf '#!/bin/bash\n# Summary: Base script\n#\n# Detail, edited.\n' > "$S/base.sh"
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
sgit add -A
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

# In a checkout --check reads the script headers from the index too, so a
# direct run judges the same snapshot as the hook.
T="$(new_tree staged_headers)"
S="$T/.agent/scripts"
sgit init -q
sgit add -A
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
printf '#!/bin/bash\necho no header now\n' > "$S/base.sh"
run_gen "$T" --check
expect "(f) git: a working copy that lost its header passes while the staged one has it" 0
sgit add .agent/scripts/base.sh
printf '#!/bin/bash\n# Summary: Base script\n#\n# Detail.\necho hi\n' > "$S/base.sh"
run_gen "$T" --check
expect "(f) git: a staged copy without a header fails though the working copy has one" 1 \
    ".agent/scripts/base.sh: no header"
# --write runs before staging, so it reads the working copy.
sgit add .agent/scripts/base.sh
printf '#!/bin/bash\n# Summary: Base script, renamed\n' > "$S/base.sh"
run_gen "$T" --write
if grep -qF '| `.agent/scripts/base.sh` | Base script, renamed |' "$T/$REF"; then
    pass "(f) git: --write reads the working copy of a tracked file"
else
    fail "(f) git: --write did not read the working copy; reference: $(cat "$T/$REF")"
fi
sgit add -A
run_gen "$T" --check
expect "(f) git: staging the script and the reference together passes" 0

# A commit that only deletes a script: the hook runs on every commit, and
# --check refuses the reference's stale row until it is regenerated.
T="$(new_tree delete_only)"
S="$T/.agent/scripts"
printf '#!/bin/bash\n# Summary: Goes away\n' > "$S/gone.sh"
sgit init -q
sgit add -A
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
mkdir -p "$T/.git/hooks"
printf '#!/bin/bash\nexec bash "%s" --check --root "$PWD"\n' "$GEN" > "$T/.git/hooks/pre-commit"
chmod +x "$T/.git/hooks/pre-commit"
sgit rm -q .agent/scripts/gone.sh
RC=0
OUT="$(sgit commit -q -m delete 2>&1)" || RC=$?
expect "(f) git: a commit that only deletes a script is refused while its row is stale" 1 \
    "is not what the script headers generate"
run_gen "$T" --write
sgit add .agent/knowledge/script_reference.md
RC=0
OUT="$(sgit commit -q -m delete 2>&1)" || RC=$?
expect "(f) git: the deletion passes once the reference is regenerated" 0
# What makes the hook run on such a commit: pre-commit passes no deleted
# paths, so the stanza must not depend on files: matching.
CONFIG="$SCRIPT_DIR/../../../.pre-commit-config.yaml"
STANZA="$(awk '/- id: script-header-check/{f=1; print; next} f && /- id:/{exit} f' "$CONFIG")"
if grep -q '^ *always_run: true' <<<"$STANZA" && ! grep -q '^ *files:' <<<"$STANZA"; then
    pass "(f) the script-header-check hook runs on every commit (always_run, no files:)"
else
    fail "(f) the script-header-check hook is not always_run; stanza: $STANZA"
fi

# A new script: --write reads untracked files git does not ignore, so the
# documented order (write, then stage both) holds. An ignored file is left
# out.
T="$(new_tree new_script)"
S="$T/.agent/scripts"
printf '.agent/scripts/*.orig\n' > "$T/.gitignore"
sgit init -q
sgit add -A
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
printf '#!/bin/bash\n# Summary: Brand new\n' > "$S/brand_new.sh"
printf '#!/bin/bash\necho scratch\n' > "$S/scratch.sh.orig"
run_gen "$T" --write
expect "(f) git: --write passes with an untracked new script and an ignored scratch file" 0
if grep -qF '| `.agent/scripts/brand_new.sh` | Brand new |' "$T/$REF" \
    && ! grep -qF 'scratch.sh.orig' "$T/$REF"; then
    pass "(f) git: --write gives an untracked new script its row, an ignored file none"
else
    fail "(f) git: --write rows for new/ignored files are wrong; reference: $(cat "$T/$REF")"
fi
sgit add .agent/scripts/brand_new.sh .agent/knowledge/script_reference.md
run_gen "$T" --check
expect "(f) git: the new script and the reference staged together pass --check" 0

# An intent-to-add entry (git add -N) is a placeholder, the empty blob: it
# is not content a commit holds, so --check leaves it out rather than
# report a header it cannot see.
printf '#!/bin/bash\n# Summary: Only intended\n' > "$S/intended.sh"
sgit add -N .agent/scripts/intended.sh
run_gen "$T" --check
expect "(f) git: an intent-to-add script is not reported as having no header" 0

# A staged blob missing from the object store is named, not a traceback.
sgit rm -q --cached .agent/scripts/intended.sh
printf '#!/bin/bash\n# Summary: Blob goes missing\n' > "$S/lost.sh"
sgit add .agent/scripts/lost.sh
LOST_SHA="$(git -C "$T" ls-files -s .agent/scripts/lost.sh | cut -d' ' -f2)"
rm -f "$T/.git/objects/${LOST_SHA:0:2}/${LOST_SHA:2}"
run_gen "$T" --check
if [[ "$RC" == 1 ]] && grep -qF "lost.sh: git cannot read its staged content" <<<"$OUT" \
    && ! grep -q Traceback <<<"$OUT"; then
    pass "(f) git: a staged blob missing from the object store is named, no traceback"
else
    fail "(f) git: a missing staged blob: exit $RC; output: $OUT"
fi

# An index git cannot read stops the run; it never falls back to the disk.
T="$(new_tree bad_index)"
sgit init -q
sgit add -A
sgit commit -q -m base
printf 'not an index' > "$T/.git/index"
run_gen "$T" --lint
expect "(f) git: an unreadable index is an error, not a disk scan" 1 "cannot read git's index"

# A checkout whose path ends in a space is still a checkout: an untracked
# file without a header is out of scope there.
T="$(new_tree "trailing ")"
S="$T/.agent/scripts"
sgit init -q
sgit add -A
sgit commit -q -m base
printf '#!/bin/bash\necho untracked\n' > "$S/untracked.sh"
run_gen "$T" --lint
expect "(f) git: a checkout path ending in a space is still checked as one" 0

# Drift after --write picked up a new script: staging only the reference
# keeps failing, so the message says to stage any new script and names the
# untracked or intent-to-add file it found.
T="$(new_tree drift_new)"
S="$T/.agent/scripts"
sgit init -q
sgit add -A
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
printf '#!/bin/bash\n# Summary: Not staged yet\n' > "$S/fresh.sh"
printf '#!/bin/bash\n# Summary: Only intended\n' > "$S/intended.sh"
sgit add -N .agent/scripts/intended.sh
run_gen "$T" --write
sgit add .agent/knowledge/script_reference.md
# An untracked symlink gets no row from --write, so it is not named either.
ln -s base.sh "$S/untracked_link"
run_gen "$T" --check
expect "(e) git: drift names the untracked and intent-to-add scripts to stage" 1 \
    "and stage the result, with any new script" \
    "  .agent/scripts/fresh.sh" "  .agent/scripts/intended.sh"
if grep -qF "untracked_link" <<<"$OUT"; then
    fail "(e) git: drift named an untracked symlink --write gives no row; output: $OUT"
else
    pass "(e) git: drift does not name an untracked symlink"
fi
rm "$S/untracked_link"
sgit add .agent/scripts/fresh.sh .agent/scripts/intended.sh
run_gen "$T" --check
expect "(e) git: staging the new scripts too passes" 0

# A tracked path staged as a symlink or a submodule whose working copy is
# now a regular script: --write gives it a row, and once it is staged
# --check agrees.
T="$(new_tree typechange)"
S="$T/.agent/scripts"
ln -s base.sh "$S/linked.sh"
sgit init -q
sgit add -A
sgit commit -q -m base
SUB_SHA="$(git -C "$T" rev-parse HEAD)"
sgit update-index --add --cacheinfo "160000,$SUB_SHA,.agent/scripts/subthing"
sgit commit -q -m gitlink
rm "$S/linked.sh"
printf '#!/bin/bash\n# Summary: Was a symlink\n' > "$S/linked.sh"
printf '#!/bin/bash\n# Summary: Was a submodule\n' > "$S/subthing"
run_gen "$T" --write
if grep -qF '| `.agent/scripts/linked.sh` | Was a symlink |' "$T/$REF" \
    && grep -qF '| `.agent/scripts/subthing` | Was a submodule |' "$T/$REF"; then
    pass "(f) git: --write reads a regular working copy staged as a symlink or submodule"
else
    fail "(f) git: --write dropped a symlink or submodule entry now a script; reference: $(cat "$T/$REF")"
fi
sgit rm -q --cached .agent/scripts/subthing
sgit add -A
run_gen "$T" --check
expect "(f) git: once staged, --check agrees with that --write" 0

# Sparse checkout: a skip-worktree entry is not on disk; --write reads its
# header from the index instead of dropping its row.
T="$(new_tree sparse)"
S="$T/.agent/scripts"
printf '#!/bin/bash\n# Summary: Outside the sparse cone\n' > "$S/faraway.sh"
sgit init -q
sgit add -A
run_gen "$T" --write
sgit add -A
sgit commit -q -m base
sgit update-index --skip-worktree .agent/scripts/faraway.sh
rm "$S/faraway.sh"
run_gen "$T" --write
if grep -qF '| `.agent/scripts/faraway.sh` | Outside the sparse cone |' "$T/$REF"; then
    pass "(f) git: --write keeps the row of a skip-worktree script missing on disk"
else
    fail "(f) git: --write dropped a skip-worktree script; reference: $(cat "$T/$REF")"
fi
sgit add .agent/knowledge/script_reference.md
run_gen "$T" --check
expect "(f) git: --check agrees with --write on a sparse checkout" 0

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
