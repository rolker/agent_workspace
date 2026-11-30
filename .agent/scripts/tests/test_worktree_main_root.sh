#!/usr/bin/env bash
# .agent/scripts/tests/test_worktree_main_root.sh
# Tests for the workspace root of the four worktree scripts (issue 585):
# worktree_create.sh, worktree_enter.sh, worktree_list.sh and
# worktree_remove.sh take the workspace's main checkout as their root,
# found from their own location by wt_main_root (_worktree_helpers.sh),
# also when they run as the copy inside a linked worktree. Before the fix
# such a copy took the worktree itself as the root: new worktrees were
# made nested under it, and the registry (gitignored, so only in the main
# checkout) read empty.
#   - wt_main_root, one case per row of its contract: the main checkout,
#     a linked worktree (under worktrees/ and elsewhere), a symlinked
#     scripts directory, a symlinked checkout path, a project worktree
#     whose main checkout is not a workspace, a project that carries its
#     own scripts, the cwd in a project worktree, the user-tier file
#     absent, present and naming another workspace, and the refusals (not
#     a git checkout, git's own error, a plain directory inside another
#     repository, a linked worktree of a --separate-git-dir clone)
#   - the copy inside a linked worktree makes, finds, lists and removes
#     workspace and project worktrees where the main checkout keeps them,
#     and removes the very worktree it runs from (cwd in the main checkout)
#   - each of the four scripts refuses, as the copy in each refusal
#     fixture: exit non-zero, ERROR: on stderr, nothing on stdout; for
#     worktree_remove.sh a real worktree sits on the path it would act on
#     and survives (directory, branch and git's entry); worktree_enter.sh
#     sourced returns 1 and the caller's shell survives
#   - git cannot name the git dirs (a git shim first on PATH fails
#     `rev-parse --git-dir/--git-common-dir`, only with --path-format=absolute
#     or always): the helper refuses for a linked worktree's copy (and for
#     the main checkout's when it cannot tell), and each of the four scripts
#     as that copy refuses and acts on nothing, as above
#   - GIT_DIR exported (in each run's subshell only) to the main checkout's
#     git dir or an unrelated repository's: the helper still prints the main
#     checkout and leaves the caller's GIT_DIR as it was; the four scripts
#     as a linked worktree's copy make, find, list and remove in the main
#     checkout's repository only, the unrelated one is unchanged, and the
#     worktree nested under the copy's own survives remove, plain and --force
# Everything runs in one sandbox (mktemp) with the real scripts copied in
# and committed, HOME set inside it, gh and git-bug stubbed to fail.
# Run: bash .agent/scripts/tests/test_worktree_main_root.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <command...>: pass when the command succeeds
    local label="$1"; shift
    if "$@"; then pass "$label"; else fail "$label"; fi
}
check_eq() {  # <label> <want> <got>
    if [ "$2" = "$3" ]; then pass "$1"; else fail "$1: want [$2], got [$3]"; fi
}
check_has() {  # <label> <needle> <haystack>
    if [[ "$3" == *"$2"* ]]; then pass "$1"; else fail "$1: want [$2] in [${3:0:600}]"; fi
}

# One sandbox for the whole run, made at top level so the trap fires
# (issue #297), physical so the paths the scripts print compare equal.
SANDBOX_RAW="$(mktemp -d)"
if [ -z "$SANDBOX_RAW" ] || [ ! -d "$SANDBOX_RAW" ]; then
    echo "FATAL: mktemp -d failed"
    exit 1
fi
trap 'rm -rf "${SANDBOX_RAW:?}"' EXIT
SANDBOX="$(cd "$SANDBOX_RAW" && pwd -P)"
if [ -z "$SANDBOX" ] || [ ! -d "$SANDBOX" ]; then
    echo "FATAL: the sandbox path could not be resolved"
    exit 1
fi

# Hermetic git and HOME: no global config, no user-tier file unless a case
# writes one, a fake identity.
export HOME="$SANDBOX/home"
mkdir -p "$HOME/.claude"
# The user-tier file, always spelled from $SANDBOX, never from $HOME.
UT_FILE="$SANDBOX/home/.claude/agent-workspace-root"
export GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset WS_ROOT WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT

gitq() { git "$@" >/dev/null 2>&1; }

SCRIPTS=(worktree_create.sh worktree_enter.sh worktree_list.sh worktree_remove.sh
         _worktree_helpers.sh _project_registry.sh _issue_helpers.sh
         _resolve_default_branch.sh _real_case_path.sh adapter)

