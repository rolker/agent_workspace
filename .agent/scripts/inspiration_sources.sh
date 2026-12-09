#!/usr/bin/env bash
# .agent/scripts/inspiration_sources.sh
# Summary: The inspiration tracker's file work for accounts, websites and suggested sources: new repositories, visits, suggestions, clone paths and the confirmed registry append (issue 730)
#
# The inspiration-tracker skill (.claude/skills/inspiration-tracker/SKILL.md)
# does the network reads and the judgment; this script does the parts a
# test can check. It makes no network call and runs no gh.
#
# Usage:
#   inspiration_sources.sh new-repos --digest <file> --listing <file> [--filter <tokens>]
#       Print, one per line, the repositories of the listing that the
#       digest's `## Known Repositories` section does not hold. The listing
#       has one line per repository: `<owner/repo><TAB><fork><TAB><archived>`,
#       fork and archived each `true` or `false`. <tokens> is the entry's
#       filter, space-separated: name globs (matched against the part after
#       the last `/`; none means `*`, several mean any) and the words
#       `include-forks` and `include-archived`. Forks and archived
#       repositories are left out unless the matching word is there.
#       Exit 10, printing nothing, when the digest does not exist yet or has
#       no Known Repositories section (the first check: a baseline, nothing
#       is new).
#   inspiration_sources.sh record-known --digest <file> --listing <file> --date <YYYY-MM-DD>
#       Add every repository of the listing (forks and archived ones too)
#       not yet in Known Repositories as `- <owner/repo> (first seen <date>)`,
#       creating the section (before `## Pending Review`, else at the end)
#       when missing. A second run with the same listing changes nothing.
#   inspiration_sources.sh last-visit --digest <file>
#       Print the newest `### YYYY-MM-DD` entry of the `## Visits` section
#       (its date line, then its text). Exit 1 when there is none, the
#       digest not existing yet included (a first visit).
#   inspiration_sources.sh record-visit --digest <file> --date <YYYY-MM-DD> --summary-file <file>
#       Append one dated entry to `## Visits` (created as for record-known).
#       Refuses an empty summary, one over 1200 characters, one with a line
#       starting `>` (a quote), a code fence, a heading or a control
#       character (a tab or a CR too), and a date the
#       digest already has or one older than its newest visit, so a digest
#       never becomes a copy of page text and stays newest last. A second
#       visit on one day is refused, not merged: the day's first summary
#       stands.
#   inspiration_sources.sh suggest --file <target> (--url <url> | --url-file <file>)
#                                  (--reason <text> | --reason-file <file>)
#                                  [--date <YYYY-MM-DD>] [--root <dir>] [--known <registry>]...
#       Append `- [suggested source] <url> -- <reason> (suggested <date>)`
#       under the target's `## Pending Review` heading, changing nothing else
#       in it. The target is a source's digest (`inspiration_<name>_digest.md`,
#       which must have that heading) or a `suggestions.md` in the private
#       folder of the root of <dir> (default: the current directory; see
#       private_folder.sh path), created with Pending Review and Skipped
#       sections when missing, after the dedupe below. Refuses any
#       other target, and above all a registry (`inspiration_registry.yml`)
#       or a private list (`private_list`), by name or through a link.
#       Exit 4, writing nothing, when the target already has the URL (in any
#       section, Skipped included), another digest or suggestions.md in the
#       target's folder or a --known registry's folder has it as a
#       `[suggested source]` line (pending, added or declined there), or a
#       --known registry already tracks it. Both sides of each compare are
#       normalised the same way (no scheme, `www.`, trailing `/` or `.git`;
#       lower case); a suggestion line's URL is read whole, a URL in prose
#       without the punctuation that ends it.
#       --url-file and --reason-file read the URL and the reason from a file
#       (one line each): text found on the web never goes on a command line.
#       The reason is one line of at most 300 characters, not only blanks,
#       with no control character (a tab or a CR too).
#       The URL must pass the URL allowlist below.
#   inspiration_sources.sh searchable [--root <dir>] [--registry <public registry> --name <name>] [--terms-file <file>]
#       Whether a web search may use an entry or search terms, by the rule in
#       .agent/knowledge/private_research.md (Searching): exit 0 it may, 1
#       the entry or a term counts as private (no search), 2 stop (a private
#       list that cannot be read). <name> by private_folder.sh is-private:
#       0 private, 3 public, 1 (no answer) public only when the public
#       registry has an entry named <name>, 2 stop. Each line of the terms
#       file is checked with is-private --within (a private topic or source
#       of the root's list contained anywhere in the term; case, Unicode
#       composition and separators ignored: NFKC, casefold, non-alphanumerics
#       removed) and the whole file with private_folder.sh scan (a private
#       source of any root's list named as a word in it).
#   inspiration_sources.sh check-url --url-file <file>
#       Exit 0 when the file's one line passes the URL allowlist, 2 when not:
#       the check before the skill pastes a URL into a command.
#   inspiration_sources.sh clone-dir --host <host> --repo <owner/repo>
#       Print the clone's path under the scratchpad: `inspiration/<owner/repo>`
#       for github.com, `inspiration/<host>/<owner/repo>` for any other host.
#   inspiration_sources.sh register --registry <file> --name <name> --entry-file <file> --confirmed <name>
#       The one writer of a registry entry. Refuses unless --confirmed equals
#       --name (the owner's yes for that source), a name the registry holds,
#       and an entry whose fields do not fit its kind or their allowlists.
#       The entry file holds the entry's fields, unindented (`kind: website`,
#       `url: ...`), with list items as `  - item` lines under an empty key;
#       block and flow values, a double-quoted value with a backslash and
#       any control character are refused. They are appended under
#       `projects:` (the file is created when missing), each value and item
#       a single-quoted YAML scalar. This only stops an accidental append:
#       the rule that a source joins a list only on the owner's yes is
#       the skill's (step 11).
#
# The allowlists (register and suggest refuse any other value):
#   host     a DNS name, optionally :port
#   repo     owner/name, GitLab subgroups a/b/c, sourcehut ~owner/name;
#            segments of letters, digits, . _ - and none `.` or `..`
#   account  one such segment
#   url      https:// only, a DNS host, then letters, digits and
#            - . _ ~ : / ? # @ ! & ( ) * + , ; = % (no blank, quote,
#            backtick, $, backslash, [ ] (a curl glob) or control character)
#   filter   letters, digits, . _ - * ? [ ] and blanks
#   name     a letter, then letters, digits, . _ -; not yes, no, true,
#            false, null, on, off, y or n (YAML would read the key as a
#            boolean or null)
#   A value that passes is safe to paste into a command; the skill
#   single-quotes it anyway.
#
# Exit: 0 done, 1 none found (last-visit) or counts as private (searchable),
#       2 a usage error, a refusal or a stop, 4 already suggested or tracked
#       (suggest), 10 baseline (new-repos).
#
# Run the tests: bash .agent/scripts/tests/test_inspiration_sources.sh

