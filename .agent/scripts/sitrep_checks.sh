#!/usr/bin/env bash
# .agent/scripts/sitrep_checks.sh
# Summary: Run the checks named in a roadmap's ## Direction section and print one TAB-separated row per line
#
# Run the checks named in a roadmap's `## Direction` section and print one
# row per line (issue #386). Read-only. The sit-rep skill formats this
# output; it decides nothing itself.
#
# Usage: sitrep_checks.sh [--root <dir>] [--roadmap <file>] [--summary] [--no-follow]
#        sitrep_checks.sh [--root <dir>] [--roadmap <file>] --list-pointers
#        sitrep_checks.sh [--root <dir>] [--roadmap <file>] --list-paths
#        sitrep_checks.sh --summary-from <rows-file>
#        sitrep_checks.sh --next-steps-from <rows-file>
#   --root     the roadmap's repository root (default: this script's own
#              checkout, resolved through symlinks, so a run through the
#              repo-root `scripts/` link finds it). Relative paths in checks
#              resolve against it, and gh-issue takes its repo from its
#              `origin` remote.
#   --roadmap  default: the root's roadmap as project_document_path
#              (_project_registry.sh) gives it -- the file the project's
#              `roadmap` setting names, else the first of docs/roadmap.md,
#              docs/ROADMAP.md and ROADMAP.md that exists (issue #551); a
#              root that is not a registered project's (the workspace)
#              reads the candidates. A setting of `none` gives the section
#              row `(roadmap not found: <root> keeps no roadmap
#              (roadmap=none))`; a roadmap key that is itself unusable
#              (set twice, an invalid value, a symbolic link), or a file
#              that resolves outside the root, gives `(roadmap not readable:
#              <reason>)` (control characters in the reason made blanks). A
#              registry or settings file that cannot be read for another
#              reason gives a warning on stderr and the candidates. With
#              nothing found the path shown is the set file, else
#              <root>/docs/roadmap.md
#   --summary  print one line instead of rows:
#                lines <true>/<total> deferrals <true>/<total>
#              (a deferral whose check is true is due), and, when the
#              section is written as paths, ` paths ...` after it (see
#              Paths below). The sit-rep stores this line in its run
#              record.
#   --summary-from <rows-file>
#              the same line, counted from rows saved by an earlier run; no
#              roadmap is read and no check runs. The sit-rep runs the checks
#              once, saves the rows, and takes both the summary it shows and
#              the one it records from them. Exit 2, with a message and no
#              summary, for an empty argument, an unreadable or empty file,
#              or a line that is not a whole row (five TAB-separated fields,
#              a known kind and result word, a date): a cut-off or failed
#              run is never counted. Blank lines are skipped. Exit 3, with
#              a message and no summary, when the rows say the roadmap was
#              not read (`(roadmap not found: ...)` or `(roadmap not
#              readable: ...)`): no Direction line was looked at, so there
#              is no 0/0 to record. A roadmap that was read and has no
#              section or no rows still counts, as 0/0. `--summary` exits
#              3 the same way. Only `line` and `deferral` rows count: a
#              part's rows (below) never enter the root's totals. A rows
#              file saved before path rows existed is read as it was.
#   --no-follow
#              read the root's roadmap only: no `Sub-roadmap | Root` table
#              is followed and no `part` row is printed. The pointer table
#              is then ignored like any other table, so a section that
#              holds only pointers gives the `(no Line or Deferral table)`
#              section row. `--summary` never follows (it counts the
#              root's rows only).
#   --list-pointers
#              run no check and print no row: one line per pointer that
#              passes every rule of a `part` row except what the
#              sub-roadmap's own Direction section holds (that file is
#              not read), as the sub-roadmap's resolved path relative to
#              the root, in order. Nothing for a roadmap that is missing
#              or unreadable or has no valid pointer. Exit 0.
#              check_design_anchors.sh reads the pointer table through
#              this, so both scripts share one parser and one set of
#              validity rules.
#   --list-paths
#              run no check, follow no pointer and print no row: one
#              TAB-separated line per group the rows would hold (Paths
#              below), in roadmap order,
#                group<TAB><name><TAB><first sentence>
#              the name as its `path` row gives it, the first sentence of
#              its opening paragraph after the bold name (up to a period
#              followed by white space or the end, or a period and a
#              closing `"` followed by either; empty for `no path`); then
#                acceptance<TAB><name><TAB><text>
#              when the section has an `**Acceptance case.**` paragraph
#              (the first one, opened by the same rules as a path's, so
#              never one in a fence or continuing other text): the group
#              it sits under, the nearest path or Across paragraph above
#              it (empty with none above it, or with no path paragraph in
#              the section), and the paragraph's text after the bold,
#              joined into one line. No `group` line for a section with
#              no path paragraph, and nothing for a roadmap that is
#              missing or unreadable, a `roadmap` setting of `none`, or one
#              that cannot be read (--roadmap above). Exit 0. The sit-rep reads the paths
#              and the acceptance case through this, so it reads them by
#              the checker's rules, never its own.
#   --next-steps-from <rows-file>
#              the next step of the root and of each part, from rows saved
#              by an earlier run (no roadmap is read, no check runs, so it
#              agrees with the rows shown). One TAB-separated line each:
#                (root)<TAB><item><TAB><result>   the first `line` row
#                                                 whose result is not true
#                (root)<TAB>none open             when every one is true
#              (with path rows, one line per group in place of `(root)`;
#              see Paths below), then, for each `part` row whose result is `true` (a followed
#              sub-roadmap), in order, the same with the sub-roadmap path
#              in place of `(root)`, from that part's `subline` rows (item
#              without the path prefix). Parts that were not followed have
#              no line here; their `part` row says why. Same exits as
#              `--summary-from` (2 for a rows file it cannot use, 3 when the
#              root's roadmap was not read).
#
# Sub-roadmaps (issue #488, ADR-0022). A part of the root may carry its own
# roadmap. The root's Direction section points at it with a third table:
#   | Sub-roadmap | Root |
#   | `parts/example/docs/roadmap.md` | `parts/example` |
#   | `docs/manifest/roadmap.md` | . |
# Cell 1 is the sub-roadmap file, cell 2 the directory its checks' paths
# are relative to (what --root gets for it); both are relative to this
# root, backticks optional, and an empty Root cell is `.`. Each valid
# pointer is followed one level: the sub-roadmap's Direction section is
# read with the same rules, under --root <root>/<Root>, and its rows are
# printed after the root's. One level is what this checker follows, not a
# limit of the rule (ADR-0022 puts none on levels of planning and design).
# A sub-roadmap's own Paths paragraphs are not read here (they are prose).
# Row kinds for parts:
#   part         one per pointer row; item = the Sub-roadmap cell as
#                written (unwrapped), check = what happened. Results:
#                  true          followed (check `read`)
#                  unknown       the target exists but cannot be read,
#                                or a directory on the way cannot be
#                                entered
#                  unchecked     a broken pointer, never fatal to the
#                                root's rows: an empty cell, extra cells,
#                                an absolute or `..` path, a path or
#                                Root outside the root, a missing target
#                                or Root, a file outside its Root, a
#                                target or Root in another git repository
#                                (a nested repository or a submodule,
#                                ADR-0022: not supported), the
#                                root's own roadmap, a sub-roadmap
#                                already followed (a cycle or a repeat),
#                                or a sub-roadmap with nothing to check
#                                (no Direction section, no Line or
#                                Deferral table, no rows; a nested
#                                pointer table is not a Line or Deferral
#                                table, so a sub-roadmap holding only
#                                one is unchecked too)
#                  not-followed  a pointer table inside a sub-roadmap
#                                (check `nested pointer`); item is
#                                `<sub-roadmap>: <cell 1>`. Not a
#                                problem: the checker follows one level.
#   subline, subdeferral, subformat
#                the sub-roadmap's `line`, `deferral` and `format` rows;
#                item = `<sub-roadmap>: <item>`, so a report names a
#                part's lines by the part's path.
# A bare `gh-issue N` in a sub-roadmap takes its repository from the
# Root's `origin`, as --root does for the root.
#
# Paths (issue #563). The root's Direction section may be written as paths,
# each a paragraph with its lines in a table under it. Rows are read in
# order, and
# a path row governs the line rows up to the next path row
# (a part's rows go by their item's `<sub-roadmap>: ` prefix instead).
# A table belongs to the nearest path or Across paragraph above it:
#   - A paragraph opens a path when its first line starts at column 0 with
#     a bold span whose text starts `Path <n>` (`**Path 1, Name.** ...`;
#     `**Paths.**` is not one), and the paragraph is not the continuation
#     of other text: the line before is blank, a table, a heading, a fence,
#     a thematic break or the section's start, never paragraph or list
#     text. A bold span wrapped over several lines is joined first, up to
#     its closing `**`. The path's name is the bold text, white space
#     collapsed, with a trailing `.` or `,` dropped (`Path 1, Name`).
#   - A paragraph opening with a bold `Across the paths` opens the group
#     `Across the paths` in the same way.
#   - Any other paragraph, list or table (the acceptance case, Format, a
#     deferral table) opens nothing: a Line table after it belongs to the
#     group above it.
#   - Line rows above the first path or Across paragraph are a group of
#     their own, `no path`.
#   - What would open a group but cannot be read as one is a `format` row,
#     `unchecked`, never a silent drop or a guess: a bold `Path <n>` or
#     `Across the paths` span at a paragraph's start that never closes
#     (the paragraph opens no group); bold text that goes on after
#     `Across the paths` (the group is still `Across the paths`); a path
#     number used twice, or a second Across paragraph (both are read, the
#     row follows the second; the summary's two `P<n>` or `across` counts
#     are not told apart). The Across ones only beside a path: a section
#     with no path paragraph gets none of these rows for Across.
# Only `line` rows are counted for a group; deferral, format and part rows
# keep their places and belong to none. A section with no path paragraph
# has no groups at all, whatever else it holds (an Across paragraph alone
# opens none), and its rows are exactly as before paths were read. A
# sub-roadmap's own path paragraphs are not read (they are prose).
# With groups, one row ahead of each group's rows:
#   path   item = the group's name. Results:
#            true       check `lines` (a path, or `no path`) or `group`
#                       (Across): line rows came under it
#            unchecked  check `no lines (no design yet)` (a path) or
#                       `no lines` (Across): no line row came under it
# Path rows never count as table rows (a section of paths with empty
# tables still gives `(no rows in the Line or Deferral tables)`), are not
# printed under --list-pointers, and enter neither total of --summary.
# With groups, --summary and --summary-from append to the line
#   ` paths <label> <true>/<total> ...`, one per group in roadmap order
# (`<label> none` for a group with no lines), the label `P<n>` for
# `Path <n>`, `across` for Across, `nopath` for `no path`; the part before
# ` paths` is unchanged. --next-steps-from prints one line per group in
# place of `(root)`, by the group's name:
#   <name><TAB><item><TAB><result>   its first line row not true
#   <name><TAB>none open             every one true
#   <name><TAB><its path row's check> no line row under it
# A `gh-issue N closed` line whose fact is true while its issue stays open
# reads `false` here; the roadmap uses another check kind for such a line
# (or an empty cell), the checker does not guess.
#
# What is read: only the `## Direction` section (up to the next level-1 or
# level-2 heading: `#` or `##` with up to 3 spaces of indent, or a setext
# `===`/`---` underline under paragraph text; `###` stays inside), outside
# fenced code. Fences are tracked from
# the top of the file, so a fenced `## Direction` example is not the
# section. A fence opens with 3+ backticks or tildes (up to 3 spaces of
# indent; after backticks, no further backtick on the line, as in
# CommonMark) and closes with a run of the same character at least as long
# and nothing after it. Tables are picked by header:
#   | Line | Check |               -> rows of kind `line`
#   | Deferral | Revisit check |   -> rows of kind `deferral`
#   | Sub-roadmap | Root |         -> pointers (see Sub-roadmaps above)
# Any other table in the section is ignored. Cells split on `|` as GFM
# does: `\|` is a literal pipe in the cell (and in the check), and no other
# backslash is special. A row with more than two cells is `unchecked`, with
# every cell after the first shown in <check>. A checklist item (`- [ ]`,
# `- [x]`) in the section prints a `format` row, `unchecked`, so the misuse
# is visible (update_roadmap.sh would tick it on merge). So does a row
# below the delimiter row with only empty cells, dashes or colons
# (`|  |  |`, `| - | |`): item `(empty row in the Line table: <row>)`.
#
# Output: one TAB-separated row per item:
#   <kind>  <item>  <result>  <check>  <date>
# Kinds: line, deferral, format, section, path (Paths above), and a part's
# kinds (Sub-roadmaps above). <check> is the cell text, or `none` when the cell is empty. `section` rows,
# result `unchecked`, say why there is nothing to check: the item is
# `(roadmap not found: <path>)`, `(no Direction section)`, `(no Line or
# Deferral table)` for a section that has none of the three tables (an
# empty section included), or `(no rows in the Line or Deferral tables)`
# for tables with a header and nothing under it (a followed pointer row
# counts as a row: a root whose section only points at parts has no section
# row, except under --no-follow). A roadmap that exists but cannot be read
# (no permission, not a regular file, under a directory that cannot be
# entered) gives `(roadmap not readable: <path>)`, result `unknown`, never
# a "no Direction section". Every run prints at least one row. Rows
# are printed only at the end, so a run that is interrupted prints none and
# exits non-zero (128 + the signal). Exit 0 when the rows were printed; 1
# when they could not be written; 2 on usage; 3 under `--summary` (and
# `--summary-from`) when the roadmap was not read.
#
# Check grammar (a cell may join several checks with ` ; `; a check may be
# wrapped in backticks, and so may a whole cell, which is unwrapped before
# it is split). Each check is split into words with `read -ra`
# under `set -f`: nothing is globbed, nothing is eval'd.
#   file-exists <relpath>
#   file-contains <relpath> <fixed string>   (the rest of the check;
#                                              grep -qF; a missing file is
#                                              false)
#   adr-status <relpath> <word>              (the first non-blank line after
#                                              the file's first `## Status`
#                                              heading outside fenced code
#                                              starts with <word>, bold or
#                                              not, any case; <word> is
#                                              letters only; a missing file
#                                              is false, no Status heading
#                                              is unknown)
#   gh-issue <N> <open|closed>               (repo from <root>'s origin)
#   gh-issue <owner/repo>#<N> <open|closed>
#   script <form>, where <form> is exactly one of
#       adapter --project <name> validate     (<name>: [A-Za-z0-9._-]+, and
#                                              registered on this machine)
#       user_tier_install.sh --check
#       user_tier_install.sh --check --require
#       check_design_anchors.sh
#     run from this script's own .agent/scripts directory (tests point
#     SITREP_SCRIPTS_DIR at a sandbox copy), with the cwd at that checkout's
#     root. A project root's .agent/scripts is never consulted.
# A path is tested as written: a trailing `/` names a directory, so
# `file-exists f.txt/` is false for a regular file f.txt.
# Anything else is `unchecked`: an absolute path or one containing `..`, a
# path that resolves (through a symlink) outside the root, an unknown kind,
# any other script form, malformed gh-issue arguments (an owner/repo slug
# must start with a letter or digit, a repo name may start with `.` or `_`),
# a bare `#N`, an empty cell.
#
# Results: true (exit 0) / false (exit 1) / unknown (could not run: gh or
# the script missing or failing, an exit above 1, grep error, timeout, no
# timeout command, an unregistered adapter name, a malformed registry, a
# directory on the path that cannot be entered) /
# unchecked (no check) / partial (a mixed cell). Several checks combine:
# any unknown -> unknown; else all unchecked -> unchecked; else any
# unchecked -> partial; else all true -> true, all false -> false, mixed ->
# partial. The five words are a trial.
#
# `script user_tier_install.sh --check` exits 1 both on drift and when it
# cannot check (a settings.json that is not valid JSON), so that case reads
# `false`, not `unknown`; its message is on stderr, which is not read here.
#
# External calls and file reads run under `timeout` ($SITREP_TIMEOUT
# seconds, default 60), with SIGKILL $SITREP_KILL_AFTER seconds later
# (default 5) for a check that ignores TERM. They never read this script's
# stdin, which is the roadmap while it is being read.
#
# ADR-0010 departure: gh-issue reads the state with `gh -R <repo> issue
# view` directly, not issue_lookup. A git-bug cache hit is not refreshed, so
# it is not "checked this run"; a gh failure gives `unknown`, never a stale
# answer.

