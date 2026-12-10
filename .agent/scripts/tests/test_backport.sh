#!/usr/bin/env bash
# .agent/scripts/tests/test_backport.sh
# The backport kind of work (issue 520, part 2b): backport.sh carries a
# merged fix of an issue to a second branch of the same repository, in its
# own worktree, with its own records folder, and the loop routes it.
#
# Synthetic and offline: a sandbox workspace (rs_make) whose origin is
# git@github.com:acme/ws.git, served from a local bare repository through
# a GIT_SSH_COMMAND stub, so the origin names a GitHub repository; a stub
# `gh` answers `pr view` from fixture files and `issue view` with a title.
# origin's default branch is rolling, which carries issue 12's merged pull
# request #40 (records-only, mixed and code commits, merged by --merge);
# jazzy, humble and ros/jazzy are second branches with no records.
#
# Run: bash .agent/scripts/tests/test_backport.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_records_sandbox.sh
source "$SCRIPT_DIR/_records_sandbox.sh"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <condition-exit-status> [detail]
    if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1${3:+ ($3)}"; fi
}

SANDBOX="$(mktemp -d -p "$RS_ROOT")"
unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT GH_REPO
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[init]\n\tdefaultBranch = main\n[user]\n\tname = t\n\temail = t@t\n' > "$GIT_CONFIG_GLOBAL"
export AGENT_NAME="Test Agent" AGENT_EMAIL="t@example.com" AGENT_MODEL="test-model"
export HOME="$SANDBOX/home" GIT_EDITOR=true
mkdir -p "$HOME"

STUB="$SANDBOX/stubbin"
REM="$SANDBOX/remotes/github.com"
FIX="$SANDBOX/fix"
mkdir -p "$STUB" "$REM/acme" "$FIX"
printf '#!/usr/bin/env bash\ncd "%s" && eval "exec ${@: -1}"\n' "$REM" > "$STUB/fakessh"
export GIT_SSH_COMMAND="$STUB/fakessh"
cat > "$STUB/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
    "pr view")
        num="$3"; shift 3; repo=""
        while [ $# -gt 0 ]; do case "$1" in -R|--repo) repo="$2"; shift 2 ;; *) shift ;; esac; done
        f="$GH_FIX/pr_$(printf '%s' "$repo" | tr '/' '_')_${num}.json"
        [ -f "$f" ] || { echo "GraphQL: Could not resolve to a PullRequest with the number of '$num'." >&2; exit 1; }
        cat "$f"; exit 0 ;;
    "issue view")
        if [[ " $* " == *" --jq "* ]]; then echo "Fix the thing"; else echo '{"title":"Fix the thing","state":"CLOSED"}'; fi
        exit 0 ;;
esac
exit 1
EOF
printf '#!/usr/bin/env bash\nexit 1\n' > "$STUB/git-bug"
chmod +x "$STUB/"*
export PATH="$STUB:$PATH" GH_FIX="$FIX"

WS="$(rs_make "$SANDBOX/ws")"
S="$WS/.agent/scripts"
BARE="$REM/acme/ws.git"
git init -q --bare -b main "$BARE"
git -C "$WS" remote add origin git@github.com:acme/ws.git

