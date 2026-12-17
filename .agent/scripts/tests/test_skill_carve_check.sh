#!/usr/bin/env bash
# .agent/scripts/tests/test_skill_carve_check.sh
# Tests for .agent/scripts/skill_carve_check.sh (issue 258): the line-count
# check of a skill carved into SKILL.md and references/. Each case builds a
# small git repository under a mktemp -d folder, commits an old SKILL.md,
# writes the carved files and the two lists, and runs the check. Cases: a
# clean carve passes; a lost line, a doubled line, an unlisted addition and
# a re-wrapped or re-indented line fail; a legitimate repeat split across
# files passes; a listed rewrite passes and an unlisted one fails; a stale
# rewrite fails; a pointer with a backtick, a digit or a banned word after
# "it holds", without "it holds", or naming a missing file fails; a banned
# word inside a longer word passes; a rewrite row with an empty new or old
# side fails; an old file over the 128 KiB a single environment variable
# can hold is read in full; usage errors exit 2.
#
# The temporary repositories are removed file by file, then folder by
# folder with rmdir.
#
# Run: bash .agent/scripts/tests/test_skill_carve_check.sh

set -uo pipefail
# Run from a git hook, an inherited GIT_DIR, GIT_INDEX_FILE or GIT_WORK_TREE
# would send the fixture repositories' `git -C` calls to the real checkout;
# the same list run_script_tests.sh unsets.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR \
      GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$SCRIPT_DIR/../skill_carve_check.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

ROOTS=()
cleanup() {
    local r
    for r in "${ROOTS[@]}"; do
        [[ -d "$r" ]] || continue
        find "$r" -type f -exec rm -f {} +
        find "$r" -depth -type d -exec rmdir {} \;
    done
}
trap cleanup EXIT

OLD='---
name: s
---

# S

Intro line.

```bash
echo one
```

## Steps

- Step A rule (below).
- Step B rule that is long
  and wraps here.
- See the Carve section below.

## Carve

```bash
echo one
```

Carve body.'

# new_repo: sets R to a repository whose HEAD holds the old SKILL.md, and
# writes the clean carve and its two lists; a case then edits one thing.
new_repo() {
    R="$(mktemp -d)" || R=""
    # Stop at once without a folder: git -C "" would act on this checkout.
    [[ -n "$R" && -d "$R" ]] || { echo "test_skill_carve_check: mktemp -d failed" >&2; exit 2; }
    ROOTS+=("$R")
    git -C "$R" init -q
    mkdir -p "$R/.claude/skills/s/references"
    printf '%s\n' "$OLD" > "$R/.claude/skills/s/SKILL.md"
    git -C "$R" add .claude/skills/s/SKILL.md
    git -C "$R" -c user.name=t -c user.email=t@example.invalid commit -qm old
    cat > "$R/.claude/skills/s/SKILL.md" <<'EOF'
---
name: s
---

# S

Intro line.

```bash
echo one
```

## Steps

- Step A rule (below).
- Step B rule that is long
  and wraps here.
- See `references/carve.md`.
- On entering Carve, read `references/carve.md` in this skill's folder (beside this `SKILL.md`); it holds the part's place and its landing check.
EOF
    cat > "$R/.claude/skills/s/references/carve.md" <<'EOF'
## Carve

```bash
echo one
```

Carve body.
EOF
    printf '%s\t%s\n' '- See the Carve section below.' '- See `references/carve.md`.' > "$R/rewrites.tsv"
    printf 'pointer\t%s\n' '- On entering Carve, read `references/carve.md` in this skill'"'"'s folder (beside this `SKILL.md`); it holds the part'"'"'s place and its landing check.' > "$R/additions.txt"
}

run_check() {  # sets OUT and RC
    OUT="$(bash "$CHECK" -C "$R" --old HEAD --skill s --rewrites "$R/rewrites.tsv" --additions "$R/additions.txt" 2>&1)"; RC=$?
}
expect() {  # expect <label> <rc> <fixed text>
    run_check
    if [[ "$RC" -ne "$2" ]]; then
        fail "$1: exit $RC, expected $2 ($(tr '\n' ';' <<< "$OUT" | cut -c1-300))"
    elif ! grep -qF -- "$3" <<< "$OUT"; then
        fail "$1: output lacks '$3' ($(tr '\n' ';' <<< "$OUT" | cut -c1-300))"
    else
        pass "$1"
    fi
}
skill() { echo "$R/.claude/skills/s/SKILL.md"; }
ref() { echo "$R/.claude/skills/s/references/carve.md"; }
replace_line() {  # replace_line <file> <old> <new>
    python3 -I -c 'import sys; p,o,n=sys.argv[1:4]; s=open(p).read(); assert o in s; open(p,"w").write(s.replace(o,n,1))' "$1" "$2" "$3"
}

new_repo
expect "a clean carve passes, with a legitimate repeat split across files" 0 "every line accounted for"
grep -qF "references/carve.md: " <<< "$OUT" && grep -qF "SKILL.md: 1-" <<< "$OUT" \
    && pass "the map lists each new file's old line runs" \
    || fail "the map lists each new file's old line runs ($OUT)"

new_repo; replace_line "$(ref)" $'Carve body.\n' ''
expect "a lost line fails" 1 "lost (expected 1, found 0): Carve body."

new_repo; printf 'Intro line.\n' >> "$(ref)"
expect "a doubled line fails" 1 "count differs (expected 1, found 2): Intro line."

new_repo; printf '\nA new rule.\n' >> "$(skill)"
expect "an addition not on the list fails" 1 "not in the old file and not on the additions list (expected 0, found 1): A new rule."

