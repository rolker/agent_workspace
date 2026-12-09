#!/usr/bin/env bash
# .agent/scripts/tests/test_check_private_sources.sh
# Tests for .agent/scripts/check_private_sources.sh (issue 729): the hook
# refuses a staged added line, a staged path and a commit message that name
# a private source, naming the file and line and never the entry; it
# passes with no list; --text checks a file (the PR body path of
# gh_create_pr.sh, whose own test covers the wrapper).
#
# Hermetic: a sandbox workspace with copies of the scripts and a sandbox
# HOME holding the private list, under one mktemp -d. Neutral names only.
#
# Run: bash .agent/scripts/tests/test_check_private_sources.sh

set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <0 pass> [detail]
    if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1${3:+ ($3)}"; fi
}

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

WS="$SANDBOX/ws"
mkdir -p "$WS/.agent/scripts"
for f in check_private_sources.sh private_folder.sh session_root.sh _project_registry.sh _settings.sh; do
    cp "$REAL_ROOT/.agent/scripts/$f" "$WS/.agent/scripts/"
done
gitq -C "$WS" init --quiet
gitq -C "$WS" add -A
gitq -C "$WS" commit --quiet -m sandbox
CHK="$WS/.agent/scripts/check_private_sources.sh"
H="$SANDBOX/home"
LISTDIR="$H/.local/share/agent_workspace/private/workspace"
mkdir -p "$LISTDIR"
printf 'source example-source\ntopic example-topic\n' > "$LISTDIR/private_list"

ALL_OUT=""  # every diagnostic of every run, checked for the entry at the end
run() {  # <args...>: in the sandbox workspace; sets OUT (stdout+stderr), RC
    RC=0
    OUT="$(cd "$WS" && HOME="$H" bash "$CHK" "$@" 2>&1)" || RC=$?
    ALL_OUT+="$OUT"$'\n'
}

echo "TEST: staged added lines"
printf 'one\ntwo\n' > "$WS/notes.md"
gitq -C "$WS" add notes.md
gitq -C "$WS" commit --quiet -m notes
printf 'one\ntwo\nthree about Example-Source\n++ b/looks like a header example-source\nfive\n' > "$WS/notes.md"
gitq -C "$WS" add notes.md
run notes.md
check "a staged line naming a private source: exit 1" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC out=$OUT"
check "names file and line 3" "$([[ "$OUT" == *"notes.md:3"* ]]; echo $?)" "$OUT"
check "a line starting with '++' is content, not a header (line 4)" "$([[ "$OUT" == *"notes.md:4"* ]]; echo $?)" "$OUT"
check "never prints the entry" "$([[ "$OUT" != *xample-*ource* ]]; echo $?)" "$OUT"
run
check "no file arguments: every staged file is read" "$([[ $RC -eq 1 && "$OUT" == *"notes.md:3"* ]]; echo $?)" "rc=$RC out=$OUT"
run other.md
check "files not given are not read" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard

echo "TEST: a topic and an unchanged line are not matched"
printf 'example-topic here\n' > "$WS/topic.md"
gitq -C "$WS" add topic.md
run topic.md
check "a topic passes (prose rule only)" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" commit --quiet -m topic
printf 'clean\n' > "$WS/deleted-line.md"
gitq -C "$WS" add deleted-line.md
run
check "clean staged text passes" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" commit --quiet -m clean

echo "TEST: a file name git quotes"
printf 'about example-source\n' > "$WS/tab"$'\t'"name.md"
gitq -C "$WS" add -A
run
check "a staged line in a quoted file name is still read" "$([[ $RC -eq 1 && "$OUT" == *"name.md:1"* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/tab"$'\t'"name.md"