# --- origin's history, built in a scratch clone -------------------------
SC="$SANDBOX/scratch"
git clone -q git@github.com:acme/ws.git "$SC" 2>/dev/null
g() { git -C "$SC" "$@" >/dev/null 2>&1; }
commit() {  # <message> -- commit everything staged and unstaged
    g add -A
    g commit -q -m "$1"
}
REC=".agent/work-plans/issue-12"
progress_head() {
    printf -- '---\nissue: 12\n---\n\n# Issue #12 — Fix the thing\n\n'
}
entry() {  # <type> [extra field lines...]
    local t="$1"; shift
    printf '## %s\n**Status**: complete\n**When**: 2026-11-10 10:00 -05:00\n**By**: t (m)\n' "$t"
    local l
    for l in "$@"; do printf '%s\n' "$l"; done
}
printf 'l1\nl2\nl3\nl4\n' > "$SC/app.txt"
printf 'o\n' > "$SC/other.txt"
commit "base"
g push -q origin main
# #43, an early part of issue 12, merged into main before the second
# branches were cut: already in jazzy.
g checkout -q -b feature/issue-12-early
printf 'early\n' > "$SC/early.txt"; commit "early part"
g checkout -q main
g merge -q --no-ff -m "Merge pull request #43 from acme/feature/issue-12-early" feature/issue-12-early
M43="$(git -C "$SC" rev-parse HEAD)"
g push -q origin main
for b in jazzy humble ros/jazzy oldbase; do g branch "$b" main; done
g checkout -q jazzy; printf 'o-jazzy\n' > "$SC/other.txt"; commit "jazzy: its own change"
g checkout -q humble; sed -i 's/^l3$/humble3/' "$SC/app.txt"; commit "humble: a line #40 also changes"
g checkout -q main
g branch rolling main
# #40, issue 12's fix, merged into rolling by --merge.
g checkout -q -b feature/issue-12 rolling
sed -i 's/^l1$/fix1/' "$SC/app.txt"; commit "code: fix line 1"
C1="$(git -C "$SC" rev-parse HEAD)"
mkdir -p "$SC/$REC"
{ progress_head; entry 'Plan Authored' '**Plan**: `p` at `abc1234`'; } > "$SC/$REC/progress.md"
commit "progress: plan authored for #12"
C2="$(git -C "$SC" rev-parse HEAD)"
sed -i 's/^l3$/fix3/' "$SC/app.txt"
{ echo; entry 'Implementation' '**Branch**: feature/issue-12 at `abc1234`'; } >> "$SC/$REC/progress.md"
commit "mixed: fix line 3 and record it"
C3="$(git -C "$SC" rev-parse HEAD)"
printf 'new\n' > "$SC/new.txt"; commit "code: add new.txt"
C4="$(git -C "$SC" rev-parse HEAD)"
g checkout -q rolling
g merge -q --no-ff -m "Merge pull request #40 from acme/feature/issue-12" feature/issue-12
M40="$(git -C "$SC" rev-parse HEAD)"
# #41, squash-merged.
g checkout -q -b feature/issue-12-sq rolling
printf 'sq\n' > "$SC/sq.txt"; commit "squash part"
g checkout -q rolling
g merge -q --squash feature/issue-12-sq
g commit -q -m "Squashed part (#41)"
S41="$(git -C "$SC" rev-parse HEAD)"
# #44, another part of issue 12, merged by --merge.
g checkout -q -b feature/issue-12-more rolling
printf 'more\n' > "$SC/more.txt"; commit "code: more"
g checkout -q rolling
g merge -q --no-ff -m "Merge pull request #44 from acme/feature/issue-12-more" feature/issue-12-more
M44="$(git -C "$SC" rev-parse HEAD)"
g push -q origin rolling jazzy humble ros/jazzy oldbase
git -C "$BARE" symbolic-ref HEAD refs/heads/rolling
git -C "$WS" fetch -q origin 2>/dev/null
git -C "$WS" remote set-head origin -a >/dev/null 2>&1

prjson() {  # <n> <state> <merge oid> <base> <head>
    printf '{"number":%s,"state":"%s","mergeCommit":%s,"baseRefName":"%s","headRefName":"%s","title":"Fix part %s","url":"https://github.com/acme/ws/pull/%s"}\n' \
        "$1" "$2" "$([[ -n "$3" ]] && printf '{"oid":"%s"}' "$3" || echo null)" "$4" "$5" "$1" "$1" > "$FIX/pr_acme_ws_$1.json"
}
prjson 40 MERGED "$M40" rolling feature/issue-12
prjson 41 MERGED "$S41" rolling feature/issue-12-sq
prjson 43 MERGED "$M43" main feature/issue-12-early
prjson 44 MERGED "$M44" rolling feature/issue-12-more
prjson 45 OPEN "" rolling feature/issue-12-open
prjson 46 MERGED "$M44" rolling feature/issue-99

