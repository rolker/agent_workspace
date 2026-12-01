#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_carried.sh
# Tests for .agent/scripts/sitrep_carried.sh (issue #632): roadmap rows
# whose issues are all closed, and open issues with a part merged, for the
# sit-rep's Problems step. Stale rows: open, unnamed, partly open,
# several-closed, finished statuses, another repository's issue, a
# Line | Check row, the close reason, a reopened issue, both table shapes,
# the roadmap read from the default branch. Part merged: a closing pull
# request, no sentence about what is left, "Part of" in an issue body only,
# two pull requests on one issue. GitHub unreadable (fails, times out,
# junk), a list at its limit, and the skips.
#
# Hermetic: gh is a stub on PATH that answers from files in the sandbox
# and logs every call; all under one `mktemp -d` sandbox (honours TMPDIR).
# TZ=UTC so close dates are the dates written below. No network.
#
# Run: bash .agent/scripts/tests/test_sitrep_carried.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUT="$(cd "$SCRIPT_DIR/.." && pwd)/sitrep_carried.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

[[ -f "$SUT" ]] || { echo "FATAL: script under test missing: $SUT" >&2; exit 1; }

SB="$(mktemp -d)"
SB="$(cd "$SB" && pwd -P)"
trap 'rm -rf "$SB"' EXIT
GIT_CEILING_DIRECTORIES="$(dirname "$SB")"
export GIT_CEILING_DIRECTORIES
export HOME="$SB/home" TZ=UTC
mkdir -p "$HOME"
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

# --- the gh stub ------------------------------------------------------------
# Answers `issue list` from issues.json and `pr list` from prs.json, each
# cut to --limit. fail_issue / fail_pr make that call fail with the file's
# content on stderr; sleep_issue makes the issue list sleep 10 s. A file
# that is not JSON is printed as it is. Every call is logged to $SB/calls.
STUB="$SB/stub"
BIN="$SB/bin"
mkdir -p "$STUB" "$BIN"
cat > "$BIN/gh" <<'GH'
#!/usr/bin/env python3
import json, os, sys, time
a = sys.argv[1:]
d = os.environ["GH_STUB"]
with open(os.environ["GH_STUB_CALLS"], "a") as f:
    f.write(" ".join(a) + "\n")
def opt(name):
    return a[a.index(name) + 1] if name in a else None
key = {"issue": "issue", "pr": "pr"}.get(a[0])
if key is None or a[1] != "list":
    sys.stderr.write("stub: unexpected gh %s\n" % " ".join(a)); sys.exit(99)
p = os.path.join(d, "fail_" + key)
if os.path.exists(p):
    sys.stderr.write(open(p).read()); sys.exit(1)
if os.path.exists(os.path.join(d, "sleep_" + key)):
    time.sleep(10)
text = open(os.path.join(d, key + "s.json")).read()
try:
    print(json.dumps(json.loads(text)[:int(opt("--limit"))]))
except ValueError:
    sys.stdout.write(text)
GH
chmod +x "$BIN/gh"
export GH_STUB="$STUB" GH_STUB_CALLS="$SB/calls"
export PATH="$BIN:$PATH"

SLUG=acme/ws

# issue <n> <OPEN|CLOSED> [reason] [day]
issue() {
    local closed=null
    [[ "$2" == CLOSED ]] && closed="\"2026-10-${4:-05}T12:00:00Z\""
    printf '{"number":%s,"title":"Issue %s","state":"%s","stateReason":"%s","closedAt":%s,"url":"https://github.com/%s/issues/%s"}' \
        "$1" "$1" "$2" "${3:-}" "$closed" "$SLUG" "$1"
}
# pr <n> <day> <body> [closes...]
pr() {
    local n="$1" d="$2" body="$3" refs="" c; shift 3
    for c in "$@"; do
        refs="$refs${refs:+,}{\"number\":$c,\"url\":\"https://github.com/$SLUG/issues/$c\"}"
    done
    python3 -c 'import json,sys; print(json.dumps({"number":int(sys.argv[1]),"title":"PR "+sys.argv[1],"body":sys.argv[3],"closingIssuesReferences":json.loads("["+sys.argv[4]+"]"),"mergedAt":"2026-11-%sT12:00:00Z"%sys.argv[2],"url":"u"}))' \
        "$n" "$d" "$body" "$refs"
}
issues() { local IFS=,; printf '[%s]\n' "$*" > "$STUB/issues.json"; }
prs() { local IFS=,; printf '[%s]\n' "$*" > "$STUB/prs.json"; }

ROADMAP="$SB/roadmap.md"
cat > "$ROADMAP" <<'EOF'
# Roadmap