echo "TEST: a staged path"
mkdir -p "$WS/digests"
printf 'clean\n' > "$WS/digests/example-source_digest.md"
gitq -C "$WS" add digests
run digests/example-source_digest.md
check "a path naming a private source: refused as 'staged file 1'" "$([[ $RC -eq 1 && "$OUT" == *"the path of staged file 1 "* ]]; echo $?)" "rc=$RC out=$OUT"
check "the path itself is not printed" "$([[ "$OUT" != *digests/* && "$OUT" != *xample-*ource* ]]; echo $?)" "$OUT"
printf 'clean\n' > "$WS/digests/a-clean.md"
printf 'one\nabout example-source\n' > "$WS/digests/example-source_digest.md"
printf 'x\nabout example-source\n' > "$WS/digests/plain.md"
gitq -C "$WS" add digests
run
check "a line in a file whose path names the source: by number, never the path" \
    "$([[ $RC -eq 1 && "$OUT" == *"staged file 2, line 2 "* && "$OUT" == *"the path of staged file 2 "* && "$OUT" != *xample-*ource* ]]; echo $?)" "rc=$RC out=$OUT"
check "a clean path is still printed with its line" "$([[ "$OUT" == *"digests/plain.md:2"* ]]; echo $?)" "$OUT"
gitq -C "$WS" reset --quiet --hard
rm -rf "$WS/digests"

echo "TEST: a staged path git quotes is still hidden (names from -z, never the quoted header)"
# A byte over 0x7f right before the name: git's header writes it as
# r\303\251<name>, where the escape's last digit touches the name.
QNAME="r"$'\303\251'"example-source.md"
printf 'about example-source\n' > "$WS/$QNAME"
TNAME="tab"$'\t'"example-source.md"
printf 'clean\n' > "$WS/$TNAME"
gitq -C "$WS" add -A
run
check "a non-ASCII byte next to the name: its line and path refused by number" \
    "$([[ $RC -eq 1 && "$OUT" == *"staged file 1, line 1 "* && "$OUT" == *"the path of staged file 1 "* ]]; echo $?)" "rc=$RC out=$OUT"
check "a tab next to the name: its path refused by number" \
    "$([[ "$OUT" == *"the path of staged file 2 "* ]]; echo $?)" "rc=$RC out=$OUT"
check "neither name is printed, raw or escaped" \
    "$([[ "$OUT" != *xample-*ource* && "$OUT" != *'\303'* && "$OUT" != *tab* ]]; echo $?)" "$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/$QNAME" "$WS/$TNAME"

echo "TEST: a file name with pathspec characters names that file only"
printf 'about example-source\n' > "$WS/star*.md"
printf 'clean\n' > "$WS/starry.md"
gitq -C "$WS" add -A
run
check "the line is placed in the file named '*'" "$([[ $RC -eq 1 && "$OUT" == *"star*.md:1"* && "$OUT" != *starry.md* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/star*.md" "$WS/starry.md"

echo "TEST: a renamed file: only its changed lines are read"
printf 'one\ntwo\nthree\nfour\nfive\n' > "$WS/before.md"
gitq -C "$WS" add before.md
gitq -C "$WS" commit --quiet -m before
gitq -C "$WS" mv before.md after.md
printf 'one\ntwo\nthree\nfour\nfive about example-source\n' > "$WS/after.md"
gitq -C "$WS" add after.md
run
check "the changed line of a renamed file: after.md:5" "$([[ $RC -eq 1 && "$OUT" == *"after.md:5"* && "$OUT" != *"after.md:1"* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard

echo "TEST: a failed git read fails the hook (exit 2), never passes"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"
REAL_GIT="$(command -v git)"
cat > "$FAKEBIN/git" <<FAKE
#!/usr/bin/env bash
for a in "\$@"; do [[ "\$a" == "\$FAIL_ON" ]] && exit 128; done
exec "$REAL_GIT" "\$@"
FAKE
chmod +x "$FAKEBIN/git"
printf 'about example-source\n' > "$WS/failing.md"
gitq -C "$WS" add failing.md
for flag in --name-status -U0; do
    RC=0
    OUT="$(cd "$WS" && HOME="$H" FAIL_ON="$flag" PATH="$FAKEBIN:$PATH" bash "$CHK" 2>&1)" || RC=$?
    ALL_OUT+="$OUT"$'\n'
    check "git diff --cached $flag fails: exit 2 with the reason" \
        "$([[ $RC -eq 2 && "$OUT" == *"git could not read"* ]]; echo $?)" "rc=$RC out=$OUT"
