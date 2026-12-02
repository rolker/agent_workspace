#!/usr/bin/env bash
# Tests for the per-root CI-wait setting (issue 550): the reader
# _ci_wait_setting.sh (both stores: the workspace's tracked
# .agent/workspace_settings and a project's .agent/projects.d/<name>), the
# command ci_wait.sh, and the workspace's own tracked value.
#
# Every fixture is synthetic, built in a sandbox workspace (a git
# repository of its own, with copies of the real scripts); no test touches
# the real registry or a real project checkout. The one exception reads the
# real tracked .agent/workspace_settings, which is the value under test.
#
# Run: bash .agent/scripts/tests/test_ci_wait_setting.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo "  PASS: $label"; PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    expected: ${expected}"
        echo "    actual:   ${actual}"
        FAIL=$((FAIL + 1))
    fi
}
assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"; PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    needle:   ${needle}"
        echo "    haystack: ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

SCRIPTS=(_ci_wait_setting.sh ci_wait.sh _project_registry.sh)

# A sandbox workspace: a git repository with the scripts committed, so a
# linked worktree carries its own copy as a real one does.
make_sandbox() {
    local sb f
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/scripts" "$sb/.agent/project_types"
    for f in "${SCRIPTS[@]}"; do cp "$REAL_ROOT/.agent/scripts/$f" "$sb/.agent/scripts/"; done
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$sb/.agent/project_types/"
    printf '.agent/projects.local\n.agent/projects.d/\n' > "$sb/.gitignore"
    gitq -C "$sb" init --quiet
    gitq -C "$sb" add -A
    gitq -C "$sb" commit --quiet -m sandbox
    echo "$sb"
}
# make_project <sb> <name> [folder]: a registered single_project; its folder
# name may differ from its registry name.
make_project() {
    local sb="$1" name="$2" folder="${3:-$2}" dir
    dir="$(mktemp -d -p "$SANDBOX")/$folder"
    mkdir -p "$dir"
    gitq -C "$dir" init --quiet
    gitq -C "$dir" commit --quiet --allow-empty -m init
    echo "$name single_project $dir" >> "$sb/.agent/projects.local"
    echo "$dir"
}
reader() {  # <sb> <args...>: ci_wait_for in a fresh shell
    local sb="$1"; shift
    bash -c 'source "$1/.agent/scripts/_ci_wait_setting.sh"; shift; ci_wait_for "$@"' _ "$sb" "$@"
}
ciw() {  # <sb> <args...>: the main checkout's ci_wait.sh
    local sb="$1"; shift
    (cd "$sb" && "$sb/.agent/scripts/ci_wait.sh" "$@")
}

echo "TEST: the workspace's own tracked value is ci_wait=never"
out="$(cd "$REAL_ROOT" && bash -c 'source .agent/scripts/_ci_wait_setting.sh; _workspace_settings_parse .agent/workspace_settings')"
assert_eq "the tracked .agent/workspace_settings holds ci_wait=never" "ci_wait"$'\t'"never" "$out"
assert_eq ".agent/workspace_settings is tracked" ".agent/workspace_settings" \
    "$(git -C "$REAL_ROOT" ls-files -- .agent/workspace_settings)"

echo "TEST: the workspace store: absent file, absent key, set, CRLF and comment lines"
sb="$(make_sandbox)"
out="$(reader "$sb" "$sb" workspace)"
assert_eq "no file: wait, default named" "wait"$'\t'"default: no .agent/workspace_settings in the main checkout" "$out"
printf '# only a comment\n' > "$sb/.agent/workspace_settings"
out="$(reader "$sb" "$sb" workspace)"
assert_eq "no key: wait, default named" "wait"$'\t'"default: no ci_wait key in .agent/workspace_settings" "$out"
printf '# what this is\r\n\r\n  ci_wait = never  \r\n' > "$sb/.agent/workspace_settings"
out="$(reader "$sb" "$sb" workspace)"
assert_eq "CRLF, a comment, blanks: never, from the file" "never"$'\t'".agent/workspace_settings in the main checkout" "$out"
assert_eq "ci_wait.sh --root workspace prints one word" "never" "$(ciw "$sb" --root workspace)"
assert_eq "ci_wait.sh --source names the source" "never (.agent/workspace_settings in the main checkout)" \
    "$(ciw "$sb" --root workspace --source)"

echo "TEST: the workspace store refuses a bad value, a duplicate, an empty value and an unknown key (exit 2, never a fall back)"
for body in 'ci_wait=sometimes' $'ci_wait=never\nci_wait=wait' 'ci_wait=' 'ci_wiat=never' 'ci_wait never'; do
    printf '%s\n' "$body" > "$sb/.agent/workspace_settings"
    rc=0; out="$(reader "$sb" "$sb" workspace 2>&1)" || rc=$?
    assert_eq "reader refuses '${body//$'\n'/\\n}': exit 2" "2" "$rc"
    assert_contains "reader names the file" "$sb/.agent/workspace_settings:" "$out"
    rc=0; out="$(ciw "$sb" --root workspace 2>&1)" || rc=$?
    assert_eq "ci_wait.sh refuses '${body//$'\n'/\\n}': exit 2" "2" "$rc"
    assert_contains "ci_wait.sh names the allowed values" "allowed values: wait, never" "$out"