bp() {  # <args...> -- backport.sh from the session root; sets OUT, RC
    OUT="$(cd "$WS" && "$S/backport.sh" "$@" 2>&1)"; RC=$?
}
dp() {  # <args...> -- dispatch_phase.sh from the session root; stdout+stderr, rc= last
    local out rc
    out=$(cd "$WS" && "$S/dispatch_phase.sh" "$@" 2>&1); rc=$?
    printf '%s\nrc=%s\n' "$out" "$rc"
}
WTB="$WS/worktrees/workspace"
BPJ="$WTB/issue-ws-12-backport-jazzy"
BPF=".agent/work-plans/issue-12/backport-jazzy/progress.md"
ptypes() {  # <progress file> -- the entry types, one per line
    python3 "$S/progress_read.py" "$1" | jq -r '.entries[].type'
}
pfield() {  # <progress file> <field> -- the newest entry's field
    python3 "$S/progress_read.py" "$1" | jq -r --arg k "$2" '.entries[-1].fields[$k] // ""'
}

# ---------------------------------------------------------------- slug
echo "TEST: the directory and the records folder take one slug"
# shellcheck source=/dev/null
(
    source "$S/_worktree_helpers.sh"
    source "$S/_resolve_work_plans_dir.sh"
    ok=0
    for b in jazzy Jazzy ros/jazzy ROS/Humble release/v1.2 a/b/c; do
        sub="$(records_backport_sub 12 "feature/issue-12-backport-$b")"
        [[ "$sub" == "/backport-$(wt_backport_slug "$b")" ]] || { echo "  slug mismatch for $b: $sub" >&2; ok=1; }
        [[ "$(wt_branch_backport_base "feature/issue-12-backport-$b")" == "$b" ]] || { echo "  base not read back for $b" >&2; ok=1; }
    done
    exit "$ok"
)
check "wt_backport_slug and records_backport_sub agree; the base reads back from the branch" $?

# ---------------------------------------------------------------- refusals
echo "TEST: sources that are not backported"
before_branches="$(git -C "$WS" for-each-ref --format='%(refname)' refs/heads | sort)"
bp --issue 12 --pr 41 --base jazzy --type workspace --no-push
check "a squash-merged source is refused (one parent), nothing made" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"not merged by --merge"* && ! -d "$BPJ" ]]; echo $?)" "$OUT"
bp --issue 12 --pr 43 --base jazzy --type workspace --no-push
check "a source already in the base is refused" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"already in origin/jazzy"* && ! -d "$BPJ" ]]; echo $?)" "$OUT"
bp --issue 12 --pr 45 --base jazzy --type workspace --no-push
check "an open (unmerged) pull request is refused" "$([[ "$RC" -eq 1 && "$OUT" == *"not merged"* ]]; echo $?)" "$OUT"
bp --issue 12 --pr 46 --base jazzy --type workspace --no-push
check "another issue's pull request is refused" "$([[ "$RC" -eq 1 && "$OUT" == *"is not issue #12's"* ]]; echo $?)" "$OUT"
bp --issue 12 --pr 47 --base jazzy --type workspace --no-push
check "a pull request gh cannot read stops (exit 4)" "$([[ "$RC" -eq 4 ]]; echo $?)" "$OUT"
bp --issue 12 --pr 40 --base rolling --type workspace --no-push
check "the source's own base is refused" "$([[ "$RC" -eq 1 && "$OUT" == *"merged into rolling itself"* ]]; echo $?)" "$OUT"
check "no refusal made a branch" \
    "$([[ "$(git -C "$WS" for-each-ref --format='%(refname)' refs/heads | sort)" == "$before_branches" ]]; echo $?)"

# ------------------------------------------------------- a clean backport
echo "TEST: a clean backport of #40 to jazzy"
bp --issue 12 --pr 40 --base jazzy --type workspace --no-push
check "backport.sh completes (exit 0)" "$([[ "$RC" -eq 0 ]]; echo $?)" "$OUT"
check "its worktree is <ordinary name>-backport-<slug>, on feature/issue-12-backport-jazzy" \
    "$([[ -d "$BPJ" && "$(git -C "$BPJ" branch --show-current)" == feature/issue-12-backport-jazzy ]]; echo $?)"
