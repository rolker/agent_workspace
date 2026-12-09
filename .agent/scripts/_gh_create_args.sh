#!/bin/bash
# .agent/scripts/_gh_create_args.sh
# Summary: Argument parsing and body-file copying shared by gh_create_issue.sh and gh_create_pr.sh
# Sourced: yes
#
# Argument parsing and body-file copying shared by gh_create_issue.sh and
# gh_create_pr.sh (issue #323). Sourced, never executed.
#
# The wrappers sign the body gh will use, so they must read the command
# line exactly as gh does (cobra / pflag):
#   - a value-taking flag consumes its value whatever it looks like:
#     `--title -b` is a title "-b", `--body '--repo=x'` is a body
#     "--repo=x", and a value `--no-signature` is a value, not the
#     wrapper's flag;
#   - long flags take `--flag VALUE` or `--flag=VALUE`;
#   - shorthands take `-b VALUE`, `-bVALUE` and `-b=VALUE` (pflag strips
#     one `=` only when something follows it, so `-b=` is the value "="),
#     and may follow boolean shorthands in one cluster (`-wb VALUE`);
#   - after `--` nothing is a flag.
# The value-taking flags are those of `gh issue create` / `gh pr create`
# in gh 2.103 plus the inherited -R/--repo. A flag outside these tables is
# passed through as one token and its following word is not consumed: a
# flag a later gh adds that takes a value given as a separate word would
# have that value read as an argument of its own. gh rejects the
# positional arguments both commands do not take, so the call fails
# rather than going out with a body the wrapper did not see.
#
# gh_create_parse <issue|pr> <arg>... sets, in the caller's scope:
#   GH_KIND             the <issue|pr> given
#   GH_ARGS             the argv for gh: every value-taking flag spelled
#                       `--<long> VALUE` (two words), boolean shorthands
#                       split one per word, the wrapper-only flags
#                       (--no-signature; --body-stdin for pr) removed,
#                       and --body-stdin replaced by `--body-file -`
#   GH_LABELS           every --label / -l value, in order
#   GH_REPO             the last -R / --repo value ("" when none)
#   GH_NO_SIGNATURE     true when --no-signature was given as a flag
#   GH_BODY_INDEX       index in GH_ARGS of the last --body value, or -1
#   GH_BODY_FILE_INDEX  index of the last --body-file value, or -1
#   GH_BODY_FILE_GIVEN  true when --body-file / -F was given (not
#                       counting the pr wrapper's --body-stdin)
#   GH_BODY_STDIN       true when --body-stdin was given (pr only)
#   GH_TITLE_INDEX      index of the last --title value, or -1
#   GH_RECOVER_INDEX    index of the last --recover value, or -1
#   GH_HEAD_INDEX       index of the last --head / -H value (pr), or -1;
#                       a word "--head" given as another flag's value
#                       does not set it
#   GH_BODY_FROM_GH     the flags given that make gh write the body
#                       itself, which the wrapper cannot sign: --template /
#                       -T and --recover (both commands), --fill / -f,
#                       --fill-first and --fill-verbose (pr); each named once
# It returns 2, with the error on stderr, when a value-taking flag has no
# value or -R / --repo has an empty one.
#
# gh_body_copy <mktemp template> reads the body file at
# GH_BODY_FILE_INDEX (stdin for "-") once into a temp copy made with
# `mktemp -t`, so under TMPDIR, sets GH_BODY_COPY to it and points the
# argument at it. It copies the --recover file at GH_RECOVER_INDEX the
# same way into GH_RECOVER_COPY, so the text gh_private_check reads is
# the text gh loads (gh never reopens the file the caller named). Any readable path is read, a pipe, a FIFO or a process
# substitution included, and every later check reads the copy, so a body
# that can be read only once is still seen whole. A body file that cannot
# be read returns 2 with the error on stderr, as does a --recover file. The
# caller owns removal: set
# `trap 'rm -f "${GH_BODY_COPY:-}" "${GH_RECOVER_COPY:-}"' EXIT` before
# calling it.
# Limit: gh resolves a relative path in a --body-file (an image or link
# such as `](./img.png)`, which --attach uploads) against that file's
# directory first, then the current directory. gh is given the copy, under
# TMPDIR, so such a path resolves against the current directory only. The
# cwd is not changed to compensate (gh's repository targeting reads it);
# instead gh_body_copy warns on stderr when the copy holds `](./` or
# `](../`. Run from the body file's directory, or use paths relative to
# the cwd, when that matters.
#
# gh_body_is_signed <marker> is true when the body gh will get (the inline
# value or the copy) already contains <marker>.
#
# gh_private_check <label> returns 2, with the reason on stderr, when the
# text the command sends names a private source of a private list on this
# machine, or the lists cannot be read (issue 729,
# .agent/knowledge/private_research.md): every argument (title, labels, a
# --head branch name), for a pull request with no --head the current
# branch's name (gh pushes it and shows it on the PR), the body copy, and
# the string values of the --recover copy (gh's JSON of a failed run,
# decoded so an escaped newline does not hide a name). A --recover file
# that cannot be read as JSON, or any --recover file when jq is missing,
# is refused too. Read-only; with no private list on this machine it passes. Call it
# after gh_body_copy. A body gh writes itself (--fill, --template, or the
# editor when no body is given) is not seen.
#
# gh_refuse_unsigned_fill <PR|issue> is true, with the reason on stderr,
# when --no-signature was not given and either --recover was (gh loads the
# recovered input over any body flag) or GH_BODY_FROM_GH is not empty and
# no body flag was given: the caller exits 2.