set -euo pipefail

PROG="inspiration_sources.sh"
die() { echo "$PROG: $*" >&2; exit 2; }

usage() {
    # The header from `Usage:` through the exit codes, however long it grows.
    sed -n '/^# Usage:$/,/^# Run the tests:/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
    exit 2
}

# --- helpers ---------------------------------------------------------------

need_file() {  # <flag> <path>
    [[ -n "$2" ]] || die "$1 is required"
    [[ -f "$2" && -r "$2" ]] || die "$1: cannot read $2"
}

check_date() {  # <date>
    [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "--date must be YYYY-MM-DD, not '$1'"
}

# --- the field allowlists ----------------------------------------------------
# Every host, repository path, account, URL, filter and name that `register`
# or `suggest` takes passes one of these, and these are the only checks: a
# value that passes holds no blank, quote, backtick, `$`, `\` or control
# character, so the skill may paste it into a command (single-quoted anyway).
# The checks run in the C locale, so a letter range means ASCII letters only.

SEG='[A-Za-z0-9._-]+'
LABEL='[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?'
HOST_RE="^${LABEL}(\\.${LABEL})*(:[0-9]{1,5})?\$"
# What may follow a URL's host: RFC 3986's characters, less the quote and
# `[` `]`, which curl would read as a glob range (the skill passes -g too).
URL_TAIL_RE='^([/?#][A-Za-z0-9._~:/?#@!&()*+,;=%-]*)?$'
FILTER_RE='^[]A-Za-z0-9._*?[ -]*$'

has_cntrl() {  # <text>: true when it holds a control character
    local LC_ALL=C
    [[ "$1" == *[[:cntrl:]]* ]]
}
valid_host() {  # <host>: a DNS name, an optional :port
    local LC_ALL=C
    [[ "$1" =~ $HOST_RE ]]
}
no_dot_segments() {  # <path>: no `.` or `..` segment
    local seg segs
    IFS=/ read -ra segs <<< "$1"
    for seg in "${segs[@]}"; do [[ "$seg" != . && "$seg" != .. ]] || return 1; done
}
valid_repo() {  # <owner/repo>, GitLab subgroups a/b/c, sourcehut ~owner/repo
    local LC_ALL=C
    [[ "$1" =~ ^~?${SEG}(/${SEG})+$ ]] && no_dot_segments "$1"
}
valid_account() {  # <account>: one segment
    local LC_ALL=C
    [[ "$1" =~ ^${SEG}$ ]] && no_dot_segments "$1"
}
valid_url() {  # <url>: https only, a DNS host, then RFC 3986 characters less the quote
    local LC_ALL=C rest host
    [[ "$1" == https://* ]] || return 1
    rest="${1#https://}"; host="${rest%%[/?#]*}"
    valid_host "$host" && [[ "${rest:${#host}}" =~ $URL_TAIL_RE ]]
}
valid_filter() {  # <tokens>: name globs and words, no shell character but * ? [ ]
    local LC_ALL=C
    [[ "$1" =~ $FILTER_RE ]]
}
# A registry key: a letter first, then letters, digits, `.`, `_` and `-`, and
# no word YAML reads as a boolean or null (a number cannot start with a
# letter), so the key stays the string it was meant to be and two names
# never load as one key.
valid_name() {  # <name>
    local LC_ALL=C
    [[ "$1" =~ ^[A-Za-z][A-Za-z0-9._-]*$ ]] || return 1
    case "${1,,}" in y|n|yes|no|true|false|null|on|off) return 1 ;; esac
}

# Run <command...> into a temporary file beside <file> and move it over
# <file> only when the command succeeded, so a failed producer leaves the
# file as it was. A link is followed: its target is replaced, the link kept.
# The temporary file starts as a copy of <file> (`cp -p`, POSIX), so it has
# <file>'s mode before the producer's output replaces its text, and it is
# removed when the run is interrupted (INT, TERM, HUP).
replace_with() {  # <file> <command...>
    local f tmp
    f="$(readlink -f -- "$1")" || die "cannot resolve $1"
    shift
    tmp="$(mktemp "$(dirname -- "$f")/.inspiration_sources.XXXXXX")" || die "cannot write beside $f"
    # shellcheck disable=SC2064  # the path is fixed now, quoted with %q
    trap "rm -f -- $(printf '%q' "$tmp"); exit 130" INT
    # shellcheck disable=SC2064
    trap "rm -f -- $(printf '%q' "$tmp"); exit 143" TERM
    # shellcheck disable=SC2064
    trap "rm -f -- $(printf '%q' "$tmp"); exit 129" HUP
    if [[ -e "$f" ]] && ! cp -p -- "$f" "$tmp"; then
        rm -f "$tmp"; die "cannot copy $f to keep its mode; it is left as it was"
    fi
    if ! "$@" > "$tmp"; then
        rm -f "$tmp"
        die "writing $f failed; it is left as it was"
    fi
    mv -f "$tmp" "$f" || { rm -f "$tmp"; die "cannot replace $f"; }
    trap - INT TERM HUP
}

# Validate a listing; print its lines (owner/repo TAB fork TAB archived).
read_listing() {  # <file>
    awk -F'\t' '
        /^[[:space:]]*$/ { next }
        NF != 3 || $1 !~ /^[A-Za-z0-9._-]+(\/[A-Za-z0-9._-]+)+$/ ||
        ($2 != "true" && $2 != "false") || ($3 != "true" && $3 != "false") {
            printf "listing line %d is not <owner/repo><TAB>true|false<TAB>true|false\n", NR > "/dev/stderr"
            bad = 1; exit
        }
        { print }
        END { exit bad ? 2 : 0 }
    ' "$1" || die "the listing $1 is malformed; nothing compared or recorded"
}

# Print the names in the digest's Known Repositories section; exit 1 when
# the digest has no such section.
known_names() {  # <digest>
    awk '
        /^## / { insec = ($0 ~ /^## Known Repositories[[:space:]]*$/); if (insec) found = 1; next }
        insec && /^- / {
            n = substr($0, 3); sub(/ \(first seen [^)]*\)[[:space:]]*$/, "", n)
            sub(/[[:space:]]+$/, "", n); print n
        }
        END { exit found ? 0 : 1 }
    ' "$1"
}

# Insert text (from a file) at the end of section <heading>; when the file
# has no such section, add it before `## Pending Review`, else at the end.
# <sep> 1 puts a blank line between the section's last line and the text.
add_to_section() {  # <file> <heading> <text-file> [<sep>]
    local f="$1" heading="$2" text="$3" sep="${4:-0}"
    awk -v heading="$heading" -v textfile="$text" -v sep="$sep" '
        # A heading is matched with its trailing blanks (and a CR) ignored,
        # as the section checks elsewhere match it.
        function trim(s) { sub(/[[:space:]]+$/, "", s); return s }
        function p(s) { print s; lastp = s; printed = 1 }
        function emit_text(   line) {
            if (trim(lastp) == heading || (sep && trim(lastp) != "")) p("")
            while ((getline line < textfile) > 0) p(line)
            close(textfile)
        }
        function flush_blanks() { while (blanks > 0) { p(""); blanks-- } }
        BEGIN { has = 0 }
        { lines[NR] = $0 }
        trim($0) == heading { has = 1 }
        END {
            insec = 0; done = 0; blanks = 0; printed = 0
            for (i = 1; i <= NR; i++) {
                l = lines[i]
                if (has && !done && insec && l ~ /^## /) {
                    emit_text(); p(""); blanks = 0; done = 1; insec = 0
                }
                if (!has && !done && l ~ /^## Pending Review[[:space:]]*$/) {
                    flush_blanks(); p(heading); emit_text(); p(""); done = 1
                }
                if (insec) {
                    if (l ~ /^[[:space:]]*$/) { blanks++; continue }
                    flush_blanks()
                }
                p(l)
                if (has && !done && trim(l) == heading) { insec = 1 }
            }
            if (!done) {
                if (has) emit_text()
                else {
                    if (printed && lastp !~ /^[[:space:]]*$/) p("")
                    p(heading); emit_text()
                }
            }
        }
    ' "$f"
}

# A URL or registry value as one comparable form: no scheme, no `www.`, no
# trailing slash or `.git`, lower case.
norm_url() {
    local u="${1,,}"
    u="${u#http://}"; u="${u#https://}"; u="${u#www.}"
    while [[ "$u" == */ ]]; do u="${u%/}"; done
    u="${u%.git}"
    printf '%s\n' "$u"
}

# Print the URLs a digest or suggestions.md holds, as written, one per line.
# A `[suggested source]` line's URL field is taken whole (a `)` or `!` at
# its end is part of it). With <prose> 1, a URL anywhere else in the text is
# taken too, less what ends it in a sentence: `.,;:!?"'>]`, and a `)` that
# closes no `(` in the URL, so `(see https://x/a).` gives https://x/a and
# `https://x/Foo_(bar).` gives https://x/Foo_(bar).
file_urls() {  # <file> <prose 0|1>
    awk -v prose="$2" '
        function trimmed(u,   c, x, o) {
            while (u != "") {
                c = substr(u, length(u), 1)
                if (index(".,;:!?\"\047>]", c)) { u = substr(u, 1, length(u) - 1); continue }
                if (c == ")") {
                    x = u; o = gsub(/\(/, "", x); x = u
                    if (o < gsub(/\)/, "", x)) { u = substr(u, 1, length(u) - 1); continue }
                }
                break
            }
            return u
        }
        { sub(/\r$/, ""); rest = $0 }
        /^- \[suggested source\] [^[:space:]]/ {
            u = substr($0, 22); sub(/[[:space:]].*$/, "", u); print u
            rest = substr($0, 22 + length(u))
        }
        prose {
            while (match(rest, /https?:\/\/[^[:space:]]+/)) {
                u = trimmed(substr(rest, RSTART, RLENGTH)); rest = substr(rest, RSTART + RLENGTH)
                if (u != "") print u
            }
        }
    ' "$1"
}

# awk: the key of a registry entry line (`  <name>:`), with an inline
# comment, a quoted key and a CR read as YAML reads them; "" for any other
# line. Shared by the duplicate-name check and registry_ids.
# shellcheck disable=SC2016  # awk code, not shell
KEY_AWK_FN='
    function entry_key(l,   k) {
        sub(/\r$/, "", l)
        if (l !~ /^  [^ #]/) return ""
        l = substr(l, 3); sub(/[[:space:]]+#.*$/, "", l); sub(/[[:space:]]+$/, "", l)
        if (l !~ /:$/) return ""
        k = substr(l, 1, length(l) - 1); sub(/[[:space:]]+$/, "", k)
        if (k ~ /^\047([^\047]|\047\047)*\047$/) { k = substr(k, 2, length(k) - 2); gsub(/\047\047/, "\047", k); return k }
        if (k ~ /^"[^"\\]*"$/) return substr(k, 2, length(k) - 2)
        if (k ~ /[:\047"]/) return ""
        return k
    }
'

# Print the names (keys) of a registry's entries, one per line.
registry_keys() {  # <registry>
    awk "$KEY_AWK_FN"'{ k = entry_key($0); if (k != "") print k }' "$1"
}

# Print the identifiers a registry tracks, one per line, normalised: a
# repository as <host>/<owner/repo>, an account as <host>/<account>, a
# website by its url.
registry_ids() {  # <registry>
    awk "$KEY_AWK_FN"'
        # The value: its inline comment dropped first, then its quotes.
        function val(s) {
            sub(/\r$/, "", s)
            sub(/^[^:]*:[[:space:]]*/, "", s); sub(/[[:space:]]+#.*$/, "", s); sub(/[[:space:]]+$/, "", s)
            if (s ~ /^\047.*\047$/) { s = substr(s, 2, length(s) - 2); gsub(/\047\047/, "\047", s) }
            else if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2)
            return s
        }
        function flush() {
            if (!inentry) return
            h = (host == "" ? "github.com" : host)
            if (url != "") print url
            if (repo != "") print h "/" repo
            if (account != "") print h "/" account
            inentry = 0; host = repo = account = url = ""
        }
        entry_key($0) != "" { flush(); inentry = 1; next }
        /^[^ #]/ { flush(); next }
        inentry && /^    host:/ { host = val($0) }
        inentry && /^    repo:/ { repo = val($0) }
        inentry && /^    account:/ { account = val($0) }
        inentry && /^    url:/ { url = val($0) }
        END { flush() }
    ' "$1" | while IFS= read -r id; do norm_url "$id"; done
}

# Read an entry file. mode=check validates it against its kind and prints
# `ok`, and refuses a list under a field that holds one value (kind, type,
# description, host, repo, account, url, filter); mode=values prints
# `<key><TAB><value>` for each scalar field and each list item, its quotes
# taken off, so an item passes its field's allowlist as a value does; mode=emit prints its lines for the registry, indented,
# with every value and list item a single-quoted YAML scalar (`'` doubled),
# which has no escapes: text such as `Review: loops`, ` # `, a backslash or
# a leading `*` or `&` stays the plain string it was meant to be. A value
# given single-quoted is read as YAML reads it; one given double-quoted is
# taken only with no backslash in it (then it holds no escape, and is
# written again single-quoted). A control character (a tab or a CR too) is
# refused anywhere. Block (`|`, `>`) and flow (`[`, `{`) values are
# refused: write a list as `- item` lines.
# shellcheck disable=SC2016  # awk code, not shell
ENTRY_AWK='
    function quoted(v) { return v ~ /^\047([^\047]|\047\047)*\047$/ || v ~ /^"[^"\\]*"$/ }
    function unq(v) {
        if (v ~ /^\047([^\047]|\047\047)*\047$/) { v = substr(v, 2, length(v) - 2); gsub(/\047\047/, "\047", v); return v }
        if (v ~ /^"[^"\\]*"$/) return substr(v, 2, length(v) - 2)
        return v
    }
    function q(v) { v = unq(v); gsub(/\047/, "\047\047", v); return "\047" v "\047" }
    function err(m) { print "entry line " NR ": " m > "/dev/stderr"; bad = 1 }
    function shape(v, what) {
        if (v ~ /^"/ && index(v, "\\")) { err(what " is double-quoted with a backslash; write it single-quoted or plain"); return 0 }
        if (!quoted(v) && v ~ /^[|>[{]/) { err(what " is a block or flow value; write a list as `- item` lines"); return 0 }
        if (!quoted(v) && v ~ /^["\047]/) { err(what " has an unbalanced quote"); return 0 }
        return 1
    }
    /[[:cntrl:]]/ { err("a control character (a tab or a CR too)"); next }
    /^[[:space:]]*$/ { next }
    /^[[:space:]]*#/ { if (mode == "emit") print "    " $0; next }
    /^[a-z_]+:([[:space:]]|$)/ {
        k = $0; sub(/:.*/, "", k)
        v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v)
        if (k in seen) err("field " k " is given twice")
        seen[k] = 1
        if (!shape(v, "field " k)) next
        val[k] = unq(v); listkey = (v == "" ? k : "")
        if (mode == "emit") print "    " k ":" (v == "" ? "" : " " q(v))
        next
    }
    /^[[:space:]]+- / {
        if (listkey == "") { err("a list item under no empty key"); next }
        it = $0; sub(/^[[:space:]]+-[[:space:]]+/, "", it); sub(/[[:space:]]+$/, "", it)
        if (!shape(it, "the item")) next
        listed[listkey] = 1
        if (mode == "emit") print "      - " q(it)
        if (mode == "values") print listkey "\t" unq(it)
        next
    }
    { err("not a field (key: value), a list item (  - item) or a comment") }
    END {
        if (bad) exit 2
        if (mode == "emit") exit 0
        if (mode == "values") { for (k in val) if (val[k] != "") print k "\t" val[k]; exit 0 }
        n = split("kind type description host repo account url filter", one, " ")
        for (i = 1; i <= n; i++) if (one[i] in listed) { print "field " one[i] " is one value, not a list" > "/dev/stderr"; exit 2 }
        kind = ("kind" in val) ? val["kind"] : "repository"
        if (kind != "repository" && kind != "account" && kind != "website") { print "kind must be repository, account or website" > "/dev/stderr"; exit 2 }
        need["repository"] = "type repo"; need["account"] = "host account"; need["website"] = "url"
        n = split(need[kind] " description", req, " ")
        for (i = 1; i <= n; i++) if (!(req[i] in val) || val[req[i]] == "") { print "a " kind " entry needs " req[i] > "/dev/stderr"; exit 2 }
        if (kind == "repository" && val["type"] != "fork" && val["type"] != "inspiration") { print "type must be fork or inspiration" > "/dev/stderr"; exit 2 }
        if (kind != "repository" && ("type" in val) && val["type"] != "inspiration") { print "an " kind " entry is inspiration-style only" > "/dev/stderr"; exit 2 }
        print "ok"
    }
'

# --- subcommands -------------------------------------------------------------

cmd_new_repos() {
    local digest="" listing="" filter="" tok
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --digest) digest="${2-}"; shift 2 || die "--digest needs a value" ;;
            --listing) listing="${2-}"; shift 2 || die "--listing needs a value" ;;
            --filter) filter="${2-}"; shift 2 || die "--filter needs a value" ;;
            *) die "new-repos: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$digest" ]] || die "--digest is required"
    need_file --listing "$listing"
    local forks=false archived=false globs=() toks=()
    # Split on blanks with read -a, never an unquoted expansion: a glob such
    # as `beta-*` must reach the match below, not the files of the cwd.
    read -r -a toks <<< "$filter"
    for tok in "${toks[@]+"${toks[@]}"}"; do
        case "$tok" in
            include-forks) forks=true ;;
            include-archived) archived=true ;;
            include-*) die "unknown filter word '$tok' (include-forks, include-archived)" ;;
            *) globs+=("$tok") ;;
        esac
    done
    [[ ${#globs[@]} -gt 0 ]] || globs=('*')
    local rows known
    rows="$(read_listing "$listing")"
    [[ ! -e "$digest" ]] || need_file --digest "$digest"
    if [[ ! -e "$digest" ]] || ! known="$(known_names "$digest")"; then
        echo "$PROG: $digest has no Known Repositories yet: first check, a baseline" >&2
        exit 10
    fi
    local name fork arch base g hit
    declare -A seen=()
    while IFS= read -r name; do [[ -n "$name" ]] && seen["$name"]=1; done <<< "$known"
    while IFS=$'\t' read -r name fork arch; do
        [[ -n "$name" ]] || continue
        [[ -z "${seen[$name]+x}" ]] || continue
        [[ "$fork" == false || "$forks" == true ]] || continue
        [[ "$arch" == false || "$archived" == true ]] || continue
        base="${name##*/}"; hit=false
        for g in "${globs[@]}"; do
            # shellcheck disable=SC2053  # the glob is meant to match
            if [[ "$base" == $g ]]; then hit=true; break; fi
        done
        # A repository is printed once, even when overlapping pages listed it twice.
        if [[ "$hit" == true ]]; then printf '%s\n' "$name"; seen["$name"]=1; fi
    done <<< "$rows"
    return 0
}

cmd_record_known() {
    local digest="" listing="" date=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --digest) digest="${2-}"; shift 2 || die "--digest needs a value" ;;
            --listing) listing="${2-}"; shift 2 || die "--listing needs a value" ;;
            --date) date="${2-}"; shift 2 || die "--date needs a value" ;;
            *) die "record-known: unknown argument '$1'" ;;
        esac
    done
    need_file --digest "$digest"
    need_file --listing "$listing"
    check_date "$date"
    local rows known="" name rest text
    rows="$(read_listing "$listing")"
    known="$(known_names "$digest")" || true
    declare -A seen=()
    while IFS= read -r name; do [[ -n "$name" ]] && seen["$name"]=1; done <<< "$known"
    text="$(mktemp)"
    # shellcheck disable=SC2064
    trap "rm -f '$text'" EXIT
    while IFS=$'\t' read -r name rest; do
        [[ -n "$name" && -z "${seen[$name]+x}" ]] || continue
        seen["$name"]=1
        printf -- '- %s (first seen %s)\n' "$name" "$date" >> "$text"
    done <<< "$rows"
    if [[ ! -s "$text" ]] && known_names "$digest" >/dev/null; then
        return 0   # nothing new, section present: nothing changes
    fi
    replace_with "$digest" add_to_section "$digest" "## Known Repositories" "$text"
}