JZ="$(git -C "$BARE" rev-parse jazzy)"
check "the branch starts from origin/jazzy" "$(git -C "$BPJ" merge-base --is-ancestor "$JZ" HEAD; echo $?)"
check "the code of #40 is carried (lines 1 and 3, new.txt), jazzy's own change kept" \
    "$([[ "$(cat "$BPJ/app.txt")" == $'fix1\nl2\nfix3\nl4' && -f "$BPJ/new.txt" && "$(cat "$BPJ/other.txt")" == o-jazzy ]]; echo $?)" \
    "$(cat "$BPJ/app.txt" 2>/dev/null)"
check "the source's records folder is not carried: no issue-12/progress.md on the branch" \
    "$([[ -z "$(git -C "$BPJ" ls-tree -r --name-only HEAD -- "$REC/progress.md")" ]]; echo $?)"
check "the backport's records are in issue-12/backport-jazzy/progress.md" \
    "$([[ -n "$(git -C "$BPJ" ls-tree -r --name-only HEAD -- "$BPF")" ]]; echo $?)"
picks="$(git -C "$BPJ" log --format=%B "$JZ..HEAD" | grep -c '^(cherry picked from commit ')"
check "three picks (the records-only commit skipped), each with its cherry-picked-from line" \
    "$([[ "$picks" -eq 3 ]]; echo $?)" "$picks"
check "the mixed pick names its source commit" \
    "$(git -C "$BPJ" log --format=%B "$JZ..HEAD" | grep -qx "(cherry picked from commit $C3)"; echo $?)"
check "no pick changes the records folder" \
    "$([[ -z "$(git -C "$BPJ" diff --name-only "$JZ" HEAD -- "$REC" | grep -v '/backport-jazzy/')" ]]; echo $?)"
