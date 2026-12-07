#!/bin/bash
# .agent/scripts/update_roadmap.sh
# Summary: Update the roadmap status rows of a completed issue in the root's roadmap file(s)
#
# Usage:
#   update_roadmap.sh --issue <N> [--root <dir>] [--dry-run]
#
# Searches for #<N> in roadmap files under --root and updates status:
#   - Table format: changes the Status column to "done" in a row whose
#     Issue cell is exactly #<N>; the Issue and Status columns are found
#     from the table's header row (_roadmap_issue_rows.sh), wherever they
#     stand; a row already finished (`done`, `declined` or `subsumed`, with
#     any markup before it, as sitrep_carried.sh reads it) is left alone;
#     a row with a cell that is exactly #<N> in a table with no Issue and
#     Status header is not marked, with a one-line warning naming the line
#   - Checklist format: changes "- [ ]" to "- [x]"
#
# Which file is the roadmap (issue #551) comes from project_document_path
# (_project_registry.sh), for the project --root belongs to: --root is its
# registered root, or a worktree of the root's own repository (merge_pr.sh
# passes the feature branch's worktree), found with
# project_document_name_for_root against the main checkout's registry.
#   - the project's `roadmap` setting names a file: that file only (a file
#     it names that does not exist: nothing is updated, with a message);
#   - the setting is `none`: nothing is updated, with a message;
#   - unset, or --root belongs to no registered project (the workspace):
#     every one of the candidates docs/roadmap.md, docs/ROADMAP.md,
#     ROADMAP.md that exists (a path that is the same file as one already
#     processed -- case-insensitive filesystems -- is skipped). A candidate
#     that is a symbolic link to another candidate path is edited through
#     the link (the link stays); one that leads anywhere else is handled as
#     before the setting existed (the edited copy replaces the link; the
#     target is not touched), with a message (a warning when it leads
#     outside --root);
#   - another key's bad line in the settings file: a warning, then the
#     roadmap key from its own line if valid, else the candidates;
#   - whether the key is set cannot be told (the registry cannot be parsed,
#     the settings file cannot be read): nothing is updated, with "cannot
#     be told: <reason>" -- a writer never ticks a file the project may not
#     have chosen (PROJECT_DOC_STRICT=1);
#   - the roadmap key itself is unusable (set twice, an invalid value, a
#     file outside --root, a symbolic link): nothing is updated, with the
#     reason.
# A file is read, written and reported under its stored name, whichever
# candidate spelling found it.
# Both formats are tried against each file found.
#
# Only matches explicit #<N> references (no fuzzy matching).
# Prints status to stderr, changed file paths to stdout.
# Always exits 0 (never blocks merge).

set -o pipefail
trap 'exit 0' EXIT

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# This script never blocks a merge: without a working helper, fall back to
# the candidate spelling (exact on case-sensitive filesystems) and say why.
# A helper that is present but fails to load keeps its own error on stderr.
REAL_CASE_HELPER="$SCRIPT_DIR/_real_case_path.sh"
real_case_problem=""
# shellcheck source=_real_case_path.sh
if [[ ! -f "$REAL_CASE_HELPER" ]]; then
    real_case_problem="not found"
elif ! source "$REAL_CASE_HELPER" || ! declare -F real_case_relpath >/dev/null; then
    real_case_problem="could not be loaded"
fi
if [[ -n "$real_case_problem" ]]; then
    echo "  ⚠️  _real_case_path.sh $real_case_problem next to update_roadmap.sh; using candidate spellings as-is" >&2
    real_case_relpath() { printf '%s\n' "$2"; }
fi

# The status-table reader shared with sitrep_carried.sh (issue #632).
# Without it the table format is not tried (with a warning); the checklist
# format still is.
# shellcheck source=_roadmap_issue_rows.sh
[[ -f "$SCRIPT_DIR/_roadmap_issue_rows.sh" ]] && source "$SCRIPT_DIR/_roadmap_issue_rows.sh"

ISSUE_NUM=""
ROOT_DIR=""
DRY_RUN=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --issue)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --issue" >&2; exit 0; }
            ISSUE_NUM="$2"; shift 2 ;;
        --root)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --root" >&2; exit 0; }
            ROOT_DIR="$2"; shift 2 ;;
        --dry-run)
            DRY_RUN=true; shift ;;
        *)
            echo "ERROR: Unknown argument: $1" >&2
            exit 0 ;;
    esac
done

