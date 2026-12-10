#!/usr/bin/env bash
# .agent/scripts/tests/test_private_folder.sh
# Tests for .agent/scripts/private_folder.sh (issue 729): where a root's
# private research folder is, which folders are refused (inside the
# workspace's or a registered project's repository, worktrees included)
# and accepted (a repository of its own, an unrelated repository), the
# private list (add, is-private), and the read-only scan.
#
# Hermetic: a sandbox workspace (a git repository with copies of the
# scripts), registered roots and HOME all live under one mktemp -d.
# Only the neutral names example-source and example-topic are used.
#
# Run: bash .agent/scripts/tests/test_private_folder.sh

set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <condition result: 0 pass> [detail]
    if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1${3:+ ($3)}"; fi
}

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# The sandbox workspace: the scripts private_folder.sh needs, committed, so
# a linked worktree carries its own copy as a real one does.
WS="$SANDBOX/ws"
mkdir -p "$WS/.agent/scripts" "$WS/.agent/project_types"
for f in private_folder.sh session_root.sh _project_registry.sh _settings.sh; do
    cp "$REAL_ROOT/.agent/scripts/$f" "$WS/.agent/scripts/"
done
cp -r "$REAL_ROOT/.agent/project_types/single_project" "$WS/.agent/project_types/"
printf '.agent/projects.local\n.agent/projects.d/\n.agent/settings.local\n.agent/scratchpad/\nworktrees/\n' > "$WS/.gitignore"
gitq -C "$WS" init --quiet
gitq -C "$WS" add -A
gitq -C "$WS" commit --quiet -m sandbox
PF="$WS/.agent/scripts/private_folder.sh"
SETTINGS="$WS/.agent/settings.local"
FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME"

# A registered project with a repository and a worktree outside it, and a
# registered root that is no repository.
PROJ="$SANDBOX/proj"
mkdir -p "$PROJ"
gitq -C "$PROJ" init --quiet
gitq -C "$PROJ" commit --quiet --allow-empty -m init
gitq -C "$PROJ" worktree add --quiet "$SANDBOX/proj-wt" -b feature/x >/dev/null 2>&1
gitq -C "$PROJ" worktree add --quiet "$PROJ/worktrees/inner" -b feature/w >/dev/null 2>&1
PLAIN="$SANDBOX/plainroot"
mkdir -p "$PLAIN"
cat > "$WS/.agent/projects.local" <<EOF
demo single_project $PROJ
plain single_project $PLAIN
EOF
gitq -C "$WS" worktree add --quiet "$SANDBOX/ws-wt" -b feature/y >/dev/null 2>&1
mkdir -p "$WS/worktrees"
gitq -C "$WS" worktree add --quiet "$WS/worktrees/inner" -b feature/z >/dev/null 2>&1

run() {  # <dir> <args...> -> sets OUT (stdout+stderr), RC
    local d="$1"; shift
    RC=0
    OUT="$(cd "$d" && HOME="$FAKE_HOME" bash "$PF" "$@" 2>&1)" || RC=$?
}
run_pf() {  # <script> <dir> <args...>
    local s="$1" d="$2"; shift 2
    RC=0
    OUT="$(cd "$d" && HOME="$FAKE_HOME" bash "$s" "$@" 2>&1)" || RC=$?
}
set_ws() { printf 'private_folder=%s\n' "$1" > "$SETTINGS"; }

echo "TEST: path: unset gives the default, created 700; ~/ expanded; relative refused"
rm -f "$SETTINGS"
run "$WS" path
want="$FAKE_HOME/.local/share/agent_workspace/private/workspace"
check "unset: default folder for the workspace" "$([[ $RC -eq 0 && "$OUT" == "$want" ]]; echo $?)" "rc=$RC out=$OUT"
check "the default folder is created" "$([[ -d "$want" ]]; echo $?)"
check "created with mode 700" "$([[ "$(stat -c %a "$want")" == 700 ]]; echo $?)" "$(stat -c %a "$want")"
# shellcheck disable=SC2088  # a literal "~/" value is what is tested
set_ws "~/research/private"
run "$WS" path
check "a ~/ value expands under HOME" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/research/private" ]]; echo $?)" "rc=$RC out=$OUT"
set_ws "research/private"
run "$WS" path
check "relative value in settings.local refused" "$([[ $RC -eq 2 && "$OUT" == *"must be an absolute path or start with ~/"* ]]; echo $?)" "rc=$RC out=$OUT"
check "nothing created for the refused relative value" "$([[ ! -e "$WS/.agent/research" && ! -e "$WS/research" ]]; echo $?)"

echo "TEST: a worktree session reads the main checkout's settings"
set_ws "$SANDBOX/from-main"
run_pf "$WS/worktrees/inner/.agent/scripts/private_folder.sh" "$WS/worktrees/inner" path
check "worktree copy, worktree cwd: the main checkout's value" "$([[ $RC -eq 0 && "$OUT" == "$SANDBOX/from-main" ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: refused inside the workspace's or a registered root's repository"
refused() {  # <label> <folder> <dir to run from>
    local before
    set_ws "$2"
    before="$(find "$SANDBOX" -path "$FAKE_HOME" -prune -o -print | sort)"
    run "${3:-$WS}" path
    check "refused: $1" "$([[ $RC -eq 2 && "$OUT" == *"refusing the private folder"* ]]; echo $?)" "rc=$RC out=$OUT"
    check "nothing created: $1" "$([[ "$(find "$SANDBOX" -path "$FAKE_HOME" -prune -o -print | sort)" == "$before" ]]; echo $?)"
}
refused "inside the workspace checkout" "$WS/.agent/scratchpad/private"
refused "inside a workspace worktree outside the checkout" "$SANDBOX/ws-wt/private"
refused "inside a workspace worktree under the checkout" "$WS/worktrees/inner/notes"
refused "inside a registered project root" "$PROJ/private"
refused "inside a project worktree outside the root" "$SANDBOX/proj-wt/private"
refused "inside a registered root that is no repository" "$PLAIN/private"
refused "through a .. that ends in the workspace" "$SANDBOX/elsewhere/../ws/private"
mkdir -p "$WS/.agent/scratchpad/own"
gitq -C "$WS/.agent/scratchpad/own" init --quiet
refused "a repository of its own nested in the workspace's work tree" "$WS/.agent/scratchpad/own"
refused "below a repository nested in the workspace's work tree" "$WS/.agent/scratchpad/own/deeper"
mkdir -p "$SANDBOX/proj-wt/vendor/nested"
gitq -C "$SANDBOX/proj-wt/vendor/nested" init --quiet
refused "a repository nested in a project worktree outside the root" "$SANDBOX/proj-wt/vendor/nested/private"
rm -rf "$SANDBOX/proj-wt/vendor"
ln -s "$PROJ" "$SANDBOX/link-to-proj"
refused "through a symbolic link into a project" "$SANDBOX/link-to-proj/private"