# The GH_* variables are this file's output, read by the sourcing wrapper.
# shellcheck disable=SC2034

# --<name> takes a value for gh <kind> create.
_gh_long_takes_value() {  # <kind> <name>
    case "$2" in
        assignee|attach|body|body-file|label|milestone|project|recover|template|title|repo)
            return 0 ;;
    esac
    case "$1:$2" in
        issue:blocked-by|issue:blocking|issue:parent|issue:type) return 0 ;;
        pr:base|pr:head|pr:reviewer) return 0 ;;
    esac
    return 1
}

# The long name of a value-taking shorthand, printed; status 1 when -<c>
# takes no value.
_gh_short_value_name() {  # <kind> <char>
    case "$2" in
        a) echo assignee ;;
        b) echo body ;;
        F) echo body-file ;;
        l) echo label ;;
        m) echo milestone ;;
        p) echo project ;;
        T) echo template ;;
        t) echo title ;;
        R) echo repo ;;
        *)
            case "$1:$2" in
                pr:B) echo base ;;
                pr:H) echo head ;;
                pr:r) echo reviewer ;;
                *) return 1 ;;
            esac
            ;;
    esac
}

# -<c> is a boolean shorthand of gh <kind> create.
_gh_short_is_bool() {  # <kind> <char>
    case "$1:$2" in
        *:e|*:w|*:h|pr:d|pr:f) return 0 ;;
    esac
    return 1
}

_gh_missing_value() {  # <long name>
    if [ "$1" = repo ]; then
        echo "❌ Error: -R/--repo requires a value (owner/repo)" >&2
    else
        echo "❌ Error: --$1 requires a value" >&2
    fi
    return 2
}

# Record one value-taking flag and its value.
_gh_take() {  # <long name> <value>
    if [ "$1" = repo ] && [ -z "$2" ]; then
        _gh_missing_value repo
        return 2
    fi
    GH_ARGS+=("--$1" "$2")
    local idx=$(( ${#GH_ARGS[@]} - 1 ))
    case "$1" in
        body)      GH_BODY_INDEX=$idx ;;
        body-file) GH_BODY_FILE_INDEX=$idx ;;
        title)     GH_TITLE_INDEX=$idx ;;
        head)      GH_HEAD_INDEX=$idx ;;
        recover)   GH_RECOVER_INDEX=$idx; _gh_note_body_from_gh --recover ;;
        label)     GH_LABELS+=("$2") ;;
        repo)      GH_REPO="$2" ;;
        template)  _gh_note_body_from_gh --template ;;
    esac
    return 0
}

_gh_note_body_from_gh() {  # <flag>
    local f
    for f in ${GH_BODY_FROM_GH[@]+"${GH_BODY_FROM_GH[@]}"}; do
        [ "$f" = "$1" ] && return 0
    done
    GH_BODY_FROM_GH+=("$1")
}