set -uo pipefail
set -f

# -P: through the repo-root `scripts/` symlink, a logical path's `../..`
# would be the checkout's parent.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPTS_DIR="${SITREP_SCRIPTS_DIR:-$SCRIPT_DIR}"
TIMEOUT_SECS="${SITREP_TIMEOUT:-60}"
KILL_AFTER="${SITREP_KILL_AFTER:-5}"

# shellcheck source=_issue_helpers.sh
source "$SCRIPT_DIR/_issue_helpers.sh"
REGISTRY_OK=true
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh" 2>/dev/null || REGISTRY_OK=false

usage() {
    echo "usage: sitrep_checks.sh [--root <dir>] [--roadmap <file>] [--summary] [--no-follow]" >&2
    echo "       sitrep_checks.sh [--root <dir>] [--roadmap <file>] --list-pointers" >&2
    echo "       sitrep_checks.sh [--root <dir>] [--roadmap <file>] --list-paths" >&2
    echo "       sitrep_checks.sh --summary-from <rows-file>" >&2
    echo "       sitrep_checks.sh --next-steps-from <rows-file>" >&2
    exit 2
}

ROOT=""
ROADMAP=""
SUMMARY=false
SUMMARY_FROM=""
NEXT_FROM=false
LIST_POINTERS=false
LIST_PATHS=false
FOLLOW=true
while [ $# -gt 0 ]; do
    case "$1" in
        --root) [ $# -ge 2 ] || usage; ROOT="$2"; shift 2 ;;
        --roadmap) [ $# -ge 2 ] || usage; ROADMAP="$2"; shift 2 ;;
        --summary) SUMMARY=true; shift ;;
        --no-follow) FOLLOW=false; shift ;;
        --list-pointers) LIST_POINTERS=true; shift ;;
        --list-paths) LIST_PATHS=true; shift ;;
        --summary-from|--next-steps-from)
            [ $# -ge 2 ] || usage
            [ -z "$SUMMARY_FROM" ] || usage
            [ -n "$2" ] || { echo "$1 needs a rows file; got an empty argument" >&2; exit 2; }
            [ "$1" = --summary-from ] || NEXT_FROM=true
            SUMMARY_FROM="$2"; shift 2 ;;
        -h|--help) usage ;;
        *) echo "unknown argument: $1" >&2; usage ;;
    esac
