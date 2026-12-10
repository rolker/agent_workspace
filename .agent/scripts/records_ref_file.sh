#!/usr/bin/env bash
# .agent/scripts/records_ref_file.sh
# Summary: Print where to read an issue's plan or progress file: this checkout's, or a read-only copy from a ref of origin (issue 520)
#
#   records_ref_file.sh <N> [plan|progress] --into <dir>
#
# The command form of records_ref_file (_resolve_work_plans_dir.sh), for a
# caller that opts in to reading an issue's records from another ref, for
# example a branch that has no records folder of its own. run-issue calls
# it at the start of a run whose branch has no progress.md of its own,
# before `dispatch_phase.sh next` (issue 520); no script calls it.
#
# The kind defaults to progress. <dir> is the caller's: it makes it with
# `mktemp -d` (in no git checkout, empty), passes it here, and removes it
# in its own EXIT trap. A copy lives as long as that folder.
#
# stdout, on exit 0, is one line "<source><TAB><path>":
#   local<TAB><path>            this checkout has the file; nothing fetched
#   origin/<ref><TAB><copy>     a read-only copy from origin/<ref>, at
#                               <dir>/.agent/work-plans/issue-<N>/<kind>.md,
#                               beside the marker <dir>/.agent/records-ref
#                               ("issue=<N> repo=<owner/repo, or
#                               origin-<hash of origin's URL> when origin
#                               names no GitHub repository>
#                               ref=origin/<ref> commit=<sha>")
# A copy goes to `dispatch_phase.sh next --read-from <copy>` (which
# answers action=backport), or to `progress_read.py <path>` or
# `review_progress.sh round --progress <path>` for a read. A local file is
# this branch's own timeline: `next` reads it without --read-from.
#
# Exit codes:
#   0  found (stdout as above)
#   1  usage, or the records gate or issue_repo.sh refused, or origin is
#      not the repository that owns the issue (a fork), or the file on a
#      ref is a symbolic link or a submodule: stderr says why
#   3  the file is on no ref tried, or GitHub answers that the repository
#      has no such issue (NOT_FOUND): a normal outcome (stderr says which)
#   4  origin or GitHub could not be asked: a stop, never "no records"
#
# user-tier: inert -- reads only: it fetches origin's default branch and
# the base it needs, by name (the clone's refspec decides which origin/*
# refs that updates), and writes the copy only into the folder the caller
# gives.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_resolve_work_plans_dir.sh
source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"

usage() {
    echo "usage: records_ref_file.sh <N> [plan|progress] --into <dir>" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 1
}

N=""
KIND="progress"
INTO=""
pos=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --into) [[ $# -ge 2 ]] || usage "--into needs a directory"; INTO="$2"; shift 2 ;;
        -h|--help) usage ;;
        -*) usage "unknown option $1" ;;
        *)
            pos=$((pos + 1))
            case "$pos" in
                1) N="$1" ;;
                2) KIND="$1" ;;
                *) usage "too many arguments" ;;
            esac
            shift ;;
    esac
done
[[ -n "$N" ]] || usage "an issue number is required"
[[ -n "$INTO" ]] || usage "--into <dir> is required (make it with mktemp -d and remove it yourself)"

records_ref_file "$N" "$KIND" --into "$INTO" .