cmd_last_visit() {
    local digest=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --digest) digest="${2-}"; shift 2 || die "--digest needs a value" ;;
            *) die "last-visit: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$digest" ]] || die "--digest is required"
    # No digest yet is a first visit, as is a digest with no visit.
    if [[ ! -e "$digest" && ! -L "$digest" ]]; then
        echo "$PROG: $digest does not exist yet: no recorded visit" >&2
        exit 1
    fi
    need_file --digest "$digest"
    # A CR (a CRLF digest) is dropped from every line before it is read.
    awk '
        { sub(/\r$/, "") }
        /^## / { insec = ($0 ~ /^## Visits[[:space:]]*$/); cur = ""; next }
        !insec { next }
        /^### [0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*$/ {
            cur = $2; n++; dates[n] = cur; body[cur] = ""; next
        }
        cur != "" { body[cur] = body[cur] $0 "\n" }
        END {
            if (n == 0) exit 1
            best = dates[1]
            for (i = 2; i <= n; i++) if (dates[i] >= best) best = dates[i]
            t = body[best]; sub(/^\n+/, "", t); sub(/\n+$/, "", t)
            print "### " best; print t
        }
    ' "$digest" || { echo "$PROG: $digest has no recorded visit" >&2; exit 1; }
}

cmd_record_visit() {
    local digest="" date="" summary=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --digest) digest="${2-}"; shift 2 || die "--digest needs a value" ;;
            --date) date="${2-}"; shift 2 || die "--date needs a value" ;;
            --summary-file) summary="${2-}"; shift 2 || die "--summary-file needs a value" ;;
            *) die "record-visit: unknown argument '$1'" ;;
        esac
    done
    need_file --digest "$digest"
    need_file --summary-file "$summary"
    check_date "$date"
    local chars
    chars="$(tr -d '\n' < "$summary" | wc -m)"
    [[ "$(tr -d '[:space:]' < "$summary" | wc -c)" -gt 0 ]] || die "the summary is empty"
    [[ "$chars" -le 1200 ]] || die "the summary is $chars characters, over 1200: write a few plain sentences, not page text"
    if grep -qE '^[[:space:]]*>' "$summary"; then die "the summary has a quoted line ('>'): summarise, never quote"; fi
    if grep -qE '^[[:space:]]*(```|~~~)' "$summary"; then die "the summary has a code fence: summarise, never copy"; fi
    if grep -qE '^[[:space:]]*#' "$summary"; then die "the summary has a heading line: plain sentences only"; fi
    if LC_ALL=C grep -q '[[:cntrl:]]' "$summary"; then die "the summary has a control character (a tab or a CR too): plain sentences only"; fi
    local newest
    newest="$(awk '
        { sub(/\r$/, "") }
        /^## / { insec = ($0 ~ /^## Visits[[:space:]]*$/); next }
        insec && /^### [0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*$/ { if ($2 > m) m = $2 }
        END { print m }
    ' "$digest")"
    if [[ -n "$newest" && ! "$date" > "$newest" ]]; then
        die "the digest already has a visit on $newest; a new visit must be dated after it (a second visit on one day is not recorded: the day's first summary stands)"
    fi
    local text
    text="$(mktemp)"
    # shellcheck disable=SC2064
    trap "rm -f '$text'" EXIT
    { printf '### %s\n\n' "$date"; sed -e '/./,$!d' "$summary" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'; } > "$text"
    replace_with "$digest" add_to_section "$digest" "## Visits" "$text" 1
}