done
if [ "$LIST_POINTERS" = true ]; then
    [ -z "$SUMMARY_FROM" ] && [ "$SUMMARY" = false ] && [ "$FOLLOW" = true ] && [ "$LIST_PATHS" = false ] || usage
fi
if [ "$LIST_PATHS" = true ]; then
    [ -z "$SUMMARY_FROM" ] && [ "$SUMMARY" = false ] || usage
    FOLLOW=false
fi

# fields <row>: sets F_K, F_I, F_R, F_C to its kind, item, result and
# check (an item may be empty, so the row is not split with read, which
# joins TABs).
fields() {
    local r="$1"
    F_K="${r%%$'\t'*}"; r="${r#*$'\t'}"
    F_I="${r%%$'\t'*}"; r="${r#*$'\t'}"
    F_R="${r%%$'\t'*}"; r="${r#*$'\t'}"
    F_C="${r%%$'\t'*}"
}

# group_label <name>: a group's label in the summary (Paths in the header).
group_label() {
    if [[ "$1" =~ ^Path[[:space:]]+([0-9]+) ]]; then
        printf 'P%s' "${BASH_REMATCH[1]}"
    elif [ "$1" = "no path" ]; then
        printf 'nopath'
    else
        printf 'across'
    fi
}

# summarize: the summary line of the rows in ROWS.
summarize() {
    local r lt=0 ln=0 dt=0 dn=0 g=-1 i out
    local -a gl=() gt=() gn=()
    for r in "${ROWS[@]}"; do
        fields "$r"
        case "$F_K" in
            line)
                ln=$((ln + 1)); [ "$F_R" = true ] && lt=$((lt + 1))
                if [ "$g" -ge 0 ]; then
                    gn[g]=$((gn[g] + 1)); [ "$F_R" = true ] && gt[g]=$((gt[g] + 1))
                fi ;;
            deferral) dn=$((dn + 1)); [ "$F_R" = true ] && dt=$((dt + 1)) ;;
            path) g=$((g + 1)); gl[g]="$(group_label "$F_I")"; gt[g]=0; gn[g]=0 ;;
        esac
    done
    out="lines $lt/$ln deferrals $dt/$dn"
    if [ "$g" -ge 0 ]; then
        out+=" paths"
        for ((i = 0; i <= g; i++)); do
            if [ "${gn[i]}" -eq 0 ]; then out+=" ${gl[i]} none"; else out+=" ${gl[i]} ${gt[i]}/${gn[i]}"; fi
        done
    fi
    echo "$out"
}

# next_steps: the --next-steps-from lines for the rows in ROWS.
next_steps() {
    local r p first="" fres="" found g=-1 i
    local -a parts=() gname=() gfirst=() gres=() gn=() gcheck=()
    for r in "${ROWS[@]}"; do
        fields "$r"
        if [ "$F_K" = path ]; then
            g=$((g + 1)); gname[g]="$F_I"; gcheck[g]="$F_C"; gn[g]=0; gfirst[g]=""; gres[g]=""
            continue
        fi
        # fres, not the item, marks "chosen": an item (the Line cell) may be
        # empty, and a result never is.
        if [ "$F_K" = line ] && [ "$F_R" != true ] && [ -z "$fres" ]; then
            first="$F_I"; fres="$F_R"
        fi
        if [ "$F_K" = line ] && [ "$g" -ge 0 ]; then
            gn[g]=$((gn[g] + 1))
            if [ "$F_R" != true ] && [ -z "${gres[g]}" ]; then gfirst[g]="$F_I"; gres[g]="$F_R"; fi
        fi
        [ "$F_K" = part ] && [ "$F_R" = true ] && parts+=("$F_I")
    done
    if [ "$g" -ge 0 ]; then
        for ((i = 0; i <= g; i++)); do
            if [ -n "${gres[i]}" ]; then
                printf '%s\t%s\t%s\n' "${gname[i]}" "${gfirst[i]}" "${gres[i]}"
            elif [ "${gn[i]}" -gt 0 ]; then
                printf '%s\tnone open\n' "${gname[i]}"
            else
                printf '%s\t%s\n' "${gname[i]}" "${gcheck[i]}"
            fi
        done
    elif [ -n "$fres" ]; then
        printf '(root)\t%s\t%s\n' "$first" "$fres"
    else
        printf '(root)\tnone open\n'
    fi
    for p in ${parts[@]+"${parts[@]}"}; do
        found=false
        for r in "${ROWS[@]}"; do
            fields "$r"
            [ "$F_K" = subline ] && [[ "$F_I" == "$p: "* ]] && [ "$F_R" != true ] || continue
            printf '%s\t%s\t%s\n' "$p" "${F_I#"$p: "}" "$F_R"
            found=true
            break
        done
        [ "$found" = true ] || printf '%s\tnone open\n' "$p"
    done
}

ROWS=()
if [ -n "$SUMMARY_FROM" ]; then
    [ -f "$SUMMARY_FROM" ] && [ -r "$SUMMARY_FROM" ] || { echo "rows file not readable: $SUMMARY_FROM" >&2; exit 2; }
    ROW_RE=$'^(line|deferral|format|section|path|part|subline|subdeferral|subformat)\t[^\t]*\t(true|false|unknown|unchecked|partial|not-followed)\t[^\t]+\t[0-9]{4}-[0-9]{2}-[0-9]{2}$'
    n=0
    not_read=""
    while IFS= read -r r || [ -n "$r" ]; do
        n=$((n + 1))
        [ -n "$r" ] || continue
        [[ "$r" =~ $ROW_RE ]] || { echo "rows file line $n is not a whole row: $SUMMARY_FROM" >&2; exit 2; }
        case "$r" in
            section$'\t(roadmap not found: '* | section$'\t(roadmap not readable: '*)
                not_read="${r#section$'\t'}"; not_read="${not_read%%$'\t'*}" ;;
        esac
        ROWS+=("$r")
    done < "$SUMMARY_FROM"
    [ "${#ROWS[@]}" -gt 0 ] || { echo "rows file has no rows: $SUMMARY_FROM" >&2; exit 2; }
    [ -z "$not_read" ] || { echo "the roadmap was not read $not_read; nothing to count" >&2; exit 3; }
    if [ "$NEXT_FROM" = true ]; then next_steps; else summarize; fi
    exit 0