if [[ -z "$ISSUE_NUM" ]]; then
    echo "ERROR: --issue <N> is required" >&2
    exit 0
fi

if ! [[ "$ISSUE_NUM" =~ ^[0-9]+$ ]]; then
    echo "ERROR: --issue value must be numeric, got '${ISSUE_NUM}'" >&2
    exit 0
fi

if [[ -z "$ROOT_DIR" ]]; then
    ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
fi

FOUND_MATCH=false

# --- Helpers ---

# Rebuild a table row with its status field (an awk -F'|' field number,
# from roadmap_issue_rows) replaced by "done", keeping the cell's spacing.
# An escaped pipe (\|, an odd run of backslashes before the pipe) inside a
# cell is not a column break, read by the reader's own pipes(), and a
# CRLF line keeps its CR. Uses awk for precise column replacement — avoids
# sed regex injection.
_replace_status_col() {
    local file="$1" line_num="$2" col="$3"
    awk -F'|' -v OFS='|' -v ln="$line_num" -v col="$col" "$_ROADMAP_PIPES_AWK"'
        NR == ln {
            # A CRLF line keeps its CR, after the last cell as before.
            cr = sub(/\r$/, "")
            $0 = pipes($0)
            s = $col
            if (s ~ /^[ \t]*$/) {
                $col = " done "
            } else {
                lead = s; sub(/[^ \t].*$/, "", lead)
                trail = s; sub(/^.*[^ \t]/, "", trail)
                $col = lead "done" trail
            }
            n = split($0, part, "\001")
            row = part[1]
            for (i = 2; i <= n; i++) row = row "\\|" part[i]
            print row (cr ? "\r" : "")
            next
        }
        { print }
    ' "$file" > "${file}.tmp" && mv "${file}.tmp" "$file"
}