cmd_suggest() {
    local target="" url="" reason="" url_file="" reason_file="" date="" root="" known=() k
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --file) target="${2-}"; shift 2 || die "--file needs a value" ;;
            --url) url="${2-}"; shift 2 || die "--url needs a value" ;;
            --reason) reason="${2-}"; shift 2 || die "--reason needs a value" ;;
            --url-file) url_file="${2-}"; shift 2 || die "--url-file needs a value" ;;
            --reason-file) reason_file="${2-}"; shift 2 || die "--reason-file needs a value" ;;
            --date) date="${2-}"; shift 2 || die "--date needs a value" ;;
            --root) root="${2-}"; shift 2 || die "--root needs a value" ;;
            --known) known+=("${2-}"); shift 2 || die "--known needs a value" ;;
            *) die "suggest: unknown argument '$1'" ;;
        esac
    done
    # Text found on the web reaches this script in a file, never on a
    # command line where a shell would run a `$(...)` or backtick in it.
    if [[ -n "$url_file" ]]; then
        [[ -z "$url" ]] || die "give --url or --url-file, not both"
        need_file --url-file "$url_file"
        url="$(cat -- "$url_file")"
    fi
    if [[ -n "$reason_file" ]]; then
        [[ -z "$reason" ]] || die "give --reason or --reason-file, not both"
        need_file --reason-file "$reason_file"
        reason="$(cat -- "$reason_file")"
    fi
    [[ -n "$target" ]] || die "--file is required"
    valid_url "$url" || die "--url must be one https URL of plain URL characters (no blank, quote, backtick, \$ or backslash)"
    [[ -n "${reason//[[:space:]]/}" && "$reason" != *$'\n'* && ${#reason} -le 300 ]] || die "--reason must be one line of at most 300 characters"
    ! has_cntrl "$reason" || die "--reason has a control character (a tab or a CR too)"
    [[ -n "$date" ]] || date="$(date +%F)"
    check_date "$date"
    # The target, and where a link leads, is never a registry or a private list.
    local base real rbase
    base="$(basename -- "$target")"
    # A target that cannot be resolved is refused: its unresolved path
    # could pass the checks below while a link sends the write elsewhere.
    real="$(readlink -f -- "$target")" || die "refused: cannot resolve $target"
    rbase="$(basename -- "$real")"
    for b in "$base" "$rbase"; do
        case "$b" in
            inspiration_registry.yml|private_list)
                die "refused: $target is a tracked list; a suggestion never joins one (the add flow, step 11, does that on the owner's yes)" ;;
        esac
    done
    local kind
    if [[ "$base" == suggestions.md && "$rbase" == suggestions.md ]]; then
        kind=suggestions
    elif [[ "$base" =~ ^inspiration_[A-Za-z0-9._-]+_digest\.md$ && "$rbase" == "$base" ]]; then
        kind=digest
    else
        die "refused: $target is neither a source's digest (inspiration_<name>_digest.md) nor a private suggestions.md"
    fi
    if [[ "$kind" == digest ]]; then
        need_file --file "$target"
        grep -qE '^## Pending Review[[:space:]]*$' "$target" || die "refused: $target has no '## Pending Review' heading"
    else
        # A suggestions.md lives only in a root's private folder, never in
        # a work tree where it could be committed.
        local pf pf_real dir_real
        pf="$("$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/private_folder.sh" path --dir "${root:-$PWD}")" \
            || die "refused: no private folder for the root ${root:-$PWD}; a suggestions.md is written only there"
        pf_real="$(readlink -f -- "$pf")" || die "refused: cannot resolve the private folder $pf"
        dir_real="$(readlink -f -- "$(dirname -- "$real")" 2>/dev/null)" || dir_real=""
        [[ -n "$dir_real" && "$dir_real" == "$pf_real" ]] \
            || die "refused: $target is not in the private folder of the root ${root:-$PWD} ($pf)"
        if [[ -e "$target" ]]; then
            need_file --file "$target"
            grep -qE '^## Pending Review[[:space:]]*$' "$target" || die "refused: $target has no '## Pending Review' heading"
        fi
    fi
    # Already suggested or decided here, or already tracked: nothing to add.
    # Both sides of every compare go through norm_url, the new URL as given.
    local nurl
    nurl="$(norm_url "$url")"
    # Each list is read whole before it is searched: a `producer | grep -q`
    # under pipefail fails when grep stops early and the producer dies of
    # SIGPIPE, which would read as "not found" and let a duplicate through.
    local found_urls="" more have
    if [[ -e "$target" ]]; then
        found_urls="$(file_urls "$target" 1)" || die "cannot read $target"
    fi
    # A suggestion pending or declined in another digest (or suggestions.md)
    # of the target's folder, or of a --known registry's folder, is not
    # suggested again either: its `[suggested source]` lines are read.
    local dirs=() d f
    dirs+=("$(dirname -- "$real")")
    for k in "${known[@]+"${known[@]}"}"; do dirs+=("$(dirname -- "$k")"); done
    for d in "${dirs[@]}"; do
        for f in "$d"/inspiration_*_digest.md "$d"/suggestions.md; do
            [[ -f "$f" && "$(readlink -f -- "$f")" != "$real" ]] || continue
            more="$(file_urls "$f" 0)" || die "cannot read $f"
            found_urls+=$'\n'"$more"
        done
    done
    have="$(while IFS= read -r u; do
        if [[ -n "$u" ]]; then norm_url "$u"; fi
    done <<< "$found_urls")"
    if grep -qxF -- "$nurl" <<< "$have"; then
        echo "$PROG: $url was suggested or decided before (in $target or a digest beside it); nothing written" >&2
        exit 4
    fi
    for k in "${known[@]+"${known[@]}"}"; do
        [[ -e "$k" ]] || continue
        need_file --known "$k"
        have="$(registry_ids "$k")" || die "cannot read the registry $k"
        if grep -qxF -- "$nurl" <<< "$have"; then
            echo "$PROG: $url is already tracked in a registry; nothing written" >&2
            exit 4
        fi
    done
    local text
    text="$(mktemp)"
    # shellcheck disable=SC2064
    trap "rm -f '$text'" EXIT
    printf -- '- [suggested source] %s -- %s (suggested %s)\n' "$url" "$reason" "$date" > "$text"
    # A new suggestions.md is made only now, after every refusal and the
    # dedupe, so a refused or duplicate suggestion leaves no file behind.
    if [[ ! -e "$target" ]]; then
        (umask 077; printf '# Suggested sources\n\n## Pending Review\n\n## Skipped\n' > "$target") || die "cannot create $target"
    fi
    replace_with "$target" add_to_section "$target" "## Pending Review" "$text"
}

