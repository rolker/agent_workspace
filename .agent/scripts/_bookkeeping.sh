#!/bin/bash
# .agent/scripts/_bookkeeping.sh
# Summary: The one "same reviewed state" rule (covered, stale, unverifiable) shared by merge_pr.sh and review_progress.sh
# Sourced: yes
#
# The one "same reviewed state" rule, shared by merge_pr.sh (gate condition
# (a) #286, the Step 2 CI target #284, the CI walk-back #300) and
# review_progress.sh sources (#309).
#
# Source it from bash:
#   source "$SCRIPT_DIR/_bookkeeping.sh"
# or run it as a read-only bridge from a non-bash caller (review_progress.sh
# sources' Python):
#   bash _bookkeeping.sh --review <wt> <review-sha> <head-sha> <issue>
#   exit 0 covered, 1 stale, 3 unverifiable, 2 usage; the reason (one line)
#   is printed on stdout for 1 and 3.
#
# Nothing here writes to a repository or fetches: every git call is a read
# (rev-parse, merge-base --is-ancestor, diff --name-only).

# The roadmap files the workflow updates on a reviewed branch
# (update_roadmap.sh, merge_pr.sh Step 1). docs/roadmap.md is the #334
# spelling (docs reorganisation); the uppercase paths stay for checkouts
# and branches that predate it. A project's `roadmap` setting may name
# another file (issue #551): bookkeeping_roadmap_paths adds it.
BOOKKEEPING_ROADMAP_PATHS=("ROADMAP.md" "docs/ROADMAP.md" "docs/roadmap.md")

# The registry helper, for the roadmap setting. Loaded once; a copy without
# it (or one that fails to load) keeps the fixed list above.
_BK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)"
if ! declare -F project_document_for_dir >/dev/null && [[ -f "$_BK_DIR/_project_registry.sh" ]]; then
    # shellcheck source=_project_registry.sh
    source "$_BK_DIR/_project_registry.sh" 2>/dev/null || true
fi

# bookkeeping_roadmap_paths <wt> -- print the roadmap path PATTERNS a
# post-review commit in checkout <wt> may touch and still be bookkeeping,
# one per line (callers match them with [[ == ]]):
# BOOKKEEPING_ROADMAP_PATHS, plus the file the project's `roadmap` setting
# names (project_document_for_dir, the same lookup update_roadmap.sh uses)
# with every character but letters, digits and . _ / - escaped, so it
# matches only itself (the setting holds no other character today, refused
# at set and at lookup by _project_document_value_error; the escape keeps
# the literal match safe should the allowed characters ever widen to ones
# extglob reads) -- when <wt> is the top of a checkout of the project root's own
# repository (the root itself, or a worktree of it: only there is the
# root-relative path also the path git diffs). Nothing is added for any
# other checkout -- the workspace (unregistered), a package repository of
# a multi-repository project, a root inside another repository -- nor when
# the setting is unset, `none`, names a missing file, cannot be used, or
# whether it is set cannot be told (PROJECT_DOC_STRICT=1: a broken
# registry, an unreadable settings file); a stale review is the safe side.
# The setting can never name README.md, an agent instruction file or the
# design (_project_document_value_error, _project_document_pair_error).
# Always returns 0.
bookkeeping_roadmap_paths() {
    local wt="$1" ws line top abs
    printf '%s\n' "${BOOKKEEPING_ROADMAP_PATHS[@]}"
    declare -F project_document_for_dir >/dev/null || return 0
    abs="$(cd "$wt" 2>/dev/null && pwd -P)" || return 0
    top="$(env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR git -C "$abs" rev-parse --show-toplevel 2>/dev/null)" \
        && top="$(cd "$top" 2>/dev/null && pwd -P)" || return 0
    [[ "$top" == "$abs" ]] || return 0
    ws="$(registry_main_checkout "$_BK_DIR/../..")"
    line="$(PROJECT_DOC_STRICT=1 project_document_for_dir "$ws" "$abs" roadmap 2>/dev/null)" || return 0
    [[ "$line" == "set "* ]] || return 0
    sed 's/[^A-Za-z0-9._/-]/\\&/g' <<< "${line#set }"
    return 0
}

