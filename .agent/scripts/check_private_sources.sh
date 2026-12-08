#!/usr/bin/env bash
# .agent/scripts/check_private_sources.sh
# Summary: Refuse a commit or text that names a private source of any root's private list (pre-commit and commit-msg hook, issue 729)
#
# The mechanical backstop of the private-research rule
# (.agent/knowledge/private_research.md): a `source` entry of a private
# list on this machine must not reach a commit or a pull request.
#
# Usage:
#   check_private_sources.sh [<file>...]
#       As the pre-commit hook `check-private-sources`. When the one
#       argument is a file in the repository's git directory (the
#       commit-msg stage passes the message file, .git/COMMIT_EDITMSG or a
#       worktree's own), the whole message is checked, `#` lines and the
#       `git commit -v` diff below the scissors line included. Otherwise
#       the staged added lines (`git diff --cached`) of the given files, or
#       of every staged file when none is given, and the staged paths
#       themselves are checked.
#   check_private_sources.sh --text <file> [<label>]
#       Check a text file (gh_create_pr.sh passes the PR's title, body and
#       other arguments); <label> names it in the report.
#
# Each finding names the file and line (`<file>:<line>`, `commit message
# line <n>`, `<label> line <n>`, or `the path of <file>`), never the
# entry. A staged path that itself names a private source is never printed
# either: it is given as `staged file <k>`, its place in
# `git diff --cached --name-only`. Read-only: the lists are read through `private_folder.sh scan`,
# which creates nothing and passes when there is no list (CI, a fresh
# machine). A binary file's content is not read (git diff shows no lines
# for it; --no-ext-diff, and no textconv), only its path. Topics are not
# matched (the rule for them is prose), and only
# workspace commits run this hook, never a project repository's.
#
# Exit codes: 0 nothing private found; 1 a private source is named; 2 the
# lists could not be read or a usage error (the reason on stderr).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCAN="$SCRIPT_DIR/private_folder.sh"

found() {
    echo "check-private-sources: a private source (from a private list on this machine) is named in:" >&2
    sed 's/^/  /' >&2
    echo "  Remove the name, or ask the owner whether this text may name it (.agent/knowledge/private_research.md)." >&2
}

# scan_text <label> < text: report "<label> line <n>" for each hit.
scan_text() {
    local label="$1" out rc=0
    out="$(bash "$SCAN" scan)" || rc=$?
    [[ "$rc" -eq 0 ]] && return 0
    [[ "$rc" -eq 1 ]] || exit 2
    while IFS= read -r hit; do printf '%s %s\n' "$label" "$hit"; done <<< "$out" | found
    exit 1
}

