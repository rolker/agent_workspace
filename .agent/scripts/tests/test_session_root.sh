#!/usr/bin/env bash
# .agent/scripts/tests/test_session_root.sh
# Tests for .agent/scripts/session_root.sh (ADR-0018 decision 6, #345): a
# session's root is the directory it was launched in -- the workspace
# checkout or a registered project root -- and an issue of another root is
# refused, naming the directory to start in.
#
# Hermetic: runs a COPY of the checkout's .agent/ (a fresh git repository)
# with a sandboxed registry; no HOME, CLI or network use.
#
# Run: bash .agent/scripts/tests/test_session_root.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
g() { git -c user.name=t -c user.email=t@t "$@"; }

WSC="$SANDBOX/ws"
mkdir -p "$WSC"
cp -r "$WS_ROOT/.agent" "$WSC/.agent"
rm -f "$WSC/.agent/projects.local"
rm -rf "$WSC/project"
g -C "$WSC" init -q
g -C "$WSC" commit -q --allow-empty -m init
SR="$WSC/.agent/scripts/session_root.sh"

R="$SANDBOX/roots"
mkdir -p "$WSC/projects/inner/sub" "$WSC/docs" "$WSC/worktrees/workspace/issue-workspace-1" "$WSC/wt/wtroot"
mkdir -p "$R/gitroot/src/deeper" "$R/gitroot/worktrees/issue-gitroot-1" "$R/wtroot" \
    "$R/par/inst1/sub" "$R/par/inst2" "$R/other/sub" "$R/unreg" \
    "$R/foo" "$R/foobar" "$R/trail/sub" "$R/x" "$R/dots/sub" "$R/real/sub" \
    "$WSC/worktrees/project/gitroot/issue-gitroot-2"
ln -s "$R/real" "$SANDBOX/link-to-real"
g -C "$R/gitroot" init -q
mkdir -p "$R/gitroot/src/pkg" && g -C "$R/gitroot/src/pkg" init -q   # nested package repo
# Git roots, so a session in a subdirectory reads the root's settings. A
# root's worktree is a real git worktree of it, here in its worktrees= dir.
for d in par trail dots real wtroot; do g -C "$R/$d" init -q; done
g -C "$R/wtroot" commit -q --allow-empty -m init
g -C "$R/wtroot" worktree add -q "$WSC/wt/wtroot/issue-wtroot-1" 2>/dev/null
REGFILE="$WSC/.agent/projects.local"
# The instances are listed before their parent, so only a longest match
# (not the last or first match) resolves a directory inside one of them.
cat > "$REGFILE" <<REG
inner    single_project  $WSC/projects/inner
gitroot  single_project  $R/gitroot
wtroot   single_project  $R/wtroot  worktrees=$WSC/wt/wtroot
inst1    single_project  $R/par/inst1  parent=par
inst2    single_project  $R/par/inst2  parent=par
par      project         $R/par     default_instance=inst1
other    single_project  $R/other
foo      single_project  $R/foo
trail    single_project  $R/trail/
dots     single_project  $R/x/../dots
linked   single_project  $SANDBOX/link-to-real
REG

# root <label> <dir> <root> <type> <project>
root() {
    local label="$1" dir="$2" want
    want="$(printf 'root=%s\ntype=%s\nproject=%s' "$3" "$4" "$5")"
    local out rc
    out="$(bash "$SR" --dir "$dir" 2>"$SANDBOX/err")"; rc=$?
    [[ "$rc" -eq 0 && "$out" == "$want" ]] && pass "$label" \
        || fail "$label (rc=$rc out='$out' err='$(cat "$SANDBOX/err")')"
}

# check <label> <dir> <want: ok|refuse|err> <stderr substring> -- <session_root.sh args>
check() {
    local label="$1" dir="$2" want="$3" why="$4" out err rc ok=1
    shift 5
    out="$(bash "$SR" --dir "$dir" "$@" 2>"$SANDBOX/err")"; rc=$?
    err="$(cat "$SANDBOX/err")"
    case "$want" in
        ok)     [[ "$rc" -eq 0 && "$out" == root=* ]] || ok=0 ;;
        refuse) [[ "$rc" -eq 1 && -z "$out" && "$err" == *"$why"* ]] || ok=0 ;;
        err)    [[ "$rc" -eq 2 && -z "$out" ]] || ok=0 ;;
    esac
    [[ "$ok" -eq 1 ]] && pass "$label" || fail "$label (rc=$rc out='$out' err='$err')"
}

