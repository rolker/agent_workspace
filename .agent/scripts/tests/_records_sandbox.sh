#!/usr/bin/env bash
# .agent/scripts/tests/_records_sandbox.sh
# Summary: Shared sandbox workspace for the suites that run the records scripts (sourced by suites, not a suite itself)
# Sourced: yes
#
# Issue 393, Part 2. The records scripts (progress_append.sh,
# review_progress.sh, dispatch_phase.sh, merge_pr.sh, cross_model_review.sh,
# worktree_create.sh and the lookup in _resolve_work_plans_dir.sh) find the
# workspace they serve as their own scripts folder's grandparent, and read
# that workspace's registry (.agent/projects.local, .agent/projects.d/). Run
# in place from this tree they would read the developer's own registry. A
# suite runs them from a copy in a sandbox workspace made here instead, so
# everything they read is the sandbox's. test_records_sandbox.sh checks that
# no suite calls them through the real scripts folder.
#
# No `test_` prefix: no runner picks this file up as a suite.
#
# Source it at the top level of a suite (not inside `$()`), before anything
# else creates temporary files:
#   source "$SCRIPT_DIR/_records_sandbox.sh"
# It sets:
#   RS_REAL_ROOT     this checkout (the real workspace), for suites that copy
#                    or read real files: never to run a records script from.
#   RS_REAL_SCRIPTS  its .agent/scripts.
#   RS_ROOT          one temporary directory for the whole run, removed by the
#                    single EXIT trap set here (issue #297: a trap set inside
#                    `$()` never fires in the suite). A suite makes its own
#                    temporary directories under it (`mktemp -d -p
#                    "$RS_ROOT"`) and sets no EXIT trap of its own. The
#                    suite stops (exit 1) when `mktemp -d` gives no new
#                    folder under $TMPDIR (else /tmp), and the trap removes
#                    $RS_ROOT only while it is still below that folder.
# It unsets GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and GIT_COMMON_DIR, so a
# suite run from a git hook cannot reach the caller's repository.
#
# Functions (each prints nothing but its result; returns non-zero with a
# message on stderr when it cannot do what it says):
#   rs_make [<dir>]
#       Make a sandbox workspace at <dir> (default: a new directory under
#       $RS_ROOT) and print its path: a git repository on `main` with one
#       empty commit; copies of .agent/scripts/ (the Python helpers and lib/
#       included, tests/ left out) and .agent/project_types/; an empty
#       .agent/projects.local and an empty .agent/projects.d/; worktrees/
#       workspace/. The copies are left untracked, as in the hand-made
#       sandboxes this replaces. When this checkout's main checkout has a
#       .venv, the sandbox gets a symlink to it, so a copied script that
#       finds the venv through git's common dir finds the same one.
# rs_register, rs_settings and rs_worktree refuse a <ws> that is not an
# rs_make sandbox below $RS_ROOT.
#   rs_register <ws> <name> <type> <root> [<key=value>...]
#       Add a line to <ws>'s registry, as register_project.sh would write it.
#   rs_settings <ws> <name> <key=value>...
#       Add lines to <ws>'s .agent/projects.d/<name>.
#   rs_worktree <ws> <issue>
#       Add the workspace worktree worktrees/workspace/issue-workspace-<issue>
#       on branch feature/issue-<issue>, and print its path.
#
# Run: sourced only; test_records_sandbox.sh exercises it.

RS_REAL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
RS_REAL_SCRIPTS="$RS_REAL_ROOT/.agent/scripts"

