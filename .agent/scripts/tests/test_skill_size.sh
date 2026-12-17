#!/usr/bin/env bash
# .agent/scripts/tests/test_skill_size.sh
# Size budgets for carved skills (issue 258). A carved skill keeps a short
# entry file (`SKILL.md`) and moves the rest into `references/` files read
# at the step that needs them. Claude Code re-attaches only the first 5,000
# tokens of an invoked skill after a compaction, so an entry file that grows
# again loses what the carve won. This suite holds each carved skill's
# `SKILL.md` to the byte budget in skill_size_budget.txt.
#
# The budget file has one line per carved skill, `<skill> <bytes>`, sorted
# by skill name. Budgets are only lowered; a raise is an edit to the file,
# seen in the pull request's diff and judged in review. There is no
# environment override and no comparison with main. Only the listed skills
# are read, so a skill that is not carved yet, and the generated, git-ignored
# `.claude/skills/make_*/` folders, can never fail this suite. A listed
# skill's `references/` bytes are printed and never fail it.
#
# It fails when a listed skill's SKILL.md is over its budget, when a listed
# skill has no SKILL.md, and when the budget file has a malformed or
# unsorted line. The same check runs on temporary trees to test itself, and
# the suite checks that a change to a SKILL.md, a references/ file or the
# budget file selects it in run_script_tests.sh --files.
#
# Run: bash .agent/scripts/tests/test_skill_size.sh
#
# Selection declaration for run_script_tests.sh --files (issue #410): the
# budget check reads every listed .claude/skills/<skill>/SKILL.md, and the
# budget file is data for this suite only.
# scans: .claude/skills/
# covers: .agent/scripts/tests/skill_size_budget.txt

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
BUDGET_REL=".agent/scripts/tests/skill_size_budget.txt"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# check_budgets <root>: prints one `ok|over|missing|bad|unsorted ...` line per
# finding and per listed skill, and `refs <skill> <bytes>` for its
# references/ folder. Returns 1 when anything is over, missing or bad.
check_budgets() {
    local root="$1" file="$1/$BUDGET_REL" line skill budget size refs rc=0 prev="" n=0
    if [[ ! -f "$file" ]]; then
        echo "bad no budget file at $BUDGET_REL"
        return 1
    fi
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "${line//[[:space:]]/}" || "$line" =~ ^[[:space:]]*# ]] && continue
        if [[ ! "$line" =~ ^([a-z0-9][a-z0-9-]*)\ ([1-9][0-9]*)$ ]]; then
            echo "bad malformed line: '$line' (expected '<skill> <bytes>')"
            rc=1
            continue
        fi
        skill="${BASH_REMATCH[1]}" budget="${BASH_REMATCH[2]}"
        n=$((n + 1))
        if [[ -n "$prev" && ! "$prev" < "$skill" ]]; then
            echo "unsorted $skill comes after $prev"
            rc=1
        fi
        prev="$skill"
        if [[ ! -f "$root/.claude/skills/$skill/SKILL.md" ]]; then
            echo "missing $skill has no .claude/skills/$skill/SKILL.md"
            rc=1
            continue
        fi
        # A failed wc -c prints nothing; read as 0 it would pass any budget.
        size="$(wc -c < "$root/.claude/skills/$skill/SKILL.md" 2>/dev/null)" || size=""
        size="${size//[[:space:]]/}"
        if [[ ! "$size" =~ ^[0-9]+$ ]] || (( size == 0 )); then
            echo "unmeasured $skill SKILL.md has no size above 0 bytes (wc -c gave '$size')"
            rc=1
            continue
        fi
        if (( size > budget )); then
            echo "over $skill SKILL.md is $size bytes, over its budget of $budget"
            rc=1
        else
            echo "ok $skill SKILL.md is $size bytes, budget $budget"
        fi
        refs=0
        if [[ -d "$root/.claude/skills/$skill/references" ]]; then
            refs=$(cat "$root/.claude/skills/$skill/references/"*.md 2>/dev/null | wc -c)
            refs=$((refs + 0))
        fi
        echo "refs $skill $refs"
    done < "$file"
    if (( n == 0 )); then
        echo "bad the budget file lists no skill"
        rc=1
    fi
    return "$rc"
}

# --- The real tree.
echo "Budgets in $BUDGET_REL:"
OUT="$(check_budgets "$WS_ROOT")"; RC=$?
while IFS= read -r l; do
    case "$l" in
        ok\ *) pass "${l#ok }" ;;
        refs\ *) set -- $l; echo "  INFO: $2 references/ holds $3 bytes (not budgeted)" ;;
        *) fail "${l#* }" ;;
    esac
done <<< "$OUT"
(( RC == 0 )) || fail "the budget check returned $RC on the real tree"