echo "== a directory's session root =="
root "the workspace checkout" "$WSC" "$WSC" workspace ""
root "a directory of the workspace checkout" "$WSC/docs" "$WSC" workspace ""
root "a workspace worktree directory" "$WSC/worktrees/workspace/issue-workspace-1" "$WSC" workspace ""
root "a registered root inside the workspace tree is its own root" "$WSC/projects/inner/sub" "$WSC/projects/inner" project inner
root "a registered git root" "$R/gitroot" "$R/gitroot" project gitroot
check "a package repo nested in a root is refused, naming the hosting dir to start at and the design rule" "$R/gitroot/src/pkg" refuse \
    "lies under the root $R/gitroot, but it is a git repository of its own ($R/gitroot/src/pkg), and a multi-repo project's root is its registered hosting directory, never a package repository nested in it -- start the session at $R/gitroot or a worktree of it" --
err="$(bash "$SR" --dir "$R/gitroot/src/pkg" 2>&1 >/dev/null)"
[[ -n "$err" && "$err" != *plugin* && "$err" != *"local settings"* ]] \
    && pass "the refusal for gitroot/src/pkg names no plugin and no 'local settings' reason" \
    || fail "the refusal for gitroot/src/pkg still blames the plugin or local settings: $err"

root "a root in no git repository, at the root itself" "$R/other" "$R/other" project other
root "a worktree under a root's own worktrees/" "$R/gitroot/worktrees/issue-gitroot-1" "$R/gitroot" project gitroot
root "a worktree in a root's worktrees= directory inside the workspace tree: that root, not the workspace" \
    "$WSC/wt/wtroot/issue-wtroot-1" "$R/wtroot" project wtroot
root "an instance inside its parent: the instance" "$R/par/inst1/sub" "$R/par/inst1" project inst1
root "a parent root itself" "$R/par" "$R/par" project par
root "a symlinked path resolves to the physical root" "$(ln -s "$R/gitroot" "$SANDBOX/gr-link" && echo "$SANDBOX/gr-link/src")" "$R/gitroot" project gitroot
echo "== a subdirectory of a root in no git repository (ADR-0023) =="
# rootsub <label> <dir> <root> <project> <subdir>: four lines, subdir= last.
rootsub() {
    local label="$1" dir="$2" want out rc
    want="$(printf 'root=%s\ntype=project\nproject=%s\nsubdir=%s' "$3" "$4" "$5")"
    out="$(bash "$SR" --dir "$dir" 2>"$SANDBOX/err")"; rc=$?
    [[ "$rc" -eq 0 && "$out" == "$want" ]] && pass "$label" \
        || fail "$label (rc=$rc out='$out' err='$(cat "$SANDBOX/err")')"
}
# nogit: a root in no git repository with neither .claude nor .mcp.json,
# a plain distro-like directory, a package repo under it, its default
# worktrees directory holding a package worktree (a plain directory with
# a repo worktree in src/); nogitwt: the same with a worktrees= override
# under the root.
mkdir -p "$R/nogit/d1/deep" "$R/nogit/d2/src" "$R/nogit/worktrees/issue-nogit-x-y-1/src" \
    "$R/nogitwt/d1" "$R/nogitwt/wt/issue-1" "$R/claude1/x" "$R/mcp1/x" "$R/mcplink/x" \
    "$R/nogit/.repos-manifest/resolved" "$R/nogit/.notes" "$R/mid/x/sub/deeper" "$R/mid/y/sub/deeper2" \
    "$R/nogitws" "$WSC/wt2/issue-1"