cmd_searchable() {
    local registry="" name="" terms="" root="" pfs rc keys line
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --registry) registry="${2-}"; shift 2 || die "--registry needs a value" ;;
            --name) name="${2-}"; shift 2 || die "--name needs a value" ;;
            --terms-file) terms="${2-}"; shift 2 || die "--terms-file needs a value" ;;
            --root) root="${2-}"; shift 2 || die "--root needs a value" ;;
            *) die "searchable: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$name" || -n "$terms" ]] || die "give --name, --terms-file or both"
    root="${root:-$PWD}"
    pfs="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/private_folder.sh"
    if [[ -n "$name" ]]; then
        [[ -n "$registry" ]] || die "--name needs --registry (the root's public registry)"
        rc=0; "$pfs" is-private --dir "$root" "$name" || rc=$?
        case "$rc" in
            0) echo "$PROG: $name counts as private: no search" >&2; exit 1 ;;
            3) ;;
            1)  # No answer on the list: public only by its public registry entry.
                keys=""
                if [[ -e "$registry" ]]; then
                    need_file --registry "$registry"
                    keys="$(registry_keys "$registry")" || die "cannot read $registry"
                fi
                if ! grep -qxF -- "$name" <<< "$keys"; then
                    echo "$PROG: $name is neither answered public nor in the public registry: it counts as private, no search" >&2
                    exit 1
                fi ;;
            *) die "the private list of $root cannot be read (is-private exit $rc): stop" ;;
        esac
    fi
    if [[ -n "$terms" ]]; then
        need_file --terms-file "$terms"
        # Each term against the root's private topics and sources, each
        # one contained anywhere in the term (NFKC, casefolded, non-alphanumerics
        # removed: case, composition and separators ignored)...
        while IFS= read -r line || [[ -n "$line" ]]; do
            line="${line%$'\r'}"
            [[ -n "${line//[[:space:]]/}" ]] || continue
            rc=0; "$pfs" is-private --dir "$root" --within "$line" || rc=$?
            case "$rc" in
                0) echo "$PROG: a search term is on the private list: no search" >&2; exit 1 ;;
                1|3) ;;
                *)  if ! command -v python3 > /dev/null 2>&1; then
                        die "python3 is not available, so the private list of $root cannot be checked against the search terms: stop"
                    fi
                    die "the private list of $root cannot be read (is-private exit $rc): stop" ;;
            esac
        done < "$terms"
        # ...and against every root's private sources, named as a word.
        rc=0; "$pfs" scan < "$terms" > /dev/null || rc=$?
        case "$rc" in
            0) ;;
            1) echo "$PROG: a search term names a private source: no search" >&2; exit 1 ;;
            *) die "the private lists cannot be read (scan exit $rc): stop" ;;
        esac
    fi
    return 0
}