# _rs_under <path> <parent>: <path> is strictly below <parent> and has no
# `..` part.
_rs_under() {
    [[ -n "${1:-}" && -n "${2:-}" && "$1" == "$2"/* && "/$1/" != *"/../"* ]]
}

# RS_ROOT is made, and later removed, only under the temporary parent that
# `mktemp -d` uses ($TMPDIR, else /tmp), resolved once here. A failed or
# empty `mktemp -d` stops the suite: on a bash that takes `cd ""` as a no-op
# the old one-liner made RS_ROOT the current directory, which the trap then
# removed.
_RS_TMP_PARENT="$(cd "${TMPDIR:-/tmp}" 2>/dev/null && pwd -P)" || _RS_TMP_PARENT=""
_rs_tmp="$(mktemp -d)" || _rs_tmp=""
RS_ROOT=""
if [[ -n "$_rs_tmp" && -d "$_rs_tmp" ]]; then
    RS_ROOT="$(cd "$_rs_tmp" && pwd -P)" || RS_ROOT=""
fi
if ! _rs_under "$RS_ROOT" "$_RS_TMP_PARENT"; then
    echo "_records_sandbox.sh: mktemp -d gave no new folder under '${_RS_TMP_PARENT:-${TMPDIR:-/tmp}}' (got '${_rs_tmp}'); stopping" >&2
    exit 1
fi
unset _rs_tmp
trap '_rs_under "${RS_ROOT:-}" "$_RS_TMP_PARENT" && rm -rf "${RS_ROOT:?}"' EXIT

# A suite run straight from a git hook inherits the caller's repository
# through these; the copied scripts and every `git -C` here would then act on
# it (an inherited GIT_OBJECT_DIRECTORY would put rs_make's init commit in the
# caller's object store). This is run_script_tests.sh's list; a suite run on
# its own needs it too.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR \
      GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX

rs_make() {  # [<dir>]
    local ws common venv
    if [[ $# -gt 0 && -n "$1" ]]; then
        ws="$1"
        mkdir -p "$ws" || return 1
        ws="$(cd "$ws" && pwd -P)" || return 1
    else
        ws="$(mktemp -d -p "$RS_ROOT")" || return 1
    fi
    if [[ -e "$ws/.git" || -e "$ws/.agent" ]]; then
        echo "rs_make: $ws already holds a repository or an .agent folder" >&2
        return 1
    fi
    git -C "$ws" init -q -b main || return 1
    git -C "$ws" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init || return 1
    mkdir -p "$ws/.agent/projects.d" "$ws/worktrees/workspace" || return 1
    cp -R "$RS_REAL_SCRIPTS" "$ws/.agent/scripts" || return 1
    rm -rf "$ws/.agent/scripts/tests"
    cp -R "$RS_REAL_ROOT/.agent/project_types" "$ws/.agent/project_types" || return 1
    : > "$ws/.agent/projects.local"
    # What the real workspace's .gitignore keeps out of `git status`.
    printf '%s\n' '.venv' '.agent/projects.local' '.agent/projects.d/' 'worktrees/' >> "$ws/.git/info/exclude"
    common="$(git -C "$RS_REAL_SCRIPTS" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || common=""
    venv="${common%/.git}/.venv"
    if [[ -n "$common" && -d "$venv" ]]; then
        ln -s "$venv" "$ws/.venv" || return 1
    fi
    printf '%s\n' "$ws"
}

_rs_need_ws() {  # <fn> <ws>: <ws> is an rs_make sandbox under $RS_ROOT
    local p=""
    [[ -n "${2:-}" ]] && p="$(cd "$2" 2>/dev/null && pwd -P)"
    if ! _rs_under "$p" "$RS_ROOT" || [[ ! -f "$p/.agent/projects.local" ]]; then
        echo "$1: '${2:-}' is not a sandbox workspace made by rs_make under \$RS_ROOT" >&2
        return 1
    fi
}

rs_register() {  # <ws> <name> <type> <root> [<key=value>...]
    _rs_need_ws rs_register "${1:-}" || return 1
    if [[ $# -lt 4 ]]; then
        echo "rs_register: usage: rs_register <ws> <name> <type> <root> [<key=value>...]" >&2
        return 1
    fi
    local ws="$1"
    shift
    printf '%s\n' "$*" >> "$ws/.agent/projects.local"
}

rs_settings() {  # <ws> <name> <key=value>...
    _rs_need_ws rs_settings "${1:-}" || return 1
    if [[ $# -lt 3 ]]; then
        echo "rs_settings: usage: rs_settings <ws> <name> <key=value>..." >&2
        return 1
    fi
    local ws="$1" name="$2" kv
    shift 2
    for kv in "$@"; do
        if [[ "$kv" != *=* ]]; then
            echo "rs_settings: '$kv' is not key=value" >&2
            return 1
        fi
        printf '%s\n' "$kv" >> "$ws/.agent/projects.d/$name"
    done
}

rs_worktree() {  # <ws> <issue>
    _rs_need_ws rs_worktree "${1:-}" || return 1
    if ! [[ "${2:-}" =~ ^[0-9]+$ ]]; then
        echo "rs_worktree: a numeric issue number is required (got '${2:-}')" >&2
        return 1
    fi
    local wt="$1/worktrees/workspace/issue-workspace-$2"
    git -C "$1" worktree add -q "$wt" -b "feature/issue-$2" >/dev/null 2>&1 || {
        echo "rs_worktree: git worktree add $wt failed" >&2
        return 1
    }
    printf '%s\n' "$wt"
}