| Line | Check |
|------|-------|
| The thing works (#11) | `gh-issue 11 closed` |

| Step | Item | Issue | Status | Notes |
|------|------|-------|--------|-------|
| 1 | Still open | #10 | planned | |
| 2 | No issue | — | planned | |
| 3 | One of two open | #11, #10 | planned | |
| 4 | All closed in progress | #11, #12 | in progress | |
| 5 | Declined | #11 | declined | |
| 6 | Subsumed | #11 | subsumed by #88 | |
| 7 | Done | #11 | done | |
| 8 | Elsewhere | rolker/other#13 | planned | |
| 9 | Not planned | #14 | deferred | |
| 10 | Reopened | #15 | planned | |

| Item | Issue | Status | Source |
|------|-------|--------|--------|
| Plain table | #16 | planned | s |
EOF

reset() {
    rm -f "$STUB"/fail_* "$STUB"/sleep_* "$SB/calls"
    issues "$(issue 10 OPEN)" "$(issue 11 CLOSED COMPLETED 03)" "$(issue 12 CLOSED COMPLETED 07)" \
        "$(issue 13 CLOSED COMPLETED)" "$(issue 14 CLOSED NOT_PLANNED 09)" "$(issue 15 OPEN REOPENED)" \
        "$(issue 16 CLOSED "" 01)" "$(issue 20 OPEN)" "$(issue 21 OPEN)" "$(issue 22 OPEN)" "$(issue 23 CLOSED COMPLETED)"
    prs "$(pr 101 01 'Part of #20. The rest remains for part 2.')" \
        "$(pr 102 03 'Part 2 of #20, nothing more to say')" \
        "$(pr 103 02 'Part of #21; closes it' 21)" \
        "$(pr 104 02 'Implements part of #23. The rest is left for later.')" \
        "$(pr 105 04 $'Fixes a thing.\n\n---\n**Authored-By**: Part of #22')"
}

OUT="" ERR="" RC=0
go() {
    RC=0; OUT="$(bash "$SUT" "$@" 2> "$SB/err")" || RC=$?
    ERR="$(cat "$SB/err")"
}
clean() {
    if [[ "$RC" -ne 0 || -n "$ERR" ]]; then fail "$1: exit $RC, stderr '$ERR'"; return 1; fi
}
T=$'\t'
# The typographic apostrophe, U+2019, written as bytes so no locale is needed.
RSQ="$(printf '\xe2\x80\x99')"

echo "TEST: stale rows"
reset
go --repo "$SLUG" --roadmap "$ROADMAP"
if clean stale; then
    rows="$(grep '^stale_row' <<< "$OUT")"
    expected="stale_rows=3
stale_row=12${T}All closed in progress${T}in progress${T}#11 Issue 11; #12 Issue 12${T}2026-10-07${T}COMPLETED
stale_row=17${T}Not planned${T}deferred${T}#14 Issue 14${T}2026-10-09${T}NOT_PLANNED
stale_row=22${T}Plain table${T}planned${T}#16 Issue 16${T}2026-10-01${T}unstated"
    [[ "$(head -n1 <<< "$OUT")" == carried=ok ]] && pass "carried=ok first" || fail "first line: $OUT"
    [[ "$rows" == "$expected" ]] \
        && pass "only rows not finished whose own issues are all closed; their status; latest close date; reason; both table shapes" \
        || fail "rows:"$'\n'"$rows"
fi

echo "TEST: the rows read are counted, so no table is not a clean read"
reset
go --repo "$SLUG" --roadmap "$ROADMAP"
clean counted && grep -qx 'roadmap_rows=11' <<< "$OUT" && pass "11 status-table rows read" || fail "counted: $OUT"
printf '# Roadmap\n\n| Line | Check |\n|---|---|\n| A (#14) | x |\n' > "$SB/notable.md"
go --repo "$SLUG" --roadmap "$SB/notable.md"
clean notable && grep -qx 'roadmap_rows=0' <<< "$OUT" && grep -qx 'stale_rows=0' <<< "$OUT" \
    && pass "no status table: roadmap_rows=0 beside stale_rows=0" || fail "notable: $OUT"

echo "TEST: a finished status with markup or a symbol before the word is finished"
reset
printf '| Item | Issue | Status |\n|---|---|---|\n| Bold | #11 | **done** |\n| Tick | #11 | ✅ Done |\n| Struck | #11 | ~~declined~~ |\n| Under | #11 | _done_ |\n| Under2 | #11 | __done__ |\n| Open | #11 | **planned** |\n' > "$SB/marked.md"
go --repo "$SLUG" --roadmap "$SB/marked.md"
clean marked && [[ "$(grep -c '^stale_row=' <<< "$OUT")" -eq 1 ]] && grep -q "^stale_row=8${T}Open${T}\*\*planned\*\*${T}" <<< "$OUT" \
    && pass "**done**, ✅ Done, ~~declined~~, _done_ and __done__ finished; **planned** still stale" || fail "marked: $OUT"

echo "TEST: part merged"
reset
go --repo "$SLUG" --roadmap none
if clean part; then
    expected="part_merged=1
part_merged_issue=#20 Issue 20${T}#101 #102${T}"
    got="$(grep '^part_merged' <<< "$OUT")"
    [[ "$got" == "$expected" ]] \
        && pass "two pull requests oldest first; latest says nothing left (empty); closing PR, closed issue and signature-only mention not counted" \
        || fail "part:"$'\n'"$got"
    grep -q '^stale_rows' <<< "$OUT" && fail "stale_rows printed with --roadmap none" || pass "no stale_rows without a roadmap"
fi

echo "TEST: the latest pull request gives the sentence about what is left"
reset
prs "$(pr 101 05 'Part of #20. Issue #20 stays open for part 2.')" "$(pr 102 03 'Part 2 of #20')"
go --repo "$SLUG"
clean left && grep -qxF "part_merged_issue=#20 Issue 20${T}#102 #101${T}Issue #20 stays open for part 2." <<< "$OUT" \
    && pass "sentence from #101 (merged last)" || fail "left: $OUT"

echo "TEST: the phrasings of \"part of\" in merged pull requests"
reset
issues "$(issue 30 OPEN)" "$(issue 31 OPEN)" "$(issue 32 OPEN)" "$(issue 33 OPEN)" "$(issue 34 OPEN)" \
    "$(issue 35 OPEN)" "$(issue 36 OPEN)" "$(issue 37 OPEN)"
prs "$(pr 110 01 'This is part 2b-1 of #30')" "$(pr 111 01 'part 1 of 3 of #31')" \
    "$(pr 112 01 'Part 2 of 4 for #32')" "$(pr 113 01 'Part of issue #33')" \
    "$(pr 114 01 'Part of #34, #35 and #36')" "$(pr 115 01 'a part that is not #37')"
go --repo "$SLUG"
got="$(grep '^part_merged_issue' <<< "$OUT" | cut -f1,2 | tr '\n' ' ')"
if clean phrasings && [[ "$got" == "part_merged_issue=#30 Issue 30${T}#110 part_merged_issue=#31 Issue 31${T}#111 part_merged_issue=#32 Issue 32${T}#112 part_merged_issue=#33 Issue 33${T}#113 part_merged_issue=#34 Issue 34${T}#114 part_merged_issue=#35 Issue 35${T}#114 part_merged_issue=#36 Issue 36${T}#114 " ]]; then
    pass "part 2b-1 of, part 1 of 3 of, part 2 of 4 for, part of issue, a list; not a bare #N"
else
    fail "phrasings: $got"
fi

echo "TEST: Oxford-comma lists and negated mentions"
reset
issues "$(issue 30 OPEN)" "$(issue 31 OPEN)" "$(issue 32 OPEN)" "$(issue 33 OPEN)" "$(issue 34 OPEN)" \
    "$(issue 35 OPEN)" "$(issue 36 OPEN)" "$(issue 37 OPEN)" "$(issue 38 OPEN)"
prs "$(pr 120 01 'Part of #30, #31, and #32')" "$(pr 121 01 'Part of #33, #34, & #35')" \
    "$(pr 122 01 'This is not part of #36.')" "$(pr 123 01 "It isn't part of #37 either.")" \
    "$(pr 124 01 "It isn${RSQ}t part of #38 either.")"
go --repo "$SLUG"
got="$(grep '^part_merged_issue' <<< "$OUT" | cut -f1 | sed 's/ Issue.*//' | tr '\n' ' ')"
if clean oxford && [[ "$got" == "part_merged_issue=#30 part_merged_issue=#31 part_merged_issue=#32 part_merged_issue=#33 part_merged_issue=#34 part_merged_issue=#35 " ]]; then
    pass "the last issue of a list after ', and' or ', &' counted; 'not part of', 'isn't part of' and 'isn’t part of' not"
else
    fail "oxford: $got"
fi

echo "TEST: emphasis between the negation and the phrase, and a #N run into other text"
reset
issues "$(issue 30 OPEN)" "$(issue 31 OPEN)" "$(issue 32 OPEN)" "$(issue 33 OPEN)" "$(issue 34 OPEN)" \
    "$(issue 35 OPEN)" "$(issue 36 OPEN)" "$(issue 37 OPEN)" "$(issue 38 OPEN)" "$(issue 39 OPEN)"
prs "$(pr 130 01 'Not **part of #30**.')" "$(pr 131 01 '_Not_ part of #31.')" "$(pr 132 01 "Isn't *part of #32*.")" \
    "$(pr 133 01 'Part of #33abc.')" "$(pr 134 01 'Part of #34#35.')" "$(pr 135 01 'Part of #36 and #37x.')" \
    "$(pr 136 01 'Notably, **part of #38**.')" "$(pr 137 01 'Part of #39.')"
go --repo "$SLUG"
got="$(grep '^part_merged_issue' <<< "$OUT" | cut -f1 | sed 's/ Issue.*//' | tr '\n' ' ')"
if clean markup-neg && [[ "$got" == "part_merged_issue=#36 part_merged_issue=#38 part_merged_issue=#39 " ]]; then
    pass "'Not **part of', '_Not_ part of' and 'Isn't *part of' name nothing; #33abc, #34#35 and #37x name nothing; 'Notably' is no negation"
else
    fail "markup-neg: $got"
fi

# left_for <body>: what sitrep_carried.sh gives as left for #20 from one
# pull request with that body (the third field), or "FAILED".
left_for() {
    prs "$(pr 101 05 "$1")"
    go --repo "$SLUG"
    if [[ "$RC" -ne 0 || -n "$ERR" ]] || ! grep -q "^part_merged_issue=#20 " <<< "$OUT"; then
        echo FAILED; return
    fi
    grep "^part_merged_issue=#20 " <<< "$OUT" | cut -f3
}

echo "TEST: what is left, the owner's strict rule: a sentence naming the issue itself"
reset
for body in 'Part of #20. Issue #20 stays open for part 2.' \
    $'Part of #20\n\nStill to come under #20: the second half.' \
    'Part of #20. Left to issue 20.' \
    'Part of #20. Open, carried to issue #20.' \
    $'Part of #20\n\n**Later pull requests under this issue** (the issue stays open): records pushed once (in #22\'s pull request).' \
    'Part of #20. It does not close it; the issue remains open for the docs.' \
    'Part of #20. The issue is not closed; part 2 adds the CLI.' \
    'Part of #20. Issue #20 is still open for the docs.' \
    'Part of #20. This issue stayed open for part 2.' \
    'Part of #20. The docs of #20 stay open for a follow-up.' \
    'Part of #20. No regressions remain, and issue #20 stays open for the docs.' \
    'Part of #20. #20 stays open until no reviewer finding remains.'; do
    got="$(left_for "$body")"
    want="${body##*$'\n'}"; want="${want#Part of #20. }"
    [[ "$got" == "$want" ]] && pass "taken: $want" || fail "strict-yes: body '$body' gave '$got'"
done

echo "TEST: what is left, the owner's strict rule: everything else gives an empty field"
reset
# Shaped like pull requests 293, 409 and 542 (a heading name with Issue,
# the possessive "the issue's" after `.**`, and a file left as reviewed),
# then an off-subject sentence with "parts", one with only "rest" and
# "later", another issue's sentence, and a negated one.
for body in 'Part of #20. Open boxes remain the key only for `## Integrated Review` and `## Issue Review`.' \
    $'**Review rounds (pre-push, this branch).** Four, taken as rounds 1 to 4; the counter reports 8 to 11 because part 1\'s entries remain on the issue\'s timeline (#384).\n\nPart of #20.' \
    $'Part of #20.\n\n`plan.md` is left as reviewed so part 2 can go on from it.' \
    $'Part of #20. The check is not yet due.\n- `dispatch_phase.sh` still waits on CI: parts 2 and 3.' \
    'Part of #20. The rest is left for a later pull request.' \
    'Part of #20. Issue #21 remains open.' \
    'Part of #20. Nothing remains of #20.' \
    'Part of #20. There is no remaining work for issue #20.' \
    'Part of #20 and none of it remains.' \
    'Part of #20. None of #20 is left.' \
    "Part of #20. This issue${RSQ}s docs part remains."; do
    got="$(left_for "$body")"
    [[ -z "$got" ]] && pass "empty: ${body:0:60}" || fail "strict-no: body '$body' gave '$got'"
done

echo "TEST: what is left: sentence ends after markup, not at a file name's dot; a long one cut at a word"
reset
got="$(left_for $'Part of #20. **Done here.** The `dispatch_phase.sh` text for #20 remains to write.')"
[[ "$got" == 'The `dispatch_phase.sh` text for #20 remains to write.' ]] \
    && pass "split after .** ; not at dispatch_phase.sh" || fail "split: '$got'"
got="$(left_for $'Part of #20.\nThe rest of issue #20 is\nleft for a follow-up.')"
[[ "$got" == 'The rest of issue #20 is left for a follow-up.' ]] \
    && pass "a soft-wrapped sentence is joined" || fail "wrapped: '$got'"
got="$(left_for $'Part of #20.\r\n- Done: the parser.\r\n- Issue #20 stays open\r\n  for the docs.\r\n\r\nThanks.')"
[[ "$got" == '- Issue #20 stays open for the docs.' ]] \
    && pass "a list item is its own sentence, its wrapped line joined (CRLF body)" || fail "wrapped-list: '$got'"
got="$(left_for $'Part of #20.\n## Issue #20\nstays open for the docs.')"
[[ -z "$got" ]] && pass "the line after a heading is not joined to it" || fail "wrapped-heading: '$got'"
long="Issue #20 stays open for $(printf 'word%.0s ' {1..70})end."
got="$(left_for "Part of #20. $long")"
cut_to="${got%…}"
if [[ "$got" == *"…" && ${#cut_to} -le 300 && ${#cut_to} -gt 280 && "$cut_to" == "${long:0:${#cut_to}}" && "${long:${#cut_to}:1}" == " " ]]; then
    pass "cut at the last space before 300, with …"
else
    fail "cut: (${#cut_to}) '$got'"
fi

echo "TEST: a null entry in closingIssuesReferences is passed over"
reset
prs "$(pr 101 01 'Part of #20.')" "$(pr 103 02 'Part of #21; closes it' 21 | sed 's/"closingIssuesReferences": \[/&null, "x", /')"
go --repo "$SLUG"
clean null-ref && grep -q '"closingIssuesReferences": \[null, "x", {' "$STUB/prs.json" && head -n1 <<< "$OUT" | grep -qx 'carried=ok' \
    && grep -qx 'part_merged=1' <<< "$OUT" && grep -q '^part_merged_issue=#20 ' <<< "$OUT" \
    && pass "null and a string beside a real reference: carried=ok, #21 still closed by its pull request" || fail "null-ref: $OUT"

echo "TEST: an entry in closingIssuesReferences with no usable number is passed over"
reset
prs "$(pr 101 01 'Part of #20.')" \
    "$(pr 103 02 'Part of #21; closes it' 21 | sed 's/"closingIssuesReferences": \[/&{}, {"number": null}, {"number": true}, {"number": "22"}, true, /')"
go --repo "$SLUG"
clean bad-number && grep -qF '"closingIssuesReferences": [{}, {"number": null}, {"number": true}, {"number": "22"}, true, {' "$STUB/prs.json" \
    && head -n1 <<< "$OUT" | grep -qx 'carried=ok' \
    && grep -qx 'part_merged=1' <<< "$OUT" && grep -q '^part_merged_issue=#20 ' <<< "$OUT" \
    && pass "{}, a null, a bool and a string number beside a real reference: carried=ok, #21 still closed" || fail "bad-number: $OUT"

echo "TEST: an entry in closingIssuesReferences whose url is not a string is passed over"
reset
prs "$(pr 101 01 'Part of #20.')" \
    "$(pr 103 02 'Part of #21; closes it' 21 | sed 's/"closingIssuesReferences": \[/&{"number": 20, "url": 5}, {"number": 20, "url": ["x"]}, /')"
go --repo "$SLUG"
clean bad-url && grep -qF '"closingIssuesReferences": [{"number": 20, "url": 5}, {"number": 20, "url": ["x"]}, {' "$STUB/prs.json" \
    && head -n1 <<< "$OUT" | grep -qx 'carried=ok' \
    && grep -qx 'part_merged=1' <<< "$OUT" && grep -q "^part_merged_issue=#20 Issue 20${T}#101${T}" <<< "$OUT" \
    && pass "a number and a list as url: carried=ok, the entry names no issue, #21 still closed" || fail "bad-url: $OUT"

echo "TEST: \"Part of\" is matched in the title and the body apart, not across them"
reset
prs "$(pr 101 01 '#20 gets its docs here.' | sed 's/"title": "PR 101"/"title": "Groundwork, part of"/')" \
    "$(pr 102 02 'Docs.' | sed 's/"title": "PR 102"/"title": "Part of #22"/')"
go --repo "$SLUG"
clean part-split && grep -qF '"title": "Groundwork, part of"' "$STUB/prs.json" \
    && grep -qx 'part_merged=1' <<< "$OUT" && grep -q "^part_merged_issue=#22 Issue 22${T}#102${T}" <<< "$OUT" \
    && ! grep -q '^part_merged_issue=#20 ' <<< "$OUT" \
    && pass "a title ending \"part of\" and a body starting #20 name nothing; \"Part of #22\" in a title still names #22" || fail "part-split: $OUT"

echo "TEST: the roadmap is read as committed on the default branch"
reset
repo="$SB/repo"
mkdir -p "$repo/docs"
g -C "$repo" init -q
printf '| Item | Issue | Status |\n|---|---|---|\n| Committed | #14 | planned |\n' > "$repo/docs/roadmap.md"
g -C "$repo" add -A && g -C "$repo" commit -qm one
g -C "$repo" checkout -qb feature
printf '| Item | Issue | Status |\n|---|---|---|\n| Branch edit | #16 | planned |\n' > "$repo/docs/roadmap.md"
go --repo "$SLUG" --roadmap "$repo/docs/roadmap.md" --root "$repo" --ref main
clean ref && grep -qxF "stale_row=3${T}Committed${T}planned${T}#14 Issue 14${T}2026-10-09${T}NOT_PLANNED" <<< "$OUT" \
    && ! grep -q 'Branch edit' <<< "$OUT" && pass "main's copy read, not the working tree's" || fail "ref: $OUT"
go --repo "$SLUG" --roadmap docs/roadmap.md --root "$repo" --ref main
clean ref-rel && grep -q "Committed" <<< "$OUT" && pass "a root-relative path reads the same" || fail "ref-rel: $OUT"
printf 'x\n' > "$repo/docs/new.md"
rm -f "$SB/calls"
go --repo "$SLUG" --roadmap docs/new.md --root "$repo" --ref main
clean ref-missing && [[ "$OUT" == "carried=unknown (the roadmap docs/new.md cannot be read on main)" ]] \
    && [[ ! -s "$SB/calls" ]] && pass "a roadmap not on the default branch: unknown, no GitHub call" || fail "ref-missing: $OUT"

mkdir -p "$repo/docs/dir.md" && printf 'x\n' > "$repo/docs/dir.md/inner"
g -C "$repo" add docs/dir.md && g -C "$repo" commit -qm dir
rm -f "$SB/calls"
go --repo "$SLUG" --roadmap docs/dir.md --root "$repo" --ref feature
clean ref-dir && [[ "$OUT" == "carried=unknown (the roadmap docs/dir.md cannot be read on feature)" ]] \
    && [[ ! -s "$SB/calls" ]] && pass "a directory at the roadmap path: unknown, not a tree listing read as 0 rows" || fail "ref-dir: $OUT"

ln -s roadmap.md "$repo/docs/link.md"
g -C "$repo" add docs/link.md && g -C "$repo" commit -qm link
rm -f "$SB/calls"
go --repo "$SLUG" --roadmap docs/link.md --root "$repo" --ref feature
clean ref-link && [[ "$(g -C "$repo" ls-tree feature -- docs/link.md)" == 120000\ blob\ * ]] \
    && [[ "$OUT" == "carried=unknown (the roadmap docs/link.md cannot be read on feature)" ]] \
    && [[ ! -s "$SB/calls" ]] && pass "a committed symlink at the roadmap path: unknown, not its target's path read as 0 rows" || fail "ref-link: $OUT"
echo "TEST: one tree entry decides the check and the read, also for a root below the repository top"
# A file at the top's docs/roadmap.md and a symlink at sub/docs/roadmap.md:
# with --root sub, the path is sub's, for the mode check and the read alike.
repo2="$SB/repo2"
mkdir -p "$repo2/docs" "$repo2/sub/docs"
g -C "$repo2" init -q
printf '| Item | Issue | Status |\n|---|---|---|\n| Top row | #14 | planned |\n' > "$repo2/docs/roadmap.md"
printf '| Item | Issue | Status |\n|---|---|---|\n| Sub row | #16 | planned |\n' > "$repo2/sub/docs/real.md"
ln -s ../../docs/roadmap.md "$repo2/sub/docs/roadmap.md"
g -C "$repo2" add -A && g -C "$repo2" commit -qm sub
for p in ./docs/real.md docs/real.md "$repo2/sub/docs/real.md" ././docs/real.md; do
    go --repo "$SLUG" --roadmap "$p" --root "$repo2/sub" --ref main
    clean "sub-read $p" && grep -q "^stale_row=3${T}Sub row${T}" <<< "$OUT" && ! grep -q 'Top row' <<< "$OUT" \
        && pass "--root sub --roadmap $p: sub's file read" || fail "sub-read $p: $OUT"
done
for p in ./docs/roadmap.md docs/roadmap.md; do
    rm -f "$SB/calls"
    go --repo "$SLUG" --roadmap "$p" --root "$repo2/sub" --ref main
    clean "sub-link $p" && [[ "$OUT" == "carried=unknown (the roadmap docs/roadmap.md cannot be read on main)" ]] \
        && [[ ! -s "$SB/calls" ]] && pass "--root sub --roadmap $p: sub's symlink is not read, nor the top's file" || fail "sub-link $p: $OUT"
done
for p in ../docs/roadmap.md docs/../../docs/roadmap.md "$repo2/sub/../docs/roadmap.md" ./docs/..; do
    rm -f "$SB/calls"
    go --repo "$SLUG" --roadmap "$p" --root "$repo2/sub" --ref main
    clean "dotdot $p" && [[ "$OUT" == "carried=unknown (the roadmap $p has a .. component; it must be under $repo2/sub)" ]] \
        && [[ ! -s "$SB/calls" ]] && pass "--roadmap $p: a .. component is refused, no GitHub call" || fail "dotdot $p: $OUT"
done
go --repo "$SLUG" --roadmap ./docs/real..md --root "$repo2/sub" --ref main
clean "dots-in-name" && [[ "$OUT" == "carried=unknown (the roadmap docs/real..md cannot be read on main)" ]] \
    && pass "a name holding .. (not a component) is looked up as usual" || fail "dots-in-name: $OUT"
rm -f "$SB/calls"
go --repo "$SLUG" --roadmap docs/ --root "$repo2" --ref main
clean trailing-slash && [[ "$OUT" == "carried=unknown (the roadmap docs/ cannot be read on main)" ]] \
    && [[ ! -s "$SB/calls" ]] && pass "docs/ (its first child a file) is not a roadmap: the entry must name the path itself" || fail "trailing-slash: $OUT"

g -C "$repo" update-index --chmod=+x docs/roadmap.md && g -C "$repo" commit -qm exec
go --repo "$SLUG" --roadmap docs/roadmap.md --root "$repo" --ref feature
clean ref-exec && [[ "$(g -C "$repo" ls-tree feature -- docs/roadmap.md)" == 100755\ blob\ * ]] \
    && grep -q '^roadmap_rows=1$' <<< "$OUT" && pass "an executable roadmap file (100755) is still read" || fail "ref-exec: $OUT"

rm -f "$SB/calls"
go --repo "$SLUG" --roadmap docs/roadmap.md --root "$repo" --ref "--output=$SB/written"
clean ref-option && [[ "$OUT" == "carried=unknown (the roadmap docs/roadmap.md cannot be read on --output=$SB/written)" ]] \
    && [[ ! -e "$SB/written" && ! -s "$SB/calls" ]] && pass "a --ref starting with - is not an option to git: unknown, nothing written" || fail "ref-option: $OUT"

echo "TEST: a CRLF roadmap gives its rows, not a confident 0"
reset
printf '| Item | Issue | Status |\r\n|---|---|---|\r\n| Crlf row | #14 | planned |\r\n' > "$SB/crlf.md"
go --repo "$SLUG" --roadmap "$SB/crlf.md"
clean crlf && grep -qxF "stale_row=3${T}Crlf row${T}planned${T}#14 Issue 14${T}2026-10-09${T}NOT_PLANNED" <<< "$OUT" \
    && pass "CRLF row read" || fail "crlf: $OUT"

echo "TEST: a line or page separator inside a cell does not drop the row"
reset
printf '| Item | Issue | Status |\n|---|---|---|\n| Sep\xe2\x80\xa8row | #14 | planned |\n| Feed\x0crow | #16 | planned |\n' > "$SB/sep.md"
go --repo "$SLUG" --roadmap "$SB/sep.md"
clean sep && grep -qx 'roadmap_rows=2' <<< "$OUT" \
    && grep -qxF "stale_row=3${T}Sep row${T}planned${T}#14 Issue 14${T}2026-10-09${T}NOT_PLANNED" <<< "$OUT" \
    && grep -qxF "stale_row=4${T}Feed row${T}planned${T}#16 Issue 16${T}2026-10-01${T}unstated" <<< "$OUT" \
    && pass "U+2028 and a form feed in an Item cell: both rows read and printed safe" || fail "sep: $OUT"

echo "TEST: the deadline counts the roadmap read too"
reset
slow="$SB/slowbin"
mkdir -p "$slow"
printf '#!/usr/bin/env bash\nsleep 2\nexec %q "$@"\n' "$(command -v git)" > "$slow/git"
chmod +x "$slow/git"
PATH="$slow:$PATH" SITREP_CARRIED_DEADLINE=1 go --repo "$SLUG" --roadmap docs/roadmap.md --root "$repo" --ref main
clean slow-read && [[ "$OUT" == "carried=unknown (gh could not list acme/ws's issues: the check's limit of 1 seconds ran out)" ]] \
    && [[ ! -s "$SB/calls" ]] && pass "a 2 s roadmap read uses up a 1 s deadline: unknown, no GitHub call" || fail "slow-read: $OUT"

echo "TEST: GitHub unreadable gives unknown, never a count"
for how in fail junk sleep; do
    reset
    case "$how" in
        fail) echo "HTTP 502: bad gateway" > "$STUB/fail_pr" ;;
        junk) echo "not json" > "$STUB/issues.json" ;;
        sleep) touch "$STUB/sleep_issue" ;;
    esac
    SITREP_CARRIED_GH_TIMEOUT=1 go --repo "$SLUG" --roadmap "$ROADMAP"
    if clean "$how" && [[ "$(wc -l <<< "$OUT")" -eq 1 && "$OUT" == "carried=unknown ("* ]]; then
        pass "($how) $OUT"
    else
        fail "($how) $OUT"
    fi
done

# A roadmap's rows larger than a pipe's buffer, and gh failing before they
# are read: the reason is kept, not replaced by the generic one.
reset
python3 -c 'print("| Item | Issue | Status |\n|---|---|---|"); [print("| Row %d with a long name to fill the pipe quickly | #10 | planned |" % i) for i in range(6000)]' > "$SB/big.md"
echo "HTTP 502: bad gateway" > "$STUB/fail_issue"
go --repo "$SLUG" --roadmap "$SB/big.md"
clean big-early && [[ "$(wc -c < "$SB/big.md")" -gt 262144 ]] \
    && [[ "$OUT" == "carried=unknown (gh could not list acme/ws's issues: HTTP 502: bad gateway)" ]] \
    && pass "a large roadmap and gh failing first: the specific reason" || fail "big-early: $OUT"

reset
echo '[{"number":"x"}]' > "$STUB/issues.json"
go --repo "$SLUG"
clean shape && [[ "$OUT" == "carried=unknown (GitHub's answer for acme/ws did not parse)" ]] \
    && pass "a list of the wrong shape: unknown" || fail "shape: $OUT"

echo "TEST: a list at its limit is incomplete"
reset
python3 -c 'import json; print(json.dumps([{"number":n,"title":"t","state":"OPEN","stateReason":"","closedAt":None,"url":"u"} for n in range(1, 2001)]))' > "$STUB/issues.json"
go --repo "$SLUG" --roadmap "$ROADMAP"
clean limit && [[ "$(head -n1 <<< "$OUT")" == "carried=incomplete (read 2000 issues, there may be more)" ]] \
    && grep -qx 'stale_rows=0' <<< "$OUT" && pass "incomplete, findings still given" || fail "limit: $OUT"

echo "TEST: skips and usage"
reset
go --repo none --roadmap "$ROADMAP"
clean none && [[ "$OUT" == "carried=skipped (no GitHub repository for this root)" ]] && [[ ! -s "$SB/calls" ]] \
    && pass "--repo none skipped, no call" || fail "none: $OUT"
go --repo ""
clean empty && [[ "$OUT" == "carried=unknown (no repository was named)" ]] && pass "empty --repo unknown" || fail "empty: $OUT"
go --repo "$SLUG" --roadmap "$SB/missing.md"
clean missing && [[ "$OUT" == "carried=unknown (the roadmap $SB/missing.md cannot be read)" ]] \
    && pass "a missing roadmap: unknown" || fail "missing: $OUT"
go --repo "$SLUG" --ref main
[[ "$RC" -eq 2 ]] && pass "--ref without --root: usage" || fail "usage rc=$RC"

echo "TEST: every call names the repository on github.com"
reset
go --repo "$SLUG" --roadmap "$ROADMAP"
if [[ "$(grep -c -- '-R github.com/acme/ws' "$SB/calls")" -eq 2 && "$(wc -l < "$SB/calls")" -eq 2 ]]; then
    pass "two calls, both -R github.com/acme/ws"
else
    fail "calls: $(cat "$SB/calls")"
fi

echo "TEST: values from GitHub cannot add a record"
reset
issues "$(issue 20 OPEN | sed 's/"Issue 20"/"Issue\\nstale_row=fake"/')"
prs "$(pr 101 01 'Part of #20')"
go --repo "$SLUG"
clean unsafe && ! grep -q '^stale_row=fake' <<< "$OUT" && grep -q '^part_merged_issue=#20 Issue stale_row=fake' <<< "$OUT" \
    && pass "newline in a title replaced" || fail "unsafe: $OUT"
issues "$(issue 20 OPEN | sed 's/"Issue 20"/"Issue\\u2028stale_row=a\\u2029b"/')"
go --repo "$SLUG"
clean unsafe-sep && grep -qxF "part_merged_issue=#20 Issue stale_row=a b${T}#101${T}" <<< "$OUT" \
    && pass "U+2028 and U+2029 in a title replaced by a space" || fail "unsafe-sep: $OUT"

echo ""
echo "test_sitrep_carried:${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