P="$BPJ/$BPF"
check "the entry: a complete ## Backport" "$([[ "$(ptypes "$P")" == "Backport" && "$(pfield "$P" Source-PR)" == "#40" ]]; echo $?)" "$(cat "$P")"
check "its Base names origin/jazzy and the commit used" "$([[ "$(pfield "$P" Base)" == "origin/jazzy at $JZ" ]]; echo $?)"
check "its Read-from names origin/rolling" "$([[ "$(pfield "$P" Read-from)" == "origin/rolling at "* ]]; echo $?)" "$(pfield "$P" Read-from)"
sc="$(pfield "$P" Source-Commits)"
check "its Source-Commits list the three code commits with patch-ids, not the records-only one" \
    "$([[ "$sc" == *"$C1 (patch-id "* && "$sc" == *"$C3 (patch-id "* && "$sc" == *"$C4 (patch-id "* && "$sc" != *"$C2"* ]]; echo $?)" "$sc"
check "its correlation line is the branch" \
    "$(python3 "$S/progress_read.py" "$P" | jq -e '.entries[-1].correlation.branch == "feature/issue-12-backport-jazzy"' >/dev/null; echo $?)"
check "no Hand-Resolved field for clean picks" "$([[ -z "$(pfield "$P" Hand-Resolved)" ]]; echo $?)"
check "the route makes no feature/issue-12 branch or ordinary worktree" \
    "$([[ -z "$(git -C "$WS" for-each-ref refs/heads/feature/issue-12)" && ! -d "$WTB/issue-ws-12" ]]; echo $?)"
check "nothing pushed with --no-push" "$([[ -z "$(git -C "$BARE" for-each-ref refs/heads/feature/issue-12-backport-jazzy)" ]]; echo $?)"

# ------------------------------------------------------- lookups and next
echo "TEST: the backport worktree beside the ordinary one"
(cd "$WS" && "$S/worktree_create.sh" --issue 12 --type workspace) >"$SANDBOX/create.log" 2>&1
ORD="$WTB/issue-ws-12"
check "setup: the ordinary worktree of issue 12" "$([[ -d "$ORD" ]]; echo $?)" "$(tail -5 "$SANDBOX/create.log")"
out=$(dp where --issue 12)
check "where without --backport: the ordinary worktree" "$([[ "$out" == "$ORD"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp where --issue 12 --backport jazzy)
check "where --backport jazzy: the backport worktree" "$([[ "$out" == "$BPJ"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp where --issue 12 --backport humble)
check "where --backport humble before any: none" "$([[ "$out" == *"no workspace backport worktree found for issue #12 and base humble"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr none --backport jazzy)
check "next --backport jazzy --pr none: publish" "$([[ "$out" == "action=publish"* ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr draft --backport jazzy)
check "next --backport jazzy --pr draft: publish" "$([[ "$out" == "action=publish"* ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr open --backport jazzy)
check "next --backport jazzy --pr open: checkpoint:merge (CI is its check)" "$([[ "$out" == "action=checkpoint:merge"* ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr merged --backport jazzy)
check "next --pr merged: done" "$([[ "$out" == "action=done"* ]]; echo $?)" "$out"
out=$(dp --check-exit --issue 12 --skill backport --before 0 --backport jazzy)
check "check-exit --backport --skill backport counts the backport folder's entry" "$([[ "$out" == "status=OK"* ]]; echo $?)" "$out"
out=$(dp --check-exit --issue 12 --skill backport --before 0)
check "the same check-exit without --backport reads the ordinary worktree: no Backport there" "$([[ "$out" == "status=MISSING"* ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr open)
check "next without --backport reads the ordinary worktree's timeline, never the Backport entry" \
    "$([[ "$out" != "action=checkpoint:merge"* && "$out" == *"rc=0" ]]; echo $?)" "$out"
out=$(cd "$WS" && "$S/worktree_enter.sh" --issue 12 --type workspace --print-path 2>&1)
check "worktree_enter --issue 12: the ordinary worktree" "$([[ "$out" == "$ORD" ]]; echo $?)" "$out"
out=$(cd "$WS" && "$S/worktree_enter.sh" --issue 12 --type workspace --backport jazzy --print-path 2>&1)
check "worktree_enter --backport jazzy: the backport worktree" "$([[ "$out" == "$BPJ" ]]; echo $?)" "$out"
out=$(cd "$BPJ" && "$S/worktree_enter.sh" --issue 12 --type workspace --backport jazzy --print-path 2>&1)
check "worktree_enter --backport from inside it" "$([[ "$out" == "$BPJ" ]]; echo $?)" "$out"
out=$(cd "$WS" && "$S/worktree_list.sh" 2>&1)
check "worktree_list shows the backport as issue 12, backport jazzy" "$([[ "$out" == *"Issue #12 (backport jazzy)"* ]]; echo $?)" "$(grep -n 'Issue #12' <<< "$out")"
out=$(cd "$WS" && "$S/records_file.sh" 12 progress "$BPJ" 2>&1)
check "records_file.sh in the backport worktree names its backport folder" "$([[ "$out" == "$BPJ/$BPF" ]]; echo $?)" "$out"

echo "TEST: a second backport of the same source"
bp --issue 12 --pr 40 --base jazzy --type workspace --no-push
check "the branch exists (complete, not resumable): refused, nothing written" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"exists in"* && "$(ptypes "$P" | wc -l)" -eq 1 ]]; echo $?)" "$OUT"
git -C "$BPJ" push -q origin feature/issue-12-backport-jazzy 2>/dev/null
bp --issue 12 --pr 40 --base jazzy --type workspace --no-push
check "the branch on origin: refused, naming /run-issue 12 --backport jazzy" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"origin already has the backport branch"* && "$OUT" == *"/run-issue 12 --backport jazzy"* ]]; echo $?)" "$OUT"
# The backport merges into jazzy (as its pull request would), and its
# branch and worktree go.
git -C "$BARE" update-ref refs/heads/jazzy "$(git -C "$BPJ" rev-parse HEAD)"
git -C "$BARE" update-ref -d refs/heads/feature/issue-12-backport-jazzy
(cd "$WS" && "$S/worktree_remove.sh" --issue 12 --type workspace --backport jazzy) >/dev/null 2>&1
check "worktree_remove --backport removed the backport worktree, the ordinary one kept" \
    "$([[ ! -d "$BPJ" && -d "$ORD" ]]; echo $?)"