done
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/failing.md"

echo "TEST: a binary file: its content is not read (the documented limit), its path is"
printf 'a\0about example-source\n' > "$WS/blob.bin"
gitq -C "$WS" add blob.bin
run blob.bin
check "binary content naming the source: not seen (git diff shows no lines)" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/blob.bin"

echo "TEST: a staged symbolic link and a submodule are read from the index (no file names given, as the hook runs)"
ln -s elsewhere.md "$WS/example-source_link.md"
gitq -C "$WS" add example-source_link.md
run
check "a symbolic link named after a private source, staged alone: refused by its number" \
    "$([[ $RC -eq 1 && "$OUT" == *"the path of staged file 1 "* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/example-source_link.md"
ln -s ../example-source/notes.md "$WS/plain_link.md"
gitq -C "$WS" add plain_link.md
run
check "a symbolic link whose target text names a private source: refused at its line" \
    "$([[ $RC -eq 1 && "$OUT" == *"plain_link.md:1"* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
rm -f "$WS/plain_link.md"
gitq -C "$WS" update-index --add --cacheinfo "160000,$(git -C "$WS" rev-parse HEAD),vendor/example-source"
run
check "a submodule (gitlink) whose path names a private source: refused" \
    "$([[ $RC -eq 1 && "$OUT" == *"the path of staged file 1 "* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
# diff.ignoreSubmodules=all (or a .gitmodules `ignore = all`) hides a
# submodule from git diff; the hook asks for every submodule.
gitq -C "$WS" config diff.ignoreSubmodules all
gitq -C "$WS" update-index --add --cacheinfo "160000,$(git -C "$WS" rev-parse HEAD),vendor/example-source"
run
check "a submodule whose path names a private source, under diff.ignoreSubmodules=all: refused" \
    "$([[ $RC -eq 1 && "$OUT" == *"the path of staged file 1 "* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" reset --quiet --hard
gitq -C "$WS" config --unset diff.ignoreSubmodules

echo "TEST: a write to the scan buffer that fails (a full TMPDIR) fails the hook, never passes"
# A mktemp shim makes the hook's scan buffer a link to /dev/full, so each
# write to it fails. A read of /dev/full never ends, so the run is timed:
# a hook that wrote nothing and scanned anyway would never return.
FULLBIN="$SANDBOX/fullbin"
mkdir -p "$FULLBIN"
REAL_MKTEMP="$(command -v mktemp)"
cat > "$FULLBIN/mktemp" <<SHIM
#!/usr/bin/env bash
if [[ "\$*" == -d ]]; then
    d="\$("$REAL_MKTEMP" -d)" || exit 1
    ln -s /dev/full "\$d/text" && echo "\$d"
else
    exec "$REAL_MKTEMP" "\$@"
fi
SHIM
chmod +x "$FULLBIN/mktemp"
run_full() {  # sets OUT, RC
    RC=0
    OUT="$(cd "$WS" && HOME="$H" PATH="$FULLBIN:$PATH" timeout 30 bash "$CHK" 2>&1)" || RC=$?
    ALL_OUT+="$OUT"$'\n'
}
if [[ -w /dev/full ]] && command -v timeout >/dev/null 2>&1; then
    printf 'about example-source\n' > "$WS/full.md"
    gitq -C "$WS" add full.md
    run_full
    check "an added line that cannot be written: exit 2 with the reason" \
        "$([[ $RC -eq 2 && "$OUT" == *"could not write the text to check"* ]]; echo $?)" "rc=$RC out=${OUT:0:300}"
    gitq -C "$WS" reset --quiet --hard
    rm -f "$WS/full.md"
    printf '\000\001' > "$WS/example-source.bin"
    gitq -C "$WS" add example-source.bin
    run_full
    check "a staged path that cannot be written (a binary file, no added lines): exit 2" \
        "$([[ $RC -eq 2 && "$OUT" == *"could not write the text to check"* ]]; echo $?)" "rc=$RC out=${OUT:0:300}"
    gitq -C "$WS" reset --quiet --hard
    rm -f "$WS/example-source.bin"