done
printf 'ci_wait=sometimes\n' > "$sb/.agent/workspace_settings"
out="$(reader "$sb" "$sb" workspace 2>&1)" || true
assert_contains "the bad value's reason" "ci_wait must be 'wait' or 'never', got 'sometimes'" "$out"

echo "TEST: both stores read the same grammar the same way (one value check)"
sb="$(make_sandbox)"
make_project "$sb" alpha >/dev/null
mkdir -p "$sb/.agent/projects.d"
for body in 'ci_wait=never' 'ci_wait=wait' $'# c\r\nci_wait=never\r' 'ci_wait=sometimes' $'ci_wait=wait\nci_wait=wait' 'ci_wait=' 'ci_wait'; do
    printf '%s\n' "$body" > "$sb/.agent/workspace_settings"
    printf '%s\n' "$body" > "$sb/.agent/projects.d/alpha"
    rw=0; ow="$(reader "$sb" "$sb" workspace 2>/dev/null)" || rw=$?
    rp=0; op="$(reader "$sb" "$sb" project alpha 2>/dev/null)" || rp=$?
    assert_eq "same verdict for '${body//[$'\n\r']/|}'" "$rw ${ow%%$'\t'*}" "$rp ${op%%$'\t'*}"
done

echo "TEST: the project store: absent file, absent key, set; a registry name that differs from the folder's"
sb="$(make_sandbox)"
dir="$(make_project "$sb" alpha alpha_checkout)"
out="$(reader "$sb" "$sb" project alpha)"
assert_eq "no file: wait" "wait"$'\t'"default: no .agent/projects.d/alpha" "$out"
mkdir -p "$sb/.agent/projects.d"
printf 'instructions=none\n' > "$sb/.agent/projects.d/alpha"
out="$(reader "$sb" "$sb" project alpha)"
assert_eq "no key: wait" "wait"$'\t'"default: no ci_wait key in .agent/projects.d/alpha" "$out"
printf 'ci_wait=never\r\n' > "$sb/.agent/projects.d/alpha"
out="$(reader "$sb" "$sb" project alpha)"
assert_eq "set: never" "never"$'\t'".agent/projects.d/alpha" "$out"
assert_eq "ci_wait.sh --project alpha" "never (.agent/projects.d/alpha)" "$(ciw "$sb" --project alpha --source)"
out="$(bash -c 'source "$1/.agent/scripts/_ci_wait_setting.sh"; ci_wait_project_of_root "$1" "$2"' _ "$sb" "$dir")"
assert_eq "the project of a root is its registry name, not its folder's" "alpha" "$out"
rc=0; bash -c 'source "$1/.agent/scripts/_ci_wait_setting.sh"; ci_wait_project_of_root "$1" "$2"' _ "$sb" "$SANDBOX" >/dev/null 2>&1 || rc=$?
assert_eq "a folder no project has as its root: exit 1" "1" "$rc"
printf 'ci_wait=sometimes\n' > "$sb/.agent/projects.d/alpha"
rc=0; out="$(ciw "$sb" --project alpha 2>&1)" || rc=$?
assert_eq "ci_wait.sh, a bad project value: exit 2" "2" "$rc"
assert_contains "the bad project value's reason" "ci_wait must be 'wait' or 'never', got 'sometimes'" "$out"

echo "TEST: ci_wait.sh usage errors and an unregistered project"
rc=0; ciw "$sb" >/dev/null 2>&1 || rc=$?
assert_eq "no root named: exit 2" "2" "$rc"
rc=0; ciw "$sb" --root workspace --project alpha >/dev/null 2>&1 || rc=$?
assert_eq "both named: exit 2" "2" "$rc"
rc=0; ciw "$sb" --root project >/dev/null 2>&1 || rc=$?
assert_eq "--root other than workspace: exit 2" "2" "$rc"
rc=0; out="$(ciw "$sb" --project nosuch 2>&1)" || rc=$?
assert_eq "an unregistered project: exit 1" "1" "$rc"
assert_contains "an unregistered project is named" "project 'nosuch' is not registered" "$out"

echo "TEST: ci_wait.sh run as the copy inside a worktree reads the MAIN checkout's value, never the branch's"
for pair in "never wait" "wait never"; do
    read -r branch_val main_val <<<"$pair"
    sb="$(make_sandbox)"
    wt="$sb/worktrees/issue-1"
    gitq -C "$sb" worktree add --quiet "$wt" -b feature/issue-1 >/dev/null 2>&1
    printf 'ci_wait=%s\n' "$branch_val" > "$wt/.agent/workspace_settings"
    gitq -C "$wt" add .agent/workspace_settings
    gitq -C "$wt" commit --quiet -m "branch value"
    printf 'ci_wait=%s\n' "$main_val" > "$sb/.agent/workspace_settings"
    out="$(cd "$wt" && "$wt/.agent/scripts/ci_wait.sh" --root workspace --source)"
    assert_eq "branch says $branch_val, main says $main_val: the worktree copy prints main's" \
        "$main_val (.agent/workspace_settings in the main checkout)" "$out"
done

echo ""
echo "test_ci_wait_setting: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