copy_scripts() {  # <dir>: the real scripts into <dir>/.agent/scripts
    local f
    mkdir -p "$1/.agent/scripts" "$1/.agent/project_types"
    for f in "${SCRIPTS[@]}"; do
        cp "$REAL_ROOT/.agent/scripts/$f" "$1/.agent/scripts/"
    done
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$1/.agent/project_types/"
}

# A workspace repository at <dir> on main with the scripts committed (so a
# linked worktree holds its own copy, as a real one does), gh and git-bug
# stubs (untracked), and an empty registry file (gitignored, as the real
# .agent/projects.local is: only the main checkout has it).
make_ws() {
    local ws="$1"
    copy_scripts "$ws"
    mkdir -p "$ws/stubbin"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$ws/stubbin/gh"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$ws/stubbin/git-bug"
    chmod +x "$ws/stubbin/gh" "$ws/stubbin/git-bug"
    printf 'worktrees/\nstubbin/\nplain/\n.agent/projects.local\n' > "$ws/.gitignore"
    gitq -C "$ws" init -q -b main
    gitq -C "$ws" add -A
    gitq -C "$ws" commit -q -m "workspace scripts"
    : > "$ws/.agent/projects.local"
}

# A plain project repository at <dir> on main with one commit and an
# origin that fails fast (never the network).
make_project() {
    mkdir -p "$1"
    gitq -C "$1" init -q -b main
    printf 'project\n' > "$1/README.md"
    gitq -C "$1" add README.md
    gitq -C "$1" commit -q -m init
    gitq -C "$1" remote add origin "file:///nonexistent/$(basename "$1").git"
}

