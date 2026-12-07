#!/usr/bin/env bash
# .agent/scripts/ci_wait.sh
# Summary: Print whether a root's pull-request merges wait for CI: its resolved ci_wait, wait or never
#
# Print whether a root's pull-request merges wait for CI (issue 550): its
# resolved `ci_wait`, `wait` (the default) or `never`. Read-only. The issue
# loop runs it to decide whether its own CI holds apply (run-issue steps 4
# and 9); merge_pr.sh reads the same value through the same helper
# (_ci_wait_setting.sh), so the two never disagree.
#
# Usage:
#   ci_wait.sh --root workspace [--source]
#   ci_wait.sh --project <name> [--source]
#
# Prints one word, `wait` or `never`. With --source, the word is followed
# on the same line by where it came from, in parentheses, e.g.
#   never (.agent/workspace_settings in the main checkout)
#   wait (default: no ci_wait key in .agent/projects.d/<name>)
#
# Where each root's value lives (details in _ci_wait_setting.sh):
#   - the workspace: the tracked .agent/workspace_settings of the MAIN
#     checkout, found as merge_pr.sh finds it (the first entry of `git
#     worktree list --porcelain` run from this script's own directory), so
#     a copy of this script inside a worktree reads main's value, never the
#     branch's.
#   - a project: the key ci_wait in .agent/projects.d/<name> (per machine),
#     set with `project_setting.sh set <name> ci_wait=never`. A parent root
#     resolves to its default or only instance, as --project does
#     everywhere.
#
# What the values mean: `wait` is merge_pr.sh's CI wait as it has always
# been. `never` reads no CI verdict before the merge; a review check-run
# still in progress on the pull request still holds it. No root has a local
# pass before the merge (issue 696): with `never`, what its CI checks after
# the merge, if it runs there (for the workspace, validate.yml on main),
# and a nightly check where it is switched on, are its checks.
#
# Exit codes:
#   0  the value printed
#   1  the project is not registered (or the registry is malformed), or no
#      main checkout could be found
#   2  usage error, or the setting's store is invalid (the reasons on
#      stderr; nothing printed): the merge would refuse the same way

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_ci_wait_setting.sh
source "$SCRIPT_DIR/_ci_wait_setting.sh"

USAGE="Usage: $0 --root workspace [--source] | --project <name> [--source]"

ROOT_KIND=""
PROJECT=""
SHOW_SOURCE=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --root)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --root" >&2; echo "$USAGE" >&2; exit 2; }
            ROOT_KIND="$2"; shift 2 ;;
        --project)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --project" >&2; echo "$USAGE" >&2; exit 2; }
            PROJECT="$2"; shift 2 ;;
        --source)
            SHOW_SOURCE=true; shift ;;
        -h|--help)
            echo "$USAGE"; exit 0 ;;
        *)
            echo "ERROR: Unknown argument: $1" >&2; echo "$USAGE" >&2; exit 2 ;;
    esac
done

if [[ -n "$ROOT_KIND" && "$ROOT_KIND" != "workspace" ]]; then
    echo "ERROR: --root takes only 'workspace'; name a project with --project <name>" >&2
    exit 2
fi
if [[ -n "$ROOT_KIND" && -n "$PROJECT" ]] || [[ -z "$ROOT_KIND" && -z "$PROJECT" ]]; then
    echo "ERROR: give exactly one of --root workspace or --project <name>" >&2
    echo "$USAGE" >&2
    exit 2
fi

# The main checkout, as merge_pr.sh resolves it: git lists the main
# worktree first, whatever the cwd and whichever copy of this script runs.
ROOT_DIR=$({ git -C "$SCRIPT_DIR" worktree list --porcelain 2>/dev/null \
    | head -n1 | sed 's/^worktree //'; } || true)
if [[ -z "$ROOT_DIR" ]]; then
    echo "ERROR: ci_wait.sh must run from a copy inside a git checkout of the workspace" >&2
    exit 1
fi

_rc=0
if [[ -n "$ROOT_KIND" ]]; then
    _out="$(ci_wait_for "$ROOT_DIR" workspace)" || _rc=$?
else
    _name="$(registry_resolve_project_arg "$ROOT_DIR" "$PROJECT")" || exit 1
    _out="$(ci_wait_for "$ROOT_DIR" project "$_name")" || _rc=$?
fi
if [[ $_rc -ne 0 ]]; then
    echo "ERROR: ci_wait cannot be read (reasons above); allowed values: wait, never" >&2
    exit 2
fi

if [[ "$SHOW_SOURCE" == true ]]; then
    printf '%s (%s)\n' "${_out%%$'\t'*}" "${_out#*$'\t'}"
else
    printf '%s\n' "${_out%%$'\t'*}"
fi
