#!/bin/bash
# .agent/scripts/progress_append.sh
# Summary: Append one ADR-0013 entry to an issue's progress.md and commit only that file (entry on stdin)
#
# Ported from ros2_agent_workspace's .agent/scripts/progress_append.sh
# (issue #269 PR A) — see docs/decisions/0013-progress-md-entry-type-vocabulary.md.
#
# Usage:
#   .agent/scripts/progress_append.sh [-C <dir>] <issue-number> \
#       [--title "<issue title>"] [--name "<agent name>" --email "<agent email>"] < entry.md
#
# Reads ONE progress entry from stdin — the first non-blank line must be an
# ADR-0013 "## <Entry Type>" heading — appends it to
# the issue's progress.md where the records lookup (records_file in
# _resolve_work_plans_dir.sh) puts it, today
# <repo-root>/.agent/work-plans/issue-<N>/progress.md, on a backport branch
# (feature/issue-<N>-backport-<base>) issue-<N>/backport-<slug>/progress.md
# (issue 520), (creating the file with
# frontmatter, and the heading from --title, if absent), then stages and
# commits ONLY that file as the agent identity with the fixed message
# "progress: <entry type> for #<N>".
#
# Scope discipline (what makes this script allowlist-safe):
#   - the target path is derived from the issue number, never taken from input
#   - the commit message is fixed apart from the entry-type slot
#   - `git commit -- <file>` commits only that path; a dirty index is untouched
#   - identity comes from $AGENT_NAME/$AGENT_EMAIL (set_git_identity_env.sh)
#     or --name/--email, and the script FAILS LOUD when unset — it never falls
#     back to human git config. Note: the values are not validated beyond
#     non-empty (an arbitrary --email is possible); agent-pattern enforcement
#     is the job of check-commit-identity.py (pre-commit) and any CI-side
#     author check on agent-convention branches.
#
# -C <dir> targets another worktree (the `git -C` pattern the skills use);
# default is the repo containing the current directory. Scope note: -C may
# name any git repo on the host (worktrees live outside the workspace root),
# but the records gate below commits only into issue <N>'s own checkout
# (issue 437). The blast radius stays tiny because everything else is
# derived/fixed; keep it that way when modifying this script.
#
# Exit codes: 0 ok, 2 usage/validation error, 3 git failure, 4 refused: the
# target checkout is not the issue's own (a main checkout or one on its
# default branch, another issue's worktree, or inside a package worktree a
# checkout that is not the issue's, or progress.md reached through a symlink;
# records_path --write in _resolve_work_plans_dir.sh names the right checkout).
# The refusal comes before entry validation: a bad entry aimed there exits 4.

if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
    echo "Error: This script should be executed, not sourced."
    echo "  Run: ${BASH_SOURCE[0]} $*"
    return 1
fi
set -uo pipefail

usage() {
    echo "Usage: $0 [-C <dir>] <issue-number> [--title <title>] [--name <name> --email <email>] < entry.md" >&2
    exit 2
}