mkdir -p "$R/mid/x/.claude"                         # a .claude between the root and the session
: > "$R/mid/y/sub/.mcp.json"                        # ...and a .mcp.json two levels down
mkdir -p "$R/nogit/d2/src/pkg" && g -C "$R/nogit/d2/src/pkg" init -q
g -C "$R/nogit/d2/src/pkg" commit -q --allow-empty -m init
g -C "$R/nogit/d2/src/pkg" worktree add -q "$R/nogit/worktrees/issue-nogit-x-y-1/src/pkg" 2>/dev/null
mkdir -p "$R/claude1/.claude"                       # an empty .claude directory
: > "$R/mcp1/.mcp.json"                             # only a .mcp.json
ln -s "$SANDBOX/no-such-mcp" "$R/mcplink/.mcp.json" # a .mcp.json link (dangling)
cp "$REGFILE" "$SANDBOX/reg.before-nogit"
cat >> "$REGFILE" <<REG
nogit    single_project  $R/nogit
nogitwt  single_project  $R/nogitwt  worktrees=$R/nogitwt/wt
claude1  single_project  $R/claude1
mcp1     single_project  $R/mcp1
mcplink  single_project  $R/mcplink
mid      single_project  $R/mid
nogitws  single_project  $R/nogitws  worktrees=$WSC/wt2
REG
root "at the root of a root in no git repository: no subdir= line" "$R/nogit" "$R/nogit" project nogit
rootsub "a plain subdirectory of such a root is accepted, with subdir=" "$R/nogit/d1" "$R/nogit" nogit d1
rootsub "...and below it, subdir= is the first component" "$R/nogit/d1/deep" "$R/nogit" nogit d1
rootsub "the other root's former refusal: a subdirectory of a root holding neither file" "$R/other/sub" "$R/other" other sub
# A flat ros2_colcon root (issue 625: the manifest tool's init without
# --distro-dirs): no directory per distro, its resolve in
# .repos-manifest/resolved/, a layer's directory <root>/<layer> with its
# clones in src/. A session starts at the root or in a layer's directory.
mkdir -p "$R/flat/.repos-manifest/resolved" "$R/flat/core/src/pkg_a"
printf '# distro: fakefox\ncore\n' > "$R/flat/.repos-manifest/resolved/layers.txt"
g -C "$R/flat/core/src/pkg_a" init -q
echo "flat     ros2_colcon     $R/flat" >> "$REGFILE"
root "a flat root, at the root: no subdir= line" "$R/flat" "$R/flat" project flat
rootsub "a flat root's layer directory: accepted, subdir=<layer>" "$R/flat/core" "$R/flat" flat core
rootsub "...and its src/: subdir= is still the layer" "$R/flat/core/src" "$R/flat" flat core
check "a clone in a flat root's layer is refused as a nested repo, naming the root" "$R/flat/core/src/pkg_a" refuse \
    "lies under the root $R/flat, but it is a git repository of its own ($R/flat/core/src/pkg_a)" --
check "a git repository nested under a subdirectory of such a root is refused with the nested-repo message" "$R/nogit/d2/src/pkg" refuse \
    "lies under the root $R/nogit, but it is a git repository of its own ($R/nogit/d2/src/pkg), and a multi-repo project's root is its registered hosting directory, never a package repository nested in it -- start the session at $R/nogit" --
check "the root's worktrees directory is refused" "$R/nogit/worktrees" refuse \
    "is in the worktrees directory ($R/nogit/worktrees) of the root $R/nogit" --
check "a package worktree (a plain directory) in it is refused, never subdir=worktrees" "$R/nogit/worktrees/issue-nogit-x-y-1" refuse \
    "is in the worktrees directory ($R/nogit/worktrees)" --
check "a repository of a package worktree is refused for the worktrees directory, not as a nested repo" "$R/nogit/worktrees/issue-nogit-x-y-1/src/pkg" refuse \
    "is in the worktrees directory ($R/nogit/worktrees) of the root $R/nogit" --
err="$(bash "$SR" --dir "$R/nogit/worktrees/issue-nogit-x-y-1/src/pkg" 2>&1 >/dev/null)"
[[ "$err" != *"git repository of its own"* ]] && pass "...and not with the nested-repo reason" \
    || fail "a package worktree's repository refused as a nested repo: $err"
check "a worktrees= directory inside the workspace repository: refused for the worktrees directory" "$WSC/wt2/issue-1" refuse \
    "is in the worktrees directory ($WSC/wt2) of the root $R/nogitws" --
check "a dot-directory of the root is refused (the manifest tool's records)" "$R/nogit/.repos-manifest" refuse \
    "is in $R/nogit/.repos-manifest, a dot-directory of the root $R/nogit" --
