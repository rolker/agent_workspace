#!/usr/bin/env bash
# Tests for records_file.sh (issue 520): the command form of records_file,
# which skills use to pass an issue's timeline to a script instead of
# building the path themselves.
#
# Run: bash .agent/scripts/tests/test_records_file.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/_records_sandbox.sh"
RS_WS="$(rs_make)" || exit 1
RF="$RS_WS/.agent/scripts/records_file.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <command...>
    local label="$1"; shift
    if "$@"; then pass "$label"; else fail "$label"; fi
}

T="$(mktemp -d -p "$RS_ROOT")"
T="$(cd "$T" && pwd -P)"

echo "=== records_file.sh (issue 520) ==="

REPO="$T/repo"
git init -q -b feature/issue-12 "$REPO"
mkdir -p "$REPO/sub"

echo "TEST: an ordinary issue branch"
OUT=$(cd "$REPO/sub" && "$RF" 12); RC=$?
check "kind defaults to progress, from a subfolder: the checkout's issue-12/progress.md" \
    [ "$RC:$OUT" = "0:$REPO/.agent/work-plans/issue-12/progress.md" ]
OUT=$("$RF" 12 plan "$REPO"); RC=$?
check "plan, with <dir>" [ "$RC:$OUT" = "0:$REPO/.agent/work-plans/issue-12/plan.md" ]
check "the file need not exist (nothing created)" [ ! -e "$REPO/.agent" ]

echo "TEST: a backport branch"
git -C "$REPO" checkout -q -b feature/issue-12-backport-jazzy
OUT=$("$RF" 12 progress "$REPO"); RC=$?
check "feature/issue-12-backport-jazzy: issue-12/backport-jazzy/progress.md" \
    [ "$RC:$OUT" = "0:$REPO/.agent/work-plans/issue-12/backport-jazzy/progress.md" ]

echo "TEST: refusals"
RC=0; "$RF" >/dev/null 2>&1 || RC=$?
check "no issue number: usage (1)" [ "$RC" = 1 ]
RC=0; "$RF" abc >/dev/null 2>&1 || RC=$?
check "a non-numeric issue: usage (1)" [ "$RC" = 1 ]
RC=0; "$RF" 12 notes "$REPO" >/dev/null 2>&1 || RC=$?
check "an unknown kind: usage (1)" [ "$RC" = 1 ]
RC=0; "$RF" 12 progress "$T/missing" >/dev/null 2>&1 || RC=$?
check "a <dir> that does not exist: usage (1)" [ "$RC" = 1 ]
mkdir -p "$T/plain"
RC=0; ERR=$("$RF" 12 progress "$T/plain" 2>&1 >/dev/null) || RC=$?
check "a <dir> in no git checkout: refused (1) with a message" bash -c '[ "$1" = 1 ] && [ -n "$2" ]' _ "$RC" "$ERR"
PKG="$T/pkgwt"
mkdir -p "$PKG"
git init -q -b main "$PKG"
git init -q -b feature/issue-12 "$PKG/lib"
printf '# worktree-repos issue=acme/lib#12 base=main\norigin\tlib\tfeature/issue-12\n' > "$PKG/.worktree-repos"
RC=0; "$RF" 12 progress "$PKG" >/dev/null 2>&1 || RC=$?
check "a package worktree's top folder: refused by the records gate (1)" [ "$RC" = 1 ]
OUT=$("$RF" 12 progress "$PKG/lib"); RC=$?
check "the package worktree's issue checkout: its own file" [ "$RC:$OUT" = "0:$PKG/lib/.agent/work-plans/issue-12/progress.md" ]

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