else
    echo "  SKIP: no writable /dev/full or no timeout here, so the full-TMPDIR check did not run"
fi

echo "TEST: the commit message (commit-msg stage)"
MSG="$WS/.git/COMMIT_EDITMSG"
printf 'Add notes\n\nFrom the example-source survey\n# example-source in a comment line\n' > "$MSG"
run .git/COMMIT_EDITMSG
check "a message naming a private source: exit 1, line 3 named" "$([[ $RC -eq 1 && "$OUT" == *"commit message line 3"* ]]; echo $?)" "rc=$RC out=$OUT"
check "a '#' line is checked too (-m, -F and cleanup=verbatim keep it)" "$([[ "$OUT" == *"commit message line 4"* ]]; echo $?)" "$OUT"
check "never prints the entry" "$([[ "$OUT" != *example-source* ]]; echo $?)" "$OUT"
printf 'Add notes\n' > "$MSG"
run .git/COMMIT_EDITMSG
check "a clean message passes" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
printf 'Add notes\n# ------------------------ >8 ------------------------\n+example-source in the diff git commit -v shows\n' > "$MSG"
run .git/COMMIT_EDITMSG
check "the text below the scissors line is checked too" "$([[ $RC -eq 1 && "$OUT" == *"commit message line 3"* ]]; echo $?)" "rc=$RC out=$OUT"
printf 'Add notes\n# Please enter the commit message\n# ------------------------ >8 ------------------------\n' > "$MSG"
run .git/COMMIT_EDITMSG
check "clean '#' lines and a scissors line pass" "$([[ $RC -eq 0 ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$WS" worktree add --quiet "$SANDBOX/wt" -b feature/x >/dev/null 2>&1
WT_MSG="$(git -C "$SANDBOX/wt" rev-parse --path-format=absolute --git-dir)/COMMIT_EDITMSG"
printf 'about example-source\n' > "$WT_MSG"
RC=0; OUT="$(cd "$SANDBOX/wt" && HOME="$H" bash "$CHK" "$WT_MSG" 2>&1)" || RC=$?
check "a linked worktree's message file is read as a message" "$([[ $RC -eq 1 && "$OUT" == *"commit message line 1"* ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: --text (the pull request path)"
printf 'title\nbody with example-source\n' > "$SANDBOX/pr.txt"
run --text "$SANDBOX/pr.txt" "the pull request"
check "--text: refused, label and line named" "$([[ $RC -eq 1 && "$OUT" == *"the pull request line 2"* && "$OUT" != *example-source* ]]; echo $?)" "rc=$RC out=$OUT"
run --text "$SANDBOX/missing.txt"
check "--text with an unreadable file: exit 2" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC"

echo "TEST: an unreadable list fails the hook (exit 2), never passes"
if [[ "$(id -u)" -ne 0 ]]; then
    chmod 000 "$LISTDIR/private_list"
    printf 'clean\n' > "$SANDBOX/clean.txt"
    run --text "$SANDBOX/clean.txt" "the pull request"
    check "an unreadable list: exit 2 with the reason" "$([[ $RC -eq 2 && "$OUT" == *"cannot read the private list"* ]]; echo $?)" "rc=$RC out=$OUT"
    chmod 600 "$LISTDIR/private_list"
else
    echo "  SKIP: running as root"
fi