check "...and below it" "$R/nogit/.repos-manifest/resolved" refuse "a dot-directory of the root $R/nogit" --
check "...whatever its name" "$R/nogit/.notes" refuse "is in $R/nogit/.notes, a dot-directory" --
check "a .claude between the root and the session: refused, naming it" "$R/mid/x/sub" refuse \
    "and from the root down to it there is $R/mid/x/.claude/: a session started outside git reads the settings of its own directory only" --
check "...also from further below" "$R/mid/x/sub/deeper" refuse "there is $R/mid/x/.claude/:" --
rootsub "a .claude in the session's own directory is its own: accepted" "$R/mid/x" "$R/mid" mid x
check "a .mcp.json two levels between: refused, naming it" "$R/mid/y/sub/deeper2" refuse "there is $R/mid/y/sub/.mcp.json:" --
rootsub "...while the directory holding it is accepted" "$R/mid/y/sub" "$R/mid" mid y
check "a worktrees= override under the root is refused too" "$R/nogitwt/wt/issue-1" refuse \
    "is in the worktrees directory ($R/nogitwt/wt) of the root $R/nogitwt" --
rootsub "...while a plain subdirectory beside it is accepted" "$R/nogitwt/d1" "$R/nogitwt" nogitwt d1
check "a root holding an empty .claude directory: refused, naming it and what to do" "$R/claude1/x" refuse \
    "which is in no git repository, and from the root down to it there is $R/claude1/.claude/: a session started outside git reads the settings of its own directory only, so what a directory above it holds (hooks, permission rules, MCP servers) would never reach a session started in $R/claude1/x -- move or remove $R/claude1/.claude/, or put a rule you want in every session in ~/.claude/settings.json, or start the session at $R/claude1" --
check "a root holding only .mcp.json: refused, naming it" "$R/mcp1/x" refuse "there is $R/mcp1/.mcp.json:" --
check "a root holding a .mcp.json link (dangling): refused, naming it" "$R/mcplink/x" refuse "there is $R/mcplink/.mcp.json:" --
mkdir -p "$R/mcp1/.claude"
check "a root holding both: refused, naming both" "$R/mcp1/x" refuse "there is $R/mcp1/.claude/ and $R/mcp1/.mcp.json:" --
mkdir -p "$R/mid/y/.claude"; : > "$R/mid/.mcp.json"
check "three found, root down: listed with commas and a final and" "$R/mid/y/sub/deeper2" refuse \
    "there is $R/mid/.mcp.json, $R/mid/y/.claude/ and $R/mid/y/sub/.mcp.json:" --
rm -rf "$R/mid/y/.claude" "$R/mid/.mcp.json"
root "the root itself is accepted whatever it holds" "$R/claude1" "$R/claude1" project claude1
for d in "$R/gitroot/worktrees/issue-gitroot-1" "$WSC/wt/wtroot/issue-wtroot-1" "$R/gitroot/src/deeper" "$WSC/docs"; do
    out="$(bash "$SR" --dir "$d" 2>/dev/null)"
    [[ -n "$out" && "$out" != *subdir=* ]] && pass "no subdir= line for ${d#"$SANDBOX"/}" \
        || fail "subdir= printed (or refused) for ${d#"$SANDBOX"/}: $out"
done
out="$(bash "$SR" --dir "$R/nogit/d1" --type project --project nogit 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == *"subdir=d1" ]] && pass "its own issue passes from <root>/d1, with subdir=" \
    || fail "own issue from <root>/d1 (rc=$rc out=$out)"
check "an issue of another root is still refused from <root>/d1" "$R/nogit/d1" refuse \
    "start a session in $R/gitroot for this issue" -- --type project --project gitroot
cp "$SANDBOX/reg.before-nogit" "$REGFILE"

echo "== path edge cases =="
check "a registered root's name is no prefix match: /r/foobar is not under /r/foo" "$R/foobar" refuse \
    "is neither in the workspace checkout ($WSC) nor under a registered project root" --
check "...so a session there cannot take foo's issue either" "$R/foobar" refuse \
    "is neither in the workspace checkout" -- --type project --project foo