if [[ "${1:-}" == --text ]]; then
    [[ $# -ge 2 && $# -le 3 && -r "$2" ]] || { echo "usage: check_private_sources.sh --text <file> [<label>]" >&2; exit 2; }
    scan_text "${3:-$2}" < "$2"
    exit 0
fi

GIT_DIR_ABS="$(git rev-parse --path-format=absolute --git-dir 2>/dev/null)" || {
    echo "check-private-sources: not in a git repository" >&2
    exit 2
}
GIT_DIR_ABS="$(cd "$GIT_DIR_ABS" && pwd -P)"

# The commit-msg stage: one argument, a file in the git directory.
if [[ $# -eq 1 && -f "$1" ]]; then
    msg_dir="$(cd "$(dirname "$1")" && pwd -P)"
    if [[ "$msg_dir" == "$GIT_DIR_ABS" || "$msg_dir" == "$GIT_DIR_ABS"/* ]]; then
        # The whole message is checked, `#` lines and the scissors tail of
        # `git commit -v` included: `git commit -m`/`-F` (cleanup
        # whitespace) and commit.cleanup=verbatim keep `#` lines, and the
        # hook cannot know which cleanup the commit uses.
        scan_text "commit message" < "$1"
        exit 0
    fi
fi

# The pre-commit stage: each staged added line, and each staged path, as
# one line of text; LOC_FILE[i] and LOC_LINE[i] say where line i+1 came
# from (LOC_LINE is empty for a path).
declare -a LOC_FILE=() LOC_LINE=()
TEXT_FILE="$(mktemp)"
trap 'rm -f "$TEXT_FILE"' EXIT
file="" lineno=0 in_header=0
while IFS= read -r line; do
    # A file's header runs from `diff --git` to its first hunk; only there
    # is a `+++ ` line a header (an added line may start with "++").
    if [[ "$line" == 'diff --git '* ]]; then
        in_header=1; file=""
        continue
    fi
    if [[ "$in_header" -eq 1 ]]; then
        case "$line" in
            '+++ b/'*) file="${line#+++ b/}" ;;
            # A name git quotes (a tab, a quote, a byte over 0x7f).
            '+++ "b/'*) file="${line#+++ \"b/}"; file="${file%\"}" ;;
            '+++ '*) file="(a staged file)" ;;
        esac
        [[ "$line" == '@@ '* ]] || continue
        in_header=0
    fi
    case "$line" in
        '@@ '*)
            # @@ -a[,b] +c[,d] @@: the next added line is line c.
            lineno="${line#*+}"
            lineno="${lineno%%[, ]*}"
            ;;
        '+'*)
            printf '%s\n' "${line#+}" >> "$TEXT_FILE"
            LOC_FILE+=("$file"); LOC_LINE+=("$lineno")
            lineno=$((lineno + 1))
            ;;
    esac
done < <(git diff --cached -U0 --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ -- "$@")
while IFS= read -r -d '' path; do
    # One text line per path, so the line numbers stay aligned.
    printf '%s\n' "${path//$'\n'/ }" >> "$TEXT_FILE"
    LOC_FILE+=("$path"); LOC_LINE+=("")
done < <(git diff --cached --name-only --diff-filter=ACR -z -- "$@")

[[ ${#LOC_FILE[@]} -gt 0 ]] || exit 0
rc=0
out="$(bash "$SCAN" scan < "$TEXT_FILE")" || rc=$?
[[ "$rc" -eq 0 ]] && exit 0
[[ "$rc" -eq 1 ]] || exit 2

# The files the findings name, each checked itself: a name that holds a
# private source is shown by its place in `git diff --cached --name-only`.
declare -a HIT_IDX=() NAMES=()
declare -A NAME_SEEN=() SHOWN=() HIDDEN=()
while IFS= read -r hit; do
    n="${hit#line }"
    HIT_IDX+=("$((n - 1))")
    f="${LOC_FILE[$((n - 1))]}"
    if [[ -z "${NAME_SEEN[$f]+x}" ]]; then
        NAME_SEEN[$f]=1
        NAMES+=("$f")
    fi
done <<< "$out"
rc=0
name_hits="$(printf '%s\n' "${NAMES[@]//$'\n'/ }" | bash "$SCAN" scan)" || rc=$?
[[ "$rc" -le 1 ]] || exit 2
for i in "${!NAMES[@]}"; do SHOWN[${NAMES[$i]}]="${NAMES[$i]}"; done
if [[ "$rc" -eq 1 ]]; then
    declare -a STAGED=()
    while IFS= read -r -d '' path; do STAGED+=("$path"); done \
        < <(git diff --cached --name-only -z -- "$@")
    while IFS= read -r hit; do
        f="${NAMES[$((${hit#line } - 1))]}"
        label="a staged file"
        for k in "${!STAGED[@]}"; do
            if [[ "${STAGED[$k]}" == "$f" ]]; then label="staged file $((k + 1))"; break; fi
        done
        SHOWN[$f]="$label"; HIDDEN[$f]=1
    done <<< "$name_hits"
fi
for i in "${HIT_IDX[@]}"; do
    f="${LOC_FILE[$i]}"
    if [[ -n "${HIDDEN[$f]:-}" ]]; then
        note="(list the staged files: git diff --cached --name-only)"
        if [[ -n "${LOC_LINE[$i]}" ]]; then
            printf '%s, line %s %s\n' "${SHOWN[$f]}" "${LOC_LINE[$i]}" "$note"
        else
            printf 'the path of %s %s\n' "${SHOWN[$f]}" "$note"
        fi
    elif [[ -n "${LOC_LINE[$i]}" ]]; then
        printf '%s:%s\n' "$f" "${LOC_LINE[$i]}"
    else
        printf 'the path of %s\n' "$f"
    fi
done | found
exit 1