echo "TEST: a registry with errors fails the hook (exit 2), shown, never a silent pass"
printf 'not a registry line\n' > "$WS/.agent/projects.local"
printf 'clean\n' > "$SANDBOX/clean.txt"
run --text "$SANDBOX/clean.txt" "the pull request"
check "a registry with errors: exit 2, the reason on stderr" "$([[ $RC -eq 2 && "$OUT" == *"has errors"* && "$OUT" == *"not checked"* ]]; echo $?)" "rc=$RC out=$OUT"
rm -f "$WS/.agent/projects.local"

echo "TEST: research and inspiration-tracker's check in a project's repository (issue 728)"
# No hook runs there: the skills stage their files, then run the script
# with no file names (every staged file: git commit commits the whole
# index) and --text on the commit message, from the project's worktree.
PROJ="$SANDBOX/projhome"
gitq init --quiet "$PROJ"
gitq -C "$PROJ" commit --quiet --allow-empty -m init
mkdir -p "$PROJ/.agents/workspace-context"
printf '# Research Digest\n\n## A topic\n\nSee example-source for it.\n' > "$PROJ/.agents/workspace-context/research_digest.md"
gitq -C "$PROJ" add .agents/workspace-context/research_digest.md
RC=0; OUT="$(cd "$PROJ" && HOME="$H" bash "$CHK" .agents/workspace-context/research_digest.md 2>&1)" || RC=$?
ALL_OUT+="$OUT"$'\n'
check "a staged digest naming a private source in a project repository: exit 1" "$([[ $RC -eq 1 && "$OUT" == *"research_digest.md:5"* ]]; echo $?)" "rc=$RC out=$OUT"
printf '# Research Digest\n\n## A topic\n\nGeneric text.\n' > "$PROJ/.agents/workspace-context/research_digest.md"
gitq -C "$PROJ" add .agents/workspace-context/research_digest.md
RC=0; OUT="$(cd "$PROJ" && HOME="$H" bash "$CHK" 2>&1)" || RC=$?
check "a clean staged digest passes (no file names)" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
# A leftover staged in a resumed worktree, beside the clean digest: the
# skills' no-file-names run reads it too.
printf 'notes on example-source\n' > "$PROJ/leftover.md"
gitq -C "$PROJ" add leftover.md
RC=0; OUT="$(cd "$PROJ" && HOME="$H" bash "$CHK" 2>&1)" || RC=$?
ALL_OUT+="$OUT"$'\n'
check "a staged leftover naming a private source: exit 1 with no file names" "$([[ $RC -eq 1 && "$OUT" == *"leftover.md:1"* ]]; echo $?)" "rc=$RC out=$OUT"
gitq -C "$PROJ" rm --cached --quiet leftover.md
rm -f "$PROJ/leftover.md"
printf 'research: about example-source\n' > "$SANDBOX/msg728"
RC=0; OUT="$(cd "$PROJ" && HOME="$H" bash "$CHK" --text "$SANDBOX/msg728" "commit message" 2>&1)" || RC=$?
ALL_OUT+="$OUT"$'\n'
check "a commit message naming it: exit 1, as 'commit message line 1'" "$([[ $RC -eq 1 && "$OUT" == *"commit message line 1"* ]]; echo $?)" "rc=$RC out=$OUT"
printf 'research: a topic\n' > "$SANDBOX/msg728"
RC=0; OUT="$(cd "$PROJ" && HOME="$H" bash "$CHK" --text "$SANDBOX/msg728" "commit message" 2>&1)" || RC=$?
check "a clean commit message passes" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"

echo "TEST: no list passes, and creates nothing"
rm -rf "$H/.local"
before="$(find "$H" | sort)"
printf 'example-source\n' > "$WS/n.md"
gitq -C "$WS" add n.md
run n.md
check "no list on this machine: passes" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
check "nothing created under HOME" "$([[ "$(find "$H" | sort)" == "$before" ]]; echo $?)"

echo "TEST: no diagnostic of any run above names the entry"
check "the entry never appears in any output" "$([[ "${ALL_OUT,,}" != *example-source* ]]; echo $?)" "$ALL_OUT"

echo ""
echo "test_check_private_sources: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