# _bk_display <text> -- print <text> as safe ASCII for a reason line.
# Reasons end up in the terminal and, through the merge gate's
# `**Conditions**:` field, in a committed progress.md, which must stay valid
# UTF-8 on one line. So a path read raw from `diff -z` (any bytes but NUL)
# or any other caller-supplied text is C-quoted the way core.quotePath
# quotes a path, without the surrounding quotes: backslash and double quote
# are escaped, \t \n \r get their C escapes, every other byte outside
# printable ASCII (control bytes, DEL, ESC, and each byte of a non-ASCII or
# invalid UTF-8 name) becomes a three-digit octal escape, and a backtick
# becomes \140 so the reason's `code span` stays closed. Matching never
# uses this form; it is display only. Runs in a subshell so LC_ALL=C (byte
# iteration) cannot leak into the caller. The input is capped at
# BK_DISPLAY_MAX (256) bytes before the loop, with "...(+N bytes)" appended
# for the rest: a reason line stays short, and the per-byte substring loop
# (quadratic in the length) stays fast on an arbitrarily long committed path.
BK_DISPLAY_MAX=256
_bk_display() (
    LC_ALL=C
    local s="$1" out="" c o i more=0
    if (( ${#s} > BK_DISPLAY_MAX )); then
        more=$(( ${#s} - BK_DISPLAY_MAX ))
        s="${s:0:BK_DISPLAY_MAX}"
    fi
    for ((i = 0; i < ${#s}; i++)); do
        c="${s:i:1}"
        case "$c" in
            '\') out+='\\' ;;
            '"') out+='\"' ;;
            $'\t') out+='\t' ;;
            $'\n') out+='\n' ;;
            $'\r') out+='\r' ;;
            '`') out+='\140' ;;
            [' '-'~']) out+="$c" ;;
            *) printf -v o '\\%03o' "'$c"; out+="$o" ;;
        esac
    done
    (( more > 0 )) && out+="...(+${more} bytes)"
    printf '%s' "$out"
)

# _only_bookkeeping_between <wt> <from-sha> <to-sha> <allowed-path>...
# <to> is "the same reviewed state" as <from> when <from> is an ancestor of
# <to> and every path that differs is one of the document files this
# workflow writes on the reviewed branch after review (progress.md records,
# work-plan addenda, roadmap updates). The comparison is the endpoint tree
# diff, so a later bookkeeping commit can never hide an earlier code commit,
# and renames are not detected, so a move into an allowed path still counts
# its source path. An allowed entry may be a glob. Returns 0 on equivalence;
# 1 when a difference is verified (not an ancestor in a complete history, or
# a path outside the allowed set); 3 when git cannot answer (an ancestry
# check that exits other than 0/1 or prints an error:/fatal: line, a failed
# diff, a non-ancestor in a shallow repository). Prints the reason for 1 and 3 (one line, for the
# caller to quote; every quoted value is passed through _bk_display, so the
# line is safe ASCII); callers that only ask "covered or not" treat any
# non-zero alike. Both SHAs must be full and resolvable in <wt>; callers
# resolve short SHAs first so an ambiguous prefix is a failure there, not a
# silent match here.
_only_bookkeeping_between() {
    local wt="$1" from="$2" to="$3"; shift 3
    local -a allowed=("$@")
    local -a diff_paths
    local p a ok anc_err anc_errline anc_rc=0 shallow
    # Only a clean "no" (exit 1 with no git error line) in a complete history
    # is a verified non-ancestor. git also exits 1 when it cannot read a
    # commit on the walk (it prints an `error:`/`fatal:` line), and a shallow
    # clone's cut history answers "no" for an ancestor it cannot see. Other
    # stderr (trace output, warnings) is not a failure; GIT_TRACE* is unset
    # for the check anyway so a caller's tracing cannot add noise.
    anc_err=$(env -u GIT_TRACE -u GIT_TRACE_PACKET -u GIT_TRACE_PERFORMANCE \
        -u GIT_TRACE_SETUP -u GIT_TRACE2 -u GIT_TRACE2_EVENT -u GIT_TRACE2_PERF \
        git -C "$wt" merge-base --is-ancestor "$from" "$to" 2>&1 >/dev/null) || anc_rc=$?
    anc_errline=$(grep -m1 -E '^(error|fatal):' <<<"$anc_err" || true)
    if [[ "$anc_rc" -ne 0 ]]; then
        if [[ "$anc_rc" -ne 1 || -n "$anc_errline" ]]; then
            echo "could not check whether \`$(_bk_display "${from:0:7}")\` is an ancestor of \`$(_bk_display "${to:0:7}")\` (git exit ${anc_rc}: $(_bk_display "${anc_errline:-${anc_err%%$'\n'*}}"))"
            return 3
        fi
        shallow=$(git -C "$wt" rev-parse --is-shallow-repository 2>/dev/null) || shallow=""
        if [[ "$shallow" != "false" ]]; then
            echo "\`$(_bk_display "${from:0:7}")\` is not an ancestor of \`$(_bk_display "${to:0:7}")\` in a shallow (or unknown-depth) repository, whose history may be cut"
            return 3
        fi
        echo "\`$(_bk_display "${from:0:7}")\` is not an ancestor of \`$(_bk_display "${to:0:7}")\` (force-push or a concurrent history change)"
        return 1
    fi
    # --no-renames: a rename is reported as its deletion AND its addition, so
    # a code file moved into an exempt directory still names its old path.
    # (With rename detection only the destination would be listed.)
    # --no-relative / --ignore-submodules=none: user config (diff.relative,
    # diff.ignoreSubmodules, submodule.*.ignore) must not filter the paths;
    # <wt> may be a subdirectory and a submodule pointer is a real change.
    # -z: paths are NUL-terminated and never quoted. Without it,
    # core.quotePath (default true) C-quotes a non-ASCII or otherwise
    # unusual path ("caf\303\251.md"), which then fails the allowed-path
    # match, and a newline in a path would split it into two entries.
    # Bash variables cannot hold NUL, so the paths are read straight from
    # the process substitution; git's exit status follows the last NUL as an
    # unterminated "rc=<N>" trailer, which the final (failing) read leaves
    # in $p. Anything but rc=0 is a failed diff.
    diff_paths=()
    while IFS= read -r -d '' p; do
        diff_paths+=("$p")
    done < <(git -C "$wt" diff --no-renames --no-relative --ignore-submodules=none --name-only -z "$from" "$to" 2>/dev/null; printf 'rc=%s' "$?")
    if [[ "$p" != "rc=0" ]]; then
        echo "could not diff \`$(_bk_display "${from:0:7}")\`..\`$(_bk_display "${to:0:7}")\` in $(_bk_display "$wt")"
        return 3
    fi
    for p in ${diff_paths[@]+"${diff_paths[@]}"}; do
        [[ -z "$p" ]] && continue
        ok=false
        for a in ${allowed[@]+"${allowed[@]}"}; do
            # Unquoted RHS on purpose: an allowed entry may be a glob (the
            # review policy passes the issue's whole work-plans dir). Callers
            # that pass literal paths are unaffected — those carry no glob
            # metacharacters.
            # shellcheck disable=SC2053
            [[ "$p" == $a ]] && { ok=true; break; }
        done
        if [[ "$ok" == false ]]; then
            # Displayed C-quoted (safe ASCII, one line); matched raw above.
            echo "touches \`$(_bk_display "$p")\`, which is not a merge-time document file"
            return 1
        fi
    done
    return 0
}

# _review_bookkeeping_between <wt> <review-sha> <head-sha> <issue>
# The review policy: is a review recorded at <review-sha> still a review of
# <head-sha>? Yes when only THIS issue's work-plan directory and the roadmap
# files (bookkeeping_roadmap_paths <wt>) changed in between. Another issue's work-plan directory is not
# exempt (a stray commit of it is a real change to this branch). The SHAs
# may be short; each must resolve to exactly one commit in <wt>.
# Returns 0 covered; 1 stale (a verified code/other-path change or a
# non-ancestor in a complete history); 3 unverifiable (bad issue, <wt> not a
# repository, a SHA that does not resolve there, or a git failure / shallow
# history inside _only_bookkeeping_between). Prints the reason for 1 and 3.
_review_bookkeeping_between() {
    local wt="$1" from="$2" to="$3" issue="$4" from_full to_full
    if [[ ! "$issue" =~ ^[0-9]+$ ]]; then
        echo "no issue number to scope the work-plan exemption (got '$(_bk_display "$issue")')"
        return 3
    fi
    if ! git -C "$wt" rev-parse --git-dir >/dev/null 2>&1; then
        echo "$(_bk_display "$wt") is not a git repository"
        return 3
    fi
    # Hex only: a ref name ("HEAD", a branch) or an option-like argument
    # must never be resolved as if it were a recorded commit.
    from_full=""
    if [[ "$from" =~ ^[0-9a-fA-F]{4,64}$ ]]; then
        from_full=$(git -C "$wt" rev-parse --verify --quiet "${from}^{commit}" 2>/dev/null) || from_full=""
    fi
    if [[ -z "$from_full" ]]; then
        echo "review \`$(_bk_display "${from:-?}")\` does not resolve to one commit in $(_bk_display "$wt")"
        return 3
    fi
    to_full=""
    if [[ "$to" =~ ^[0-9a-fA-F]{4,64}$ ]]; then
        to_full=$(git -C "$wt" rev-parse --verify --quiet "${to}^{commit}" 2>/dev/null) || to_full=""
    fi
    if [[ -z "$to_full" ]]; then
        echo "head \`$(_bk_display "${to:-?}")\` does not resolve to one commit in $(_bk_display "$wt")"
        return 3
    fi
    local -a roadmaps=()
    mapfile -t roadmaps < <(bookkeeping_roadmap_paths "$wt")
    _only_bookkeeping_between "$wt" "$from_full" "$to_full" \
        ".agent/work-plans/issue-${issue}/*" "${roadmaps[@]}"
}

# Bridge for non-bash callers. Arguments are passed as data, never evaluated.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    if [[ "$#" -ne 5 || "$1" != "--review" ]]; then
        echo "usage: _bookkeeping.sh --review <wt> <review-sha> <head-sha> <issue>" >&2
        exit 2
    fi
    shift
    _review_bookkeeping_between "$@"
    exit $?
fi