cmd_check_url() {
    local url_file="" url
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --url-file) url_file="${2-}"; shift 2 || die "--url-file needs a value" ;;
            *) die "check-url: unknown argument '$1'" ;;
        esac
    done
    need_file --url-file "$url_file"
    url="$(cat -- "$url_file")"
    valid_url "$url" || die "refused: not one https URL of plain URL characters (no blank, quote, backtick, \$ or backslash)"
}

cmd_clone_dir() {
    local host="" repo=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --host) host="${2-}"; shift 2 || die "--host needs a value" ;;
            --repo) repo="${2-}"; shift 2 || die "--repo needs a value" ;;
            *) die "clone-dir: unknown argument '$1'" ;;
        esac
    done
    host="${host,,}"
    valid_host "$host" || die "--host '$host' is not a host name"
    # The owner may start with `~` (sourcehut: ~user/repo); no `.` or `..` segment.
    valid_repo "$repo" || die "--repo '$repo' is not <owner>/<repo> (no '.' or '..' segment)"
    if [[ "$host" == github.com ]]; then
        printf 'inspiration/%s\n' "$repo"
    else
        printf 'inspiration/%s/%s\n' "${host//:/_}" "$repo"
    fi
}

cmd_register() {
    local registry="" name="" entry="" confirmed="" confirmed_set=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --registry) registry="${2-}"; shift 2 || die "--registry needs a value" ;;
            --name) name="${2-}"; shift 2 || die "--name needs a value" ;;
            --entry-file) entry="${2-}"; shift 2 || die "--entry-file needs a value" ;;
            --confirmed) confirmed="${2-}"; confirmed_set=true; shift 2 || die "--confirmed needs a value" ;;
            *) die "register: unknown argument '$1'" ;;
        esac
    done
    [[ "$confirmed_set" == true ]] || die "refused: no --confirmed; a source joins a registry only on the owner's yes for it"
    valid_name "$name" || die "--name must be one word: a letter, then letters, digits, . _ - (and not yes, no, true, false, null, on or off)"
    [[ "$confirmed" == "$name" ]] || die "refused: --confirmed '$confirmed' is not --name '$name'"
    [[ -n "$registry" ]] || die "--registry is required"
    [[ "$(basename -- "$registry")" == inspiration_registry.yml ]] || die "refused: $registry is not an inspiration_registry.yml"
    # Where a link leads is checked too, as suggest does.
    local real
    if [[ -L "$registry" ]]; then
        real="$(readlink -f -- "$registry")" || die "refused: cannot resolve the link $registry"
        [[ "$(basename -- "$real")" == inspiration_registry.yml ]] \
            || die "refused: $registry leads to $real, not an inspiration_registry.yml"
    fi
    need_file --entry-file "$entry"
    # The entry's fields: unindented `key: value` or `key:` lines, list
    # items (`  - item`) under an empty key, and comment lines.
    local fields k v
    fields="$(awk -v mode=check "$ENTRY_AWK" "$entry")" || die "the entry in $entry does not fit its kind; nothing written"
    [[ "$fields" == ok ]] || die "the entry in $entry could not be read"
    # The fields the skill pastes into commands pass their allowlists, and
    # so does every list item under one of them (check refused such a list;
    # this is the second line of defence).
    fields="$(awk -v mode=values "$ENTRY_AWK" "$entry")" || die "the entry in $entry could not be read"
    while IFS=$'\t' read -r k v; do
        case "$k" in
            host) valid_host "$v" || die "refused: host '$v' is not a host name; nothing written" ;;
            repo) valid_repo "$v" || die "refused: repo '$v' is not <owner>/<repo> of letters, digits, . _ -; nothing written" ;;
            account) valid_account "$v" || die "refused: account '$v' is not one word of letters, digits, . _ -; nothing written" ;;
            url) valid_url "$v" || die "refused: url '$v' is not an https URL of plain URL characters; nothing written" ;;
            filter) valid_filter "$v" || die "refused: filter '$v' holds a character other than letters, digits, . _ - * ? [ ] and blanks; nothing written" ;;
        esac
    done <<< "$fields"
    # Whether the registry exists is decided once, here: every later step
    # follows this answer, so nothing can see a file a step below creates.
    local exists=false
    if [[ -e "$registry" || -L "$registry" ]]; then
        exists=true
        need_file --registry "$registry"
        grep -qE '^projects:[[:space:]]*$' "$registry" || die "refused: $registry has no 'projects:' key"
        if awk '/^projects:[[:space:]]*$/ { p = 1; next } p && /^[^ #]/ { found = 1 } END { exit !found }' "$registry"; then
            die "refused: $registry has a top-level key after projects:; append by hand"
        fi
        local keys
        keys="$(registry_keys "$registry")" || die "cannot read $registry"
        if grep -qxF -- "$name" <<< "$keys"; then
            die "refused: $registry already has an entry named $name"
        fi
    else
        [[ -d "$(dirname -- "$registry")" ]] || die "no folder for $registry: create the records folder first (step 11 says how)"
    fi
    if [[ "$exists" == true ]]; then
        replace_with "$registry" registry_text true "$registry" "$name" "$entry"
        return 0
    fi
    # A new registry: written whole to a temporary file, then linked into
    # place, which fails rather than replace a registry made meanwhile.
    local tmp
    tmp="$(mktemp "$(dirname -- "$registry")/.inspiration_sources.XXXXXX")" || die "cannot write beside $registry"
    if ! registry_text false "$registry" "$name" "$entry" > "$tmp"; then
        rm -f "$tmp"; die "writing $registry failed; nothing written"
    fi
    chmod "$(printf '%o' $(( 0666 & ~8#$(umask) )))" "$tmp" 2>/dev/null || true
    if ! ln -- "$tmp" "$registry" 2>/dev/null; then
        rm -f "$tmp"
        if [[ -e "$registry" || -L "$registry" ]]; then
            die "refused: $registry appeared while it was written; nothing written"
        fi
        die "cannot link the new $registry into place (a file system without hard links?); nothing written"
    fi
    rm -f "$tmp"
}

