#!/usr/bin/env bash
# .agent/scripts/_roadmap_issue_rows.sh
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
#       break. <item> is the `Item` cell, else the first cell. <issues> is
#       the bare #N references in the Issue cell, as numbers separated by
#       spaces (empty when there is none): only a bare #N is this
#       repository's issue, so an `owner/repo#N` is another repository's
#       and is not listed. Cells are trimmed; a TAB or a \037 (the unit
#       separator, which a reader may put in place of TAB to read empty
#       fields) inside one becomes a space.
#
#   A table is a run of lines starting with `|`; its header is its first
#   line when the second is a separator row (`|---|:-:|`). A table with no
#   Issue or no Status column gives no rows (the `| Line | Check |` and
#   `| Item | Source | Status |` tables, for instance), nor does a table
#   inside a fenced code block. A line's trailing CR is dropped, so a file
#   with CRLF line ends reads as one with LF. Reads only; prints nothing
#   for a file with no such table.

roadmap_issue_rows() {
    awk '
        function trim(s) { gsub(/^[ \t\r]+|[ \t\r]+$/, "", s); return s }
        function out(s) { gsub(/\001/, "\\|", s); gsub(/[\t\037]/, " ", s); return s }
        function bare(s,    o, pre, n, seen) {
            o = ""; split("", seen)
            while (match(s, /#[0-9]+/)) {
                pre = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""
                n = substr(s, RSTART + 1, RLENGTH - 1) + 0
                # A number written twice (#12, #12) is listed once.
                if (pre !~ /[A-Za-z0-9_.\/-]/ && !(n in seen)) { seen[n] = 1; o = o (o == "" ? "" : " ") n }
                s = substr(s, RSTART + RLENGTH)
            }
            return o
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
                fence = 1; fch = substr(mark, 1, 1); flen = length(mark); table = 0; next
            }
            if (fence && substr(mark, 1, 1) == fch && length(mark) >= flen && rest ~ /^[ \t]*$/) {
                fence = 0; table = 0; next
            }
        }
        fence { next }
        {
            line = $0
            gsub(/\\[|]/, "\001", line)
            if (line !~ /^[ \t]*\|/) { table = 0; next }
            if (!table) { table = 1; head = line; hdr = 0; ic = 0; sc = 0; tc = 0; next }
            if (!hdr) {
                if (line !~ /^[ \t]*\|[ \t|:-]*$/ || line !~ /-/) { hdr = -1; next }
                hdr = 1
                n = split(head, h, "|")
                for (i = 2; i <= n; i++) {
                    c = tolower(trim(h[i]))
                    if ((c == "issue" || c == "issues") && !ic) ic = i
                    else if (c == "status" && !sc) sc = i
                    else if (c == "item" && !tc) tc = i
                }
                if (!tc) tc = 2
                next
            }
            if (hdr != 1 || !ic || !sc) next
            split(line, f, "|")
            cell = trim(f[ic])
            printf "%d\t%d\t%d\t%s\t%s\t%s\t%s\n", NR, ic, sc, out(trim(f[tc])), out(cell), out(trim(f[sc])), bare(cell)
        }
    ' "$1"
}
