#!/usr/bin/env bash
# .agent/scripts/tests/test_roadmap_issue_rows.sh
# Tests for .agent/scripts/_roadmap_issue_rows.sh (issue #632): the
# header-driven reader of a roadmap's status tables shared by
# update_roadmap.sh and sitrep_carried.sh. Columns come from the header in
# any position; only a bare #N is listed; tables with no Issue or Status
# column, tables in code fences and tables with no separator give no rows.
#
# Run: bash .agent/scripts/tests/test_roadmap_issue_rows.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../_roadmap_issue_rows.sh
source "$SCRIPT_DIR/../_roadmap_issue_rows.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT
f="$TMP_ROOT/roadmap.md"
T=$'\t'

cat > "$f" <<'EOF'
# Roadmap

| Line | Check |
|------|-------|
| A line naming (#7) | `gh-issue 7 closed` |

| Step | Item | Issue | Status | Notes |
|------|------|-------|--------|-------|
| 1 | Stepped | #7 | planned | a \| b |
| 2 | Several | #235, #237 | in progress | x |
| 3 | Elsewhere | rolker/other#396 | in progress | x |
| 4 | Mixed | #12, acme/x#13 | planned | x |
| 5 | None | — | planned | x |

| Item | Source | Status |
|------|--------|--------|
| No issue column | s | planned |

| Status | Notes | Issue |
|:------:|-------|-------|
| deferred | no item column | #51 |

```
| Item | Issue | Status |
|------|-------|--------|
| In a fence | #99 | planned |
```

| Item | Issue | Status |
| Not a header (no separator) | #98 | planned |
EOF

echo "TEST: rows, fields and issues"
out="$(roadmap_issue_rows "$f")"
expected="9${T}4${T}5${T}Stepped${T}#7${T}planned${T}7
10${T}4${T}5${T}Several${T}#235, #237${T}in progress${T}235 237
11${T}4${T}5${T}Elsewhere${T}rolker/other#396${T}in progress${T}
12${T}4${T}5${T}Mixed${T}#12, acme/x#13${T}planned${T}12
13${T}4${T}5${T}None${T}—${T}planned${T}
21${T}4${T}2${T}deferred${T}#51${T}deferred${T}51"
if [[ "$out" == "$expected" ]]; then
    pass "header-driven columns; bare #N only; tables without Issue/Status, fenced or without a separator give no rows"
else
    fail "got:"$'\n'"$out"
fi

echo "TEST: the table lines no readable table claims"
out="$(roadmap_unread_table_lines "$f")"
expected="3${T}| Line | Check |
5${T}| A line naming (#7) | \`gh-issue 7 closed\` |
15${T}| Item | Source | Status |
17${T}| No issue column | s | planned |
29${T}| Item | Issue | Status |
30${T}| Not a header (no separator) | #98 | planned |"
if [[ "$out" == "$expected" ]]; then
    pass "unreadable tables' lines (not their separator rows) and a run with no separator; not the readable tables, not the fenced one"
else
    fail "got:"$'\n'"$out"
fi
out="$(printf '| Lone | #3 |\n\ntext\n| Last | #4 |' | roadmap_unread_table_lines -)"
if [[ "$out" == "1${T}| Lone | #3 |"$'\n'"4${T}| Last | #4 |" ]]; then
    pass "a one-line run, mid-file and at the end of the file"
else
    fail "one-line: $out"
fi

echo "TEST: an escaped pipe before the Issue column does not shift it"
printf '| Item | Issue | Status |\n|---|---|---|\n| a \\| b | #5 | planned |\n' > "$f"
out="$(roadmap_issue_rows "$f")"
if [[ "$out" == "3${T}3${T}4${T}a \\| b${T}#5${T}planned${T}5" ]]; then
    pass "escaped pipe kept in the item; Issue and Status read"
else
    fail "got: $out"
fi

echo "TEST: a pipe after an escaped backslash is a column break; after three backslashes it is escaped"
# `\\|` is an escaped backslash and then a column break: the Issue cell is
# the next one. `\|` and `\\\|` escape the pipe and keep it in the cell.
cat > "$f" <<'EOF'
| Item | Issue | Status |
|---|---|---|
| a \\| #5 | planned |
| b \| c | #6 | planned |
| d \\\| e | #7 | planned |
EOF
out="$(roadmap_issue_rows "$f")"
expected="3${T}3${T}4${T}a \\\\${T}#5${T}planned${T}5
4${T}3${T}4${T}b \\| c${T}#6${T}planned${T}6
5${T}3${T}4${T}d \\\\\\| e${T}#7${T}planned${T}7"
if [[ "$out" == "$expected" ]]; then
    pass "a pipe after two backslashes splits (issue #5 read); after one or three it stays in the item"
else
    fail "got:"$'\n'"$out"
fi

echo "TEST: stdin with -, and a tab in a cell"
out="$(printf '| Item | Issue | Status |\n|---|---|---|\n| a\tb | #6 | done |\n' | roadmap_issue_rows -)"
if [[ "$out" == "3${T}3${T}4${T}a b${T}#6${T}done${T}6" ]]; then
    pass "read from stdin; tab became a space"
else
    fail "got: $out"
fi

echo "TEST: a fence closes only on its own kind and length"
cat > "$f" <<'EOF'
~~~markdown
```
| Item | Issue | Status |
|------|-------|--------|
| Inside the tilde fence | #97 | planned |
~~~
````
```
| Item | Issue | Status |
|---|---|---|
| Inside the long fence | #96 | planned |
````

| Item | Issue | Status |
|---|---|---|
| Outside | #95 | planned |
EOF
out="$(roadmap_issue_rows "$f")"
if [[ "$out" == "16${T}3${T}4${T}Outside${T}#95${T}planned${T}95" ]]; then
    pass "backticks inside a tilde fence and a shorter run inside a longer one do not close it"
else
    fail "got:"$'\n'"$out"
fi

echo "TEST: a line starting with inline code is not a fence"
printf '```x``` is inline code\n\n| Item | Issue | Status |\n|---|---|---|\n| After | #94 | planned |\n' > "$f"
out="$(roadmap_issue_rows "$f")"
if [[ "$out" == "5${T}3${T}4${T}After${T}#94${T}planned${T}94" ]]; then
    pass "the table after it is read"
else
    fail "got: $out"
fi

echo "TEST: an Issues header is read as Issue"
out="$(printf '| Item | Issues | Status |\n|---|---|---|\n| Row | #8, #9 | planned |\n' | roadmap_issue_rows -)"
if [[ "$out" == "3${T}3${T}4${T}Row${T}#8, #9${T}planned${T}8 9" ]]; then
    pass "Issues column read"
else
    fail "got: $out"
fi

echo "TEST: a number written twice in one Issue cell is listed once"
out="$(printf '| Item | Issue | Status |\n|---|---|---|\n| Row | #12, #12 and #13, #012 | planned |\n' | roadmap_issue_rows -)"
if [[ "$out" == "3${T}3${T}4${T}Row${T}#12, #12 and #13, #012${T}planned${T}12 13" ]]; then
    pass "12 13, each once, in the order first written"
else
    fail "got: $out"
fi

echo "TEST: a #N run into a letter, digit, _ or another # is not listed"
out="$(printf '| Item | Issue | Status |\n|---|---|---|\n| R | #14#15, #15abc, #21_x, #16, (#17), #18. o/r#19 #20/x | p |\n' | roadmap_issue_rows - | cut -f7)"
if [[ "$out" == "16 17 18 20" ]]; then
    pass "#14#15, #15abc and #21_x name nothing; (#17), #18. and #20/x are listed"
else
    fail "got: $out"
fi

echo "TEST: CRLF line ends read as LF"
out="$(printf '| Item | Issue | Status |\r\n|---|---|---|\r\n| Row | #6 | planned |\r\n' | roadmap_issue_rows -)"
if [[ "$out" == "3${T}3${T}4${T}Row${T}#6${T}planned${T}6" ]]; then
    pass "separator row recognised; no CR in any field"
else
    fail "got: $(od -c <<< "$out" | head -n 4)"
fi

echo ""
echo "test_roadmap_issue_rows:${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