git -C "$WS" branch -D feature/issue-12-backport-jazzy >/dev/null 2>&1
bp --issue 12 --pr 40 --base jazzy --type workspace --no-push
check "records on origin/jazzy with a ## Backport for #40: refused" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"backported to jazzy already"* && ! -d "$BPJ" ]]; echo $?)" "$OUT"
bp --issue 12 --pr 44 --base jazzy --type workspace --no-push
check "another pull request of issue 12 to jazzy is not refused, and appends to the same folder" \
    "$([[ "$RC" -eq 0 && "$(ptypes "$BPJ/$BPF" | tr '\n' ' ')" == "Backport Backport " && -f "$BPJ/more.txt" ]]; echo $?)" "$OUT"

echo "TEST: merging rolling into jazzy afterwards"
MRG="$SANDBOX/mergecheck"
git clone -q git@github.com:acme/ws.git "$MRG" 2>/dev/null
git -C "$MRG" checkout -q jazzy
git -C "$MRG" merge -q --no-edit origin/rolling >"$SANDBOX/merge.log" 2>&1
check "no add/add conflict: issue-12/progress.md and issue-12/backport-jazzy/progress.md both kept" \
    "$([[ $? -eq 0 && -f "$MRG/$REC/progress.md" && -f "$MRG/$BPF" ]]; echo $?)" "$(cat "$SANDBOX/merge.log")"

echo "TEST: a base with / and a second base"
bp --issue 12 --pr 40 --base ros/jazzy --type workspace --no-push
RJ="$WTB/issue-ws-12-backport-ros~jazzy"
check "base ros/jazzy: directory and folder take the ~ slug" \
    "$([[ "$RC" -eq 0 && -d "$RJ" && -f "$RJ/.agent/work-plans/issue-12/backport-ros~jazzy/progress.md" ]]; echo $?)" "$OUT"
bp --issue 12 --pr 40 --base oldbase --type workspace --no-push
check "a backport to another base does not collide" \
    "$([[ "$RC" -eq 0 && -d "$WTB/issue-ws-12-backport-oldbase" && -d "$RJ" ]]; echo $?)" "$OUT"

# ------------------------------------------------ conflict, retry, takeover
echo "TEST: a conflict, then retry and takeover"
HB="$WTB/issue-ws-12-backport-humble"
HP="$HB/.agent/work-plans/issue-12/backport-humble/progress.md"
bp --issue 12 --pr 40 --base humble --type workspace --no-push
check "the pick of the mixed commit conflicts: exit 3, a failed entry" \
    "$([[ "$RC" -eq 3 && "$(python3 "$S/progress_read.py" "$HP" | jq -r '.entries[-1].status')" == failed ]]; echo $?)" "$OUT"
check "it names the conflicting commit, the commits not picked and the base" \
    "$([[ "$(pfield "$HP" Conflict)" == "$C3" && "$(pfield "$HP" Not-Picked)" == "$C4" && "$(pfield "$HP" Base)" == "origin/humble at $(git -C "$BARE" rev-parse humble)" ]]; echo $?)" "$(cat "$HP")"
check "the pick before it stays committed; nothing pushed" \
    "$([[ "$(head -n1 "$HB/app.txt")" == fix1 && -z "$(git -C "$BARE" for-each-ref refs/heads/feature/issue-12-backport-humble)" ]]; echo $?)"
out=$(dp next --issue 12 --pr none --backport humble)
check "next: checkpoint:phase-failed phase=backport" "$([[ "$out" == "action=checkpoint:phase-failed"* && "$out" == *"phase=backport"* ]]; echo $?)" "$out"
answer() {  # <decision>
    entry Checkpoint '**Decided-by**: owner' '**After**: phase-failed' '**Phase**: backport' "**Decision**: $1" \
        | "$S/progress_append.sh" -C "$HB" 12 >/dev/null 2>&1
}
answer retry
out=$(dp next --issue 12 --pr none --backport humble)
check "retry: action=backport phase=backport (rerun with the failed entry's arguments)" \
    "$([[ "$out" == "action=backport"* && "$out" == *"phase=backport"* && "$out" != *"mode=inline"* ]]; echo $?)" "$out"