fi

[ -n "$ROOT" ] || ROOT="$SCRIPT_DIR/../.."
ROOT="$(cd "$ROOT" 2>/dev/null && pwd -P)" || { echo "root not found" >&2; exit 2; }
# The default roadmap (header, --roadmap): through the one document lookup.
ROADMAP_NOTE=""   # "none: <why>" or "error: <why>" when the lookup says so
if [ -z "$ROADMAP" ]; then
    ROADMAP="$ROOT/docs/roadmap.md"
    if [ "$REGISTRY_OK" = true ]; then
        _ws="$(registry_main_checkout "$SCRIPT_DIR/../..")"
        # A registry or settings file that cannot be read for a reason
        # outside the roadmap key: a warning on stderr, the candidates.
        project_document_query project_document_for_dir "$_ws" "$ROOT" roadmap
        if [ "$PROJECT_DOC_RC" -eq 0 ] && [ "$PROJECT_DOC_LINE" = none ]; then
            ROADMAP_NOTE="none: $ROOT keeps no roadmap (roadmap=none)"
        elif [ "$PROJECT_DOC_RC" -eq 0 ] || { [ "$PROJECT_DOC_RC" -eq 1 ] && [ -n "$PROJECT_DOC_LINE" ]; }; then
            # Found, or a set file that is missing: the file the setting names.
            ROADMAP="$ROOT/${PROJECT_DOC_LINE#* }"
        elif [ "$PROJECT_DOC_RC" -ne 1 ]; then
            ROADMAP_NOTE="error: ${PROJECT_DOC_WHY:-the roadmap setting cannot be read}"
        fi
        unset _ws
    fi
fi
TODAY="$(date +%Y-%m-%d)"

TIMEOUT_BIN=""
if command -v timeout >/dev/null 2>&1; then
    TIMEOUT_BIN=timeout
elif command -v gtimeout >/dev/null 2>&1; then
    TIMEOUT_BIN=gtimeout
fi

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

# A relative path inside the root: no leading /, no `..` anywhere.
safe_rel() {
    [ -n "$1" ] && [[ "$1" != /* ]] && [[ "$1" != *..* ]]
}

# in_root <relpath>: sets RESOLVED to <root>/<relpath> with every symlink on
# the way resolved. Returns 0 when that is inside the root (a dangling final
# link included; it then does not exist), 1 when it leaves the root, 2 when
# the parent directory does not exist (nothing to look at), 3 when it cannot
# be told: a directory on the way that cannot be entered, or a link that
# could not be resolved.
in_root() {
    local p="$ROOT/$1" dir
    RESOLVED=""
    dir="$(cd -P -- "$(dirname -- "$p")" 2>/dev/null && pwd -P)" || { why_no_parent "$1"; return; }
    case "$dir" in "$ROOT"|"$ROOT"/*) ;; *) return 1 ;; esac
    RESOLVED="$dir/$(basename -- "$p")"
    if [ -L "$RESOLVED" ] && [ -e "$RESOLVED" ]; then
        command -v realpath >/dev/null 2>&1 || return 3
        RESOLVED="$(realpath -- "$RESOLVED" 2>/dev/null)" || return 3
        case "$RESOLVED" in "$ROOT"|"$ROOT"/*) ;; *) return 1 ;; esac
    fi
    # dirname and basename drop a trailing slash; put it back so the path
    # is tested as written: `f.txt/` names a directory, and a regular file
    # there does not exist.
    [[ "$1" != */ ]] || RESOLVED="$RESOLVED/"
    return 0
}

# why_no_parent <relpath>: the parent of <relpath> could not be entered.
# Walks down from the root: a component that is missing or not a directory
# means the path does not exist (2); a directory that cannot be entered
# means it cannot be told (3), since what is under it cannot be seen.
why_no_parent() {
    local cur="$ROOT" comp comps
    IFS=/ read -ra comps <<< "$(dirname -- "$1")"
    for comp in "${comps[@]}"; do
        [ -n "$comp" ] && [ "$comp" != . ] || continue
        cur="$cur/$comp"
        if [ -d "$cur" ]; then
            [ -x "$cur" ] || return 3
        else
            return 2
        fi
    done
    return 3
}

# check_path <relpath>: echoes nothing and returns 0 when the path is usable
# (RESOLVED set); otherwise echoes the result word for the check and
# returns 1.
check_path() {
    local rc=0
    safe_rel "$1" || { echo unchecked; return 1; }
    in_root "$1" || rc=$?
    case "$rc" in
        0) return 0 ;;
        1) echo unchecked ;;
        2) echo false ;;
        *) echo unknown ;;
    esac
    return 1
}

# Interruption. Each cell's checks run in a process substitution that the
# main loop reads with `read`, which a trapped signal interrupts at once
# (a foreground wait would hold the trap until the check ended, and
# `timeout` runs the check in its own process group, out of reach of a
# Ctrl-C). On INT or TERM the trap stops that reader, kills everything
# under it (the subshells, `timeout`, the check and its children, found
# with `pgrep -P`), then dies of the same signal: no rows, exit 128 + the
# signal. Without pgrep only the reader is killed and the check runs on
# until its timeout. A run started with INT ignored cannot trap it.
CHILD=""
kill_tree() {  # <pid>: stop it so it forks no more, kill what is under it, then it
    local c
    kill -STOP "$1" 2>/dev/null || return 0
    if command -v pgrep >/dev/null 2>&1; then
        for c in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$c"; done
    fi
    kill -KILL "$1" 2>/dev/null
}
on_signal() {  # <INT|TERM>
    trap '' INT TERM
    [ -z "$CHILD" ] || kill_tree "$CHILD"
    trap - INT TERM
    kill -s "$1" "$$"
}
trap 'on_signal INT' INT
trap 'on_signal TERM' TERM

# run_bounded <cmd...>: runs under the timeout, stdin from /dev/null;
# returns its exit code, or 125 when there is no timeout command.
run_bounded() {
    [ -n "$TIMEOUT_BIN" ] || return 125
    "$TIMEOUT_BIN" -k "$KILL_AFTER" "$TIMEOUT_SECS" "$@" </dev/null
}

exit_to_result() {
    case "$1" in
        0) echo true ;;
        1) echo false ;;
        *) echo unknown ;;
    esac
}

check_gh_issue() {  # <ref> <state>
    local ref="$1" want="${2,,}" slug n url out rc=0
    [[ "$want" == open || "$want" == closed ]] || { echo unchecked; return; }
    if [[ "$ref" =~ ^[0-9]+$ ]]; then
        n="$ref"
        url="$(git -C "$ROOT" remote get-url origin 2>/dev/null)" || { echo unknown; return; }
        slug="$(extract_gh_slug "$url")"
        [ -n "$slug" ] || { echo unknown; return; }
    elif [[ "$ref" =~ ^([A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*)#([0-9]+)$ ]]; then
        slug="${BASH_REMATCH[1]}"
        n="${BASH_REMATCH[2]}"
    else
        echo unchecked; return
    fi
    command -v gh >/dev/null 2>&1 || { echo unknown; return; }
    out="$(run_bounded gh -R "$slug" issue view "$n" --json state --jq .state 2>/dev/null)" || rc=$?
    [ "$rc" -eq 0 ] || { echo unknown; return; }
    out="$(trim "${out,,}")"
    if [ "$out" = "$want" ]; then
        echo true
    elif [[ "$out" == open || "$out" == closed ]]; then
        echo false
    else
        echo unknown
    fi
}

check_script() {  # <words...> (after the `script` kind word)
    local runner_root rc=0 name="${1:-}"
    case "$#:$*" in
        "4:adapter --project "*" validate")
            [[ "$2" == --project && "$4" == validate && "$3" =~ ^[A-Za-z0-9._-]+$ ]] || { echo unchecked; return; }
            ;;
        "2:user_tier_install.sh --check" | "3:user_tier_install.sh --check --require" | "1:check_design_anchors.sh") ;;
        *) echo unchecked; return ;;
    esac
    runner_root="$(cd "$SCRIPTS_DIR/../.." 2>/dev/null && pwd)" || { echo unknown; return; }
    [ -x "$SCRIPTS_DIR/$name" ] || { echo unknown; return; }
    if [ "$name" = adapter ]; then
        # Look the name up first: the adapter exits 1 for an unregistered
        # name or a malformed registry too, which must not read as false.
        [ "$REGISTRY_OK" = true ] || { echo unknown; return; }
        registry_lookup "$runner_root" "$3" >/dev/null 2>&1 || { echo unknown; return; }
    fi
    (cd "$runner_root" && run_bounded "$SCRIPTS_DIR/$name" "${@:2}") >/dev/null 2>&1 </dev/null || rc=$?
    exit_to_result "$rc"
}