# In a run's own subshell only: export GIT_DIR=$TEST_GIT_DIR when that is
# set (a plain variable of this shell, never exported here), and only to a
# git dir inside the sandbox.
use_test_git_dir() {
    [ -n "${TEST_GIT_DIR:-}" ] || return 0
    case "$TEST_GIT_DIR" in
        "$SANDBOX"/*) export GIT_DIR="$TEST_GIT_DIR" ;;
        *) echo "FATAL: TEST_GIT_DIR is outside the sandbox: $TEST_GIT_DIR" >&2; return 1 ;;
    esac
}

# Runs <script> with args, cwd <cwd>, the stubs first on PATH; sets
# OUT (stdout), ERR (stderr), RC.
run_script() {  # <cwd> <script> <args...>
    local cwd="$1" script="$2" ef
    shift 2
    ef="$SANDBOX/stderr.$$"
    RC=0
    OUT="$(cd "$cwd" && use_test_git_dir && PATH="${SHIM_PATH:+$SHIM_PATH:}$WS/stubbin:$PATH" "$script" "$@" 2>"$ef")" || RC=$?
    ERR="$(cat "$ef")"
}

# wt_main_root from the copy in <scripts_dir>, cwd <cwd>; sets OUT, ERR, RC.
# SHIM_PATH, when set, goes first on PATH (a git shim, below).
run_helper() {  # <cwd> <scripts_dir>
    local ef="$SANDBOX/stderr.$$"
    RC=0
    OUT="$(cd "$1" && use_test_git_dir && PATH="${SHIM_PATH:+$SHIM_PATH:}$PATH" bash -c 'source "$1/_worktree_helpers.sh" && wt_main_root "$1" test.sh' _ "$2" 2>"$ef")" || RC=$?
    ERR="$(cat "$ef")"
}

check_refused() {  # <label>: the last run refused cleanly
    check_eq "$1: exit 1" 1 "$RC"
    check_eq "$1: nothing on stdout" "" "$OUT"
    check_has "$1: ERROR on stderr" "ERROR:" "$ERR"
}

has_branch() { git -C "$1" rev-parse --verify --quiet "refs/heads/$2" >/dev/null; }
git_lists() { git -C "$1" worktree list --porcelain | grep -qxF "worktree $2"; }

# ------------------------------------------------------------- fixture ---
WS="$SANDBOX/ws"
make_ws "$WS"
PROJ="$SANDBOX/projects/demo"
make_project "$PROJ"
echo "demo single_project $PROJ" > "$WS/.agent/projects.local"
W3="$WS/worktrees/workspace/issue-workspace-3"
mkdir -p "$WS/worktrees/workspace"
gitq -C "$WS" worktree add -q -b feature/issue-3 "$W3" main
W3S="$W3/.agent/scripts"
if [ ! -x "$W3S/worktree_create.sh" ] || [ -e "$W3/.agent/projects.local" ]; then
    echo "FATAL: sandbox setup failed (the worktree must carry the scripts and no registry)"
    exit 1
fi

# ======================================================= the helper ===
echo "TEST: wt_main_root, by case"

run_helper "$WS" "$WS/.agent/scripts"
check_eq "main checkout copy: prints the main checkout" "$WS" "$OUT"
check_eq "main checkout copy: exit 0, stderr empty" "0:" "$RC:$ERR"

run_helper "$W3" "$W3S"
check_eq "linked worktree copy under worktrees/: prints the main checkout" "$WS" "$OUT"
check_eq "linked worktree copy: exit 0" 0 "$RC"

ELSEWHERE="$SANDBOX/elsewhere-wt"
gitq -C "$WS" worktree add -q -b feature/elsewhere "$ELSEWHERE" main
run_helper "$ELSEWHERE" "$ELSEWHERE/.agent/scripts"
check_eq "linked worktree outside the main checkout: prints the main checkout" "$WS" "$OUT"

run_helper "$SANDBOX" "$W3S"
check_eq "cwd plays no part (cwd outside every checkout)" "$WS" "$OUT"

# The script reached by an absolute path while the cwd is in a project
# worktree (the user-tier call): only its location counts.
PWT="$SANDBOX/projects/demo-side-wt"
gitq -C "$PROJ" worktree add -q -b side "$PWT" main
run_helper "$PWT" "$WS/.agent/scripts"
check_eq "cwd in a project worktree: prints the workspace main checkout" "$WS" "$OUT"

# The user-tier file is never read: absent, naming another workspace, the
# same answer.
OTHER_WS="$SANDBOX/other-ws"
make_ws "$OTHER_WS"
run_helper "$W3" "$W3S"; no_file="$OUT"
echo "$OTHER_WS" > "$UT_FILE"
run_helper "$W3" "$W3S"; with_file="$OUT"
check_eq "user-tier file naming another workspace: same answer" "$no_file" "$with_file"
check_eq "user-tier file naming another workspace: still this main checkout" "$WS" "$with_file"
echo "$WS" > "$UT_FILE"
run_helper "$OTHER_WS" "$OTHER_WS/.agent/scripts"
check_eq "user-tier file naming this workspace, copy of the other: the other" "$OTHER_WS" "$OUT"
rm -f "$UT_FILE"

# A symlinked .agent/scripts: the checkout is the link's grandparent, not
# the target's.
LINKWS="$SANDBOX/linkws"
make_ws "$LINKWS"
mkdir -p "$SANDBOX/deep/elsewhere"
mv "$LINKWS/.agent/scripts" "$SANDBOX/deep/elsewhere/scripts"
ln -s "$SANDBOX/deep/elsewhere/scripts" "$LINKWS/.agent/scripts"
run_helper "$LINKWS" "$LINKWS/.agent/scripts"
check_eq "symlinked .agent/scripts: prints the checkout holding the link" "$LINKWS" "$OUT"

# A symlinked path to the checkout: printed physical.
ln -s "$WS" "$SANDBOX/ws-link"
run_helper "$SANDBOX" "$SANDBOX/ws-link/worktrees/workspace/issue-workspace-3/.agent/scripts"
check_eq "symlinked checkout path: prints the physical main checkout" "$WS" "$OUT"

# A worktree of a project repository that carries a copy of the scripts on
# a branch, whose main checkout holds none: not a workspace checkout.
NOTWS="$SANDBOX/projects/notws"
make_project "$NOTWS"
gitq -C "$NOTWS" checkout -q -b carries
copy_scripts "$NOTWS"
gitq -C "$NOTWS" add -A
gitq -C "$NOTWS" commit -q -m "a copy of the scripts on a branch"
gitq -C "$NOTWS" checkout -q main
NOTWS_WT="$SANDBOX/projects/notws-wt"
gitq -C "$NOTWS" worktree add -q "$NOTWS_WT" carries
run_helper "$NOTWS_WT" "$NOTWS_WT/.agent/scripts"
check_refused "project worktree, main checkout without the scripts"
check_has "project worktree: says it is not a workspace checkout" "not a workspace checkout" "$ERR"
check_has "project worktree: names the main checkout" "$NOTWS" "$ERR"

# A project that carries its own copy on main: its own main checkout (what
# git names and where the scripts are; the plan's open question).
CARRIES="$SANDBOX/projects/carries"
make_project "$CARRIES"
copy_scripts "$CARRIES"
gitq -C "$CARRIES" add -A
gitq -C "$CARRIES" commit -q -m "own copy of the scripts"
CARRIES_WT="$SANDBOX/projects/carries-wt"
gitq -C "$CARRIES" worktree add -q -b side "$CARRIES_WT" main
run_helper "$CARRIES_WT" "$CARRIES_WT/.agent/scripts"
check_eq "project carrying the scripts: its own main checkout" "$CARRIES" "$OUT"

# Refusal fixtures, shared with the script refusals below. Each has a real
# linked worktree on the path a script would act on from that copy.
# (a) not a git checkout
NOGIT="$SANDBOX/nogit"
copy_scripts "$NOGIT"
mkdir -p "$NOGIT/worktrees/workspace"
gitq -C "$WS" worktree add -q -b feature/nogit-3 "$NOGIT/worktrees/workspace/issue-workspace-3" main
# (b) a plain directory inside another repository (the workspace itself)
PLAIN="$WS/plain"
copy_scripts "$PLAIN"
mkdir -p "$PLAIN/worktrees/workspace"
gitq -C "$WS" worktree add -q -b feature/plain-3 "$PLAIN/worktrees/workspace/issue-workspace-3" main
# (c) a linked worktree of a --separate-git-dir clone (git names no main
# checkout for it), with a second linked worktree under it named issue 4
SEP="$SANDBOX/sepclone"
gitq clone -q --separate-git-dir="$SANDBOX/sep.git" "$WS" "$SEP"
mkdir -p "$SEP/worktrees/workspace"
SEP3="$SEP/worktrees/workspace/issue-workspace-3"
gitq -C "$SEP" worktree add -q -b feature/issue-3 "$SEP3" main
mkdir -p "$SEP3/worktrees/workspace"
SEP4="$SEP3/worktrees/workspace/issue-workspace-4"
gitq -C "$SEP" worktree add -q -b feature/issue-4 "$SEP4" main
# (d) a checkout whose .git names a missing git dir: git's own error
BROKEN="$SANDBOX/broken"
copy_scripts "$BROKEN"
echo "gitdir: $SANDBOX/no-such-gitdir" > "$BROKEN/.git"

for d in "$NOGIT/worktrees/workspace/issue-workspace-3" "$PLAIN/worktrees/workspace/issue-workspace-3" "$SEP3" "$SEP4"; do
    if [ ! -d "$d/.agent/scripts" ]; then
        echo "FATAL: refusal fixture $d was not made"
        exit 1
    fi
done
if ! (cd "$SEP" && git rev-parse --git-dir >/dev/null 2>&1) || [ -z "$(git -C "$SEP3" rev-parse --git-common-dir 2>/dev/null)" ]; then
    echo "FATAL: the --separate-git-dir clone was not made"
    exit 1
fi

# The line git itself prints when `rev-parse --show-toplevel` fails in <dir>
# (the call wt_main_root quotes), asked of the same git here. Its wording
# differs between git versions and locales (for the checkout whose .git names
# a missing git dir, git 2.43 names that git dir, the CI runner's git names the
# .git file), so the refusal is checked for quoting this line, never for words
# of it.
git_line() {  # <dir>
    (cd "$1" && env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR \
        git -C "$1" rev-parse --show-toplevel 2>&1 >/dev/null | head -n1)
}
check_quotes_git() {  # <label> <dir>: the last refusal quotes git's own line for <dir>
    local line
    line="$(git_line "$2")"
    if [ -z "$line" ]; then
        fail "$1: git printed no error line in $2, so the case tests nothing"
        return
    fi
    check_has "$1" "(git: $line)" "$ERR"
}

run_helper "$NOGIT" "$NOGIT/.agent/scripts"
check_refused "not a git checkout"
check_has "not a git checkout: says so" "is not a git checkout" "$ERR"
check_quotes_git "not a git checkout: carries git's own line" "$NOGIT"
check_has "not a git checkout: names the script" "test.sh" "$ERR"

run_helper "$BROKEN" "$BROKEN/.agent/scripts"
check_refused "git fails"
check_has "git fails: says it is not a git checkout" "is not a git checkout" "$ERR"
check_quotes_git "git fails: carries git's own line" "$BROKEN"

run_helper "$PLAIN" "$PLAIN/.agent/scripts"
check_refused "plain directory inside another repository"
check_has "plain directory: says it is not the top level" "is not the top level of a git checkout" "$ERR"

run_helper "$SEP3" "$SEP3/.agent/scripts"
check_refused "linked worktree of a --separate-git-dir clone"
check_has "--separate-git-dir worktree: says git names no main checkout" "main checkout git does not name" "$ERR"

run_helper "$SEP" "$SEP/.agent/scripts"
check_eq "the --separate-git-dir main checkout itself is accepted" "$SEP" "$OUT"

# registry_main_checkout answering nothing (it does not today, but nothing
# else stops it): refused, never resolved against the cwd. `cd ""` succeeds
# in the cwd, so without a guard the cwd (here another workspace's main
# checkout) would be printed as the root.
RC=0
OUT="$(cd "$OTHER_WS" && bash -c 'source "$1/_worktree_helpers.sh" && registry_main_checkout() { :; } && wt_main_root "$1" test.sh' _ "$W3S" 2>"$SANDBOX/stderr.empty")" || RC=$?
ERR="$(cat "$SANDBOX/stderr.empty")"
check_refused "main checkout answered empty"
check_has "main checkout answered empty: says the root is unknown" "(unknown) holds no .agent/scripts/_worktree_helpers.sh" "$ERR"

# ============================== the copy inside a linked worktree ===
echo "TEST: the copy inside a linked worktree makes, finds, lists and removes where the main checkout keeps them"

run_script "$W3" "$W3S/worktree_create.sh" --issue 9 --type workspace --allow-unverified-branch
W9="$WS/worktrees/workspace/issue-workspace-9"
check_eq "create --type workspace from the copy: exit 0 ($(tail -n2 <<<"$ERR"))" 0 "$RC"
check "create: the new worktree is under the main checkout ($W9)" test -d "$W9"
check "create: nothing nested under the worktree the copy runs from" test ! -e "$W3/worktrees"
check "create: git lists it from the main checkout" git_lists "$WS" "$W9"

run_script "$W3" "$W3S/worktree_enter.sh" --issue 3 --type workspace --print-path
check_eq "enter --print-path finds the worktree the copy runs from" "$W3" "$OUT"
run_script "$W3" "$W3S/worktree_enter.sh" --issue 9 --type workspace --print-path
check_eq "enter --print-path finds a sibling worktree" "$W9" "$OUT"

# The registry is the main checkout's: a registered project is found.
run_script "$W3" "$W3S/worktree_create.sh" --issue 5 --type project --project demo --allow-unverified-branch
check_eq "create --type project from the copy: exit 0 ($(tail -n2 <<<"$ERR"))" 0 "$RC"
P5="$(find "$PROJ/worktrees" -maxdepth 1 -name 'issue-*-5' -type d 2>/dev/null | head -n1)"
check "create --type project: the worktree is under the registered project's base" test -n "$P5"
check "create --type project: git lists it in the project" git_lists "$PROJ" "$P5"

run_script "$W3" "$W3S/worktree_list.sh" --json
check_eq "list --json from the copy: exit 0" 0 "$RC"
check_has "list --json from the copy: holds the project worktree" "$P5" "$OUT"
check_has "list --json from the copy: holds the workspace worktree" "$W9" "$OUT"

run_script "$W3" "$W3S/worktree_enter.sh" --issue 5 --type project --project demo --print-path
check_eq "enter --type project from the copy finds it" "$P5" "$OUT"

# The same with the user-tier file naming another workspace: no change.
echo "$OTHER_WS" > "$UT_FILE"
run_script "$W3" "$W3S/worktree_enter.sh" --issue 5 --type project --project demo --print-path
check_eq "enter with the user-tier file naming another workspace: the same" "$P5" "$OUT"
rm -f "$UT_FILE"

run_script "$W3" "$W3S/worktree_remove.sh" --issue 5 --type project --project demo
check_eq "remove --type project from the copy: exit 0 ($(tail -n2 <<<"$OUT$ERR"))" 0 "$RC"
check "remove --type project: the worktree is gone" test ! -e "$P5"

run_script "$W3" "$W3S/worktree_remove.sh" --issue 9 --type workspace
check_eq "remove --type workspace from the copy: exit 0 ($(tail -n2 <<<"$OUT$ERR"))" 0 "$RC"
check "remove --type workspace: the sibling worktree is gone" test ! -e "$W9"

# The copy removes the worktree it runs from, cwd in the main checkout (as
# merge_pr.sh run as that copy does after its cd to the main checkout).
run_script "$WS" "$W3S/worktree_remove.sh" --issue 3 --type workspace
check_eq "remove its own worktree, cwd main checkout: exit 0 ($(tail -n2 <<<"$OUT$ERR"))" 0 "$RC"
check "remove its own worktree: the tree is gone" test ! -e "$W3"
check "remove its own worktree: git no longer lists it" bash -c '! git -C "$1" worktree list --porcelain | grep -qxF "worktree $2"' _ "$WS" "$W3"
check_has "remove its own worktree: the closing listing is printed" "Remaining worktrees:" "$OUT"
check "remove its own worktree: the main checkout is intact" test -f "$WS/.agent/scripts/worktree_remove.sh"

# ============================================== the four refusals ===
echo "TEST: each script refuses as the copy in each refusal fixture, and acts on nothing"

refusal_case() {  # <label> <own checkout> <repo holding the target> <target worktree> <target issue> <target branch>
    local label="$1" own="$2" repo="$3" target="$4" issue="$5" branch="$6" s="$2/.agent/scripts"
    run_script "$own" "$s/worktree_create.sh" --issue 11 --type workspace --allow-unverified-branch
    check_refused "$label, create"
    check "$label, create: no worktree made under the copy's checkout" bash -c '! compgen -G "$1/worktrees/workspace/*-11" >/dev/null' _ "$own"
    check "$label, create: no branch made" bash -c '! git -C "$1" rev-parse --verify --quiet refs/heads/feature/issue-11 >/dev/null' _ "$repo"

    run_script "$own" "$s/worktree_enter.sh" --issue "$issue" --type workspace --print-path
    check_refused "$label, enter --print-path"

    RC=0
    OUT="$(cd "$own" && PATH="${SHIM_PATH:+$SHIM_PATH:}$WS/stubbin:$PATH" bash -c 'source "$1" --issue "$2" --type workspace; echo "survived rc=$?"' _ "$s/worktree_enter.sh" "$issue" 2>"$SANDBOX/stderr.$$")" || RC=$?
    ERR="$(cat "$SANDBOX/stderr.$$")"
    check_eq "$label, enter sourced: returns 1, the caller's shell survives, nothing else on stdout" "survived rc=1" "$OUT"
    check_has "$label, enter sourced: ERROR on stderr" "ERROR:" "$ERR"

    run_script "$own" "$s/worktree_list.sh"
    check_refused "$label, list"

    run_script "$own" "$s/worktree_remove.sh" --issue "$issue" --type workspace
    check_refused "$label, remove"
    check "$label, remove: the worktree on its path is still there" test -d "$target/.agent/scripts"
    check "$label, remove: its branch is still there" has_branch "$repo" "$branch"
    check "$label, remove: git still lists it" git_lists "$repo" "$target"
    run_script "$own" "$s/worktree_remove.sh" --issue "$issue" --type workspace --force
    check_refused "$label, remove --force"
    check "$label, remove --force: the worktree is still there" test -d "$target/.agent/scripts"
    check "$label, remove --force: git still lists it" git_lists "$repo" "$target"
}

refusal_case "not a git checkout" "$NOGIT" "$WS" "$NOGIT/worktrees/workspace/issue-workspace-3" 3 feature/nogit-3
refusal_case "plain directory inside another repository" "$PLAIN" "$WS" "$PLAIN/worktrees/workspace/issue-workspace-3" 3 feature/plain-3
refusal_case "--separate-git-dir linked worktree" "$SEP3" "$SEP" "$SEP4" 4 feature/issue-4

# ============================== git cannot name the git dirs ===
# When `git rev-parse --path-format=absolute --git-dir/--git-common-dir`
# fails (git older than 2.31, or any failure after --show-toplevel worked),
# the registry helper answers with the folder itself, as for a main
# checkout. wt_main_root must not take that as the main checkout: it asks
# git again and refuses when it cannot confirm. A git shim, first on PATH
# for these runs only, fails exactly those calls: mode "old" only with
# --path-format=absolute (the plain calls answer), mode "all" every
# rev-parse for --git-dir or --git-common-dir.
echo "TEST: git cannot name the git dirs: the copy in a linked worktree refuses, nothing is acted on"

REAL_GIT="$(command -v git)"
make_git_shim() {  # <dir> <mode: old|all>
    mkdir -p "$1"
    cat > "$1/git" <<EOF
#!/usr/bin/env bash
rp=0 dir=0 pf=0
for a in "\$@"; do
    case "\$a" in
        rev-parse) rp=1 ;;
        --git-dir|--git-common-dir) dir=1 ;;
        --path-format=absolute) pf=1 ;;
    esac
done
if [ "\$rp" = 1 ] && [ "\$dir" = 1 ] && { [ "$2" = all ] || [ "\$pf" = 1 ]; }; then
    echo "fatal: git shim refused: rev-parse \$*" >&2
    exit 128
fi
exec "$REAL_GIT" "\$@"
EOF
    chmod +x "$1/git"
}
SHIM_OLD="$SANDBOX/gitshim-old"
SHIM_ALL="$SANDBOX/gitshim-all"
make_git_shim "$SHIM_OLD" old
make_git_shim "$SHIM_ALL" all

# A linked worktree of the workspace, and under it a real linked worktree
# on the path a remove would act on if the copy took its own worktree as
# the root (the defect: worktrees/workspace/issue-workspace-8 there).
W7="$WS/worktrees/workspace/issue-workspace-7"
gitq -C "$WS" worktree add -q -b feature/issue-7 "$W7" main
mkdir -p "$W7/worktrees/workspace"
W7N8="$W7/worktrees/workspace/issue-workspace-8"
gitq -C "$WS" worktree add -q -b feature/shim-8 "$W7N8" main
if [ ! -x "$W7/.agent/scripts/worktree_remove.sh" ] || [ ! -d "$W7N8/.agent/scripts" ]; then
    echo "FATAL: the git shim fixture was not made"
    exit 1
fi
if PATH="$SHIM_ALL:$PATH" git -C "$W7" rev-parse --git-dir >/dev/null 2>&1 \
   || PATH="$SHIM_OLD:$PATH" git -C "$W7" rev-parse --path-format=absolute --git-common-dir >/dev/null 2>&1 \
   || ! PATH="$SHIM_OLD:$PATH" git -C "$W7" rev-parse --git-common-dir >/dev/null 2>&1 \
   || ! PATH="$SHIM_ALL:$PATH" git -C "$W7" rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "FATAL: the git shims do not fail exactly the calls they are for"
    exit 1
fi

SHIM_PATH="$SHIM_OLD"
run_helper "$W7" "$W7/.agent/scripts"
check_refused "shim old, linked worktree copy"
check_has "shim old, linked worktree copy: says the main checkout could not be confirmed" "whose main checkout could not be confirmed" "$ERR"
check_has "shim old, linked worktree copy: names the worktree" "$W7" "$ERR"
run_helper "$WS" "$WS/.agent/scripts"
check_eq "shim old, main checkout copy: still prints the main checkout" "$WS" "$OUT"
check_eq "shim old, main checkout copy: exit 0, stderr empty" "0:" "$RC:$ERR"
refusal_case "shim old (no --path-format)" "$W7" "$WS" "$W7N8" 8 feature/shim-8

SHIM_PATH="$SHIM_ALL"
run_helper "$W7" "$W7/.agent/scripts"
check_refused "shim all, linked worktree copy"
check_has "shim all, linked worktree copy: says it cannot confirm" "cannot confirm that $W7 is the main checkout" "$ERR"
check_has "shim all, linked worktree copy: carries git's own line" "git shim refused" "$ERR"
run_helper "$WS" "$WS/.agent/scripts"
check_refused "shim all, main checkout copy (could not tell is not yes)"
check_has "shim all, main checkout copy: carries git's own line" "git shim refused" "$ERR"
refusal_case "shim all (git dirs unknown)" "$W7" "$WS" "$W7N8" 8 feature/shim-8
unset SHIM_PATH

check "after the shim cases: the worktree the copy runs from is intact" git_lists "$WS" "$W7"

# ============================================== an exported GIT_DIR ===
# GIT_DIR in the caller's environment makes `git -C <dir>` answer for the
# repository it names, not for <dir>. Exported (in each run's subshell
# only) to the main checkout's git dir and to an unrelated repository's,
# the copy in a linked worktree still takes the main checkout as its root,
# the caller's GIT_DIR is left as it was, and the scripts' own git calls
# act on the root's repository: nothing is made, listed or removed in the
# unrelated repository, and the worktree nested under the copy's own
# (where the defect would act) survives remove, plain and --force.
echo "TEST: an exported GIT_DIR: the copy in a linked worktree still acts on the main checkout, and on nothing else"

UNREL="$SANDBOX/unrelated"
make_project "$UNREL"
gitq -C "$UNREL" branch unrelated-side
unrel_state() { git -C "$UNREL" for-each-ref --format='%(refname)' | sort; git -C "$UNREL" worktree list --porcelain; }
UNREL_BEFORE="$(unrel_state)"
W12="$WS/worktrees/workspace/issue-workspace-12"

for TEST_GIT_DIR in "$WS/.git" "$UNREL/.git"; do
    gd_label="GIT_DIR=$( [ "$TEST_GIT_DIR" = "$WS/.git" ] && echo "the main checkout's" || echo "an unrelated repository's")"
    if [ ! -d "$TEST_GIT_DIR" ]; then
        echo "FATAL: $TEST_GIT_DIR is not a git dir"
        exit 1
    fi

    run_helper "$W7" "$W7/.agent/scripts"
    check_eq "$gd_label, helper from the linked worktree's copy: prints the main checkout" "$WS" "$OUT"
    check_eq "$gd_label, helper: exit 0, stderr empty" "0:" "$RC:$ERR"
    got="$(cd "$W7" && use_test_git_dir && bash -c 'source "$1/_worktree_helpers.sh" && wt_main_root "$1" test.sh >/dev/null && printf "%s" "${GIT_DIR-unset}"' _ "$W7/.agent/scripts" 2>/dev/null)"
    check_eq "$gd_label, helper: the caller's GIT_DIR is unchanged after it returns" "$TEST_GIT_DIR" "$got"

    run_script "$W7" "$W7/.agent/scripts/worktree_create.sh" --issue 12 --type workspace --allow-unverified-branch
    check_eq "$gd_label, create from the copy: exit 0 ($(tail -n2 <<<"$ERR"))" 0 "$RC"
    check "$gd_label, create: the worktree is under the main checkout" test -d "$W12/.agent/scripts"
    check "$gd_label, create: git lists it in the main checkout's repository" git_lists "$WS" "$W12"
    check "$gd_label, create: nothing nested under the copy's worktree" bash -c '! compgen -G "$1/worktrees/workspace/*-12" >/dev/null' _ "$W7"

    run_script "$W7" "$W7/.agent/scripts/worktree_enter.sh" --issue 12 --type workspace --print-path
    check_eq "$gd_label, enter --print-path from the copy: the main checkout's worktree" "$W12" "$OUT"

    run_script "$W7" "$W7/.agent/scripts/worktree_list.sh" --json
    check_eq "$gd_label, list --json from the copy: exit 0" 0 "$RC"
    check_has "$gd_label, list: holds the main checkout's worktree" "$W12" "$OUT"
    check "$gd_label, list: names nothing of the unrelated repository" bash -c '[[ "$1" != *"$2"* ]]' _ "$OUT" "$UNREL"

    run_script "$W7" "$W7/.agent/scripts/worktree_remove.sh" --issue 8 --type workspace
    check "$gd_label, remove of the nested path's issue: not acted on (exit $RC)" test "$RC" -ne 0
    check "$gd_label, remove: the nested worktree is still there" test -d "$W7N8/.agent/scripts"
    check "$gd_label, remove: its branch is still there" has_branch "$WS" feature/shim-8
    check "$gd_label, remove: git still lists it" git_lists "$WS" "$W7N8"
    run_script "$W7" "$W7/.agent/scripts/worktree_remove.sh" --issue 8 --type workspace --force
    check "$gd_label, remove --force of the nested path's issue: not acted on (exit $RC)" test "$RC" -ne 0
    check "$gd_label, remove --force: the nested worktree is still there" test -d "$W7N8/.agent/scripts"
    check "$gd_label, remove --force: its branch is still there" has_branch "$WS" feature/shim-8
    check "$gd_label, remove --force: git still lists it" git_lists "$WS" "$W7N8"

    run_script "$W7" "$W7/.agent/scripts/worktree_remove.sh" --issue 12 --type workspace
    check_eq "$gd_label, remove the main checkout's worktree from the copy: exit 0 ($(tail -n2 <<<"$OUT$ERR"))" 0 "$RC"
    check "$gd_label, remove: that worktree is gone" test ! -e "$W12"
    check "$gd_label, remove: git no longer lists it" bash -c '! git -C "$1" worktree list --porcelain | grep -qxF "worktree $2"' _ "$WS" "$W12"
    check_eq "$gd_label: the unrelated repository's branches and worktrees are unchanged" "$UNREL_BEFORE" "$(unrel_state)"
    # Clean up after a failed case, so the next GIT_DIR starts afresh.
    if [ -d "$W12" ]; then gitq -C "$WS" worktree remove --force "$W12"; fi
    gitq -C "$WS" branch -D feature/issue-12
done
unset TEST_GIT_DIR

# A project worktree is untouched by every refusal above.
check "a project worktree is untouched by the refusals" test -f "$PWT/README.md"
check "git still lists the project worktree" git_lists "$PROJ" "$PWT"

echo ""
echo "test_worktree_main_root: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
