#!/usr/bin/env bash
# Tests for .agent/scripts/update_roadmap.sh roadmap discovery (issue #334):
# ROADMAP.md, docs/ROADMAP.md and docs/roadmap.md are all discovered, and a
# file reachable under two candidate spellings is processed once, under the
# name it is stored as. Runs on case-sensitive (Linux) and case-insensitive
# (macOS default) filesystems: the suite probes TMPDIR and adapts the
# "one file, two spellings" fixture.
#
# Run: bash .agent/scripts/tests/test_update_roadmap.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPDATE="${SCRIPT_DIR}/../update_roadmap.sh"

PASS=0
FAIL=0

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

CASE_INSENSITIVE=false
touch "$TMP_ROOT/case_probe"
[[ -e "$TMP_ROOT/CASE_PROBE" ]] && CASE_INSENSITIVE=true
rm -f "$TMP_ROOT/case_probe"
echo "filesystem under TMPDIR: $($CASE_INSENSITIVE && echo case-insensitive || echo case-sensitive)"

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

roadmap_body='# Roadmap

- [ ] Something (#7)
'

for rel in ROADMAP.md docs/ROADMAP.md docs/roadmap.md; do
    echo "TEST: roadmap at $rel is discovered and updated"
    root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
    mkdir -p "$root/docs"
    printf '%s' "$roadmap_body" > "$root/$rel"
    stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
    if [[ "$stdout" == "$root/$rel" ]] && grep -qF -- '- [x] Something (#7)' "$root/$rel"; then
        pass "($rel) checked off; changed path printed once"
    else
        fail "($rel) stdout='$stdout' file=$(tr '\n' '|' < "$root/$rel")"
    fi
done

echo "TEST: a file reachable as both docs/ROADMAP.md and docs/roadmap.md is processed once"
# On a case-insensitive filesystem the stored docs/ROADMAP.md answers both
# probes; on a case-sensitive one a symlink stands in for the second
# spelling (it exercises the -ef same-file guard).
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/docs/ROADMAP.md"
$CASE_INSENSITIVE || ln -s ROADMAP.md "$root/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>"$TMP_ROOT/alias.err")"
stderr="$(cat "$TMP_ROOT/alias.err")"
# Without the same-file guard the second spelling is visited again and
# reports "docs/roadmap.md: #7 already checked" on stderr.
if [[ "$stdout" == "$root/docs/ROADMAP.md" ]] && [[ "$stderr" != *"docs/roadmap.md"* ]]; then
    pass "(alias) same file under both spellings: processed and reported once"
else
    fail "(alias) stdout='$stdout' stderr='$stderr'"
fi

echo "TEST: a stored docs/roadmap.md keeps its name through the update"
# On a case-insensitive filesystem the docs/ROADMAP.md probe (checked
# first) opens this file; it must be reported, and written back, as
# docs/roadmap.md.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
stored="$(cd "$root/docs" && printf '%s\n' *)"
if [[ "$stdout" == "$root/docs/roadmap.md" ]] && [[ "$stored" == "roadmap.md" ]]; then
    pass "(stored-name) reported as docs/roadmap.md; directory still holds roadmap.md"
else
    fail "(stored-name) stdout='$stdout' docs/ holds: $stored"
fi

echo "TEST: distinct root and docs/ roadmaps are both still processed"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/ROADMAP.md"
printf '%s' "$roadmap_body" > "$root/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
if [[ "$stdout" == "$root/ROADMAP.md"$'\n'"$root/docs/roadmap.md" ]]; then
    pass "(both) two distinct roadmap files: both updated"
else
    fail "(both) stdout='$stdout'"
fi

echo "TEST: without _real_case_path.sh the roadmap is still updated, with a warning"
# update_roadmap.sh never blocks a merge: a copy of it with no helper beside
# it warns on stderr naming the helper and updates via the candidate spelling.
# The fixture is stored as docs/ROADMAP.md — the first docs/ probe — so the
# candidate spelling that finds it is its stored name on case-sensitive and
# case-insensitive filesystems alike (a stored docs/roadmap.md would be found,
# and reported, as docs/ROADMAP.md on macOS without the helper).
nohelper="$(mktemp -d "$TMP_ROOT/nohelper.XXXXXX")"
cp "$UPDATE" "$nohelper/update_roadmap.sh"
[[ ! -e "$nohelper/_real_case_path.sh" ]] || fail "(no-helper) fixture: helper unexpectedly present"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/docs/ROADMAP.md"
rc=0
stdout="$("$nohelper/update_roadmap.sh" --issue 7 --root "$root" 2>"$TMP_ROOT/nohelper.err")" || rc=$?
stderr="$(cat "$TMP_ROOT/nohelper.err")"
if [[ "$stderr" == *"_real_case_path.sh not found"* ]]; then
    pass "(no-helper) stderr warning names _real_case_path.sh"
else
    fail "(no-helper) stderr was: $stderr"
fi
if [[ $rc -eq 0 ]] && [[ "$stdout" == "$root/docs/ROADMAP.md" ]] \
    && grep -qF -- '- [x] Something (#7)' "$root/docs/ROADMAP.md"; then
    pass "(no-helper) roadmap still checked off; changed path printed"
else
    fail "(no-helper) rc=$rc stdout='$stdout' file=$(tr '\n' '|' < "$root/docs/ROADMAP.md")"
fi

echo "TEST: a present-but-broken _real_case_path.sh is reported as unloadable, not missing"
# The load error itself stays visible on stderr, the warning says "could not
# be loaded", and the roadmap is still updated via the candidate spelling.
broken="$(mktemp -d "$TMP_ROOT/broken.XXXXXX")"
cp "$UPDATE" "$broken/update_roadmap.sh"
printf 'real_case_relpath() {\n' > "$broken/_real_case_path.sh"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/docs/ROADMAP.md"
rc=0
stdout="$("$broken/update_roadmap.sh" --issue 7 --root "$root" 2>"$TMP_ROOT/broken.err")" || rc=$?
stderr="$(cat "$TMP_ROOT/broken.err")"
if [[ "$stderr" == *"_real_case_path.sh"*"syntax error"* ]] \
    && [[ "$stderr" == *"_real_case_path.sh could not be loaded"* ]] \
    && [[ "$stderr" != *"not found"* ]]; then
    pass "(broken-helper) load error shown; warning says could not be loaded"
else
    fail "(broken-helper) stderr was: $stderr"
fi
if [[ $rc -eq 0 ]] && [[ "$stdout" == "$root/docs/ROADMAP.md" ]] \
    && grep -qF -- '- [x] Something (#7)' "$root/docs/ROADMAP.md"; then
    pass "(broken-helper) roadmap still checked off; changed path printed"
else
    fail "(broken-helper) rc=$rc stdout='$stdout' file=$(tr '\n' '|' < "$root/docs/ROADMAP.md")"
fi

echo "TEST: a _real_case_path.sh that loads but defines no real_case_relpath is unloadable too"
# Sourcing succeeds, so only the function check catches it: the warning says
# "could not be loaded" (not "not found") and the fallback still updates.
empty="$(mktemp -d "$TMP_ROOT/empty.XXXXXX")"
cp "$UPDATE" "$empty/update_roadmap.sh"
printf '# no functions here\n' > "$empty/_real_case_path.sh"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '%s' "$roadmap_body" > "$root/docs/ROADMAP.md"
rc=0
stdout="$("$empty/update_roadmap.sh" --issue 7 --root "$root" 2>"$TMP_ROOT/empty.err")" || rc=$?
stderr="$(cat "$TMP_ROOT/empty.err")"
if [[ "$stderr" == *"_real_case_path.sh could not be loaded"* ]] \
    && [[ "$stderr" != *"not found"* ]]; then
    pass "(empty-helper) warning says could not be loaded"
else
    fail "(empty-helper) stderr was: $stderr"
fi
if [[ $rc -eq 0 ]] && [[ "$stdout" == "$root/docs/ROADMAP.md" ]] \
    && grep -qF -- '- [x] Something (#7)' "$root/docs/ROADMAP.md"; then
    pass "(empty-helper) roadmap still checked off; changed path printed"
else
    fail "(empty-helper) rc=$rc stdout='$stdout' file=$(tr '\n' '|' < "$root/docs/ROADMAP.md")"
fi

echo "TEST: Direction rows survive an update for an issue they mention (#386)"
# The Direction section's formats keep its rows out of update_roadmap.sh's
# reach: a Line row and a Deferral row mention the issue only in prose,
# `(#7)`, and their check cells start with a kind word, never a bare `#7`.
# A control row elsewhere is still flipped. A checklist item is NOT safe:
# it is pinned here as flipped, which is why the Direction header forbids
# that form and sitrep_checks.sh prints a `format` row for one.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
line_row='| The gate finds the records (#7) | `gh-issue 7 closed` |'
deferral_row='| Paused thing (#7): after the run | gh-issue 7 closed |'
cat > "$root/docs/roadmap.md" <<EOF
# Roadmap

## Direction

| Line | Check |
|------|-------|
$line_row

| Deferral | Revisit check |
|----------|---------------|
$deferral_row

- [ ] A checklist deferral (#7)

## Work

| Item | Issue | Status | Notes |
|------|-------|--------|-------|
| Control row | #7 | planned | flips |
EOF
"$UPDATE" --issue 7 --root "$root" >/dev/null 2>&1
f="$root/docs/roadmap.md"
if grep -qxF -- "$line_row" "$f" && grep -qxF -- "$deferral_row" "$f"; then
    pass "(direction) Line and Deferral rows byte-identical"
else
    fail "(direction) rows changed: $(sed -n '/## Direction/,/## Work/p' "$f" | tr '\n' '|')"
fi
if grep -qxF -- '| Control row | #7 | done | flips |' "$f"; then
    pass "(direction) control row elsewhere flipped to done"
else
    fail "(direction) control row: $(grep 'Control row' "$f")"
fi
if grep -qxF -- '- [x] A checklist deferral (#7)' "$f"; then
    pass "(direction) checklist line is flipped (pinned: the reason the form is forbidden)"
else
    fail "(direction) checklist line: $(grep 'checklist deferral' "$f")"
fi

echo "TEST: a sub-roadmap (issue #488) outside the three candidate paths is never edited; the root's roadmap still is"
# A part's roadmap (tools/<t>/docs/roadmap.md, docs/<part>/roadmap.md) is a
# Direction-format file that holds no status; only the root's own three
# candidate paths are processed, so a sub-roadmap at any other path is left
# alone (one at ROADMAP.md, docs/ROADMAP.md or docs/roadmap.md would not be:
# docs/design.md says so).
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs/part" "$root/tools/t/docs"
printf '%s' "$roadmap_body" > "$root/docs/roadmap.md"
part_body='# Part

| Item | Issue | Status |
|---|---|---|
| Part row | #7 | open |

- [ ] Part checklist (#7)
'
printf '%s' "$part_body" > "$root/docs/part/roadmap.md"
printf '%s' "$part_body" > "$root/tools/t/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
if [[ "$stdout" == "$root/docs/roadmap.md" ]] \
    && [[ "$(cat "$root/docs/part/roadmap.md")" == "$(printf '%s' "$part_body")" ]] \
    && [[ "$(cat "$root/tools/t/docs/roadmap.md")" == "$(printf '%s' "$part_body")" ]]; then
    pass "(sub-roadmap) the root's roadmap updated; both part roadmaps byte-identical"
else
    fail "(sub-roadmap) stdout='$stdout' part=$(tr '\n' '|' < "$root/docs/part/roadmap.md")"
fi

echo "TEST: columns come from the table header (issue #632)"
# A `| Step | Item | Issue | Status |` table has its issue in the fourth
# cell; the old fixed-column reading missed it. A row naming several
# issues, or another repository's issue with the same number, is left
# alone; so is a `| Line | Check |` row naming (#7) in prose. An escaped
# pipe in a later cell is kept as it was.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
multi_row='| 2 | Several | #7, #8 | planned | x |'
cross_row='| 3 | Elsewhere | rolker/other#7 | in progress | x |'
check_row='| A line naming (#7) | `gh-issue 7 closed` |'
cat > "$root/docs/roadmap.md" <<EOF
# Roadmap

| Line | Check |
|------|-------|
$check_row

| Step | Item | Issue | Status | Notes |
|------|------|-------|--------|-------|
| 1 | Stepped | #7 |  planned  | a \\| b |
$multi_row
$cross_row

| Item | Issue | Status | Source |
|------|-------|--------|--------|
| Plain | #7 | deferred | s |
EOF
stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
f="$root/docs/roadmap.md"
if grep -qxF -- '| 1 | Stepped | #7 |  done  | a \| b |' "$f" && grep -qxF -- '| Plain | #7 | done | s |' "$f"; then
    pass "(header) Step table's fourth cell and Item table's second cell both marked done; spacing and escaped pipe kept"
else
    fail "(header) file=$(tr '\n' '|' < "$f")"
fi
if grep -qxF -- "$multi_row" "$f" && grep -qxF -- "$cross_row" "$f" && grep -qxF -- "$check_row" "$f"; then
    pass "(header) multi-issue, other-repository and Line | Check rows byte-identical"
else
    fail "(header) rows changed: $(tr '\n' '|' < "$f")"
fi
if [[ "$stdout" == "$f"$'\n'"$f" ]]; then
    pass "(header) the file reported once per changed row"
else
    fail "(header) stdout='$stdout'"
fi

echo "TEST: a pipe after an escaped backslash is a column break when a row is marked (issue #632)"
# `\\|` ends its cell, so #7 is the Issue cell and the row is marked done;
# `\|` and `\\\|` keep their pipe in the cell and are written back as they
# were.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
cat > "$root/docs/roadmap.md" <<'EOF'
| Item | Issue | Status |
|---|---|---|
| a \\| #7 | planned |
| b \| c | #7 | planned |
| d \\\| e | #7 | planned |
EOF
stdout="$("$UPDATE" --issue 7 --root "$root" 2>"$TMP_ROOT/bs.err")"
f="$root/docs/roadmap.md"
if grep -qxF -- '| a \\| #7 | done |' "$f" && grep -qxF -- '| b \| c | #7 | done |' "$f" \
    && grep -qxF -- '| d \\\| e | #7 | done |' "$f" && [[ "$(grep -c . <<< "$stdout")" == 3 ]]; then
    pass "(backslash) all three rows marked done; each row's backslashes kept"
else
    fail "(backslash) stdout='$stdout' stderr=$(cat "$TMP_ROOT/bs.err") file=$(tr '\n' '|' < "$f")"
fi

echo "TEST: a pipe after an escaped backslash is a break in the warning path too (issue #632)"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
cat > "$root/docs/roadmap.md" <<'EOF'
| Item | Ticket | State |
|---|---|---|
| a \\| #7 | planned |
| b \| #7 | planned |
| c \\\| #7 | planned |
EOF
"$UPDATE" --issue 7 --root "$root" >/dev/null 2>"$TMP_ROOT/bswarn.err"
warns="$(grep -F 'no Issue and Status header' "$TMP_ROOT/bswarn.err")"
if [[ "$warns" == "  ⚠️  docs/roadmap.md:3: #7 is on a row of a table with no Issue and Status header; not marked" ]]; then
    pass "(backslash-warn) the row with two backslashes before #7 warned; one or three backslashes silent"
else
    fail "(backslash-warn) stderr=$(cat "$TMP_ROOT/bswarn.err")"
fi

echo "TEST: an empty Item cell does not shift the fields (issue #632)"
# The reader's TAB-separated fields hold an empty one here; read with TAB
# as IFS, the empty field collapsed and the row was silently not marked.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '| Item | Issue | Status |\n|---|---|---|\n|  | #7 | planned |\n' > "$root/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>/dev/null)"
if grep -qxF -- '|  | #7 | done |' "$root/docs/roadmap.md" && [[ "$stdout" == "$root/docs/roadmap.md" ]]; then
    pass "(empty-item) row marked done"
else
    fail "(empty-item) stdout='$stdout' file=$(tr '\n' '|' < "$root/docs/roadmap.md")"
fi

echo "TEST: a CRLF roadmap is read and keeps its line ends (issue #632)"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '# R\r\n\r\n| Item | Issue | Status |\r\n|---|---|---|\r\n| Row | #7 | planned |\r\n| Other | #8 | planned |\r\n' > "$root/docs/roadmap.md"
stdout="$("$UPDATE" --issue 7 --root "$root" 2>"$TMP_ROOT/crlf.err")"
expected=$'# R\r\n\r\n| Item | Issue | Status |\r\n|---|---|---|\r\n| Row | #7 | done |\r\n| Other | #8 | planned |\r\n'
if [[ "$(cat "$root/docs/roadmap.md"; echo .)" == "${expected}." && "$stdout" == "$root/docs/roadmap.md" ]]; then
    pass "(crlf) row marked done; every line still ends in CRLF"
else
    fail "(crlf) stdout='$stdout' stderr=$(cat "$TMP_ROOT/crlf.err") file=$(od -c "$root/docs/roadmap.md" | head -n 8)"
fi

echo "TEST: a finished status with markup is left alone, as sitrep_carried.sh reads it (issue #632)"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '| Item | Issue | Status |\n|---|---|---|\n| Bold | #7 | **done** |\n| Tick | #7 | ✅ Done |\n| Declined | #7 | declined |\n| Doneness | #7 | doneness |\n| Under | #7 | _done_ |\n| Under2 | #7 | __done__ |\n' > "$root/docs/roadmap.md"
"$UPDATE" --issue 7 --root "$root" >/dev/null 2>"$TMP_ROOT/finished.err"
f="$root/docs/roadmap.md"
if grep -qxF '| Bold | #7 | **done** |' "$f" && grep -qxF '| Tick | #7 | ✅ Done |' "$f" \
    && grep -qxF '| Declined | #7 | declined |' "$f" && grep -qxF '| Doneness | #7 | done |' "$f" \
    && grep -qxF '| Under | #7 | _done_ |' "$f" && grep -qxF '| Under2 | #7 | __done__ |' "$f" \
    && grep -qF 'already marked **done**' "$TMP_ROOT/finished.err"; then
    pass "(finished) **done**, _done_, __done__, ✅ Done and declined kept; 'doneness' (not the word) marked done"
else
    fail "(finished) stderr=$(cat "$TMP_ROOT/finished.err") file=$(tr '\n' '|' < "$f")"
fi

echo "TEST: #N in a table with no Issue and Status header: not marked, one warning per row (issue #632)"
# The fixed-column reader marked such a row by position; the header reader
# does not, and says so. #N in prose (a Direction Line row) is no warning,
# nor is another repository's, a cell holding `\| #7`, or a readable
# table's row.
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
cat > "$root/docs/roadmap.md" <<'EOF'
| Line | Check |
|------|-------|
| A line naming (#7) | `gh-issue 7 closed` |

| Item | Ticket | State |
|------|--------|-------|
| Old shape | #7 | planned |
| Twice | #7 | #7 |
| Elsewhere | acme/x#7 | planned |
| Other | #70 | planned |
| \| #7 | planned |

| No separator | #7 | planned |

| Item | Issue | Status |
|---|---|---|
| Readable | #7 | planned |
EOF
"$UPDATE" --issue 7 --root "$root" >/dev/null 2>"$TMP_ROOT/unread.err"
f="$root/docs/roadmap.md"
warns="$(grep -F 'no Issue and Status header' "$TMP_ROOT/unread.err")"
expected="  ⚠️  docs/roadmap.md:7: #7 is on a row of a table with no Issue and Status header; not marked
  ⚠️  docs/roadmap.md:8: #7 is on a row of a table with no Issue and Status header; not marked
  ⚠️  docs/roadmap.md:13: #7 is on a row of a table with no Issue and Status header; not marked"
if [[ "$warns" == "$expected" ]] && grep -qxF '| Old shape | #7 | planned |' "$f" \
    && grep -qxF '| Readable | #7 | done |' "$f"; then
    pass "(unread) lines 7, 8 and 13 warned once each, left as written; prose, other repository, #70 and an escaped pipe before #7 silent; readable row marked"
else
    fail "(unread) stderr=$(cat "$TMP_ROOT/unread.err") file=$(tr '\n' '|' < "$f")"
fi

echo "TEST: without _roadmap_issue_rows.sh the tables are not read, with a warning; checklists still are"
noreader="$(mktemp -d "$TMP_ROOT/noreader.XXXXXX")"
cp "$UPDATE" "$noreader/update_roadmap.sh"
root="$(mktemp -d "$TMP_ROOT/root.XXXXXX")"
mkdir -p "$root/docs"
printf '| Item | Issue | Status |\n|---|---|---|\n| Row | #7 | planned |\n\n- [ ] Something (#7)\n' > "$root/docs/roadmap.md"
"$noreader/update_roadmap.sh" --issue 7 --root "$root" >/dev/null 2>"$TMP_ROOT/noreader.err"
if grep -qF '_roadmap_issue_rows.sh could not be loaded' "$TMP_ROOT/noreader.err" \
    && grep -qxF '| Row | #7 | planned |' "$root/docs/roadmap.md" \
    && grep -qxF -- '- [x] Something (#7)' "$root/docs/roadmap.md"; then
    pass "(no-reader) warning; table row untouched; checklist item checked"
else
    fail "(no-reader) stderr=$(cat "$TMP_ROOT/noreader.err") file=$(tr '\n' '|' < "$root/docs/roadmap.md")"
fi

echo ""
echo "test_update_roadmap:${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
