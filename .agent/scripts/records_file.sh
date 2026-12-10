#!/usr/bin/env bash
# .agent/scripts/records_file.sh
# Summary: Print where an issue's plan or progress file is for a checkout, from the records lookup (a backport branch's own folder included)
#
#   records_file.sh <N> [plan|progress] [<dir>]
#
# The command form of records_file (_resolve_work_plans_dir.sh), for a
# skill that passes an issue's timeline to a script (`review_progress.sh
# sources|findings --progress`, `progress_read.py`) and so must not build
# the path itself: on a backport branch (feature/issue-<N>-backport-<base>,
# issue 520) the timeline is issue-<N>/backport-<base-slug>/progress.md,
# not issue-<N>/progress.md. The kind defaults to progress; <dir> (default
# the current directory) is a folder in the checkout to ask for.
#
# stdout, on exit 0: the file's path, whether or not it exists yet (a new
# timeline's first writer creates it). Nothing is fetched or read.
#
# Exit codes:
#   0  printed the path
#   1  usage, <dir> in no git checkout, or the records gate refused it (a
#      package worktree's top folder or a sibling checkout): stderr says why
#
# user-tier: inert -- reads only: it asks git for the checkout's top folder
# and branch, and writes nothing.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_resolve_work_plans_dir.sh
source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"

usage() {
    echo "usage: records_file.sh <N> [plan|progress] [<dir>]" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 1
}

N=""
KIND="progress"
DIR="."
pos=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help) usage ;;
        -*) usage "unknown option $1" ;;
        *)
            pos=$((pos + 1))
            case "$pos" in
                1) N="$1" ;;
                2) KIND="$1" ;;
                3) DIR="$1" ;;
                *) usage "too many arguments" ;;
            esac
            shift ;;
    esac
done
[[ "$N" =~ ^[0-9]+$ ]] || usage "a numeric issue number is required (got '$N')"
case "$KIND" in
    plan|progress) ;;
    *) usage "the kind must be plan or progress (got '$KIND')" ;;
esac
[[ -d "$DIR" ]] || usage "'$DIR' is not a directory"

records_file "$N" "$KIND" "$DIR" || exit 1