# A root registered as a subfolder of a repository: a folder in another
# worktree of that repository is in the root's repository too.
MONO="$SANDBOX/mono"
mkdir -p "$MONO/packages/sub"
gitq -C "$MONO" init --quiet
gitq -C "$MONO" commit --quiet --allow-empty -m init
gitq -C "$MONO" worktree add --quiet "$SANDBOX/mono-wt" -b feature/m >/dev/null 2>&1
cp "$WS/.agent/projects.local" "$SANDBOX/projects.local.saved"
printf 'sub single_project %s\n' "$MONO/packages/sub" >> "$WS/.agent/projects.local"
refused "in another worktree of the repository a subfolder root is registered in" "$SANDBOX/mono-wt/private"
mv "$SANDBOX/projects.local.saved" "$WS/.agent/projects.local"
# A root that is no repository of its own but lies in one (as under a
# repository at the home folder): the refusal says the whole repository is
# out and where to go instead.
HREPO="$SANDBOX/homerepo"
mkdir -p "$HREPO/rootdir"
gitq -C "$HREPO" init --quiet
cp "$WS/.agent/projects.local" "$SANDBOX/projects.local.saved"
printf 'homeroot single_project %s\n' "$HREPO/rootdir" >> "$WS/.agent/projects.local"
set_ws "$HREPO/notes/private"
run "$WS" path
check "a folder in the repository a plain root lies in: refused, the remedy names that repository" \
    "$([[ $RC -eq 2 && "$OUT" == *"is not a repository of its own: it lies in the repository at $HREPO"* && "$OUT" == *"choose a folder outside $HREPO"* ]]; echo $?)" "rc=$RC out=$OUT"
mv "$SANDBOX/projects.local.saved" "$WS/.agent/projects.local"
rm -rf "$HREPO"

echo "TEST: accepted: a repository of its own, inside an unrelated repository, a plain folder"
mkdir -p "$SANDBOX/privrepo"
gitq -C "$SANDBOX/privrepo" init --quiet
set_ws "$SANDBOX/privrepo"
run "$WS" path
check "a folder that is its own git repository" "$([[ $RC -eq 0 && "$OUT" == "$SANDBOX/privrepo" ]]; echo $?)" "rc=$RC out=$OUT"
mkdir -p "$SANDBOX/unrelated"
gitq -C "$SANDBOX/unrelated" init --quiet
set_ws "$SANDBOX/unrelated/notes/private"
run "$WS" path
check "a folder inside an unrelated repository" "$([[ $RC -eq 0 && -d "$SANDBOX/unrelated/notes/private" ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: a project's folder: its own key, its default, the 'workspace' name"
rm -f "$SETTINGS"
run "$PROJ" path
check "project unset: default under its registered name" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/.local/share/agent_workspace/private/demo" ]]; echo $?)" "rc=$RC out=$OUT"
mkdir -p "$WS/.agent/projects.d"
printf 'private_folder=~/proj-private\n' > "$WS/.agent/projects.d/demo"
run "$PROJ" path
check "project key, ~/ expanded" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/proj-private" ]]; echo $?)" "rc=$RC out=$OUT"
run "$PROJ/worktrees/inner" path
check "a project worktree session uses the project's folder" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/proj-private" ]]; echo $?)" "rc=$RC out=$OUT"
printf 'private_folder=proj-private\n' > "$WS/.agent/projects.d/demo"
run "$PROJ" path
check "relative value in projects.d refused" "$([[ $RC -eq 2 && "$OUT" == *"projects.d/demo is invalid"* ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$WS/.agent/projects.d/demo"
mkdir -p "$SANDBOX/clash"
echo "workspace single_project $SANDBOX/clash" >> "$WS/.agent/projects.local"
run "$SANDBOX/clash" path
check "a project named 'workspace' with the key unset is refused" "$([[ $RC -eq 2 && "$OUT" == *"set its own"* ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "scan is not blocked by it (its default is the workspace's folder, read anyway)" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^workspace /d' "$WS/.agent/projects.local"

echo "TEST: a parent root's folder: its registry field, its default, the 'workspace' name"
# A parent root has no projects.d file; its per-machine setting is the
# private_folder= field of its registry line.
FAM="$SANDBOX/fam"
mkdir -p "$FAM"
cp "$WS/.agent/projects.local" "$SANDBOX/registry.saved"
echo "fam project $FAM" >> "$WS/.agent/projects.local"
run "$FAM" path
check "parent unset: default under its registered name" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/.local/share/agent_workspace/private/fam" ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^fam /d' "$WS/.agent/projects.local"
# shellcheck disable=SC2088  # a literal "~/" value is what is tested
echo "fam project $FAM private_folder=~/fam-private" >> "$WS/.agent/projects.local"
run "$FAM" path
check "parent field, ~/ expanded" "$([[ $RC -eq 0 && "$OUT" == "$FAKE_HOME/fam-private" ]]; echo $?)" "rc=$RC out=$OUT"
mkdir -p "$SANDBOX/famrepo"
gitq -C "$SANDBOX/famrepo" init --quiet
sed -i '/^fam /d' "$WS/.agent/projects.local"
echo "fam project $FAM private_folder=$SANDBOX/famrepo" >> "$WS/.agent/projects.local"
run "$FAM" path
check "a parent's folder may be a repository of its own (a private one)" "$([[ $RC -eq 0 && "$OUT" == "$SANDBOX/famrepo" ]]; echo $?)" "rc=$RC out=$OUT"
run "$FAM" add source example-famsource
check "add from a parent root writes to its own folder" "$([[ $RC -eq 0 && "$(cat "$SANDBOX/famrepo/private_list")" == "source example-famsource" ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" bash "$PF" scan <<< "about example-famsource" 2>/dev/null)" || RC=$?
check "scan reads a parent's list from its set folder" "$([[ $RC -eq 1 && "$OUT" == "line 1" ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^fam /d' "$WS/.agent/projects.local"
echo "fam project $FAM private_folder=$PROJ/private" >> "$WS/.agent/projects.local"
run "$FAM" path
check "a parent's folder inside a registered project is refused" "$([[ $RC -eq 2 && "$OUT" == *"refusing the private folder"* ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^fam /d' "$WS/.agent/projects.local"
# A parent root named 'workspace': unset is refused (it would share the
# workspace's folder), set works for path and add.
mkdir -p "$SANDBOX/wsparent"
echo "workspace project $SANDBOX/wsparent" >> "$WS/.agent/projects.local"
run "$SANDBOX/wsparent" path
check "a parent named 'workspace', unset: refused, told to set the field" "$([[ $RC -eq 2 && "$OUT" == *"parent root named 'workspace'"* && "$OUT" == *"private_folder=<path> to its line"* ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "scan is not blocked by it" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^workspace /d' "$WS/.agent/projects.local"
echo "workspace project $SANDBOX/wsparent private_folder=$SANDBOX/wsparent-private" >> "$WS/.agent/projects.local"
run "$SANDBOX/wsparent" path
check "a parent named 'workspace' with the field set: path works" "$([[ $RC -eq 0 && "$OUT" == "$SANDBOX/wsparent-private" ]]; echo $?)" "rc=$RC out=$OUT"
run "$SANDBOX/wsparent" add topic example-topic
check "a parent named 'workspace' with the field set: add works" "$([[ $RC -eq 0 && -f "$SANDBOX/wsparent-private/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
cp "$SANDBOX/registry.saved" "$WS/.agent/projects.local"