root "--dir with a trailing slash" "$R/gitroot/" "$R/gitroot" project gitroot
root "--dir with '..' in it" "$R/gitroot/src/../worktrees/issue-gitroot-1" "$R/gitroot" project gitroot
root "a registry path with a trailing slash" "$R/trail/sub" "$R/trail" project trail
root "a registry path with '..' in it" "$R/dots/sub" "$R/dots" project dots
root "a registered root given as a symlink, entered by its real path" "$R/real/sub" "$R/real" project linked
root "a registered root given as a symlink, entered through the link" "$SANDBOX/link-to-real/sub" "$R/real" project linked
check "a symlinked root's own issue passes from its real path" "$R/real" ok "" -- --type project --project linked
root "a directory under the retired worktrees/project/<registered-name>/ belongs to the workspace" \
    "$WSC/worktrees/project/gitroot/issue-gitroot-2" "$WSC" workspace ""
check "...so that registered project's issue is refused there, naming its root" \
    "$WSC/worktrees/project/gitroot/issue-gitroot-2" refuse "start a session in $R/gitroot" -- --type project --project gitroot

check "an unregistered directory is no session's root" "$R/unreg" refuse \
    "is neither in the workspace checkout ($WSC) nor under a registered project root" --
check "a path that is not a directory" "$R/no-such" refuse "is not a directory" --
out="$(cd "$R/other" && bash "$SR")"; rc=$?
[[ "$rc" -eq 0 && "$out" == "root=$R/other"* ]] && pass "without --dir, the current directory is used" \
    || fail "default directory (rc=$rc out=$out)"

echo "== skill_prefix.sh answers everywhere; a workspace session is bare =="
# The refusals above are about the root, not the plugin (enabled once at
# user scope, #446): skill_prefix.sh answers for every directory, those
# session_root.sh refuses included, and a session whose root is the
# workspace gets the bare names.
SPX="$WSC/.agent/scripts/skill_prefix.sh"
for d in "$WSC" "$WSC/docs" "$WSC/projects/inner/sub" "$R/gitroot" "$R/gitroot/src/deeper" "$R/gitroot/src/pkg" \
         "$R/other" "$R/other/sub" "$R/par/inst1/sub" "$R/unreg" "$WSC/wt/wtroot/issue-wtroot-1" \
         "$SANDBOX/link-to-real/sub"; do
    sr="$(bash "$SR" --dir "$d" 2>/dev/null)"
    sp="$(bash "$SPX" --dir "$d" 2>/dev/null)"; b=$?
    if [[ "$b" -ne 0 ]]; then
        fail "skill_prefix.sh exits $b for ${d#"$SANDBOX"/}"
    elif [[ "$sr" == *"type=workspace"* && "$sp" != "skill_prefix=" ]]; then
        fail "a workspace session in ${d#"$SANDBOX"/} is not told bare ($sp)"
    else
        pass "skill_prefix.sh answers for ${d#"$SANDBOX"/} ($sp)"
    fi
done

echo "== a copy in a worktree of the workspace reads the main checkout's registry =="
g -C "$WSC" worktree add -q "$SANDBOX/ws-wt" 2>/dev/null
mkdir -p "$SANDBOX/ws-wt/.agent" && cp -r "$WSC/.agent/scripts" "$SANDBOX/ws-wt/.agent/"
WTSR="$SANDBOX/ws-wt/.agent/scripts/session_root.sh"
out="$(bash "$WTSR" --dir "$R/gitroot" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "root=$R/gitroot"$'\n'"type=project"$'\n'"project=gitroot" ]] \
    && pass "the worktree copy finds a registered root through the main checkout's registry" \
    || fail "worktree copy, registered root (rc=$rc out=$out)"
out="$(bash "$WTSR" --dir "$SANDBOX/ws-wt" --type project --project gitroot 2>&1)"; rc=$?
[[ "$rc" -eq 1 && "$out" == *"start a session in $R/gitroot"* && "$out" != *"not registered"* ]] \
    && pass "the worktree copy refuses another root's issue, naming it, not 'not registered'" \
    || fail "worktree copy, cross-root refusal (rc=$rc out=$out)"
out="$(bash "$WTSR" --dir "$SANDBOX/ws-wt" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "root=$WSC"$'\n'"type=workspace"* ]] \
    && pass "a linked worktree of the workspace outside its tree is the workspace's" \
    || fail "worktree of the workspace outside its tree (rc=$rc out=$out)"