gh_create_parse() {  # <issue|pr> <arg>...
    local kind="$1"
    shift
    GH_KIND="$kind"
    GH_ARGS=()
    GH_LABELS=()
    GH_REPO=""
    GH_NO_SIGNATURE=false
    GH_BODY_INDEX=-1
    GH_BODY_FILE_INDEX=-1
    GH_BODY_FILE_GIVEN=false
    GH_BODY_STDIN=false
    GH_TITLE_INDEX=-1
    GH_RECOVER_INDEX=-1
    GH_HEAD_INDEX=-1
    GH_BODY_FROM_GH=()

    local arg name value rest c long
    while [ $# -gt 0 ]; do
        arg="$1"
        shift
        case "$arg" in
            --)
                GH_ARGS+=("--" "$@")
                break
                ;;
            --no-signature)
                GH_NO_SIGNATURE=true
                ;;
            --body-stdin)
                if [ "$kind" = pr ]; then
                    GH_BODY_STDIN=true
                    _gh_take body-file - || return 2
                else
                    GH_ARGS+=("$arg")
                fi
                ;;
            --?*)
                name="${arg#--}"
                name="${name%%=*}"
                if _gh_long_takes_value "$kind" "$name"; then
                    if [[ "$arg" == *=* ]]; then
                        value="${arg#*=}"
                    elif [ $# -gt 0 ]; then
                        value="$1"
                        shift
                    else
                        _gh_missing_value "$name"
                        return 2
                    fi
                    [ "$name" = body-file ] && GH_BODY_FILE_GIVEN=true
                    _gh_take "$name" "$value" || return 2
                else
                    if [ "$kind" = pr ]; then
                        case "$arg" in
                            --fill|--fill-first|--fill-verbose) _gh_note_body_from_gh "$arg" ;;
                            --fill=*|--fill-first=*|--fill-verbose=*)
                                [ "${arg#*=}" = false ] || _gh_note_body_from_gh "${arg%%=*}" ;;
                        esac
                    fi
                    GH_ARGS+=("$arg")
                fi
                ;;
            -?*)
                rest="${arg#-}"
                while [ -n "$rest" ]; do
                    c="${rest:0:1}"
                    rest="${rest:1}"
                    if long=$(_gh_short_value_name "$kind" "$c"); then
                        if [ ${#rest} -ge 2 ] && [ "${rest:0:1}" = "=" ]; then
                            value="${rest:1}"
                        elif [ -n "$rest" ]; then
                            value="$rest"
                        elif [ $# -gt 0 ]; then
                            value="$1"
                            shift
                        else
                            _gh_missing_value "$long"
                            return 2
                        fi
                        rest=""
                        [ "$long" = body-file ] && GH_BODY_FILE_GIVEN=true
                        _gh_take "$long" "$value" || return 2
                    elif _gh_short_is_bool "$kind" "$c"; then
                        if [ ${#rest} -ge 2 ] && [ "${rest:0:1}" = "=" ]; then
                            [ "$kind:$c" = pr:f ] && [ "${rest:1}" != false ] && _gh_note_body_from_gh --fill
                            GH_ARGS+=("-$c$rest")
                            rest=""
                        else
                            [ "$kind:$c" = pr:f ] && _gh_note_body_from_gh --fill
                            GH_ARGS+=("-$c")
                        fi
                    else
                        # Unknown shorthand: gh rejects it; pass the rest
                        # of the cluster through untouched.
                        GH_ARGS+=("-$c$rest")
                        rest=""
                    fi
                done
                ;;
            *)
                GH_ARGS+=("$arg")
                ;;
        esac
    done
    return 0
}

gh_body_copy() {  # <mktemp template>
    if [ "$GH_RECOVER_INDEX" -ge 0 ]; then
        local rsrc="${GH_ARGS[$GH_RECOVER_INDEX]}"
        GH_RECOVER_COPY=$(mktemp -t gh_recover.XXXXXX.json) || return 2
        if [ -d "$rsrc" ] || ! cat -- "$rsrc" > "$GH_RECOVER_COPY" 2>/dev/null; then
            echo "❌ Error: cannot read the --recover file '$rsrc'" >&2
            return 2
        fi
        GH_ARGS[$GH_RECOVER_INDEX]="$GH_RECOVER_COPY"
    fi
    [ "$GH_BODY_FILE_INDEX" -ge 0 ] || return 0
    local src="${GH_ARGS[$GH_BODY_FILE_INDEX]}"
    GH_BODY_COPY=$(mktemp -t "$1")
    if [ "$src" = "-" ]; then
        if ! cat > "$GH_BODY_COPY"; then
            echo "❌ Error: could not read the body from standard input" >&2
            return 2
        fi
    elif [ -d "$src" ] || ! cat -- "$src" > "$GH_BODY_COPY" 2>/dev/null; then
        echo "❌ Error: cannot read --body-file '$src'" >&2
        return 2
    fi
    GH_ARGS[$GH_BODY_FILE_INDEX]="$GH_BODY_COPY"
    if [ "$src" != "-" ] && grep -Eq -- '\]\(\.\.?/' "$GH_BODY_COPY"; then
        echo "⚠️  --body-file '$src' has relative paths (\`](./\` or \`](../\`). gh is given a copy of it under TMPDIR, so they resolve against the current directory ($PWD), not the file's directory ($(cd "$(dirname -- "$src")" 2>/dev/null && pwd || dirname -- "$src"))." >&2
    fi
    return 0
}

gh_private_check() {  # <label>
    # Each write to the scanned text is checked: a short write (a full
    # TMPDIR) would scan less than gh is given, so it fails closed. A
    # newline follows the body copy: a body with no final newline would
    # otherwise run into the text after it (the branch name), and a
    # private name at its end would lose its right boundary.
    local text rc=0 recover branch decoded
    text=$(mktemp -t gh_private.XXXXXX) || return 2
    if ! printf '%s\n' "${GH_ARGS[@]}" > "$text" \
        || { [ -n "${GH_BODY_COPY:-}" ] && ! { cat -- "$GH_BODY_COPY" && printf '\n'; } >> "$text"; }; then
        rc=3
    fi
    # A pull request with no --head is made from the current branch,
    # which gh pushes and shows on the PR: its name is checked too.
    # GH_HEAD_INDEX is set by the parser, so a value that reads
    # "--head" (a title, say) is not taken for the flag.
    if [ "$rc" -eq 0 ] && [ "$GH_KIND" = pr ] && [ "$GH_HEAD_INDEX" -lt 0 ]; then
        branch=$(git branch --show-current 2>/dev/null) || branch=""
        if [ -n "$branch" ] && ! printf '%s\n' "$branch" >> "$text"; then
            rc=3
        fi
    fi
    if [ "$rc" -eq 0 ] && [ "$GH_RECOVER_INDEX" -ge 0 ]; then
        recover="${GH_ARGS[$GH_RECOVER_INDEX]}"
        if ! command -v jq >/dev/null 2>&1; then
            echo "❌ Error: jq is not installed, so the --recover file '$recover' cannot be checked for private sources" >&2
            rc=2
        elif ! decoded=$(jq -r '.. | strings' < "$recover" 2>/dev/null); then
            echo "❌ Error: cannot read the --recover file '$recover' as JSON, so its text cannot be checked for private sources" >&2
            rc=2
        elif ! printf '%s\n' "$decoded" >> "$text"; then
            rc=3
        fi
    fi
    if [ "$rc" -eq 3 ]; then
        echo "❌ Error: could not write the text to check for private sources ($text; is TMPDIR full?), so it was not checked" >&2
        rc=2
    fi
    if [ "$rc" -eq 0 ] && ! bash "$(dirname "${BASH_SOURCE[0]}")/check_private_sources.sh" --text "$text" "$1"; then
        rc=2
    fi
    rm -f "$text"
    return "$rc"
}

# True (status 0), with the reason on stderr, when the command would go
# out with a body gh writes itself (GH_BODY_FROM_GH, with no --body /
# --body-file; --recover even with one) and no --no-signature. The
# wrappers exit 2 on it: that body is not theirs to sign, so an unsigned
# PR or issue needs the opt-out.
gh_refuse_unsigned_fill() {  # <"PR"|"issue">
    [ "$GH_NO_SIGNATURE" = true ] && return 1
    local f
    # --recover is refused with or without a body: gh loads the recovered
    # input over --body / --body-file after reading them, so the signed
    # body (and the parent reference) would be replaced.
    for f in ${GH_BODY_FROM_GH[@]+"${GH_BODY_FROM_GH[@]}"}; do
        if [ "$f" = --recover ]; then
            echo "❌ Error: --recover makes gh load the recovered input over any --body / --body-file, so the $1 would go out without the signature this wrapper adds." >&2
            echo "   Pass --no-signature to recover it unsigned, or create the $1 again with --body / --body-file." >&2
            return 0
        fi
    done
    if [ "$GH_BODY_INDEX" -ge 0 ] || [ "$GH_BODY_FILE_INDEX" -ge 0 ]; then
        return 1
    fi
    [ ${#GH_BODY_FROM_GH[@]} -gt 0 ] || return 1
    echo "❌ Error: ${GH_BODY_FROM_GH[*]} with no --body / --body-file lets gh write the $1 body, which this wrapper cannot sign." >&2
    echo "   Give the body with --body or --body-file (it is signed), or pass --no-signature to create the $1 unsigned." >&2
    return 0
}

# No pipe: a `printf | grep -q` under pipefail can lose the match when
# grep exits early and printf takes SIGPIPE on a long body.
gh_body_is_signed() {  # <marker>
    if [ "$GH_BODY_INDEX" -ge 0 ]; then
        [[ "${GH_ARGS[$GH_BODY_INDEX]}" == *"$1"* ]]
    elif [ "$GH_BODY_FILE_INDEX" -ge 0 ]; then
        grep -Fq -- "$1" "${GH_ARGS[$GH_BODY_FILE_INDEX]}"
    else
        return 1
    fi
}