# Print the registry with the entry appended: the existing text (or a new
# `projects:` key), a blank line, `  <name>:` and the entry's fields.
registry_text() {  # <exists> <registry> <name> <entry>
    if [[ "$1" == true ]]; then
        cat -- "$2" || return 1
        [[ -z "$(tail -c1 -- "$2")" ]] || echo
        echo ""
    else
        echo "projects:"
    fi
    printf '  %s:\n' "$3"
    awk -v mode=emit "$ENTRY_AWK" "$4" || return 1
}

# --- dispatch ----------------------------------------------------------------

[[ $# -gt 0 ]] || usage
sub="$1"; shift
case "$sub" in
    new-repos) cmd_new_repos "$@" ;;
    record-known) cmd_record_known "$@" ;;
    last-visit) cmd_last_visit "$@" ;;
    record-visit) cmd_record_visit "$@" ;;
    suggest) cmd_suggest "$@" ;;
    searchable) cmd_searchable "$@" ;;
    check-url) cmd_check_url "$@" ;;
    clone-dir) cmd_clone_dir "$@" ;;
    register) cmd_register "$@" ;;
    -h|--help) usage ;;
    *) die "unknown subcommand '$sub' (new-repos, record-known, last-visit, record-visit, suggest, searchable, check-url, clone-dir, register)" ;;
esac