echo "== an issue of the session's own root passes =="
check "workspace session, workspace issue" "$WSC/docs" ok "" -- --type workspace
check "project session, its own project" "$R/gitroot" ok "" -- --type project --project gitroot
check "nested package repo, even for the hosting root's project" "$R/gitroot/src/pkg" refuse \
    "start the session at $R/gitroot" -- --type project --project gitroot
check "a root inside the workspace tree, its own project" "$WSC/projects/inner" ok "" -- --type project --project inner
check "parent root, the parent's default instance" "$R/par" ok "" -- --type project --project par
check "parent root, another instance it owns" "$R/par" ok "" -- --type project --project inst2

echo "== an issue of another root is refused, naming where to start =="
check "workspace session, a project outside the tree" "$WSC" refuse \
    "start a session in $R/gitroot for this issue" -- --type project --project gitroot
check "workspace session, a registered root inside the workspace tree" "$WSC/docs" refuse \
    "start a session in $WSC/projects/inner" -- --type project --project inner
check "project session, a workspace issue" "$R/gitroot/src/deeper" refuse \
    "start a session in $WSC for this issue" -- --type workspace
check "project session, another project" "$R/gitroot" refuse \
    "start a session in $R/other" -- --type project --project other
check "an instance session, its sibling instance" "$R/par/inst1" refuse \
    "start a session in $R/par/inst2" -- --type project --project inst2
check "the refusal names this session's root too" "$R/gitroot" refuse \
    "this session's root is $R/gitroot" -- --type workspace
check "an unregistered --project is refused" "$WSC" refuse "project 'nope' is not registered" \
    -- --type project --project nope
check "a workspace session: --type project with several registered asks for --project and lists them" "$WSC" refuse \
    "names no project: no registered project here (cwd $WSC). Registered: inner, gitroot, wtroot, inst1, inst2, par, other, foo, trail, dots, linked. Pass --project <name> or register one: .agent/scripts/register_project"".sh <path>" -- --type project
check "a project session: --type project alone means its own project" "$R/gitroot/src/deeper" ok "" -- --type project
check "a parent-root session: --type project alone means the parent's default instance" "$R/par" ok "" -- --type project

echo "== --type project without --project =="
cp "$REGFILE" "$SANDBOX/reg.full"
printf 'gitroot  single_project  %s\n' "$R/gitroot" > "$REGFILE"
check "the single registered project: its own session passes" "$R/gitroot" ok "" -- --type project
check "the single registered project: a session in its nested package repo is still refused" "$R/gitroot/src/pkg" refuse \
    "start the session at $R/gitroot" -- --type project
check "the single registered project: a workspace session is refused" "$WSC" refuse \
    "start a session in $R/gitroot" -- --type project
mkdir -p "$R/legacy-src" && g -C "$R/legacy-src" init -q
ln -s "$R/legacy-src" "$WSC/project"
check "a project/ symlink is not read (issue #265 part 4): a workspace session still means the single registered project" "$WSC" refuse \
    "start a session in $R/gitroot" -- --type project
check "a project/ symlink: a registered project's session is refused for a workspace issue" "$R/gitroot" refuse \
    "start a session in $WSC for this issue" -- --type workspace
check "a project/ symlink: a registered project's session still means its own project" "$R/gitroot" ok "" -- --type project
: > "$REGFILE"
check "a project/ symlink and nothing registered: --type project refuses naming the registration script" "$WSC" refuse \
    "names no project: no registered project here (cwd $WSC), and none is registered. Register one: .agent/scripts/register_project"".sh <path>" -- --type project
rm -f "$WSC/project"
cp "$SANDBOX/reg.full" "$REGFILE"

echo "== usage and registry errors are exit 2 =="
check "--project without --type" "$WSC" err "" -- --project gitroot
check "an unknown --type" "$WSC" err "" -- --type layer
check "an unknown option" "$WSC" err "" -- --bogus
printf 'bad name!  single_project  /x\n' >> "$REGFILE"
check "a registry that does not parse" "$WSC" err "" --
cp "$SANDBOX/reg.full" "$REGFILE"

echo ""
echo "test_session_root: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