echo "TEST: two roots set to one folder: path and add refused"
mkdir -p "$WS/.agent/projects.d" "$SANDBOX/shared-private"
printf 'private_folder=%s\n' "$SANDBOX/shared-private" > "$WS/.agent/projects.d/demo"
set_ws "$SANDBOX/shared-private"
run "$WS" path
check "the workspace's folder is the project's too: path refused, the other root named" "$([[ $RC -eq 2 && "$OUT" == *"private folder of the registered root 'demo' too"* ]]; echo $?)" "rc=$RC out=$OUT"
run "$PROJ" add topic example-topic
check "from the project: add refused, nothing written" "$([[ $RC -eq 2 && "$OUT" == *"private folder of the workspace too"* && ! -e "$SANDBOX/shared-private/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
ln -s "$SANDBOX/shared-private" "$SANDBOX/shared-alias"
set_ws "$SANDBOX/shared-alias"
run "$WS" path
check "the same folder through a symbolic link: refused" "$([[ $RC -eq 2 && "$OUT" == *"too"* ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$WS/.agent/projects.d/demo" "$SANDBOX/shared-alias" "$SETTINGS"
rmdir "$SANDBOX/shared-private"

echo "TEST: add and is-private"
rm -f "$SETTINGS"
LIST="$FAKE_HOME/.local/share/agent_workspace/private/workspace/private_list"
rm -f "$LIST"
run "$WS" add source example-source
check "add source exits 0, prints nothing" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add source example-source
run "$WS" add source Example-Source
check "add is idempotent (one line, case ignored)" "$([[ "$(grep -c 'example-source' "$LIST")" == 1 ]]; echo $?)" "$(cat "$LIST")"
check "list file mode 600" "$([[ "$(stat -c %a "$LIST")" == 600 ]]; echo $?)" "$(stat -c %a "$LIST")"
run "$WS" add topic "example topic about boats"
run "$WS" is-private example-source
check "is-private: listed source exits 0, prints nothing" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" is-private "EXAMPLE TOPIC ABOUT BOATS"
check "is-private: listed topic, case ignored" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" is-private example-other
check "is-private: unlisted exits 1" "$([[ $RC -eq 1 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add public "example open topic"
run "$WS" is-private "Example Open Topic"
check "is-private: a recorded public answer exits 3, prints nothing" "$([[ $RC -eq 3 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" is-private --within "tools on Example Topic About Boatsheds"
check "is-private --within: a topic inside longer text, case ignored, exits 0" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" is-private --within "my-example-sourcefork"
check "is-private --within: a source inside a longer word exits 0" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" is-private "tools on example topic about boats"
check "is-private without --within: a topic inside longer text exits 1" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC"
run "$WS" is-private --within "example boats and topics"
check "is-private --within: text holding no whole entry exits 1" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC"
run "$WS" is-private --within "more on example open topic"
check "is-private --within: a public entry inside longer text is no answer (1)" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC"
run "$WS" is-private --within "Example Open Topic"
check "is-private --within: a whole public entry still exits 3" "$([[ $RC -eq 3 ]]; echo $?)" "rc=$RC"
# python3 hidden: a PATH holding only symlinks to the tools the script needs.
NOPY="$SANDBOX/nopy-bin"
mkdir -p "$NOPY"
for t in bash git grep sed dirname basename cat tr cut sort mkdir stat readlink realpath head tail wc mktemp env uname id awk date; do
    tp="$(command -v "$t" 2>/dev/null)" && [[ "$tp" == /* ]] && ln -sf "$tp" "$NOPY/$t"
done
RC=0
OUT="$(cd "$WS" && PATH="$NOPY" HOME="$FAKE_HOME" "$BASH" "$PF" is-private --within "tools on example topic about boats" 2>&1)" || RC=$?
check "is-private --within without python3: exit 2" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
check "is-private --within without python3: one stderr line naming python3" "$([[ "$OUT" == *python3* && "$OUT" != *$'\n'* ]]; echo $?)" "out=$OUT"
check "is-private --within without python3: no list text on either stream" "$([[ "$OUT" != *boats* && "$OUT" != *example* && "$OUT" != *sourcefork* ]]; echo $?)" "out=$OUT"
# Any separator between a topic's words, or none, still matches.
for sep in "  " $'\t' "-" "_" "" $'\xc2\xa0'; do
    run "$WS" is-private --within "tools on example${sep}topic${sep}about${sep}boats"
    check "is-private --within: topic words joined by '$(printf '%q' "$sep")' exit 0, print nothing" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
done
run "$WS" add topic "example   spaced    topic"
run "$WS" is-private --within "on example spaced topic today"
check "is-private --within: a topic stored with inner runs of blanks matches single spaces" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" add topic "Ärger Über"
RC=0
OUT="$(cd "$WS" && LC_ALL=C HOME="$FAKE_HOME" bash "$PF" is-private --within "viel ärger über boote" 2>&1)" || RC=$?
check "is-private --within under LC_ALL=C: non-ASCII letters fold (Ärger Über in ärger über)" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" is-private --within $'viel A\xcc\x88rger U\xcc\x88ber'
check "is-private --within: decomposed accents match a composed topic" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" add topic $'example cafe\xcc\x81 topic'
run "$WS" is-private --within $'the example caf\xc3\xa9-topic'
check "is-private --within: composed accents match a decomposed topic" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" add topic "--"
run "$WS" is-private --within "boats - and _ tools"
check "is-private --within: a public term with no topic exits 1 (a topic folding to nothing is skipped)" "$([[ $RC -eq 1 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add public "example open topic"
check "add public is idempotent" "$([[ $RC -eq 0 && "$(grep -c 'example open topic' "$LIST")" == 1 ]]; echo $?)" "rc=$RC"
run "$WS" add public "Example Topic About Boats"
check "add public refuses a name held as private" "$([[ $RC -eq 2 && "$OUT" == *"holds as private"* ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add topic "example open topic"
run "$WS" is-private "example open topic"
check "private wins over an earlier public answer" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" add source "two words"
check "a source with a blank is refused" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC"
run "$WS" add other example-source
check "an unknown kind is a usage error" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC"
run "$SANDBOX/unrelated" add topic example-topic
check "add outside every root refuses to run" "$([[ $RC -ne 0 && "$OUT" == *"refusing to run"* ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: add after a last line with no newline keeps both entries"
cp "$LIST" "$LIST.keep"
printf 'topic example-unterminated' > "$LIST"
run "$WS" add source example-appended
check "add after an unterminated line: exits 0" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
check "the two entries stay on their own lines" "$([[ "$(cat "$LIST")" == $'topic example-unterminated\nsource example-appended' ]]; echo $?)" "$(cat "$LIST")"
run "$WS" is-private example-unterminated
check "the earlier entry still matches" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
run "$WS" is-private example-appended
check "the added entry matches" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC"
mv "$LIST.keep" "$LIST"

echo "TEST: add holds a lock across its read, duplicate check and append"
if command -v flock >/dev/null 2>&1; then
    LOCKF="$(dirname "$LIST")/.private_list.lock"
    before_list="$(cat "$LIST")"
    # Another add holds the lock: this one waits, then refuses, writing nothing.
    RC=0
    OUT="$(cd "$WS" && flock -x "$LOCKF" \
        env HOME="$FAKE_HOME" PRIVATE_LIST_LOCK_WAIT=1 bash "$PF" add source example-locked 2>&1)" || RC=$?
    check "add while another add holds the lock: refused, exit 2" \
        "$([[ $RC -eq 2 && "$OUT" == *"holds the lock"* ]]; echo $?)" "rc=$RC out=$OUT"
    check "nothing written while the lock was held" "$([[ "$(cat "$LIST")" == "$before_list" ]]; echo $?)"
    # Eight adds of one entry at once write it once.
    for _ in 1 2 3 4 5 6 7 8; do
        (cd "$WS" && HOME="$FAKE_HOME" bash "$PF" add source example-race) &
    done
    wait
    check "eight adds of one entry at once: one line" \
        "$([[ "$(grep -ci '^source example-race$' "$LIST")" -eq 1 ]]; echo $?)" "$(grep -ci 'example-race' "$LIST")"
    check "the lock file is mode 600" "$([[ "$(stat -c %a "$LOCKF")" == 600 ]]; echo $?)" "$(stat -c %a "$LOCKF")"
else
    echo "  SKIP: no flock here, so add runs unlocked"
fi

echo "TEST: add refuses a list that is a symbolic link"
mv "$LIST" "$LIST.real"
ln -s "$WS/linked_list" "$LIST"
run "$WS" add source example-linked
check "a symlinked list: refused, exit 2" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link"* ]]; echo $?)" "rc=$RC out=$OUT"
check "nothing written through the link" "$([[ ! -e "$WS/linked_list" ]]; echo $?)"
rm -f "$LIST"; mv "$LIST.real" "$LIST"

echo "TEST: a symbolic link inside the private folder may not point into a checkout"
LF="$SANDBOX/linkfolder"
set_ws "$LF"
mkdir -p "$LF" "$SANDBOX/outside-target"
ln -s "$WS/.agent" "$LF/clones"
run "$WS" path
check "a link into the workspace: path refused, exit 2, the link named" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link clones points to"* && "$OUT" == *"the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add topic example-topic
check "a link into the workspace: add refused, nothing written" "$([[ $RC -eq 2 && ! -e "$LF/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/clones"
mkdir -p "$LF/sub"
ln -s "$SANDBOX/proj-wt/new_digest.md" "$LF/sub/research_digest.md"
run "$WS" path
check "a dangling link nested deeper, into a project's worktree: refused" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link sub/research_digest.md"* && "$OUT" == *"repository of the registered root 'demo'"* ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/sub/research_digest.md"
ln -s "$SANDBOX/outside-target" "$LF/clones"
run "$WS" path
check "a link outside every checkout: accepted" "$([[ $RC -eq 0 && "$OUT" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/clones"
# A link to a folder that holds a checkout: refused, naming the link the
# user made and the checkout it holds (the checkout has no links of its own).
mkdir -p "$SANDBOX/srcdir"
gitq -C "$PROJ" worktree add --quiet "$SANDBOX/srcdir/demo-wt" -b feature/s >/dev/null 2>&1
ln -s "$SANDBOX/srcdir" "$LF/clones"
run "$WS" path
check "a link to a folder holding a project worktree: refused, the link and the worktree named" \
    "$([[ $RC -eq 2 && "$OUT" == *"symbolic link clones points to $SANDBOX/srcdir, which holds a work tree of the repository of the registered root 'demo'"* && "$OUT" == *"$SANDBOX/srcdir/demo-wt"* ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/clones"
gitq -C "$PROJ" worktree remove --force "$SANDBOX/srcdir/demo-wt" >/dev/null 2>&1
rmdir "$SANDBOX/srcdir"
ln -s "$SANDBOX" "$LF/clones"
run "$WS" path
check "a link to a folder holding the workspace: refused" "$([[ $RC -eq 2 && "$OUT" == *"which holds the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/clones"
# A chain: a link to an outside folder that holds a link into a checkout.
mkdir -p "$SANDBOX/hop1"
ln -s "$WS/.agent" "$SANDBOX/hop1/into-ws"
ln -s "$SANDBOX/hop1" "$LF/clones"
run "$WS" path
check "a two-level chain (a linked outside folder holding a link into the workspace): refused" \
    "$([[ $RC -eq 2 && "$OUT" == *"$SANDBOX/hop1/into-ws (reached through a linked folder)"* && "$OUT" == *"the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
# Three levels: the private folder links to hop2, which links to hop1.
rm "$LF/clones"
mkdir -p "$SANDBOX/hop2"
ln -s "$SANDBOX/hop1" "$SANDBOX/hop2/next"
ln -s "$SANDBOX/hop2" "$LF/clones"
run "$WS" path
check "a three-level chain into the workspace: refused" "$([[ $RC -eq 2 && "$OUT" == *"into-ws"* ]]; echo $?)" "rc=$RC out=$OUT"
# A loop of links outside every checkout ends, and is accepted.
rm "$SANDBOX/hop1/into-ws"
ln -s "$SANDBOX/hop2" "$SANDBOX/hop1/back"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" timeout 30 bash "$PF" path 2>&1)" || RC=$?
check "a loop of links outside every checkout: ends, accepted" "$([[ $RC -eq 0 && "$OUT" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
rm -rf "$SANDBOX/hop1" "$SANDBOX/hop2"
rm -f "$LF/clones"

echo "TEST: links are checked against the roots read once per run"
# The link check reads the registry and each root's repository once, and
# looks up each folder links lead into once; every refusal of a folder
# setting holds for a link too, and a refused link after many accepted
# ones into the same folder is still refused.
link_refused() {  # <label> <target> <text the refusal must hold>
    ln -s "$2" "$LF/clones"
    run "$WS" path
    check "a link $1: refused" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link clones points to"* && "$OUT" == *"$3"* ]]; echo $?)" "rc=$RC out=$OUT"
    rm "$LF/clones"
}
link_refused "into a registered root that is no repository" "$PLAIN/notes" "inside the registered root 'plain'"
link_refused "into a workspace worktree outside the checkout" "$SANDBOX/ws-wt/notes" "repository of the workspace"
mkdir -p "$SANDBOX/proj-wt/vendor/nested"
gitq -C "$SANDBOX/proj-wt/vendor/nested" init --quiet
link_refused "into a repository nested in a project worktree outside the root" "$SANDBOX/proj-wt/vendor/nested" "inside a work tree of the repository of the registered root 'demo'"
rm -rf "$SANDBOX/proj-wt/vendor"
cp "$WS/.agent/projects.local" "$SANDBOX/projects.local.saved"
printf 'sub single_project %s\n' "$MONO/packages/sub" >> "$WS/.agent/projects.local"
link_refused "into another worktree of the repository a subfolder root is registered in" "$SANDBOX/mono-wt/notes" "repository of the registered root 'sub'"
mv "$SANDBOX/projects.local.saved" "$WS/.agent/projects.local"
mkdir -p "$SANDBOX/many"
for n in 1 2 3 4 5; do ln -s "$SANDBOX/many/f$n" "$LF/many$n"; done
run "$WS" path
check "five links into one outside folder: accepted" "$([[ $RC -eq 0 && "$OUT" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
ln -s "$WS/.agent/scratchpad/x" "$LF/zz-into-ws"
run "$WS" path
check "then a link into the workspace beside them: refused" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link zz-into-ws points to"* ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$LF"/many* "$LF/zz-into-ws"
rm -rf "$SANDBOX/many"
# A link whose target lies in the private folder itself is passed over
# (the folder passed the check, and its own links are all listed), and a
# link to the folder itself ends.
mkdir -p "$LF/inner"
ln -s "$LF/inner" "$LF/to-inner"
ln -s "$LF" "$LF/inner/to-self"
ln -s "$WS/.agent" "$LF/inner/into-ws"
run "$WS" path
check "a link into the private folder holding a link into the workspace: the inner link refused" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link inner/into-ws points to"* ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/inner/into-ws"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" timeout 30 bash "$PF" path 2>&1)" || RC=$?
check "links into the private folder and to itself: accepted" "$([[ $RC -eq 0 && "$OUT" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
rm -rf "$LF/inner" "$LF/to-inner"
# A refusal exits from inside the walk; its temporary folder is removed.
mkdir -p "$SANDBOX/tmpdir"
ln -s "$WS/.agent" "$LF/clones"
RC=0; OUT="$(cd "$WS" && HOME="$FAKE_HOME" TMPDIR="$SANDBOX/tmpdir" bash "$PF" path 2>&1)" || RC=$?
check "a refused link: no temporary folder left" "$([[ $RC -eq 2 && -z "$(ls -A "$SANDBOX/tmpdir")" ]]; echo $?)" "rc=$RC left=$(ls -A "$SANDBOX/tmpdir")"
rm "$LF/clones"
rm -rf "$SANDBOX/tmpdir"

echo "TEST: a private folder that holds a checkout is refused"
# Links into the private folder are passed over, so a checkout inside it
# would let a link reach that checkout unchecked: the folder is refused.
gitq -C "$PROJ" worktree add --quiet "$LF/demo-wt" -b feature/held >/dev/null 2>&1
ln -s "$LF/demo-wt/notes" "$LF/notes"
run "$WS" path
check "holding a project worktree, a link into it: path refused, the worktree named" \
    "$([[ $RC -eq 2 && "$OUT" == *"refusing the private folder $LF: it holds a work tree of the repository of the registered root 'demo'"* && "$OUT" == *"$LF/demo-wt"* && "$OUT" == *"holds no checkout"* ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add topic example-topic
check "holding a project worktree: add refused, nothing written" "$([[ $RC -eq 2 && ! -e "$LF/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
rm "$LF/notes"
gitq -C "$PROJ" worktree remove --force "$LF/demo-wt" >/dev/null 2>&1
cp "$WS/.agent/projects.local" "$SANDBOX/projects.local.saved"
mkdir -p "$LF/heldroot"
printf 'held single_project %s\n' "$LF/heldroot" >> "$WS/.agent/projects.local"
run "$WS" path
check "holding a registered root: path refused, the root named" \
    "$([[ $RC -eq 2 && "$OUT" == *"it holds the registered root 'held' ($LF/heldroot)"* ]]; echo $?)" "rc=$RC out=$OUT"
mv "$SANDBOX/projects.local.saved" "$WS/.agent/projects.local"
rm -rf "$LF/heldroot"
# A private source's clone is no registered root: accepted.
mkdir -p "$LF/clones/example-source"
gitq -C "$LF/clones/example-source" init --quiet
run "$WS" path
check "a repository under clones/ that is no registered root: accepted" "$([[ $RC -eq 0 && "$OUT" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
rm -rf "$LF/clones"

echo "TEST: a linked folder outside every checkout with a subfolder that cannot be listed"
if [[ "$(id -u)" -eq 0 ]]; then
    echo "  SKIP: running as root, every folder can be listed"
else
    DATA="$SANDBOX/data"
    mkdir -p "$DATA/locked" "$DATA/ok"
    chmod 000 "$DATA/locked"
    ln -s "$DATA" "$LF/clones"
    run "$WS" path
    check "path: the subfolder is skipped with a warning, the folder accepted" \
        "$([[ $RC -eq 0 && "$OUT" == *"warning: skipped"* && "$OUT" == *"$DATA/locked"* && "$(tail -n 1 <<< "$OUT")" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
    run "$WS" add topic example-topic
    check "add: the subfolder is skipped, the entry written" "$([[ $RC -eq 0 && -f "$LF/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
    ln -s "$DATA/locked" "$LF/locked-link"
    run "$WS" path
    check "a link to a folder that cannot be listed: skipped with a warning, accepted" "$([[ $RC -eq 0 && "$(tail -n 1 <<< "$OUT")" == "$LF" ]]; echo $?)" "rc=$RC out=$OUT"
    rm "$LF/locked-link"
    ln -s "$WS/.agent" "$DATA/ok/into-ws"
    run "$WS" path
    check "a chain past the skipped subfolder into the workspace: still refused" "$([[ $RC -eq 2 && "$OUT" == *"$DATA/ok/into-ws (reached through a linked folder)"* ]]; echo $?)" "rc=$RC out=$OUT"
    rm "$DATA/ok/into-ws" "$LF/clones"
    mkdir -p "$LF/mine"
    chmod 000 "$LF/mine"
    run "$WS" path
    check "a folder in the private folder that cannot be listed: path refused, exit 2" "$([[ $RC -eq 2 && "$OUT" == *"cannot list $LF, or a folder in it"* ]]; echo $?)" "rc=$RC out=$OUT"
    chmod 700 "$LF/mine" "$DATA/locked"
    rm -rf "$DATA"
fi
rm -rf "$LF"
# The private folder is itself a symbolic link to a folder elsewhere: the
# links inside it are still checked.
LF_REAL="$SANDBOX/linkfolder-real"
mkdir -p "$LF_REAL"
ln -s "$LF_REAL" "$LF"
ln -s "$WS/.agent" "$LF_REAL/clones"
run "$WS" path
check "a private folder that is a symbolic link: a link inside it into the workspace, path refused" "$([[ $RC -eq 2 && "$OUT" == *"symbolic link clones points to"* ]]; echo $?)" "rc=$RC out=$OUT"
run "$WS" add topic example-topic
check "a private folder that is a symbolic link: add refused, nothing written" "$([[ $RC -eq 2 && ! -e "$LF_REAL/private_list" ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$LF" "$LF_REAL/clones"
rmdir "$LF_REAL"
rm -f "$SETTINGS"

echo "TEST: scan: read-only, every root's list, line numbers only"
SCAN_HOME="$SANDBOX/scanhome"
mkdir -p "$SCAN_HOME"
before="$(find "$SCAN_HOME" "$WS" -path "$WS/.git" -prune -o -print | sort)"
RC=0; OUT="$(cd "$WS" && printf 'a\nexample-source\n' | HOME="$SCAN_HOME" bash "$PF" scan 2>&1)" || RC=$?
check "no list: passes" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
check "no list: nothing created" "$([[ "$(find "$SCAN_HOME" "$WS" -path "$WS/.git" -prune -o -print | sort)" == "$before" ]]; echo $?)"
# The source is private to the project 'demo'; the scan runs from the workspace.
mkdir -p "$SCAN_HOME/.local/share/agent_workspace/private/demo"
printf '# a comment\nsource example-source\ntopic example-topic\nnonsense-line example-hidden\n' \
    > "$SCAN_HOME/.local/share/agent_workspace/private/demo/private_list"
text=$'first line\nsecond line\nwe compared example-source today\nexample-topic is only a topic\nEXAMPLE-SOURCE again\nexample-sourceful is another word'
RC=0; ERR="$SANDBOX/scan.err"
OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>"$ERR")" || RC=$?
check "a project's source is caught from the workspace: exit 1" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC out=$OUT"
check "names lines 3 and 5" "$([[ "$OUT" == *"line 3"* && "$OUT" == *"line 5"* ]]; echo $?)" "$OUT"
check "a topic is not matched (line 4), nor a longer word (line 6)" "$([[ "$OUT" != *"line 4"* && "$OUT" != *"line 6"* ]]; echo $?)" "$OUT"
ALL="$OUT$(cat "$ERR")"
check "never prints an entry, even from a bad list line" "$([[ "$ALL" != *example-source* && "$ALL" != *EXAMPLE* && "$ALL" != *example-hidden* ]]; echo $?)" "$ALL"
check "a bad list line is warned about by number, on stderr" "$([[ "$(cat "$ERR")" == *"line 4 is not"* ]]; echo $?)" "$(cat "$ERR")"
printf 'public example-shown\n' >> "$SCAN_HOME/.local/share/agent_workspace/private/demo/private_list"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "about example-shown" 2>/dev/null)" || RC=$?
check "a public entry is not matched by scan" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$SANDBOX/unrelated" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>/dev/null)" || RC=$?
check "scan needs no session root" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< $'clean\ntext' 2>/dev/null)" || RC=$?
check "clean text passes" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
mkdir -p "$SCAN_HOME/.local/share/agent_workspace/private/workspace"
printf 'source example.dotted\n' > "$SCAN_HOME/.local/share/agent_workspace/private/workspace/private_list"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< $'exampleXdotted\nsee inspiration_example.dotted_digest.md\nexample.dottedness' 2>/dev/null)" || RC=$?
check "the workspace's list is read too; '.' in a name is literal; '_' is a boundary" "$([[ $RC -eq 1 && "$OUT" == "line 2" ]]; echo $?)" "rc=$RC out=$OUT"
printf 'not a registry line\n' >> "$WS/.agent/projects.local"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>&1)" || RC=$?
check "a registry with errors fails the scan closed (exit 2), its errors shown" "$([[ $RC -eq 2 && "$OUT" == *"has errors"* && "$OUT" == *"projects.local:3"* && "$OUT" == *"not checked"* ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "clean text" 2>&1)" || RC=$?
check "a registry with errors fails even clean text (no silent pass)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
sed -i '/^not a registry line$/d' "$WS/.agent/projects.local"
printf 'private_folder=relative\n' > "$WS/.agent/projects.d/demo"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>&1)" || RC=$?
check "an unreadable setting fails the scan closed (exit 2)" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the setting of 'demo'"* ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$WS/.agent/projects.d/demo"

echo "TEST: an unreadable workspace settings file fails closed (exit 2), never the default"
if [[ "$(id -u)" -eq 0 ]]; then
    echo "  SKIP: running as root, an unreadable file is still read"
else
    set_ws "$SANDBOX/configured"
    chmod 000 "$SETTINGS"
    RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>&1)" || RC=$?
    check "scan: an unreadable settings.local exits 2" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the setting of the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
    run "$WS" path
    check "path: an unreadable settings.local exits 2, no default folder" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the setting of the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
    chmod 600 "$SETTINGS"
fi
rm -f "$SETTINGS"; mkdir "$SETTINGS"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "$text" 2>&1)" || RC=$?
check "scan: a settings.local that is a folder exits 2" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the setting of the workspace"* ]]; echo $?)" "rc=$RC out=$OUT"
rmdir "$SETTINGS"

echo "TEST: scan fails closed when grep or its pattern builder errors"
SHIM="$SANDBOX/shim"
mkdir -p "$SHIM"
REAL_GREP="$(command -v grep)"; REAL_SED="$(command -v sed)"
# Each shim fails only on the scan's own call and runs the real tool
# otherwise.
cat > "$SHIM/grep" <<SH
#!/bin/bash
if [[ "\$*" == "-a -n -i -E -f "* ]]; then
    [[ -n "\${GREP_LOG:-}" ]] && { printf 'argv: %s\\n' "\$*"; printf 'mode: %s\\n' "\$(stat -c %a "\$6")"; } >> "\$GREP_LOG"
    [[ -n "\${FAIL_GREP:-}" ]] && exit 2
fi
exec "$REAL_GREP" "\$@"
SH
cat > "$SHIM/sed" <<SH
#!/bin/bash
[[ "\$*" == *'(^|[^[:alnum:]])('* && -n "\${FAIL_SED:-}" ]] && exit 4
exec "$REAL_SED" "\$@"
SH
chmod +x "$SHIM/grep" "$SHIM/sed"
RC=0; OUT="$(cd "$WS" && FAIL_GREP=1 PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "a grep error is exit 2, not clean" "$([[ $RC -eq 2 && "$OUT" == *"grep failed"* ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && FAIL_SED=1 PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "a pattern builder error is exit 2, not clean" "$([[ $RC -eq 2 && "$OUT" == *"cannot build the patterns"* ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$WS" && PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "about example-source" 2>/dev/null)" || RC=$?
check "through the shims with no failure: still a match" "$([[ $RC -eq 1 && "$OUT" == "line 1" ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: the patterns reach grep by a private file, never its command line"
GREP_LOG="$SANDBOX/grep.log"; PAT_TMP="$SANDBOX/pattmp"
rm -f "$GREP_LOG"; mkdir -p "$PAT_TMP"
RC=0; OUT="$(cd "$WS" && GREP_LOG="$GREP_LOG" TMPDIR="$PAT_TMP" PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "about example-source" 2>/dev/null)" || RC=$?
check "scan through the logging shim: still a match" "$([[ $RC -eq 1 && "$OUT" == "line 1" ]]; echo $?)" "rc=$RC out=$OUT"
check "grep was given a pattern file (-f)" "$(grep -q '^argv: -a -n -i -E -f ' "$GREP_LOG"; echo $?)" "$(cat "$GREP_LOG" 2>/dev/null)"
check "no private name in grep's argument list" "$(! grep -qiE 'example-source|example.dotted' "$GREP_LOG"; echo $?)" "$(cat "$GREP_LOG")"
check "the pattern file is mode 600" "$(grep -qx 'mode: 600' "$GREP_LOG"; echo $?)" "$(cat "$GREP_LOG")"
check "the pattern file is removed after a match" "$([[ -z "$(ls -A "$PAT_TMP")" ]]; echo $?)" "$(ls -A "$PAT_TMP")"
RC=0; OUT="$(cd "$WS" && TMPDIR="$PAT_TMP" HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "the pattern file is removed after a clean pass" "$([[ $RC -eq 0 && -z "$(ls -A "$PAT_TMP")" ]]; echo $?)" "rc=$RC $(ls -A "$PAT_TMP")"
RC=0; OUT="$(cd "$WS" && FAIL_GREP=1 TMPDIR="$PAT_TMP" PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "the pattern file is removed on a grep error too" "$([[ $RC -eq 2 && -z "$(ls -A "$PAT_TMP")" ]]; echo $?)" "rc=$RC $(ls -A "$PAT_TMP")"
RC=0; OUT="$(cd "$WS" && FAIL_SED=1 TMPDIR="$PAT_TMP" PATH="$SHIM:$PATH" HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "the pattern file is removed on a pattern builder error too" "$([[ $RC -eq 2 && -z "$(ls -A "$PAT_TMP")" ]]; echo $?)" "rc=$RC $(ls -A "$PAT_TMP")"

echo "TEST: a list that exists but cannot be read: is-private and scan exit 2, never pass"
UNR_LIST="$SCAN_HOME/.local/share/agent_workspace/private/demo/private_list"
printf 'source example-source\n' > "$UNR_LIST"
rm -f "$SETTINGS"
if [[ "$(id -u)" -eq 0 ]]; then
    echo "  SKIP: running as root, an unreadable file is still read"
else
    chmod 000 "$UNR_LIST"
    RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
    check "scan: an unreadable list fails closed (exit 2)" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the private list"* ]]; echo $?)" "rc=$RC out=$OUT"
    RC=0; OUT="$(cd "$PROJ" && HOME="$SCAN_HOME" bash "$PF" is-private example-other 2>&1)" || RC=$?
    check "is-private: an unreadable list exits 2, not 1 (unlisted)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
    chmod 600 "$UNR_LIST"
    # The list's folder, or a parent of it, cannot be searched: the list
    # cannot even be tested for, which is never "no list".
    UNR_DIR="${UNR_LIST%/*}"
    for blocked in "$UNR_DIR" "${UNR_DIR%/*}"; do
        chmod a-x "$blocked"
        RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "example-source" 2>&1)" || RC=$?
        check "scan: ${blocked#"$SCAN_HOME"/} cannot be searched: exit 2, never a pass" "$([[ $RC -eq 2 && "$OUT" == *"cannot be searched"* ]]; echo $?)" "rc=$RC out=$OUT"
        RC=0; OUT="$(cd "$PROJ" && HOME="$SCAN_HOME" bash "$PF" is-private example-source 2>&1)" || RC=$?
        check "is-private: ${blocked#"$SCAN_HOME"/} cannot be searched: exit 2, not 1 (unlisted)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
        chmod u+x "$blocked"
    done
fi
mv "$UNR_LIST" "$UNR_LIST.bak" && mkdir "$UNR_LIST"
RC=0; OUT="$(cd "$WS" && HOME="$SCAN_HOME" bash "$PF" scan <<< "clean" 2>&1)" || RC=$?
check "scan: a list that is a folder fails closed (exit 2)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
rmdir "$UNR_LIST"
ln -s "$SANDBOX/missing-target" "$UNR_LIST"
RC=0; OUT="$(cd "$PROJ" && HOME="$SCAN_HOME" bash "$PF" is-private example-source 2>&1)" || RC=$?
check "is-private: a dangling list link exits 2" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$UNR_LIST"; mv "$UNR_LIST.bak" "$UNR_LIST"

echo ""
echo "test_private_folder: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