n_before="$(ptypes "$HP" | wc -l)"; h_before="$(git -C "$HB" rev-parse HEAD)"
bp --issue 12 --pr 40 --base humble --type workspace --no-push
check "rerun on the same base: refused (the same picks conflict again), nothing written" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"conflict again"* && "$(ptypes "$HP" | wc -l)" -eq "$n_before" && "$(git -C "$HB" rev-parse HEAD)" == "$h_before" ]]; echo $?)" "$OUT"
bp --issue 12 --pr 44 --base humble --type workspace --no-push
check "another Source-PR on that branch: refused as the branch exists" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"exists in"* ]]; echo $?)" "$OUT"
# The base moves: a rerun starts over in place and keeps the failed entry.
g checkout -q humble; printf 'h2\n' > "$SC/humble2.txt"; commit "humble moves"; g push -q origin humble
HB2="$(git -C "$BARE" rev-parse humble)"
bp --issue 12 --pr 40 --base humble --type workspace --no-push
check "the base moved: it starts over on the new base and conflicts again, the first failed entry kept" \
    "$([[ "$RC" -eq 3 && "$(ptypes "$HP" | grep -c '^Backport$')" -eq 2 && "$(pfield "$HP" Base)" == "origin/humble at $HB2" ]] \
        && git -C "$HB" merge-base --is-ancestor "$HB2" HEAD; echo $?)" "$OUT"
# A code commit that names no listed pick, with the base moved again: no reset.
answer retry
printf 'stray\n' > "$HB/stray.txt"; git -C "$HB" add stray.txt; git -C "$HB" commit -q -m "a commit by hand"
g checkout -q humble; printf 'h3\n' > "$SC/humble3.txt"; commit "humble moves again"; g push -q origin humble
h_before="$(git -C "$HB" rev-parse HEAD)"; n_before="$(ptypes "$HP" | wc -l)"
bp --issue 12 --pr 40 --base humble --type workspace --no-push
check "a hand commit it cannot account for: refused before any reset, nothing written" \
    "$([[ "$RC" -eq 1 && "$OUT" == *"names none of the commits"* && "$(git -C "$HB" rev-parse HEAD)" == "$h_before" && "$(ptypes "$HP" | wc -l)" -eq "$n_before" ]]; echo $?)" "$OUT"
git -C "$HB" reset -q --hard HEAD~1
# Takeover: the host picks the conflicting commit by hand, keeping the
# source's progress.md the pick brought in (backport.sh removes it again).
answer takeover
out=$(dp next --issue 12 --pr none --backport humble)
check "takeover: action=backport phase=backport mode=inline" \
    "$([[ "$out" == "action=backport"* && "$out" == *"mode=inline"* ]]; echo $?)" "$out"
git -C "$HB" cherry-pick -x "$C3" >/dev/null 2>&1
sed -i -e '/^<<<<<<<\|^=======\|^>>>>>>>/d' -e '/^humble3$/d' "$HB/app.txt"
git -C "$HB" add app.txt "$REC/progress.md" >/dev/null 2>&1
git -C "$HB" cherry-pick --continue >"$SANDBOX/cont.log" 2>&1
HAND1="$(git -C "$HB" rev-parse HEAD)"
check "setup: the hand pick names the conflicting commit and brought the source's progress.md" \
    "$([[ "$(git -C "$HB" log -1 --format=%B | grep "^(cherry picked")" == "(cherry picked from commit $C3)" && -n "$(git -C "$HB" ls-tree --name-only HEAD -- "$REC/progress.md")" ]]; echo $?)" \
    "$(git -C "$HB" log -1 --format=%B; git -C "$HB" status --short | head -5; cat "$SANDBOX/cont.log")"
bp --issue 12 --pr 40 --base humble --type workspace --no-push
check "rerun after the hand pick: complete, the rest picked" \
    "$([[ "$RC" -eq 0 && "$(python3 "$S/progress_read.py" "$HP" | jq -r '.entries[-1].status')" == complete && -f "$HB/new.txt" ]]; echo $?)" "$OUT"
