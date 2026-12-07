#!/usr/bin/env bash
# .agent/scripts/_roadmap_issue_rows.sh
# Summary: roadmap_issue_rows and roadmap_unread_table_lines: the one grammar for a roadmap's status-table rows
# Sourced: yes
#
# Sourced helper: the status-table rows of a roadmap that have an Issue
# column (issue #632). Shared by update_roadmap.sh (which marks a row done
# when its issue merges) and sitrep_carried.sh (which reports rows whose
# issues are all closed), so both read one grammar.
#
#   roadmap_issue_rows <file|->
#       One TAB-separated line per data row of every table whose header
#       row has an `Issue` (or `Issues`) cell and a `Status` cell (any
#       order, any other columns; case does not matter):
#         <line>  <issue field>  <status field>  <item>  <issue cell>  <status>  <issues>
#       <line> is the row's line number in the file. The two field numbers
#       are awk -F'|' field numbers (the first cell is field 2), counted
#       with an escaped pipe (\|) inside a cell not taken as a column
#       break. A pipe is escaped when an odd number of backslashes stands
#       before it (`\|`, `\\\|`); after an even number (`\\|`, an escaped
#       backslash) it is a column break. <item> is the `Item` cell, else
#       the first cell. <issues> is
#       the bare #N references in the Issue cell, as numbers separated by
#       spaces (empty when there is none): only a bare #N is this
#       repository's issue, so an `owner/repo#N` is another repository's
#       and is not listed, nor is a #N run into a letter, digit, `_` or
#       another `#` (`#15abc`, `#14#15`); each number is listed once. Cells are trimmed; a TAB or a \037 (the unit
#       separator, which a reader may put in place of TAB to read empty
#       fields) inside one becomes a space.
#
#   roadmap_unread_table_lines <file|->
#       The other table lines: one `<line>\t<text>` line for each line
#       starting with `|` (outside a fenced code block) that no table read
#       above claims: every line of a table with no Issue or no Status
#       column (but its separator row, which names nothing), and of a run
#       of `|` lines with no separator row. <text> is
#       the line as written, a TAB or \037 in it a space. update_roadmap.sh
#       warns when a cell of such a line is exactly the #N it would mark.
#
#   A table is a run of lines starting with `|`; its header is its first
#   line when the second is a separator row (`|---|:-:|`). A table with no
#   Issue or no Status column gives no rows (the `| Line | Check |` and
#   `| Item | Source | Status |` tables, for instance), nor does a table
#   inside a fenced code block. A line's trailing CR is dropped, so a file
#   with CRLF line ends reads as one with LF. Reads only; prints nothing
#   for a file with no such table.

roadmap_issue_rows() { _roadmap_tables 0 "$1"; }
roadmap_unread_table_lines() { _roadmap_tables 1 "$1"; }

# The awk function both readers use for escaped pipes: pipes(s) returns s
# with each escaped pipe (an odd run of backslashes before it) written as
# \001 in place of its last backslash and the pipe, the backslashes before
# that kept; a pipe after an even run is left a column break.
# update_roadmap.sh uses it too, so a row is split the same way when it is
# read and when it is rewritten.
# shellcheck disable=SC2016  # awk source, not shell expansion
_ROADMAP_PIPES_AWK='
    function pipes(s,    o, k) {
        o = ""
        while (match(s, /\\+[|]/)) {
            k = RLENGTH - 1
            o = o substr(s, 1, RSTART - 1 + k - k % 2) (k % 2 ? "\001" : "|")
            s = substr(s, RSTART + RLENGTH)
        }
        return o s
    }
'

# Each line of stdin with its escaped pipes written as \001 (pipes() above).
roadmap_mark_pipes() { awk "$_ROADMAP_PIPES_AWK"'{ print pipes($0) }'; }

# One reader for both: unread=0 prints the rows of the readable tables,
# unread=1 every other table line.
_roadmap_tables() {
    awk -v unread="$1" "$_ROADMAP_PIPES_AWK"'
        function trim(s) { gsub(/^[ \t\r]+|[ \t\r]+$/, "", s); return s }
        function out(s) { gsub(/\001/, "\\|", s); gsub(/[\t\037]/, " ", s); return s }
        # Both neighbours are read from the cell itself, not from what is
        # left after a match: `#14#15` and `#15abc` name nothing.
        function bare(s,    o, pre, post, n, seen, at, t) {
            o = ""; split("", seen); at = 0; t = s
            while (match(t, /#[0-9]+/)) {
                at += RSTART
                pre = at > 1 ? substr(s, at - 1, 1) : ""
                post = substr(s, at + RLENGTH, 1)
                n = substr(s, at + 1, RLENGTH - 1) + 0
                # A number written twice (#12, #12) is listed once.
                if (pre !~ /[A-Za-z0-9_.\/#-]/ && post !~ /[A-Za-z0-9_#]/ && !(n in seen)) {
                    seen[n] = 1; o = o (o == "" ? "" : " ") n
                }
                at += RLENGTH - 1
                t = substr(s, at + 1)
            }
            return o
        }
        # The end of a table: a header still waiting for its second line
        # (a one-line run) is a line no table claims.
        function endtable() {
            if (unread && table && !hdr) print headnr "\t" out(head)
            table = 0
        }
        # A CRLF file reads as an LF one (the line numbers are the same).
        { sub(/\r$/, "") }
        # A fence closes only on a line of its own character, at least as
        # long as the one that opened it, with nothing after but spaces. A
        # backtick run with another backtick later on its line is inline
        # code (```x```), not a fence: the info string of a fence holds none.
        match($0, /^[ \t]*(```+|~~~+)/) {
            mark = substr($0, RSTART, RLENGTH); sub(/^[ \t]*/, "", mark)
            rest = substr($0, RSTART + RLENGTH)
            if (!fence && !(substr(mark, 1, 1) == "`" && rest ~ /`/)) {
                endtable(); fence = 1; fch = substr(mark, 1, 1); flen = length(mark); next
            }
            if (fence && substr(mark, 1, 1) == fch && length(mark) >= flen && rest ~ /^[ \t]*$/) {
                fence = 0; table = 0; next
            }
        }
        fence { next }
        {
            line = $0
            line = pipes(line)
            if (line !~ /^[ \t]*\|/) { endtable(); next }
            if (!table) { table = 1; head = line; headnr = NR; hdr = 0; ic = 0; sc = 0; tc = 0; next }
            if (!hdr) {
                if (line !~ /^[ \t]*\|[ \t|:-]*$/ || line !~ /-/) {
                    hdr = -1
                    if (unread) { print headnr "\t" out(head); print NR "\t" out(line) }
                    next
                }
                hdr = 1
                n = split(head, h, "|")
                for (i = 2; i <= n; i++) {
                    c = tolower(trim(h[i]))
                    if ((c == "issue" || c == "issues") && !ic) ic = i
                    else if (c == "status" && !sc) sc = i
                    else if (c == "item" && !tc) tc = i
                }
                if (!tc) tc = 2
                if (unread && (!ic || !sc)) print headnr "\t" out(head)
                next
            }
            if (hdr != 1 || !ic || !sc) { if (unread) print NR "\t" out(line); next }
            if (unread) next
            split(line, f, "|")
            cell = trim(f[ic])
            printf "%d\t%d\t%d\t%s\t%s\t%s\t%s\n", NR, ic, sc, out(trim(f[tc])), out(cell), out(trim(f[sc])), bare(cell)
        }
        END { endtable() }
    ' "$2"
}