DIR="."
TITLE=""
NAME="${AGENT_NAME:-}"
EMAIL="${AGENT_EMAIL:-}"
ISSUE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -C)      [[ $# -ge 2 ]] || usage; DIR="$2"; shift 2 ;;
        --title) [[ $# -ge 2 ]] || usage; TITLE="$2"; shift 2 ;;
        --name)  [[ $# -ge 2 ]] || usage; NAME="$2"; shift 2 ;;
        --email) [[ $# -ge 2 ]] || usage; EMAIL="$2"; shift 2 ;;
        -*)      usage ;;
        *)       [[ -n "$ISSUE" ]] && usage; ISSUE="$1"; shift ;;
    esac
done

[[ "$ISSUE" =~ ^[0-9]+$ ]] || { echo "error: issue number must be numeric (got '${ISSUE:-}')" >&2; exit 2; }
if [[ -z "$NAME" || -z "$EMAIL" ]]; then
    echo "error: agent identity unset — source set_git_identity_env.sh (exports AGENT_NAME/AGENT_EMAIL)" >&2
    echo "       or pass --name/--email. Refusing to fall back to human git config." >&2
    exit 2
fi

git -C "$DIR" rev-parse --show-toplevel >/dev/null 2>&1 \
    || { echo "error: '$DIR' is not inside a git repository" >&2; exit 2; }

# The records gate (records_path --write on progress.md itself, see
# _resolve_work_plans_dir.sh), before anything is written. Inside a package
# worktree (a .worktree-repos manifest encloses the target or <dir>), only
# the issue's own checkout commits its records: a sibling checkout with the
# same issue number, or the worktree's top folder, is refused (issue 429).
# Everywhere, the file, every symlink resolved, must sit at the place it
# names in issue <N>'s own checkout (<dir>'s, never the current directory's):
# not on its default branch, on feature/issue-<N>, or for a detached HEAD or
# another branch name in a folder issue-*-<N> (issue 437). The merge
# script's record, -C <the PR's worktree> from the root, passes.
# shellcheck source=_resolve_work_plans_dir.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_resolve_work_plans_dir.sh"
# Where the records are: the records lookup (records_root / records_file,
# issue 393), never a path built here. ROOT, the checkout the commit runs
# in, is the lookup's base, so the commit lands where the file is.
ROOT=$(records_root "$ISSUE" "$DIR") || exit 2
FILE=$(records_file "$ISSUE" progress "$DIR") || exit 4
records_path --write "$FILE" "$DIR" >/dev/null || exit 4

ENTRY=$(cat)
# All entry/title validation (heading, writable-type whitelist, one heading
# per call, balanced fences, single-line title) lives in _progress_entry.sh,
# shared with review_progress.sh's compatibility path so both writers apply
# identical guards. See that file for the rationale of each check.
# shellcheck source=_progress_entry.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_progress_entry.sh"
ENTRY_TYPE=$(progress_entry_validate "$ENTRY" "$TITLE") || exit 2

TYPE_MSG=$(printf '%s' "$ENTRY_TYPE" | tr '[:upper:]' '[:lower:]')

FILE_REL="${FILE#"$ROOT"/}"
mkdir -p "$(dirname "$FILE")"
if [[ ! -f "$FILE" ]]; then
    {
        printf -- '---\nissue: %s\n---\n\n' "$ISSUE"
        if [[ -n "$TITLE" ]]; then
            printf '# Issue #%s — %s\n' "$ISSUE" "$TITLE"
        else
            printf '# Issue #%s\n' "$ISSUE"
        fi
    } > "$FILE"
fi
# Idempotency guard: the entry is appended before the commit, so a naive re-run
# after a commit failure (exit 3) would double-append. If the file already ends
# with this exact entry (a prior run appended but its commit failed), skip the
# re-append and just re-attempt the commit. This is not full transactionality —
# it only covers the append-then-commit-failed replay.
if progress_entry_is_tail "$FILE" "$ENTRY"; then
    echo "note: identical entry already present as file tail (uncommitted from a prior run?) — skipping re-append, re-attempting commit" >&2
else
    # Checked explicitly: the script runs without `set -e`, and a silent append
    # failure would fall through to the "already committed" no-op path below and
    # exit 0 without ever writing the entry.
    # (A simple command, not a `{ }` group: bash does not reliably surface a
    # failed redirection on a compound command to `if !`.)
    if ! printf '\n%s\n' "$ENTRY" >> "$FILE"; then
        echo "error: could not append to $FILE_REL (not writable?) — nothing committed" >&2
        exit 3
    fi
fi

git -C "$ROOT" add -- "$FILE_REL" || exit 3
# If nothing is staged for this file, the entry is already committed (a prior
# run appended AND committed this exact entry — the append guard above then
# skipped the re-append). That is success, not a git failure: report it and
# exit 0 rather than letting the empty `git commit` below fail into exit 3
# (which a prompt-free caller would otherwise read as a real commit failure).
if git -C "$ROOT" diff --cached --quiet -- "$FILE_REL"; then
    echo "note: '$ENTRY_TYPE' entry already committed for #$ISSUE (nothing to commit) — treating as success" >&2
    echo "no-op: '$ENTRY_TYPE' entry already committed to $FILE_REL (nothing appended or committed)"
    exit 0
fi
# Force the validated identity onto BOTH author and committer via the GIT_*
# env vars: ambient GIT_AUTHOR_*/GIT_COMMITTER_* (exported by
# set_git_identity_env.sh) outrank `-c user.name/email`, so `-c` alone can be
# silently overridden by a stale/human identity. Setting the four vars here
# makes the override authoritative; the `-c` flags remain as a fallback when
# GIT_* are unset.
# Note: `git commit -- <pathspec>` commits only that path; if a future
# pre-commit hook mutated progress.md and exited 0, the hook's edit would stay
# unstaged and the tree could desync from HEAD. No such hook exists today.
if ! GIT_AUTHOR_NAME="$NAME" GIT_AUTHOR_EMAIL="$EMAIL" \
     GIT_COMMITTER_NAME="$NAME" GIT_COMMITTER_EMAIL="$EMAIL" \
     git -C "$ROOT" -c user.name="$NAME" -c user.email="$EMAIL" \
        commit -m "progress: $TYPE_MSG for #$ISSUE" -- "$FILE_REL"; then
    echo "error: commit failed (pre-commit hook?) — $FILE_REL is appended and staged; fix and re-commit" >&2
    exit 3
fi
echo "appended + committed '$ENTRY_TYPE' entry to $FILE_REL"