new_repo; replace_line "$(skill)" $'- Step B rule that is long\n  and wraps here.' '- Step B rule that is long and wraps here.'
expect "a re-wrapped line fails" 1 "lost (expected 1, found 0): - Step B rule that is long"

new_repo; replace_line "$(skill)" '  and wraps here.' '    and wraps here.'
expect "a re-indented line fails" 1 "lost (expected 1, found 0): and wraps here."

new_repo; replace_line "$(skill)" '- Step A rule (below).' '- Step A rule (`references/carve.md`).'
expect "a rewrite that is not listed fails" 1 "lost (expected 1, found 0): - Step A rule (below)."

new_repo; printf '%s\t%s\n' '- No such line.' '- Anything.' >> "$R/rewrites.tsv"
expect "a stale rewrite whose old line is not in the old file fails" 1 "the old line is not in the old file: - No such line."

pointer_case() {  # pointer_case <label> <pointer tail> <expected text>
    new_repo
    local p='- On entering Carve, read `references/carve.md` in this skill'"'"'s folder (beside this `SKILL.md`); it holds '"$2"
    replace_line "$(skill)" "$(sed -n '$p' "$(skill)")" "$p"
    printf 'pointer\t%s\n' "$p" > "$R/additions.txt"
    expect "$1" "${4:-1}" "$3"
}
pointer_case "a pointer with a backtick span after it holds fails (a summary)" 'the checks: run `check_design_anchors.sh`.' 'pointer holds a backtick span'
pointer_case "a pointer with a digit after it holds fails (a summary)" 'the landing check: exit 2 is no pass.' 'pointer holds a digit'
pointer_case "a pointer with a banned word after it holds fails (a summary)" 'the landing check; a broken pointer must block.' "pointer holds the word 'must'"
pointer_case "a banned word inside a longer word passes" 'the rounds and the running order.' 'every line accounted for' 0
new_repo
p='- On entering Carve, read `references/carve.md` first.'
replace_line "$(skill)" "$(sed -n '$p' "$(skill)")" "$p"
printf 'pointer\t%s\n' "$p" > "$R/additions.txt"
expect "a pointer without it holds fails" 1 'pointer lacks "it holds"'
new_repo
p='- On entering Carve, read `references/gone.md` in this skill'"'"'s folder; it holds the part.'
replace_line "$(skill)" "$(sed -n '$p' "$(skill)")" "$p"
printf 'pointer\t%s\n' "$p" > "$R/additions.txt"
expect "a pointer naming a missing file fails" 1 'pointer names a missing file references/gone.md'

# The rule is also gone from the new file, so only the refusal catches it.
new_repo; printf '%s\t%s\n' '- Step A rule (below).' '' >> "$R/rewrites.tsv"
replace_line "$(skill)" $'- Step A rule (below).\n' ''
expect "a rewrite row with an empty new side fails (it would delete a rule)" 1 "rewrites row 2: a side is empty"
new_repo; printf '%s\t%s\n' '' '- A new rule.' >> "$R/rewrites.tsv"
expect "a rewrite row with an empty old side fails (it would rewrite the blank lines)" 1 "rewrites row 2: a side is empty"

# An old file of about 200 KiB, over the kernel's cap on one environment
# variable (MAX_ARG_STRLEN, 128 KiB): carved into itself, it must pass, and a
# line lost near its end must still be found.
new_repo
python3 -I -c 'import sys; open(sys.argv[1],"w").write("".join(f"Line {i} of a long old skill file, padded to make it large.\n" for i in range(3500)))' "$(skill)"
git -C "$R" add .claude/skills/s/SKILL.md
git -C "$R" -c user.name=t -c user.email=t@example.invalid commit -qm big
: > "$R/rewrites.tsv"; : > "$R/additions.txt"; rm -f "$(ref)"
if [[ "$(wc -c < "$(skill)")" -gt 131072 ]]; then
    expect "an old file over 128 KiB is read in full and passes" 0 "every line accounted for"
    replace_line "$(skill)" $'Line 3498 of a long old skill file, padded to make it large.\n' ''
    expect "a line lost near the end of an old file over 128 KiB fails" 1 "lost (expected 1, found 0): Line 3498 of"
else
    fail "the large old file is not over 128 KiB ($(wc -c < "$(skill)") bytes)"
fi

new_repo
OUT="$(bash "$CHECK" -C "$R" --skill s --rewrites "$R/rewrites.tsv" --additions "$R/additions.txt" 2>&1)"; RC=$?
[[ $RC -eq 2 ]] && pass "a missing --old is a usage error (exit 2)" || fail "a missing --old exits $RC, expected 2"
OUT="$(bash "$CHECK" -C "$R" --old no-such-rev --skill s --rewrites "$R/rewrites.tsv" --additions "$R/additions.txt" 2>&1)"; RC=$?
[[ $RC -eq 2 ]] && pass "an unreadable old revision exits 2" || fail "an unreadable old revision exits $RC, expected 2"

# A file Python cannot decode is a file that cannot be read: exit 2, named.
new_repo; printf 'Bad byte: \xff\n' >> "$(ref)"
expect "a reference file that is not UTF-8 exits 2 and is named" 2 "cannot read references/carve.md"
new_repo; printf 'Bad byte: \xff\n' >> "$R/additions.txt"
expect "an additions list that is not UTF-8 exits 2 and is named" 2 "cannot read $R/additions.txt"
new_repo
printf 'Bad byte: \xff\n' >> "$(skill)"
git -C "$R" add .claude/skills/s/SKILL.md
git -C "$R" -c user.name=t -c user.email=t@example.invalid commit -qm bad
expect "an old SKILL.md that is not UTF-8 exits 2 and is named" 2 "cannot read the old SKILL.md"

echo ""
echo "test_skill_carve_check: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