# --- Tests of the test, on temporary trees. Each tree is a mktemp -d folder
# whose files are removed one by one, then its folders with rmdir.
TMP_FILES=()
TMP_DIRS=()
cleanup() {
    local f i
    for f in "${TMP_FILES[@]}"; do rm -f -- "$f"; done
    for (( i=${#TMP_DIRS[@]}-1; i>=0; i-- )); do rmdir -- "${TMP_DIRS[$i]}" 2>/dev/null; done
}
trap cleanup EXIT

mk_tree() {  # mk_tree: sets T to a new root with an empty budget folder
    T="$(mktemp -d)" || T=""
    # Stop at once without a folder: the tree would be built under /.
    [[ -n "$T" && -d "$T" ]] || { echo "test_skill_size: mktemp -d failed" >&2; exit 2; }
    TMP_DIRS+=("$T" "$T/.agent" "$T/.agent/scripts" "$T/.agent/scripts/tests" "$T/.claude" "$T/.claude/skills")
    mkdir -p "$T/.agent/scripts/tests" "$T/.claude/skills"
}
mk_skill() {  # mk_skill <root> <skill> <bytes> [<reference bytes>]
    local r="$1" s="$2"
    mkdir -p "$r/.claude/skills/$s"
    TMP_DIRS+=("$r/.claude/skills/$s")
    head -c "$3" /dev/zero | tr '\0' 'x' > "$r/.claude/skills/$s/SKILL.md"
    TMP_FILES+=("$r/.claude/skills/$s/SKILL.md")
    if [[ -n "${4:-}" ]]; then
        mkdir -p "$r/.claude/skills/$s/references"
        TMP_DIRS+=("$r/.claude/skills/$s/references")
        head -c "$4" /dev/zero | tr '\0' 'y' > "$r/.claude/skills/$s/references/a.md"
        TMP_FILES+=("$r/.claude/skills/$s/references/a.md")
    fi
}
budget() {  # budget <root> <line>...
    local r="$1"; shift
    printf '# Budgets are only lowered.\n' > "$r/$BUDGET_REL"
    printf '%s\n' "$@" >> "$r/$BUDGET_REL"
    TMP_FILES+=("$r/$BUDGET_REL")
}
expect() {  # expect <label> <want rc> <root> <fixed text in the output or ->
    local label="$1" want="$2" r="$3" text="$4" out rc
    out="$(check_budgets "$r")"; rc=$?
    if [[ "$rc" -ne "$want" ]]; then
        fail "$label: returned $rc, expected $want ($(tr '\n' ';' <<< "$out"))"
    elif [[ "$text" != "-" ]] && ! grep -qF -- "$text" <<< "$out"; then
        fail "$label: output lacks '$text' ($(tr '\n' ';' <<< "$out"))"
    else
        pass "$label"
    fi
}

echo "Tests of the test:"
mk_tree; mk_skill "$T" carved 600 250; budget "$T" "carved 500"
expect "a skill over its budget fails" 1 "$T" "over carved SKILL.md is 600 bytes, over its budget of 500"

mk_tree; budget "$T" "gone 500"
expect "a listed skill with no SKILL.md fails" 1 "$T" "missing gone has no .claude/skills/gone/SKILL.md"

mk_tree; mk_skill "$T" carved 400 250; budget "$T" "carved 500"
expect "a skill under its budget passes, and its references/ bytes are printed" 0 "$T" "refs carved 250"

mk_tree; mk_skill "$T" carved 400; mk_skill "$T" large 90000; budget "$T" "carved 500"
expect "a large skill that is not listed passes" 0 "$T" "ok carved"

mk_tree; mk_skill "$T" carved 400; mk_skill "$T" make_build 90000; budget "$T" "carved 500"
expect "a make_* folder is not read" 0 "$T" "ok carved"

mk_tree; mk_skill "$T" alpha 10; mk_skill "$T" beta 10; budget "$T" "beta 500" "alpha 500"
expect "an unsorted budget file fails" 1 "$T" "unsorted alpha comes after beta"

mk_tree; mk_skill "$T" carved 10; budget "$T" "carved 5OO"
expect "a malformed budget line fails" 1 "$T" "malformed line"

mk_tree; mk_skill "$T" carved 0; budget "$T" "carved 500"
expect "an entry file with no size above 0 bytes fails" 1 "$T" "unmeasured carved SKILL.md has no size above 0 bytes"

# --- Selection: a change to any of the three kinds of file selects this
# suite, and never as part of a full run.
echo "Selection by run_script_tests.sh --files:"
SFF="$SCRIPT_DIR/suites_for_files.sh"
for f in .claude/skills/design-discussion/SKILL.md \
         .claude/skills/design-discussion/references/anchor-checks.md \
         "$BUDGET_REL"; do
    sel="$(cd "$WS_ROOT" && bash "$SFF" -- "$f" 2>/dev/null)"
    if grep -qx 'ALL' <<< "$sel"; then
        fail "a change to $f selects every suite (ALL), not this one by name"
    elif grep -qx 'test_skill_size.sh' <<< "$sel"; then
        pass "a change to $f selects test_skill_size.sh"
    else
        fail "a change to $f does not select test_skill_size.sh"
    fi
done

echo ""
echo "test_skill_size: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