check "its Hand-Resolved names the hand pick" "$([[ "$(pfield "$HP" Hand-Resolved)" == "$HAND1" ]]; echo $?)" "$(pfield "$HP" Hand-Resolved)"
check "the source's progress.md the hand pick brought is gone again" \
    "$([[ -z "$(git -C "$HB" ls-tree --name-only HEAD -- "$REC/progress.md")" ]]; echo $?)"
out=$(dp next --issue 12 --pr open --backport humble)
check "next --pr open on a hand-resolved backport: review-code, not the merge question" \
    "$([[ "$out" == "action=review-code"* ]]; echo $?)" "$out"
out=$(dp --issue 12 --skill review-code --backport humble)
check "the review-code handoff diffs against origin/humble and says the branch has no plan of its own" \
    "$([[ "$out" == *"worktree=$HB"* && "$out" == *"task=/review-code --branch origin/humble --issue 12 (a backport to humble: the branch has no plan of its own;"* ]]; echo $?)" "$out"

echo "TEST: worktree_enter's current-top fallback and a backport worktree"
(cd "$WS" && "$S/worktree_remove.sh" --issue 12 --type workspace --force) >/dev/null 2>&1
check "setup: the ordinary worktree removed" "$([[ ! -d "$ORD" && -d "$HB" ]]; echo $?)"
out=$(cd "$HB" && "$S/worktree_enter.sh" --issue 12 --type workspace --print-path 2>&1); rc=$?
check "inside the backport, --issue 12 alone does not take its top folder" "$([[ "$rc" -ne 0 && "$out" != "$HB" ]]; echo $?)" "$out"
out=$(cd "$HB" && "$S/worktree_enter.sh" --issue 12 --type workspace --backport jazzy --print-path 2>&1); rc=$?
check "inside the humble backport, --backport jazzy does not take it" "$([[ "$out" != "$HB" ]]; echo $?)" "$out"
out=$(dp next --issue 12 --pr open)
check "next without --backport, no ordinary worktree: no backport worktree is read" \
    "$([[ "$out" != "action=review-code"* && "$out" != "action=checkpoint:merge"* ]]; echo $?)" "$out"

# ------------------------------------------------------ worktree_create
echo "TEST: worktree_create.sh --backport's refusals"
wc_out() { OUT="$(cd "$WS" && "$S/worktree_create.sh" "$@" 2>&1)"; RC=$?; }
wc_out --issue 12 --type workspace --branch feature/issue-12-backport-x
check "--branch of the reserved form without --backport: refused" "$([[ "$RC" -ne 0 && "$OUT" == *"reserved for backport worktrees"* ]]; echo $?)" "$OUT"
wc_out --issue 12 --type workspace --backport x --parent-issue 3
check "--backport with --parent-issue: refused" "$([[ "$RC" -ne 0 && "$OUT" == *"--backport cannot be used with --parent-issue"* ]]; echo $?)" "$OUT"
wc_out --issue 12 --type workspace --backport x --workflow collaborative
check "--backport with --workflow: refused" "$([[ "$RC" -ne 0 && "$OUT" == *"--backport cannot be used with --workflow"* ]]; echo $?)" "$OUT"
wc_out --issue 12 --type workspace --backport jazzy --base humble
check "--base other than the backport base: refused" "$([[ "$RC" -ne 0 && "$OUT" == *"differs from --backport"* ]]; echo $?)" "$OUT"
wc_out --issue 12 --type workspace --backport humble
check "a backport branch that exists: refused" "$([[ "$RC" -ne 0 && "$OUT" == *"already exists"* ]]; echo $?)" "$OUT"
wc_out --issue 12 --type workspace --backport nosuch
check "a base origin lacks: refused, nothing made" \
    "$([[ "$RC" -ne 0 && ! -d "$WTB/issue-ws-12-backport-nosuch" && -z "$(git -C "$WS" for-each-ref refs/heads/feature/issue-12-backport-nosuch)" ]]; echo $?)" "$OUT"

echo
echo "=== Summary ==="
echo "  PASS: $PASS"
echo "  FAIL: $FAIL"
[[ "$FAIL" -gt 0 ]] && exit 1
exit 0