check_adr_status() {  # <relpath> <word>
    local path="$1" want="${2,,}" line word rc=0 out
    [[ "$want" =~ ^[a-z]+$ ]] || { echo unchecked; return; }
    check_path "$path" || return
    [ -e "$RESOLVED" ] || { echo false; return; }
    # Fences as in the roadmap reader; CRs dropped first.
    out="$(run_bounded awk '
        { sub(/\r$/, "") }
        {
            l = $0; sub(/^ ? ? ?/, "", l)
            if (match(l, /^(```+|~~~+)/)) {
                run = substr(l, 1, RLENGTH); rest = substr(l, RLENGTH + 1)
                if (!fence) {
                    if (substr(run, 1, 1) != "`" || index(rest, "`") == 0) {
                        fence = substr(run, 1, 1); flen = length(run); next
                    }
                } else {
                    if (substr(run, 1, 1) == fence && length(run) >= flen && rest ~ /^[ \t]*$/) fence = ""
                    next
                }
            }
            if (fence) next
        }
        f && NF { print; found = 1; exit }
        /^##[[:space:]]+Status[[:space:]]*$/ { f = 1 }
        END { if (!found) exit 3 }' "$RESOLVED" 2>/dev/null)" || rc=$?
    [ "$rc" -eq 0 ] || { echo unknown; return; }
    line="$(trim "$out")"
    line="${line#"${line%%[!*_]*}"}"
    [[ "$line" =~ ^([A-Za-z]+) ]] || { echo unknown; return; }
    word="${BASH_REMATCH[1],,}"
    if [ "$word" = "$want" ]; then echo true; else echo false; fi
}

check_one() {  # <single check text>
    local c="$1" words kind path rest rc=0
    c="$(trim "$c")"
    if [[ "$c" == \`*\` ]] && [ "${#c}" -ge 2 ]; then
        c="${c:1:${#c}-2}"
        c="$(trim "$c")"
    fi
    [ -n "$c" ] || { echo unchecked; return; }
    read -ra words <<< "$c"
    kind="${words[0]}"
    case "$kind" in
        file-exists)
            [ "${#words[@]}" -eq 2 ] || { echo unchecked; return; }
            check_path "${words[1]}" || return
            if [ -e "$RESOLVED" ]; then echo true; else echo false; fi
            ;;
        file-contains)
            [[ "$c" =~ ^file-contains[[:space:]]+([^[:space:]]+)[[:space:]]+(.*[^[:space:]])$ ]] || { echo unchecked; return; }
            path="${BASH_REMATCH[1]}"
            rest="${BASH_REMATCH[2]}"
            check_path "$path" || return
            [ -e "$RESOLVED" ] || { echo false; return; }
            run_bounded grep -qF -- "$rest" "$RESOLVED" 2>/dev/null || rc=$?
            exit_to_result "$rc"
            ;;
        adr-status)
            [ "${#words[@]}" -eq 3 ] || { echo unchecked; return; }
            check_adr_status "${words[1]}" "${words[2]}"
            ;;
        gh-issue)
            [ "${#words[@]}" -eq 3 ] || { echo unchecked; return; }
            check_gh_issue "${words[1]}" "${words[2]}"
            ;;
        script)
            [ "${#words[@]}" -ge 2 ] || { echo unchecked; return; }
            check_script "${words[@]:1}"
            ;;
        *) echo unchecked ;;
    esac
}

combine() {  # <results...>
    local r n=0 t=0 f=0 u=0 c=0
    for r in "$@"; do
        n=$((n + 1))
        case "$r" in
            true) t=$((t + 1)) ;;
            false) f=$((f + 1)) ;;
            unknown) u=$((u + 1)) ;;
            *) c=$((c + 1)) ;;
        esac
    done
    if [ "$u" -gt 0 ]; then echo unknown
    elif [ "$c" -eq "$n" ]; then echo unchecked
    elif [ "$c" -gt 0 ]; then echo partial
    elif [ "$t" -eq "$n" ]; then echo true
    elif [ "$f" -eq "$n" ]; then echo false
    else echo partial
    fi
}

check_cell() {  # <cell text>
    local cell part results=() rest
    # A whole cell in one pair of backticks is unwrapped before the split.
    cell="$(trim "$1")"
    if [[ "$cell" =~ ^\`([^\`]*)\`$ ]]; then
        cell="${BASH_REMATCH[1]}"
    fi
    rest="$cell"
    while :; do
        if [[ "$rest" == *" ; "* ]]; then
            part="${rest%%" ; "*}"
            rest="${rest#*" ; "}"
        else
            part="$rest"
            rest=""
        fi
        results+=("$(check_one "$part")")
        [ -n "$rest" ] || break
    done
    combine "${results[@]}"
}

emit() {  # <kind> <item> <result> <check>
    local item="${2//$'\t'/ }" check="${4//$'\t'/ }"
    [ -n "$check" ] || check="none"
    ROWS+=("$1"$'\t'"$item"$'\t'"$3"$'\t'"$check"$'\t'"$TODAY")
}

# split_row <line>: sets CELLS to the trimmed cells of a table row, split
# on unescaped pipes as GFM does; `\|` becomes a literal `|` in its cell.
split_row() {
    local s i ch cur="" ended=false parts=()
    s="$(trim "$1")"
    for ((i = 0; i < ${#s}; i++)); do
        ch="${s:i:1}"
        if [ "$ch" = '\' ] && [ "${s:i+1:1}" = '|' ]; then
            cur+='|'; i=$((i + 1)); ended=false
        elif [ "$ch" = '|' ]; then
            parts+=("$cur"); cur=""; ended=true
        else
            cur+="$ch"; ended=false
        fi
    done
    [ "$ended" = true ] || parts+=("$cur")
    # A leading pipe leaves an empty first piece.
    [[ "$s" == '|'* ]] && parts=("${parts[@]:1}")
    CELLS=()
    for cur in "${parts[@]}"; do
        CELLS+=("$(trim "$cur")")
    done
}

START_RE='^ {0,3}##[[:space:]]+Direction([[:space:]]+#+)?[[:space:]]*$'
END_RE='^ {0,3}##?([[:space:]]|$)'
SETEXT_RE='^ {0,3}(=+|-+)[[:space:]]*$'
NOT_PARA_RE='^[[:space:]]*$|^ {0,3}(#|>|[-*+]([[:space:]]|$)|[0-9]+[.)]([[:space:]]|$))'
THEMATIC_RE='^ {0,3}((\*[[:space:]]*){3,}|(-[[:space:]]*){3,}|(_[[:space:]]*){3,})$'
FENCE_RE='^ {0,3}(`{3,}|~{3,})(.*)$'

# roadmap_state <file>: found | missing | unreadable. A file that exists but
# cannot be opened (no read permission, a directory) is not read as a
# roadmap without the section: that would be a false "no Direction section".
roadmap_state() {
    local f="$1" d
    if [ ! -e "$f" ]; then
        # Missing, unless the nearest directory above it that can be seen
        # cannot be entered: then what is under it cannot be told.
        d="$(dirname -- "$f")"
        while [ ! -e "$d" ] && [ "$d" != / ] && [ "$d" != . ]; do d="$(dirname -- "$d")"; done
        if [ -d "$d" ] && [ ! -x "$d" ]; then echo unreadable; else echo missing; fi
    elif [ ! -f "$f" ] || ! { : < "$f"; } 2>/dev/null; then
        echo unreadable
    else
        echo found
    fi
}

# unwrap <cell>: the cell trimmed, one pair of enclosing backticks dropped.
unwrap() {
    local c
    c="$(trim "$1")"
    if [[ "$c" =~ ^\`([^\`]*)\`$ ]]; then c="$(trim "${BASH_REMATCH[1]}")"; fi
    printf '%s' "$c"
}

# scan_roadmap <file> <part>: read the Direction section of <file> and emit
# its rows. <part> is empty for the root's roadmap; for a sub-roadmap it is
# the pointer's path, which prefixes every item and turns the kinds into
# subline/subdeferral/subformat. Pointer rows of the root are collected in
# POINTERS (one "<cell 1>\t<cell 2>\t<cell count>" each, unless --no-follow);
# in a sub-roadmap they print `part` rows, `not-followed` (one level). Sets
# SCAN_SECTION and SCAN_TABLE (true|false) and SCAN_ROWS: the line,
# deferral and format rows emitted, plus the root's pointer rows when they
# are followed. A nested pointer, or a pointer under --no-follow, is not
# content: a sub-roadmap whose only table points further is "no Line or
# Deferral table", never a part read with nothing open.
scan_roadmap() {
    local file="$1" part="$2" kpre="" ipre="" raw run item cell extra x result
    local in_section=false in_fence=false fence_char="" fence_len=0
    local table=none      # none | line | deferral | pointer | other
    local prev_table_line=false
    local after_header=false   # the last table line was a header (the delimiter row is next)
    local prev_para=false # the line before was paragraph text (a setext underline may follow)
    local start_rows="${#ROWS[@]}" pointers=0 nested=0
    # Paths (root only): open_ok = a paragraph may open on this line (the
    # line before was blank, a table, a heading, a fence, a thematic break
    # or the section's start); bold = a bold span at a paragraph's start
    # still open (wrapped), joined so far; bold_at = the row index the
    # paragraph opened at.
    # ptext_on = the lines of a group's opening paragraph are being read
    # into GTEXT, or the acceptance case's into ACC_TEXT (ptext_to: group
    # or acc; path_mark).
    local open_ok=false bold="" bold_on=false bold_at=0 ptext_on=false ptext_to=group
    if [ -n "$part" ]; then kpre=sub; ipre="$part: "; fi
    GMARKS=(); GRAW=(); GTEXT=(); PENDING=(); ACC_GROUP=""; ACC_TEXT=""; ACC_SEEN=false
    SCAN_SECTION=false
    SCAN_TABLE=false
    while IFS= read -r raw || [ -n "$raw" ]; do
        raw="${raw%$'\r'}"
        # Fences are tracked from the top of the file, so a fenced example
        # of the section is never taken for it.
        # A backtick opener with a backtick after it is inline code, not a
        # fence (CommonMark); inside a fence such a line closes nothing.
        if [[ "$raw" =~ $FENCE_RE ]] && { [ "$in_fence" = true ] \
            || [ "${BASH_REMATCH[1]:0:1}" = '~' ] || [[ "${BASH_REMATCH[2]}" != *'`'* ]]; }; then
            run="${BASH_REMATCH[1]}"
            if [ "$in_fence" = false ]; then
                in_fence=true; fence_char="${run:0:1}"; fence_len="${#run}"
            elif [ "${run:0:1}" = "$fence_char" ] && [ "${#run}" -ge "$fence_len" ] \
                && [ -z "$(trim "${BASH_REMATCH[2]}")" ]; then
                in_fence=false
            fi
            prev_table_line=false; table=none; prev_para=false
            open_ok=true; ptext_on=false; bold_unclosed
            continue
        fi
        [ "$in_fence" = true ] && continue
        if [ "$in_section" = false ]; then
            if [[ "$raw" =~ $START_RE ]]; then
                in_section=true
                SCAN_SECTION=true
                open_ok=true
            fi
            continue
        fi
        # A level-1 or level-2 heading ends the section: ATX (`#`, `##`,
        # up to 3 spaces of indent) or setext (a `===` or `---` line under
        # paragraph text).
        if [[ "$raw" =~ $END_RE ]] || { [ "$prev_para" = true ] && [[ "$raw" =~ $SETEXT_RE ]]; }; then
            break
        fi
        if [[ "$raw" =~ ^[[:space:]]*\| ]]; then
            prev_para=false
            open_ok=true; ptext_on=false; bold_unclosed
            if [ "$prev_table_line" = false ]; then
                split_row "$raw"
                table=other
                if [ "${#CELLS[@]}" -eq 2 ]; then
                    case "${CELLS[0],,}|${CELLS[1],,}" in
                        "line|check") table=line; SCAN_TABLE=true ;;
                        "deferral|revisit check") table=deferral; SCAN_TABLE=true ;;
                        # A pointer table makes the section something to
                        # read only where it is followed: in the root's
                        # roadmap without --no-follow. Under --no-follow it
                        # is ignored, and in a sub-roadmap it is a nested
                        # pointer, listed but not content (issue #488).
                        "sub-roadmap|root")
                            table=pointer
                            [ -n "$part" ] || [ "$FOLLOW" = false ] || SCAN_TABLE=true ;;
                    esac
                fi
                prev_table_line=true
                after_header=true
                continue
            fi
            prev_table_line=true
            [ "$table" = line ] || [ "$table" = deferral ] || [ "$table" = pointer ] \
                || { after_header=false; continue; }
            # The delimiter row is the one right under the header. Further
            # down, a row of only empty cells, dashes and colons is a data
            # row with nothing in it: shown as a format problem, not dropped.
            if [[ "$raw" =~ ^[[:space:]|:-]+$ ]]; then
                if [ "$after_header" = true ]; then
                    after_header=false
                elif [ "$table" = pointer ]; then
                    if [ -n "$part" ]; then
                        nested=$((nested + 1))
                        emit part "$ipre(empty row in the Sub-roadmap table: $(trim "$raw"))" not-followed "nested pointer"
                    elif [ "$FOLLOW" = true ]; then
                        pointers=$((pointers + 1))
                        POINTERS+=($'\t\t2')
                    fi
                else
                    emit "${kpre}format" "$ipre(empty row in the ${table^} table: $(trim "$raw"))" unchecked ""
                fi
                continue
            fi
            after_header=false
            split_row "$raw"
            item="${CELLS[0]:-}"
            cell="${CELLS[1]:-}"
            if [ "$table" = pointer ]; then
                if [ -n "$part" ]; then
                    nested=$((nested + 1))
                    emit part "$ipre$(unwrap "$item")" not-followed "nested pointer"
                elif [ "$FOLLOW" = true ]; then
                    pointers=$((pointers + 1))
                    POINTERS+=("${item//$'\t'/ }"$'\t'"${cell//$'\t'/ }"$'\t'"${#CELLS[@]}")
                fi
                continue
            fi
            if [ "${#CELLS[@]}" -gt 2 ]; then
                # Extra cells are shown, never dropped.
                extra="${CELLS[1]}"
                for x in "${CELLS[@]:2}"; do extra+=" | $x"; done
                emit "$kpre$table" "$ipre$item" unchecked "(${#CELLS[@]} cells) $extra"
                continue
            fi
            if [ -z "$(trim "$cell")" ] || [ "$LIST_POINTERS" = true ] || [ "$LIST_PATHS" = true ]; then
                emit "$kpre$table" "$ipre$item" unchecked ""
            else
                # Read through a pipe, not $(...), so a signal is handled
                # while the check runs (see Interruption above).
                exec 4< <(check_cell "$cell")
                CHILD=$!
                result=""
                IFS= read -r result <&4 || true
                exec 4<&-
                CHILD=""
                emit "$kpre$table" "$ipre$item" "${result:-unknown}" "$cell"
            fi
            continue
        fi
        prev_table_line=false
        table=none
        # A thematic break (`---`, `***`) is not paragraph text either.
        if [[ "$raw" =~ $NOT_PARA_RE ]] || [[ "$raw" =~ $SETEXT_RE ]] || [[ "$raw" =~ $THEMATIC_RE ]]; then
            prev_para=false
        else
            prev_para=true
        fi
        if [ -z "$part" ]; then
            # A path or Across paragraph (Paths in the header). A bold
            # span still open goes on through paragraph text only, and so
            # does the text of a group's opening paragraph.
            if [ "$ptext_on" = true ]; then
                if [ "$prev_para" = false ]; then ptext_on=false
                elif [ "$ptext_to" = acc ]; then ACC_TEXT+="${ACC_TEXT:+ }$(trim "$raw")"
                else GTEXT[-1]+="${GTEXT[-1]:+ }$(trim "$raw")"; fi
            fi
            if [ "$bold_on" = true ]; then
                if [ "$prev_para" = true ]; then bold+=" $(trim "$raw")"; else bold_unclosed; fi
            elif [ "$open_ok" = true ] && [ "$prev_para" = true ] && [[ "$raw" == '**'* ]]; then
                bold="${raw:2}"; bold_on=true; bold_at="${#ROWS[@]}"
            fi
            if [ "$bold_on" = true ] && [[ "$bold" == *'**'* ]]; then
                bold_on=false
                path_mark "${bold%%\*\**}" "$bold_at" "${bold#*\*\*}"
            fi
            # Only a blank line, a heading or a thematic break lets the
            # next line open a paragraph; text and list items do not.
            if [[ "$raw" =~ ^[[:space:]]*$ ]] || [[ "$raw" =~ ^\ {0,3}# ]] || [[ "$raw" =~ $THEMATIC_RE ]]; then
                open_ok=true
            else
                open_ok=false
            fi
        fi
        if [[ "$raw" =~ ^[[:space:]]*[-*+][[:space:]]+\[[[:space:]xX]\][[:space:]]*(.*)$ ]]; then
            emit "${kpre}format" "$ipre${BASH_REMATCH[1]}" unchecked ""
        fi
    done < "$file"
    bold_unclosed
    SCAN_ROWS=$(( ${#ROWS[@]} - start_rows - nested + pointers ))
}

# bold_unclosed: ends a bold span still open at a paragraph's start (the
# caller's bold_on and bold). One that would have named a path or Across
# but never closed opens no group: a format row says so, so the path is
# never dropped unseen.
bold_unclosed() {
    local t
    local -a w
    [ "$bold_on" = true ] || return 0
    bold_on=false
    read -ra w <<< "$bold"
    t="${w[*]-}"
    t="(a bold **${w[*]:0:6} at a paragraph's start never closes: it opens no group)"
    if [[ "${w[*]-}" =~ ^Path\ [0-9]+ ]]; then
        emit format "$t" unchecked ""
    elif [[ "${w[*]-}" == "Across the paths"* ]]; then
        # An Across paragraph matters only beside a path: group_rows shows
        # this row only then, so a section with no path keeps its rows.
        PENDING+=("${#ROWS[@]}"$'\t'"format"$'\t'"${t//$'\t'/ }"$'\t'"unchecked"$'\t'"none"$'\t'"$TODAY")
    fi
}

# path_mark <bold text> <row index> <text after the bold>: when the bold
# text at a paragraph's start names a path or Across, note the group in
# GMARKS ("<row index>\t<path|across>\t<name>"), its bold text in GRAW
# and its paragraph's text in GTEXT (the rest of the paragraph is read in
# while ptext_on). The first `Acceptance case` paragraph notes the group
# it sits in, the last one opened above it (ACC_GROUP), and its text after
# the bold (ACC_TEXT, read in the same way). Anything else is
# not a group.
path_mark() {
    local t
    local -a w
    read -ra w <<< "$1"
    t="${w[*]-}"
    t="${t%[.,]}"
    if [[ "$t" =~ ^Path\ [0-9]+ ]]; then
        GMARKS+=("$2"$'\t'path$'\t'"$t")
    elif [[ "$t" == "Across the paths"* ]]; then
        # The group is `Across the paths` whatever follows; group_rows
        # shows more words, never takes them into its name.
        GMARKS+=("$2"$'\t'across$'\t'"Across the paths")
    else
        if [ "$t" = "Acceptance case" ] && [ "$ACC_SEEN" = false ]; then
            ACC_SEEN=true
            [ "${#GMARKS[@]}" -eq 0 ] || ACC_GROUP="${GMARKS[-1]#*$'\t'*$'\t'}"
            ACC_TEXT="$(trim "$3")"; ptext_to=acc; ptext_on=true
        fi
        return 0
    fi
    GRAW+=("$t")
    GTEXT+=("$(trim "$3")")
    ptext_to=group; ptext_on=true
}

# first_sentence <text>: up to the first period followed by white space or
# the end, or a period and a closing double quotation mark followed by
# either (a quoted sentence); all of it when there is none.
first_sentence() {
    local t="$1" i n="${#1}" c
    for ((i = 1; i < n; i++)); do
        [ "${t:i:1}" = . ] || continue
        c="${t:i+1:1}"
        if [ -z "$c" ] || [[ "$c" == [[:space:]] ]]; then printf '%s' "${t:0:i+1}"; return; fi
        if [ "$c" = '"' ]; then
            c="${t:i+2:1}"
            if [ -z "$c" ] || [[ "$c" == [[:space:]] ]]; then printf '%s' "${t:0:i+2}"; return; fi
        fi
    done
    printf '%s' "$t"
}

# group_rows: put a path row ahead of each group's rows in ROWS (the
# root's rows only; it runs before anything else is added). Nothing when
# no path paragraph was found: an Across paragraph alone opens no group.
group_rows() {
    local m i k n="${#ROWS[@]}" lo hi c pn p first=-1 has_path=false across=false
    local -a at=() kind=() name=() cnt=() out=()
    local -A seen=()
    for m in ${GMARKS[@]+"${GMARKS[@]}"}; do
        at+=("${m%%$'\t'*}"); m="${m#*$'\t'}"
        kind+=("${m%%$'\t'*}"); name+=("${m#*$'\t'}")
        [ "${kind[-1]}" != path ] || has_path=true
    done
    [ "$has_path" = true ] || return 0
    for ((k = 0; k < ${#at[@]}; k++)); do
        lo="${at[k]}"
        if [ $((k + 1)) -lt "${#at[@]}" ]; then hi="${at[k+1]}"; else hi="$n"; fi
        c=0
        for ((i = lo; i < hi; i++)); do [[ "${ROWS[i]}" == line$'\t'* ]] && c=$((c + 1)); done
        cnt+=("$c")
    done
    for ((i = 0; i < at[0]; i++)); do
        if [[ "${ROWS[i]}" == line$'\t'* ]]; then first="$i"; break; fi
    done
    k=0
    for ((i = 0; i <= n; i++)); do
        [ "$i" -ne "$first" ] || out+=("path"$'\t'"no path"$'\t'"true"$'\t'"lines"$'\t'"$TODAY")
        while [ "$k" -lt "${#at[@]}" ] && [ "${at[k]}" -eq "$i" ]; do
            if [ "${cnt[k]}" -gt 0 ] && [ "${kind[k]}" = path ]; then m=$'true\tlines'
            elif [ "${cnt[k]}" -gt 0 ]; then m=$'true\tgroup'
            elif [ "${kind[k]}" = path ]; then m=$'unchecked\tno lines (no design yet)'
            else m=$'unchecked\tno lines'; fi
            out+=("path"$'\t'"${name[k]//$'\t'/ }"$'\t'"$m"$'\t'"$TODAY")
            # Two paths with one number share a summary label (P<n>): shown,
            # never told apart by guessing.
            if [ "${kind[k]}" = path ] && [[ "${name[k]}" =~ ^Path\ ([0-9]+) ]]; then
                pn="${BASH_REMATCH[1]}"
                [ -z "${seen[$pn]:-}" ] \
                    || out+=("format"$'\t'"(path number $pn is used twice: ${name[k]//$'\t'/ }; the summary's P$pn counts are not told apart)"$'\t'"unchecked"$'\t'"none"$'\t'"$TODAY")
                seen[$pn]=1
            fi
            # Likewise a second Across paragraph (two `across` labels), and
            # bold text that goes on after `Across the paths`.
            if [ "${kind[k]}" = across ]; then
                [ "$across" = false ] \
                    || out+=("format"$'\t'"(a second Across the paths paragraph; the summary's two across counts are not told apart)"$'\t'"unchecked"$'\t'"none"$'\t'"$TODAY")
                across=true
                [ "${GRAW[k]}" = "Across the paths" ] \
                    || out+=("format"$'\t'"(the Across paragraph's bold text is not just \"Across the paths\": ${GRAW[k]//$'\t'/ })"$'\t'"unchecked"$'\t'"none"$'\t'"$TODAY")
            fi
            k=$((k + 1))
        done
        for p in ${PENDING[@]+"${PENDING[@]}"}; do
            [ "${p%%$'\t'*}" -ne "$i" ] || out+=("${p#*$'\t'}")
        done
        [ "$i" -eq "$n" ] || out+=("${ROWS[i]}")
    done
    ROWS=("${out[@]}")
}

# real_path <absolute path>: the path with its directory resolved, and the
# file itself when it is a link (realpath), as in_root resolves a target.
real_path() {
    local d
    d="$(cd -P -- "$(dirname -- "$1")" 2>/dev/null && pwd -P)" || { printf '%s' "$1"; return; }
    d="$d/$(basename -- "$1")"
    if [ -L "$d" ] && command -v realpath >/dev/null 2>&1; then
        realpath -- "$d" 2>/dev/null || printf '%s' "$d"
    else
        printf '%s' "$d"
    fi
}

# repo_top <dir>: the top of the git repository <dir> is in (symlinks
# resolved), or nothing outside one.
repo_top() {
    local t
    t="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || return 0
    (cd -P -- "$t" 2>/dev/null && pwd -P)
}

# follow_pointer <cell 1> <cell 2> <cell count>: check one pointer row of the
# root and, when it is valid, read the sub-roadmap with its Root as --root.
# Always emits the `part` row first, then the part's rows.
follow_pointer() {
    local item rdir n="$3" rc=0 target rootdir f idx save_root why=""
    item="$(unwrap "$1")"
    rdir="$(unwrap "$2")"
    [ -n "$rdir" ] || rdir=.
    if [ -z "$item" ]; then
        emit part "(empty Sub-roadmap cell)" unchecked "no sub-roadmap named"; return
    fi
    if [ "$n" -gt 2 ]; then
        emit part "$item" unchecked "($n cells) a pointer row has two cells: Sub-roadmap and Root"; return
    fi
    safe_rel "$item" || { emit part "$item" unchecked "not a path inside the root (absolute, or with ..)"; return; }
    [ "$rdir" = . ] || safe_rel "$rdir" || { emit part "$item" unchecked "Root $rdir is not a path inside the root (absolute, or with ..)"; return; }
    in_root "$item" || rc=$?
    case "$rc" in
        0) ;;
        1) emit part "$item" unchecked "outside the root (through a link)"; return ;;
        2) emit part "$item" unchecked "not found"; return ;;
        *) emit part "$item" unknown "cannot be told: a directory on the way cannot be entered"; return ;;
    esac
    target="${RESOLVED%/}"
    case "$(roadmap_state "$target")" in
        found) ;;
        missing) emit part "$item" unchecked "not found"; return ;;
        *) emit part "$item" unknown "not readable"; return ;;
    esac
    rootdir="$(cd -P -- "$ROOT/$rdir" 2>/dev/null && pwd -P)" || { emit part "$item" unchecked "Root $rdir not found"; return; }
    case "$rootdir" in "$ROOT"|"$ROOT"/*) ;; *) emit part "$item" unchecked "Root $rdir is outside the root"; return ;; esac
    case "$target" in "$rootdir"/*) ;; *) emit part "$item" unchecked "the file is outside its Root $rdir"; return ;; esac
    # A pointer into another repository is not supported (ADR-0022): a
    # target or Root in a nested repository or a submodule would take a
    # bare gh-issue's repository from that repository's origin.
    if [ "$(repo_top "$(dirname -- "$target")")" != "$ROOT_TOP" ] \
        || [ "$(repo_top "$rootdir")" != "$ROOT_TOP" ]; then
        emit part "$item" unchecked "in another repository (a nested repository or a submodule)"; return
    fi
    if [ "$target" = "$ROADMAP_REAL" ]; then
        emit part "$item" unchecked "points at the root's own roadmap"; return
    fi
    for f in ${FOLLOWED[@]+"${FOLLOWED[@]}"}; do
        if [ "$f" = "$target" ]; then
            emit part "$item" unchecked "already followed (a repeated or circular pointer)"; return
        fi
    done
    FOLLOWED+=("$target")
    [ "$LIST_POINTERS" = false ] || return 0
    idx="${#ROWS[@]}"
    emit part "$item" true "read"
    save_root="$ROOT"
    ROOT="$rootdir"
    scan_roadmap "$target" "$item"
    ROOT="$save_root"
    if [ "$SCAN_SECTION" = false ]; then why="no Direction section"
    elif [ "$SCAN_TABLE" = false ]; then why="no Line or Deferral table"
    elif [ "$SCAN_ROWS" -eq 0 ]; then why="no rows in the Line or Deferral tables"
    fi
    if [ -n "$why" ]; then
        ROWS[idx]="part"$'\t'"$item"$'\t'"unchecked"$'\t'"$why"$'\t'"$TODAY"
    fi
}

POINTERS=()
FOLLOWED=()
ACC_SEEN=false; ACC_GROUP=""; ACC_TEXT=""
[ "$SUMMARY" = false ] || FOLLOW=false
case "$ROADMAP_NOTE" in
    none:*)  ROADMAP_STATE=none ;;
    error:*) ROADMAP_STATE=error ;;
    *)       ROADMAP_STATE="$(roadmap_state "$ROADMAP")" ;;
esac
if [ "$ROADMAP_STATE" = found ]; then
    scan_roadmap "$ROADMAP" ""
    group_rows
fi

if [ "$LIST_PATHS" = true ]; then
    k=0; g=0
    for r in ${ROWS[@]+"${ROWS[@]}"}; do
        fields "$r"
        [ "$F_K" = path ] || continue
        g=$((g + 1))
        if [ "$F_I" = "no path" ]; then
            printf 'group\tno path\t\n' || exit 1
        else
            printf 'group\t%s\t%s\n' "$F_I" "$(first_sentence "${GTEXT[k]//$'\t'/ }")" || exit 1
            k=$((k + 1))
        fi
    done
    if [ "$ACC_SEEN" = true ]; then
        [ "$g" -gt 0 ] || ACC_GROUP=""
        printf 'acceptance\t%s\t%s\n' "$ACC_GROUP" "${ACC_TEXT//$'\t'/ }" || exit 1
    fi
    exit 0
fi

if [ "$ROADMAP_STATE" = missing ]; then
    emit section "(roadmap not found: $ROADMAP)" unchecked ""
elif [ "$ROADMAP_STATE" = none ]; then
    emit section "(roadmap not found: ${ROADMAP_NOTE#none: })" unchecked ""
elif [ "$ROADMAP_STATE" = unreadable ]; then
    emit section "(roadmap not readable: $ROADMAP)" unknown ""
elif [ "$ROADMAP_STATE" = error ]; then
    emit section "(roadmap not readable: ${ROADMAP_NOTE#error: })" unknown ""
elif [ "$SCAN_SECTION" = false ]; then
    emit section "(no Direction section)" unchecked ""
elif [ "$SCAN_TABLE" = false ]; then
    emit section "(no Line or Deferral table)" unchecked ""
elif [ "$SCAN_ROWS" -eq 0 ]; then
    emit section "(no rows in the Line or Deferral tables)" unchecked ""
fi

if [ "${#POINTERS[@]}" -gt 0 ]; then
    ROADMAP_REAL="$(real_path "$ROADMAP")"
    ROOT_TOP="$(repo_top "$ROOT")"
    for p in "${POINTERS[@]}"; do
        c1="${p%%$'\t'*}"; p="${p#*$'\t'}"
        follow_pointer "$c1" "${p%%$'\t'*}" "${p#*$'\t'}"
    done
fi

if [ "$LIST_POINTERS" = true ]; then
    for f in ${FOLLOWED[@]+"${FOLLOWED[@]}"}; do
        printf '%s\n' "${f#"$ROOT"/}" || exit 1
    done
    exit 0
fi

if [ "$SUMMARY" = true ]; then
    if [ "$ROADMAP_STATE" != found ]; then
        item="${ROWS[0]#*$'\t'}"
        echo "the roadmap was not read ${item%%$'\t'*}; nothing to count" >&2
        exit 3
    fi
    summarize || exit 1
else
    printf '%s\n' "${ROWS[@]}" || exit 1
fi
exit 0