# Try table format: a table whose header names an Issue and a Status
# column, in any position (`| Item | Issue | Status | ... |`, `| Step |
# Item | Issue | Status | ... |`), read by roadmap_issue_rows. A row is
# matched only when its Issue cell is exactly #<N>: a row naming several
# issues, or another repository's (owner/repo#N), is never marked done by
# one merge. A table with no Issue column (`| Line | Check |`) is not read.
_try_table_format() {
    local roadmap="$1" label="$2"

    if ! declare -F roadmap_issue_rows >/dev/null; then
        echo "  ⚠️  ${label}: _roadmap_issue_rows.sh could not be loaded next to update_roadmap.sh; status tables not read" >&2
        return 0
    fi

    # The rows are read with \037 as the separator, not TAB: TAB is
    # whitespace to `read`, so adjacent TABs (an empty Item cell) would
    # collapse into one and shift every later field.
    local line_num _ic status_field _item issue_cell status_col _issues
    while IFS=$'\037' read -r line_num _ic status_field _item issue_cell status_col _issues; do
        if [[ "$issue_cell" != "#${ISSUE_NUM}" ]]; then
            continue
        fi

        FOUND_MATCH=true
        # Finished as sitrep_carried.sh reads it (its FINISHED): done,
        # declined or subsumed as a word, after any leading markup or
        # symbols and with markup after it (`**done**`, `_done_`, `✅ Done`).
        # Such a row is left as written.
        if [[ "${status_col,,}" =~ ^[^[:alnum:]]*(done|declined|subsumed)([^[:alnum:]]|$) ]]; then
            echo "  ${label}: #${ISSUE_NUM} already marked ${status_col}" >&2
            continue
        fi

        echo "  ${label}: #${ISSUE_NUM} — updating status from '${status_col}' to 'done'" >&2
        if [[ "$DRY_RUN" == false ]]; then
            _replace_status_col "$roadmap" "$line_num" "$status_field"
            local new_status
            new_status=$(roadmap_issue_rows "$roadmap" | awk -F'\t' -v ln="$line_num" '$1 == ln { print $6 }')
            if [[ "${new_status,,}" == "done" ]]; then
                echo "$roadmap"
            else
                echo "  ⚠️  ${label}: replacement did not take effect" >&2
            fi
        fi
    done < <(roadmap_issue_rows "$roadmap" 2>/dev/null | tr '\t' '\037')

    # A row with a cell that is exactly #<N> (the row this script marked by
    # position before the header was read) in a table with no Issue and
    # Status header is not marked; say so, one line per row, rather than
    # leave it silently as it was. #<N> in prose, `(#7)` in a Direction
    # Line row, is not such a cell and gets no warning.
    local text cell
    local -a cells
    while IFS=$'\t' read -r line_num text; do
        # An escaped pipe is part of its cell, not a break: a placeholder
        # keeps `\| #7` from trimming to `#7`, while the pipe after `\\`
        # (an escaped backslash) is a break, as in the reader.
        IFS='|' read -ra cells <<< "$(roadmap_mark_pipes <<< "$text")"
        for cell in "${cells[@]}"; do
            cell="${cell#"${cell%%[![:space:]]*}"}"; cell="${cell%"${cell##*[![:space:]]}"}"
            [[ "$cell" == "#${ISSUE_NUM}" ]] || continue
            echo "  ⚠️  ${label}:${line_num}: #${ISSUE_NUM} is on a row of a table with no Issue and Status header; not marked" >&2
            break
        done
    done < <(roadmap_unread_table_lines "$roadmap" 2>/dev/null)
}

# Try checklist format: - [ ] Item description (#N)
# Match unchecked items containing #<N> and check them.
_try_checklist_format() {
    local roadmap="$1" label="$2"

    # Portable word boundary: #N followed by non-alphanumeric or end of line
    while IFS= read -r line_num; do
        local line
        line=$(sed -n "${line_num}p" "$roadmap")

        if [[ "$line" != *"- [ ]"* ]]; then
            if [[ "$line" == *"- [x]"* ]]; then
                FOUND_MATCH=true
                echo "  ${label}: #${ISSUE_NUM} already checked" >&2
            fi
            continue
        fi

        FOUND_MATCH=true
        echo "  ${label}: #${ISSUE_NUM} — checking item" >&2
        if [[ "$DRY_RUN" == false ]]; then
            sed "${line_num}s/- \[ \]/- [x]/" "$roadmap" > "${roadmap}.tmp" && mv "${roadmap}.tmp" "$roadmap"
            if sed -n "${line_num}p" "$roadmap" | grep -q "\- \[x\]"; then
                echo "$roadmap"
            else
                echo "  ⚠️  ${label}: replacement did not take effect" >&2
            fi
        fi
    done < <(grep -nE "#${ISSUE_NUM}([^[:alnum:]_]|$)" "$roadmap" 2>/dev/null | cut -d: -f1)
}

# --- Which files: the project's roadmap setting, else the candidates ---
# The shared list (project_document_candidates), walked last to first:
# every candidate that exists is processed, so the order only sets the
# order of the printed paths and which spelling the same-file guard keeps
# (the first), and both stay as they were before the list was shared.
# This script never blocks a merge, so without the registry helper it uses
# the same list as written here and says why.
ROADMAP_CANDIDATES=("ROADMAP.md" "docs/ROADMAP.md" "docs/roadmap.md")
# The candidate the lookup chose (it has warned about that one already).
LOOKUP_FALLBACK=""
REGISTRY_HELPER="$SCRIPT_DIR/_project_registry.sh"
# shellcheck source=_project_registry.sh
if [[ -f "$REGISTRY_HELPER" ]] && source "$REGISTRY_HELPER" 2>/dev/null \
        && declare -F project_document_query >/dev/null; then
    mapfile -t _shared < <(project_document_candidates roadmap)
    ROADMAP_CANDIDATES=()
    for ((_i = ${#_shared[@]} - 1; _i >= 0; _i--)); do ROADMAP_CANDIDATES+=("${_shared[_i]}"); done
    _ws="$(registry_main_checkout "$SCRIPT_DIR/../..")"
    # A writer: when whether the key is set cannot be told, it does nothing
    # (return 3); another key's bad line leaves a warning and the key's own
    # line, else the candidates; an unusable roadmap key stops here.
    PROJECT_DOC_STRICT=1 project_document_query project_document_for_dir "$_ws" "$ROOT_DIR" roadmap
    if [[ $PROJECT_DOC_RC -eq 0 && "$PROJECT_DOC_LINE" == none ]]; then
        echo "  This project keeps no roadmap (roadmap=none in its settings); nothing to update for #${ISSUE_NUM}" >&2
        exit 0
    elif [[ $PROJECT_DOC_RC -eq 0 && "$PROJECT_DOC_LINE" == "set "* ]]; then
        ROADMAP_CANDIDATES=("${PROJECT_DOC_LINE#set }")
    elif [[ $PROJECT_DOC_RC -eq 1 && "$PROJECT_DOC_LINE" == "set "* ]]; then
        # The setting names a file that does not exist: say so rather than
        # tick a candidate the project did not choose.
        echo "  ⚠️  roadmap=${PROJECT_DOC_LINE#set } names a file not in $ROOT_DIR; nothing updated for #${ISSUE_NUM}" >&2
        exit 0
    elif [[ $PROJECT_DOC_RC -eq 3 ]]; then
        echo "  ⚠️  which file is the roadmap cannot be told: ${PROJECT_DOC_WHY:-unknown error}; nothing updated for #${ISSUE_NUM}" >&2
        exit 0
    elif [[ $PROJECT_DOC_RC -ne 0 && $PROJECT_DOC_RC -ne 1 ]]; then
        echo "  ⚠️  the roadmap setting cannot be used (${PROJECT_DOC_WHY:-unknown error}); nothing updated for #${ISSUE_NUM}" >&2
        exit 0
    elif [[ "$PROJECT_DOC_LINE" == "fallback "* ]]; then
        LOOKUP_FALLBACK="${PROJECT_DOC_LINE#fallback }"
    fi
else
    echo "  ⚠️  _project_registry.sh could not be loaded next to update_roadmap.sh; using the candidate roadmap files" >&2
fi

# The fixed candidates, whatever the setting chose: a link edited through
# must lead to one of them.
ROADMAP_CANDIDATES_ALL=("ROADMAP.md" "docs/ROADMAP.md" "docs/roadmap.md")

# --- Discover and process roadmap files ---
# Check every chosen location; try both formats against each file.
PROCESSED_ROADMAPS=()
for rel_path in "${ROADMAP_CANDIDATES[@]}"; do
    roadmap="$ROOT_DIR/$rel_path"
    [[ -f "$roadmap" ]] || continue
    # Use the stored name: on a case-insensitive filesystem the
    # docs/ROADMAP.md probe also opens a stored docs/roadmap.md; reporting
    # (stdout feeds merge_pr.sh's git add) and the write-back (mv of a temp
    # file onto the path) must use the name the file really has.
    rel_path="$(real_case_relpath "$ROOT_DIR" "$rel_path")"
    roadmap="$ROOT_DIR/$rel_path"
    # A candidate that is a symbolic link: edit the file it leads to when
    # that is one of the fixed roadmap paths inside --root (the candidates,
    # which the merge gate counts as bookkeeping), so the link stays a link.
    # Any other target is edited as before (the copy replaces the link, the
    # target is untouched): reporting the target would hand merge_pr.sh a
    # path the bookkeeping list does not name. One that leads outside gets a
    # warning unless the lookup gave one. (Messages wait for the same-file
    # guard below, so a link to a file already processed says nothing.)
    _link_note=""
    if [[ -L "$roadmap" ]]; then
        _root_abs="$(cd "$ROOT_DIR" && pwd -P)"
        _real="$(readlink -f -- "$roadmap" 2>/dev/null)" || _real=""
        _fixed=false
        for _c in "${ROADMAP_CANDIDATES_ALL[@]}"; do
            [[ -n "$_real" && "$_real" == "$_root_abs/$_c" ]] && _fixed=true
        done
        if $_fixed; then
            roadmap="$_real"
            _link_note="  ${rel_path} is a link: editing ${_real#"$_root_abs"/} through it"
            rel_path="${_real#"$_root_abs"/}"
        elif [[ -n "$_real" && "$_real" == "$_root_abs/"* ]]; then
            _link_note="  ${rel_path} is a link to ${_real#"$_root_abs"/}, not a fixed roadmap path; edited as before: the edited copy replaces the link"
        elif [[ "$rel_path" != "$LOOKUP_FALLBACK" ]]; then
            _link_note="  ⚠️  ${rel_path} leads outside $ROOT_DIR (${_real:-unresolved}); edited as before: the edited copy replaces the link"
        fi
    fi
    # On a case-insensitive filesystem docs/ROADMAP.md and docs/roadmap.md
    # are one file — process it once.
    already=false
    for seen in "${PROCESSED_ROADMAPS[@]+"${PROCESSED_ROADMAPS[@]}"}"; do
        [[ "$roadmap" -ef "$seen" ]] && { already=true; break; }
    done
    $already && continue
    PROCESSED_ROADMAPS+=("$roadmap")
    [[ -z "$_link_note" ]] || echo "$_link_note" >&2

    _try_table_format "$roadmap" "$rel_path"
    _try_checklist_format "$roadmap" "$rel_path"
done

# --- Report ---
if [[ "$FOUND_MATCH" == false ]]; then
    echo "  No roadmap entries found for #${ISSUE_NUM}" >&2
fi
