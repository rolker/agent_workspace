#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_background.sh
# Tests for .agent/scripts/sitrep_background.sh (issue #644 part (c)): the
# sit-rep's read of the nightly background checks' result file. One case per
# state: off (nothing switched on, a parent root), none (no file), unknown
# (the store not set, a file that cannot be read, is not JSON, has another
# schema or no checks object, an invalid project settings file), and ok:
# the finding fields, evidence cut to two, new and old (a run crossing
# midnight included), the cap that never cuts a new finding, a check
# missing from the file, one no longer switched on, failed and skipped
# checks, the measure, a run 47, 48 and 49 hours old, a --check run's file,
# ids printed exactly or not at all, text cleaned and cut; --finding
# matching an issue id (any case in the repo part) and nothing else. The
# sit-rep skill's own step 5 and step 6 blocks that call the script are
# read from its SKILL.md and run here, the step 6 mark-wrong offer against
# a stub runner that records its arguments.
#
# Hermetic: a sandbox workspace (a git repository holding a copy of the
# checkout's .agent/scripts and .agent/project_types), a sandbox registry
# and project roots, fixture results.json files written here, all under one
# `mktemp -d` sandbox (honours TMPDIR). HOME and AGENT_SETTINGS_FILE point
# into it, TZ=UTC, and SITREP_BACKGROUND_NOW fixes the clock. gh and curl
# are stubs on PATH that log every call: the script must make none. Every
# run of the script is checked for exit 0 and an empty stderr.
#
# Run: bash .agent/scripts/tests/test_sitrep_background.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): what
# this suite runs or copies through other scripts, farther from it than
# suites_for_files.sh follows on its own.
# covers: .agent/scripts/session_root.sh .agent/scripts/worktree_list.sh
# covers: .agent/project_types/single_project/unused_settings

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILL="$SCRIPT_DIR/../../../.claude/skills/sitrep/SKILL.md"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

[[ -f "$SRC/sitrep_background.sh" ]] || { echo "FATAL: script under test missing: $SRC/sitrep_background.sh" >&2; exit 1; }

SB="$(mktemp -d)"
SB="$(cd "$SB" && pwd -P)"
trap 'chmod -R u+rwX "$SB" 2>/dev/null; rm -rf "$SB"' EXIT
GIT_CEILING_DIRECTORIES="$(dirname "$SB")"
export GIT_CEILING_DIRECTORIES
export HOME="$SB/home" TZ=UTC
mkdir -p "$HOME/.claude"
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

# --- stubs: gh and curl log every call ---------------------------------------
BIN="$SB/bin"
mkdir -p "$BIN"
CALLS="$SB/calls"
: > "$CALLS"
for tool in gh curl; do
    cat > "$BIN/$tool" <<EOF
#!/usr/bin/env bash
echo "$tool \$*" >> "$CALLS"
[ "$tool \$1 \$2" = "gh issue view" ] && { echo "Issue title"; exit 0; }
exit 1
EOF
    chmod +x "$BIN/$tool"
done
export PATH="$BIN:$PATH"

# --- the sandbox workspace ----------------------------------------------------
WS="$SB/ws"
mkdir -p "$WS/.agent/projects.d" "$WS/docs"
cp -r "$SRC" "$WS/.agent/scripts"
rm -rf "$WS/.agent/scripts/tests"
cp -r "$SRC/../project_types" "$WS/.agent/project_types"
printf '.agent/projects.local\n.agent/projects.d/\n' > "$WS/.gitignore"
g -C "$WS" init -q
g -C "$WS" remote add origin https://github.com/acme/ws.git
g -C "$WS" add -A && g -C "$WS" commit -q -m init
printf '%s' "$WS" > "$HOME/.claude/agent-workspace-root"
SUT="$WS/.agent/scripts/sitrep_background.sh"
RUNNER="$WS/.agent/scripts/background_checks.sh"

STORE="$SB/store"
export AGENT_SETTINGS_FILE="$SB/settings.local"
# settings <key=value>...: the workspace's settings, background_results first
# unless the first argument is --no-store.
settings() {
    if [ "${1:-}" = --no-store ]; then shift; : > "$AGENT_SETTINGS_FILE"
    else echo "background_results=$STORE" > "$AGENT_SETTINGS_FILE"; fi
    local kv; for kv in "$@"; do echo "$kv" >> "$AGENT_SETTINGS_FILE"; done
}

# --- project roots ------------------------------------------------------------
R="$SB/roots"
mkroot() {  # <name>: a git root with one commit and a GitHub origin
    mkdir -p "$R/$1"
    g -C "$R/$1" init -q
    g -C "$R/$1" remote add origin "https://github.com/acme/$1.git"
    g -C "$R/$1" commit -q --allow-empty -m init
}
mkroot proj
mkroot bad
mkdir -p "$R/fam"
mkroot fam/inst
cat > "$WS/.agent/projects.local" <<REG
proj  single_project  $R/proj
bad   single_project  $R/bad
fam   project         $R/fam
inst  single_project  $R/fam/inst  parent=fam
REG
echo "background_checks=dnc" > "$WS/.agent/projects.d/proj"
printf 'background_checks=dnc\nbogus=1\n' > "$WS/.agent/projects.d/bad"
echo "background_checks=dnc" > "$WS/.agent/projects.d/fam"

# --- fixtures ------------------------------------------------------------------
NOW=1796385600                      # 2026-12-04T12:00:00Z
export SITREP_BACKGROUND_NOW="$NOW"
FP="$(printf 'a%.0s' {1..64})"
FP2="$(printf 'b%.0s' {1..64})"
# put <root name> <json>: the root's results.json; a single object with a
# schema gets the root's name as its root, as the runner writes it.
put() {
    local fixed
    mkdir -p "$STORE/$1"
    fixed="$(jq -sc --arg r "$1" 'if length == 1 and (.[0] | type) == "object" and (.[0] | has("schema"))
        then .[0] | .root = $r else empty end' <<< "$2" 2>/dev/null)"
    printf '%s\n' "${fixed:-$2}" > "$STORE/$1/results.json"
}
# put_raw <root name> <json>: written as given.
put_raw() { mkdir -p "$STORE/$1"; printf '%s\n' "$2" > "$STORE/$1/results.json"; }
# file <checks object>: a whole results.json, finished 2026-12-04T02:30-05:00
file() {
    jq -nc --argjson c "$1" '{schema: 1, root: "x", started: "2026-12-04T02:30:00-05:00",
        finished: "2026-12-04T02:30:00-05:00", checks: $c}'
}
# ran <findings array> [<started>]: a ran entry
ran() {
    jq -nc --argjson f "$1" --arg s "${2:-2026-12-04T02:30:00-05:00}" \
        '{status: "ran", reason: "", started: $s, seconds: 5, findings: $f, counts: {judged: 3}}'
}
# finding <id> <first_seen> [<title>]: a finding with a fingerprint
finding() {
    jq -nc --arg id "$1" --arg fs "$2" --arg t "${3:-Item $1}" --arg fp "$FP" \
        '{id: $id, title: $t, verdict: "done", summary: "It shipped.", first_seen: $fs,
          evidence: [{repo: "ws", ref: "abc1234", note: "the change"}], fingerprint: $fp}'
}

# --- running it ----------------------------------------------------------------
# bg <dir> [args]: run the script; sets OUT, RC; stderr must be empty, exit 0.
bg() {
    local dir="$1"; shift
    RC=0
    OUT="$(bash "$SUT" --root "$dir" "$@" 2>"$SB/err")" || RC=$?
    if [[ $RC -ne 0 || -s "$SB/err" ]]; then
        fail "run --root $dir $*: exit $RC, stderr: $(cat "$SB/err")"
    fi
}
line() { sed -n "s/^$1=//p" <<< "$OUT"; }
# field <n> <line>: the n-th TAB field (empty fields kept)
field() { cut -f"$1" <<< "$2"; }

# ============================================================================
echo "TEST: a workspace root with a finding prints every field"
settings background_checks=dnc
F1="$(jq -nc --arg fp "$FP" '{id: "acme/ws#7", title: "Add the widget", verdict: "partly done",
    summary: "Half of it shipped.", first_seen: "2026-12-04", url: "https://github.com/acme/ws/issues/7",
    evidence: [{repo: "ws", ref: "abc1234", note: "adds the widget"}, {repo: "lib", ref: "def5678", note: "tests"},
               {repo: "ws", ref: "999aaaa", note: "third"}], fingerprint: $fp}')"
put _workspace "$(file "{\"dnc\": $(ran "[$F1]")}")"
bg "$WS"
[[ "$(head -n1 <<< "$OUT")" == background=ok ]] && pass "state ok first" || fail "state: '$OUT'"
[[ "$(line background_root)" == _workspace ]] && pass "background_root=_workspace" || fail "root: '$(line background_root)'"
[[ "$(line background_script)" == "$WS/.agent/scripts/background_checks.sh" ]] \
    && pass "background_script is the main checkout's, absolute" || fail "script: '$(line background_script)'"
[[ "$(line background_run)" == 2026-12-04T02:30:00-05:00 && "$(line background_age_hours)" == 4 ]] \
    && pass "run date and age in hours" || fail "run/age: '$(line background_run)' '$(line background_age_hours)'"
[[ -z "$(line background_stale)" ]] && pass "4 hours old is not stale" || fail "stale at 4 hours"
[[ "$(line background_check)" == $'dnc\tran\t2026-12-04T02:30:00-05:00\t4\t' ]] \
    && pass "check line: name, status, start, age, reason" || fail "check: '$(line background_check)'"
want=$'dnc\tacme/ws#7\tpartly done\t2026-12-04\t2026-12-04\tnew\tAdd the widget\tHalf of it shipped.\thttps://github.com/acme/ws/issues/7\tws@abc1234: adds the widget | lib@def5678: tests (+1 more)\t'"$FP"
[[ "$(line background_finding)" == "$want" ]] && pass "finding: every field, evidence cut to two with the count" \
    || fail "finding: '$(line background_finding)'"
[[ -z "$(line background_finding_note)$(line background_findings_more)$(line background_measure)" ]] \
    && pass "no note, no more line, no measure" || fail "extra lines: '$OUT'"
[[ "$OUT" != *judged* ]] && pass "counts are not printed" || fail "counts printed"

echo "TEST: --finding matches an issue id exactly, the repo part in any case"
bg "$WS" --finding acme/ws#7
[[ "$OUT" == $'finding=dnc\tpartly done\t2026-12-04\tHalf of it shipped.' ]] && pass "match" || fail "match: '$OUT'"
bg "$WS" --finding ACME/WS#7
[[ "$OUT" == $'finding=dnc\tpartly done\t2026-12-04\tHalf of it shipped.' ]] && pass "repo part caseless" || fail "case: '$OUT'"
bg "$WS" --finding acme/ws#70
[[ -z "$OUT" ]] && pass "#70 does not match #7" || fail "#70: '$OUT'"
bg "$WS" --finding acme/other#7
[[ -z "$OUT" ]] && pass "another repo does not match" || fail "other repo: '$OUT'"
put _workspace "$(file "{\"dnc\": $(ran "[$(finding 'roadmap:ws:acme/ws#7' 2026-12-04)]")}")"
bg "$WS" --finding acme/ws#7
[[ -z "$OUT" ]] && pass "a roadmap id never matches" || fail "roadmap id matched: '$OUT'"
RC=0; OUT="$(bash "$SUT" --root "$WS" --finding 'acme/ws#7;rm' 2>&1)" || RC=$?
[[ $RC -eq 1 && "$OUT" == *"owner/repo#N"* ]] && pass "malformed --finding: exit 1" || fail "malformed: rc=$RC '$OUT'"
RC=0; OUT="$(bash "$SUT" 2>&1)" || RC=$?
[[ $RC -eq 1 ]] && pass "no --root: exit 1" || fail "no --root: rc=$RC"

echo "TEST: a project root reads the file under the project's name"
rm -rf "$STORE/_workspace"
put proj "$(file "{\"dnc\": $(ran "[$(finding acme/proj#3 2026-12-01)]")}")"
bg "$R/proj"
[[ "$(line background_root)" == proj && "$(field 2 "$(line background_finding)")" == acme/proj#3 ]] \
    && pass "project file read, background_root=proj" || fail "project: '$OUT'"
[[ "$(line background_script)" == "$WS/.agent/scripts/background_checks.sh" ]] \
    && pass "background_script from a project root is the workspace's" || fail "script: '$(line background_script)'"
bg "$R/proj" --finding acme/proj#3
[[ "$OUT" == finding=dnc* ]] && pass "--finding from a project root" || fail "project finding: '$OUT'"

echo "TEST: nothing switched on prints background=off only, even with a stale file"
settings
put _workspace "$(file "{\"dnc\": $(ran "[$(finding acme/ws#7 2026-11-01)]")}")"
bg "$WS"
[[ "$OUT" == background=off ]] && pass "absent: off only" || fail "absent: '$OUT'"
settings background_checks=none
bg "$WS"
[[ "$OUT" == background=off ]] && pass "none: off only" || fail "none: '$OUT'"
bg "$WS" --finding acme/ws#7
[[ -z "$OUT" ]] && pass "--finding with nothing on prints nothing" || fail "off --finding: '$OUT'"

echo "TEST: a parent root prints background=off only"
put fam "$(file "{\"dnc\": $(ran "[$(finding acme/fam#1 2026-12-04)]")}")"
bg "$R/fam"
[[ "$OUT" == background=off ]] && pass "parent: off" || fail "parent: '$OUT'"

echo "TEST: switched on with no file is none"
settings background_checks=dnc
rm -rf "$STORE/_workspace"
bg "$WS"
[[ "$OUT" == "background=none (no background run recorded)" ]] && pass "none" || fail "none: '$OUT'"
bg "$WS" --finding acme/ws#7
[[ -z "$OUT" ]] && pass "--finding with no file prints nothing" || fail "none --finding: '$OUT'"
rm -rf "$STORE"
bg "$WS"
[[ "$OUT" == "background=none (no background run recorded)" ]] && pass "no store yet: none" || fail "no store: '$OUT'"

echo "TEST: a store or root folder that cannot be searched is unknown, not none"
printf 'x\n' > "$SB/plainfile"
echo "background_results=$SB/plainfile/store" > "$AGENT_SETTINGS_FILE"; echo "background_checks=dnc" >> "$AGENT_SETTINGS_FILE"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: cannot be reached under $SB/plainfile/store)" ]] \
    && pass "a store under a file: unknown" || fail "store under a file: '$OUT'"
settings background_checks=dnc
mkdir -p "$STORE"; printf 'x\n' > "$STORE/_workspace"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: $STORE/_workspace cannot be searched)" ]] \
    && pass "the root's folder is a file: unknown" || fail "root folder a file: '$OUT'"
printf 'x\n' > "$SB/storefile"
echo "background_results=$SB/storefile" > "$AGENT_SETTINGS_FILE"; echo "background_checks=dnc" >> "$AGENT_SETTINGS_FILE"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: $SB/storefile cannot be searched)" ]] \
    && pass "the store is a file: unknown" || fail "store a file: '$OUT'"
# #691: "missing" is the kernel's ENOENT for the lookup, never a tool's
# message. A stat on PATH that answers every path with an invented refusal
# changes nothing (the script runs no stat): a store not yet made is still
# none.
settings background_checks=dnc
rm -rf "$STORE"
mkdir -p "$SB/statbin"
cat > "$SB/statbin/stat" <<'STAT'
#!/usr/bin/env bash
echo "stat: kein Zugriff auf '${*: -1}'" >&2
exit 1
STAT
chmod +x "$SB/statbin/stat"
RC=0; OUT="$(PATH="$SB/statbin:$PATH" bash "$SUT" --root "$WS" 2>"$SB/err")" || RC=$?
[[ $RC -eq 0 && ! -s "$SB/err" && "$OUT" == "background=none (no background run recorded)" ]] \
    && pass "a stat in other words: still none" || fail "stat in other words: rc=$RC '$OUT' $(cat "$SB/err")"
if [[ "$(id -u)" != 0 ]]; then
    # A real folder without permissions: the root's run folder (found by
    # the loop over the store and the run folder) and the store's parent
    # (-e is false for the store and everything under it, so only the
    # lookup's EACCES, which is not ENOENT, makes it unknown).
    mkdir -p "$STORE/_workspace"
    chmod 000 "$STORE/_workspace"
    bg "$WS"
    chmod 700 "$STORE/_workspace"
    [[ "$OUT" == "background=unknown (results.json: $STORE/_workspace cannot be searched)" ]] \
        && pass "a chmod 000 run folder: unknown" || fail "chmod 000 run folder: '$OUT'"
    mkdir -p "$SB/locked/store/_workspace"
    chmod 000 "$SB/locked"
    echo "background_results=$SB/locked/store" > "$AGENT_SETTINGS_FILE"; echo "background_checks=dnc" >> "$AGENT_SETTINGS_FILE"
    bg "$WS"
    chmod 700 "$SB/locked"
    [[ "$OUT" == "background=unknown (results.json: cannot be reached under $SB/locked/store)" ]] \
        && pass "a chmod 000 parent of the store: unknown, not none" || fail "chmod 000 store parent: '$OUT'"
    settings background_checks=dnc
else
    echo "  SKIP: chmod 000 cases: running as root, which searches any folder"
fi
# Review suggestion (#691): a lookup that fails for another reason than a
# missing name is unknown, though every folder that exists can be searched:
# here a name past NAME_MAX (ENAMETOOLONG).
long="$(printf 'n%.0s' {1..300})"
echo "background_results=$SB/$long/store" > "$AGENT_SETTINGS_FILE"; echo "background_checks=dnc" >> "$AGENT_SETTINGS_FILE"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: cannot be reached under $SB/$long/store)" ]] \
    && pass "a name too long: unknown, not none" || fail "name too long: '${OUT:0:120}'"
settings background_checks=dnc
if [[ "$(id -u)" != 0 && -e /proc/1/root ]] && ! ls /proc/1/root >/dev/null 2>&1; then
    echo "background_results=/proc/1/root/store" > "$AGENT_SETTINGS_FILE"; echo "background_checks=dnc" >> "$AGENT_SETTINGS_FILE"
    bg "$WS"
    [[ "$OUT" == background=unknown* ]] && pass "a real folder without search permission (/proc/1/root): unknown" || fail "/proc/1/root: '$OUT'"
    settings background_checks=dnc
else
    echo "  SKIP: no folder without search permission at hand (/proc/1/root readable)"
fi

echo "TEST: what cannot be read is unknown, with no findings"
settings --no-store background_checks=dnc
bg "$WS"
[[ "$OUT" == "background=unknown (background_results is not set)" ]] && pass "store not set" || fail "store: '$OUT'"
settings background_checks=dnc
mkdir -p "$STORE/_workspace/results.json"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: cannot be read)" ]] && pass "a directory in its place" || fail "dir: '$OUT'"
rm -rf "$STORE/_workspace"
if [[ "$(id -u)" != 0 ]]; then
    put _workspace "$(file "{\"dnc\": $(ran "[$(finding acme/ws#7 2026-12-04)]")}")"
    chmod 000 "$STORE/_workspace/results.json"
    bg "$WS"
    [[ "$OUT" == "background=unknown (results.json: cannot be read)" ]] && pass "unreadable file" || fail "unreadable: '$OUT'"
    chmod 644 "$STORE/_workspace/results.json"
else
    echo "  SKIP: unreadable file (running as root)"
fi
for c in 'not json {' '{"schema": 2, "checks": {}}' '{"schema": 1, "checks": []}' '{"schema": 1, "checks": {}} {}' \
         '{"schema": 1, "checks": {"dnc": {"status": "ran", "findings": "x"}}}' '[1]' \
         '{"schema": 1, "checks": {"dnc": false}}' '{"schema": 1, "checks": {"dnc": null}}' '{"schema": 1, "checks": {"dnc": "ran"}}' \
         '{"schema": 1, "checks": {"dnc": {"status": "ran", "findings": false}}}' '{"schema": 1, "checks": {"dnc": {"status": "ran"}}}' \
         '{"schema": 1, "checks": {"dnc": {"status": "ran", "findings": [1]}}}' '{"schema": 1, "checks": {"dnc": {"status": "weird", "findings": []}}}' \
         '{"schema": 1, "checks": {"dnc": {"findings": []}}}'; do
    put _workspace "$c"
    bg "$WS"
    case "$c" in
        'not json {') want="background=unknown (results.json: not JSON)" ;;
        *'"schema": 2'*) want="background=unknown (results.json: schema 2, not 1)" ;;
        *'"checks": []'*) want="background=unknown (results.json: checks is not an object)" ;;
        *'} {}') want="background=unknown (results.json: not one JSON value)" ;;
        *'"dnc": '*) want="background=unknown (results.json: a switched-on check's entry is malformed)" ;;
        *) want="background=unknown (results.json: not a JSON object)" ;;
    esac
    [[ "$OUT" == "$want" ]] && pass "'$c': $want" || fail "'$c': '$OUT'"
    bg "$WS" --finding acme/ws#7
    [[ -z "$OUT" ]] || fail "'$c' --finding printed '$OUT'"
done
bg "$R/bad"
[[ "$OUT" == "background=unknown (the settings file of project bad is invalid)" ]] \
    && pass "invalid project settings file" || fail "invalid project: '$OUT'"

echo "TEST: a file written for another root, or a symlink in the store, is unknown"
settings background_checks=dnc
put_raw _workspace "$(file "{\"dnc\": $(ran "[$(finding acme/ws#7 2026-12-04)]")}" | jq -c '.root = "proj"')"
bg "$WS"
[[ "$OUT" == 'background=unknown (results.json: written for root "proj", not _workspace)' ]] \
    && pass "another root's file: unknown" || fail "other root: '$OUT'"
bg "$WS" --finding acme/ws#7
[[ -z "$OUT" ]] && pass "another root's file: --finding prints nothing" || fail "other root --finding: '$OUT'"
put_raw _workspace "$(file "{\"dnc\": $(ran "[$(finding acme/ws#7 2026-12-04)]")}" | jq -c 'del(.root)')"
bg "$WS"
[[ "$OUT" == 'background=unknown (results.json: written for root null, not _workspace)' ]] \
    && pass "no root field: unknown" || fail "no root: '$OUT'"
rm -rf "$STORE/_workspace"
put proj "$(file "{\"dnc\": $(ran "[$(finding acme/ws#7 2026-12-04)]")}")"
ln -s proj "$STORE/_workspace"
bg "$WS"
[[ "$OUT" == "background=unknown (results.json: $STORE/_workspace holds a symlink, which the runner never writes)" ]] \
    && pass "the root's folder a symlink: unknown" || fail "symlinked folder: '$OUT'"
rm -f "$STORE/_workspace"; mkdir -p "$STORE/_workspace"
put _workspace "$(file "{\"dnc\": $(ran '[]')}")"
mv "$STORE/_workspace/results.json" "$STORE/_workspace/real.json"
ln -s real.json "$STORE/_workspace/results.json"
bg "$WS"
[[ "$OUT" == background=unknown*symlink* ]] && pass "results.json a symlink: unknown" || fail "symlinked file: '$OUT'"
rm -rf "$STORE/_workspace" "$STORE/proj"

echo "TEST: a settings file that cannot be read is unknown, not off"
mkdir -p "$SB/settingsdir"
AGENT_SETTINGS_FILE="$SB/settingsdir" bg "$WS"
[[ "$OUT" == "background=unknown (the settings file $SB/settingsdir cannot be read)" ]] \
    && pass "a folder in the settings file's place: unknown" || fail "settings dir: '$OUT'"
ln -s "$SB/no-such-settings" "$SB/settingslink"
AGENT_SETTINGS_FILE="$SB/settingslink" bg "$WS"
[[ "$OUT" == "background=unknown (the settings file $SB/settingslink cannot be read)" ]] \
    && pass "a dangling settings symlink: unknown" || fail "settings link: '$OUT'"
AGENT_SETTINGS_FILE="$SB/no-such-settings" bg "$WS"
[[ "$OUT" == background=off ]] && pass "no settings file at all: off" || fail "no settings: '$OUT'"

echo "TEST: stale only past 48 hours, the finding still printed with its date"
for h in 47 48 49; do
    fin="$(date -u -d "@$((NOW - h * 3600))" +%Y-%m-%dT%H:%M:%S+00:00)"
    put _workspace "$(jq -nc --arg f "$fin" --argjson e "$(ran "[$(finding acme/ws#7 2026-11-30)]" "$fin")" \
        '{schema: 1, started: $f, finished: $f, checks: {dnc: $e}}')"
    bg "$WS"
    st="$(line background_stale)"
    if [[ $h -eq 49 ]]; then
        [[ "$st" == yes ]] && pass "$h hours: stale" || fail "$h hours: not stale: '$OUT'"
    else
        [[ -z "$st" ]] && pass "$h hours: not stale" || fail "$h hours: stale"
    fi
    [[ "$(line background_age_hours)" == "$h" && "$(field 5 "$(line background_finding)")" == "${fin:0:10}" ]] \
        && pass "$h hours: age and the finding's run date printed" || fail "$h hours: '$OUT'"
done
bg "$WS" --finding acme/ws#7
[[ "$OUT" == finding=dnc*"${fin:0:10}"* ]] && pass "--finding of a stale file still printed, dated" || fail "stale --finding: '$OUT'"

echo "TEST: checks missing, no longer switched on, failed and skipped"
settings "background_checks=dnc gone_fail gone_skip later dnc"
put _workspace "$(jq -nc --argjson r "$(ran "[$(finding acme/ws#7 2026-12-04)]")" \
    --argjson old "$(ran "[$(finding acme/ws#9 2026-12-04)]")" '
    {schema: 1, finished: "2026-12-04T02:30:00-05:00",
     checks: {dnc: $r, offnow: $old,
       gone_fail: {status: "failed", reason: "exit 3\nTraceback", started: "2026-12-04T02:31:00-05:00", seconds: 1,
                   findings: [{id: "acme/ws#11", title: "x", verdict: "done", summary: "s", first_seen: "2026-12-04", evidence: []}], counts: {}},
       gone_skip: {status: "skipped", reason: "the model is not installed", started: "2026-12-04T02:32:00-05:00", seconds: 0,
                   findings: [], counts: {}}}}')"
bg "$WS"
checks="$(line background_check | cut -f1,2,5)"
[[ "$checks" == $'dnc\tran\t\ngone_fail\tfailed\texit 3 Traceback\ngone_skip\tskipped\tthe model is not installed\nlater\tmissing\tswitched on, not yet run' ]] \
    && pass "each switched-on check once, in order; reasons cleaned; missing named" || fail "checks: '$checks'"
ids="$(line background_finding | cut -f2)"
[[ "$ids" == acme/ws#7 ]] && pass "only the ran check's findings (not failed, not switched off)" || fail "ids: '$ids'"
[[ "$OUT" != *offnow* ]] && pass "a check no longer switched on is not named" || fail "offnow shown"
bg "$WS" --finding acme/ws#11
[[ -z "$OUT" ]] && pass "--finding ignores a failed check's findings" || fail "failed --finding: '$OUT'"
bg "$WS" --finding acme/ws#9
[[ -z "$OUT" ]] && pass "--finding ignores a switched-off check" || fail "off --finding: '$OUT'"

echo "TEST: a --check run's file ages each check from its own start"
settings "background_checks=dnc other"
put _workspace "$(jq -nc --argjson a "$(ran '[]' 2026-12-04T10:00:00+00:00)" --argjson b "$(ran '[]' 2026-12-01T10:00:00+00:00)" \
    '{schema: 1, finished: "2026-12-04T10:00:00+00:00", checks: {dnc: $a, other: $b}}')"
bg "$WS"
[[ "$(line background_check | cut -f1,4)" == $'dnc\t2\nother\t74' && "$(line background_age_hours)" == 2 ]] \
    && pass "ages 2 and 74 hours, file 2" || fail "ages: '$OUT'"

echo "TEST: a check whose own run is old is reported, its findings never new"
settings "background_checks=dnc other"
put _workspace "$(jq -nc --argjson a "$(ran '[]' 2026-12-04T10:00:00+00:00)" \
    --argjson b "$(ran "[$(finding acme/ws#30 2026-12-02)]" 2026-12-02T09:00:00+00:00)" \
    '{schema: 1, finished: "2026-12-04T10:00:00+00:00", checks: {dnc: $a, other: $b}}')"
bg "$WS"
[[ -z "$(line background_stale)" && "$(line background_check_stale)" == $'other\t2026-12-02T09:00:00+00:00\t51' ]] \
    && pass "file fresh, check other 51 hours old: one stale line for it" || fail "check stale: '$OUT'"
[[ "$(line background_finding | cut -f2,5,6)" == $'acme/ws#30\t2026-12-02\told' ]] \
    && pass "its finding first seen on its run date is old" || fail "stale check finding: '$(line background_finding)'"
put _workspace "$(jq -nc --argjson b "$(ran "[$(finding acme/ws#30 2026-12-02)]" 2026-12-02T09:00:00+00:00)" \
    '{schema: 1, finished: "2026-12-02T09:10:00+00:00", checks: {other: $b}}')"
bg "$WS"
[[ "$(line background_stale)" == yes && -z "$(line background_check_stale)" ]] \
    && pass "file stale: no per-check stale lines" || fail "file stale: '$OUT'"

echo "TEST: the measure: three counts, a missing key, shown 0"
settings "background_checks=a b c"
put _workspace "$(jq -nc --argjson r "$(ran '[]')" '{schema: 1, finished: "2026-12-04T02:30:00-05:00",
    checks: {a: ($r + {measure: {shown: 4, marked_wrong: 1, closed_after: 2}}),
             b: ($r + {measure: {shown: 4, closed_after: 2}}),
             c: ($r + {measure: {shown: 0, marked_wrong: 0, closed_after: 0}})}}')"
bg "$WS"
[[ "$(line background_measure)" == $'a\t4\t1\t2\nb\tunknown\nc\t0\t0\t0' ]] && pass "measure lines" || fail "measure: '$(line background_measure)'"

echo "TEST: the cap: new findings first and never cut, old ones fill to 20"
settings background_checks=dnc
many="$(for i in $(seq 1 22); do finding "acme/ws#$i" "2026-11-$(printf '%02d' "$i")"; done
        for i in 101 102 103; do finding "acme/ws#$i" 2026-12-04; done)"
put _workspace "$(file "{\"dnc\": $(ran "$(jq -sc . <<< "$many")")}")"
bg "$WS"
got="$(line background_finding | cut -f2,6 | tr '\t' ' ' | tr '\n' ',')"
want="acme/ws#101 new,acme/ws#102 new,acme/ws#103 new,$(for i in $(seq 22 -1 6); do printf 'acme/ws#%s old,' "$i"; done)"
[[ "$got" == "$want" ]] && pass "3 new first, then the newest 17 old" || fail "order: '$got'"
[[ "$(line background_findings_more)" == 5 ]] && pass "5 more" || fail "more: '$(line background_findings_more)'"
many="$(for i in $(seq 1 25); do finding "acme/ws#$i" "2026-11-$(printf '%02d' "$i")"; done)"
put _workspace "$(file "{\"dnc\": $(ran "$(jq -sc . <<< "$many")")}")"
bg "$WS"
[[ "$(line background_finding | grep -c .)" == 20 && "$(line background_findings_more)" == 5 \
   && "$(line background_finding | head -n1 | cut -f2)" == acme/ws#25 ]] \
    && pass "25 old: the newest 20 and 5 more" || fail "25 old: '$OUT'"
many="$(for i in $(seq 1 24); do finding "acme/ws#$i" 2026-12-04; done)"
put _workspace "$(file "{\"dnc\": $(ran "$(jq -sc . <<< "$many")")}")"
bg "$WS"
[[ "$(line background_finding | grep -c $'\tnew\t')" == 24 && -z "$(line background_findings_more)" ]] \
    && pass "24 new: every one printed past the cap" || fail "24 new: '$(line background_findings_more)'"

echo "TEST: a run that crosses midnight still marks its new findings new"
put _workspace "$(file "{\"dnc\": $(ran "[$(finding acme/ws#5 2026-12-04), $(finding acme/ws#6 2026-12-03), $(finding acme/ws#4 2026-12-02)]" 2026-12-03T23:50:00-05:00)}")"
bg "$WS"
[[ "$(line background_finding | cut -f2,5,6)" == $'acme/ws#5\t2026-12-03\tnew\nacme/ws#6\t2026-12-03\tnew\nacme/ws#4\t2026-12-03\told' ]] \
    && pass "started 23:50: first seen that day or the next is new, earlier is old" || fail "midnight: '$(line background_finding | cut -f2,5,6)'"

echo "TEST: text is cleaned and cut; ids printed exactly or not at all"
long="$(printf 'word%.0s ' {1..100})"
put _workspace "$(file "{\"dnc\": $(ran "$(jq -nc --arg fp "$FP" --arg long "$long" '[
    {id: "acme/ws#1", title: ("Tab\there\u0007bell\u2028sep\u2029end\u200b\u202e\u2066\ufeffX"), verdict: "done",
     summary: "First line\nbackground=ok\nbackground_finding=fake", first_seen: "2026-12-01",
     evidence: [{repo: "ws\t", ref: "r\n1", note: "n\u001bote"}], fingerprint: $fp},
    {id: "acme/ws#2", title: $long, verdict: "done", summary: ($long + $long + $long), first_seen: "2026-11-30",
     evidence: [{repo: "ws", ref: "r", note: $long}], fingerprint: $fp},
    {id: "acme/ws#3\tx", title: "tab id", verdict: "done", summary: "s", first_seen: "2026-11-29", evidence: [], fingerprint: $fp},
    {id: "acme/ws#4\u0001", title: "ctl id", verdict: "done", summary: "s", first_seen: "2026-11-28", evidence: [], fingerprint: $fp},
    {id: "acme/ws#5", title: "bad fp", verdict: "done", summary: "s", first_seen: "2026-11-27", evidence: [], fingerprint: "xyz"},
    {id: "acme/ws#6", title: "no fp", verdict: "done", summary: "s", first_seen: "2026-11-26", evidence: []},
    {id: "acme/ws#7", title: "null fp", verdict: "done", summary: "s", first_seen: "2026-11-25", evidence: [], fingerprint: null},
    {id: "acme/ws#8\u202e", title: "bidi id", verdict: "done", summary: "s", first_seen: "2026-11-24", evidence: [], fingerprint: $fp},
    {id: "acme/ws#9", title: "fp newline", verdict: "done", summary: "s", first_seen: "2026-11-23", evidence: [], fingerprint: ($fp + "\n")},
    {id: "acme/ws#10", title: "http url", verdict: "done", summary: "s", first_seen: "2026-11-22", evidence: [], fingerprint: $fp, url: "http://example.com/x"},
    {id: "acme/ws#11", title: "js url", verdict: "done", summary: "s", first_seen: "2026-11-21", evidence: [], fingerprint: $fp, url: "javascript:alert(1)"},
    {id: "acme/ws#12", title: "spaced url", verdict: "done", summary: "s", first_seen: "2026-11-20", evidence: [], fingerprint: $fp, url: "https://example.com/a b"}
  ]')")}")"
python3 -c 'import sys; t = open(sys.argv[1], encoding="utf-8").read(); sys.exit(0 if all(c in t for c in "\u2028\u2029\u200b\u202e\u2066\ufeff") else 1)' "$STORE/_workspace/results.json" \
    && pass "the fixture holds U+2028, U+2029 and the hidden characters" || fail "the fixture lacks U+2028/U+2029 or a hidden character"
bg "$WS"
n_lines="$(grep -c . <<< "$OUT")"
bad_keys="$(grep -vE '^background(_[a-z_]+)?=' <<< "$OUT" || true)"
[[ -z "$bad_keys" ]] && pass "every line is a background key; no injected line" || fail "stray lines: '$bad_keys'"
[[ "$(grep -c '^background=' <<< "$OUT")" == 1 ]] && pass "one state line" || fail "state lines: $n_lines"
f1="$(line background_finding | sed -n 1p)"
[[ "$(field 7 "$f1")" == "Tab herebell sep endX" && "$(field 8 "$f1")" == "First line background=ok background_finding=fake" \
   && "$(field 10 "$f1")" == "ws @r 1: note" ]] && pass "tabs, newlines, U+2028 and U+2029 made blanks, control and hidden characters dropped" \
    || fail "cleaned: '$f1'"
f2="$(line background_finding | sed -n 2p)"
t2="$(field 7 "$f2")"; s2="$(field 8 "$f2")"; e2="$(field 10 "$f2")"
[[ ${#t2} -le 301 && "$t2" == *"word…" && ${#s2} -le 601 && ${#s2} -gt 500 && "$s2" == *"word…" && "$e2" == *"word…" ]] \
    && pass "title cut at 300, summary at 600, evidence at 300, at a word with …" || fail "cut: ${#t2} ${#s2} '$e2'"
f3="$(line background_finding | sed -n 3p)"; f4="$(line background_finding | sed -n 4p)"; f5="$(line background_finding | sed -n 5p)"
[[ -z "$(field 2 "$f3")" && -z "$(field 11 "$f3")" && "$(field 7 "$f3")" == "tab id" ]] && pass "an id with a tab is not printed" || fail "tab id: '$f3'"
[[ -z "$(field 2 "$f4")" && -z "$(field 11 "$f4")" ]] && pass "an id with a control character is not printed" || fail "ctl id: '$f4'"
[[ -z "$(field 2 "$f5")" && -z "$(field 11 "$f5")" ]] && pass "a bad fingerprint: neither printed" || fail "bad fp: '$f5'"
notes="$(line background_finding_note)"
[[ "$notes" == $'no mark-wrong offer: id has a control character\nno mark-wrong offer: id has a control character\nno mark-wrong offer: fingerprint is not 64 hex digits\nno mark-wrong offer: no fingerprint\nno mark-wrong offer: no fingerprint\nno mark-wrong offer: id has an invisible format character\nno mark-wrong offer: fingerprint is not 64 hex digits' ]] \
    && pass "a note for each" || fail "notes: '$notes'"
[[ "$(grep -A1 '^background_finding=.*bad fp' <<< "$OUT" | tail -n1)" == "background_finding_note=no mark-wrong offer: fingerprint is not 64 hex digits" ]] \
    && pass "the note follows its finding" || fail "note order: '$OUT'"
f6="$(line background_finding | sed -n 6p)"
f7="$(line background_finding | sed -n 7p)"; f8="$(line background_finding | sed -n 8p)"
[[ -z "$(field 2 "$f6")" && -z "$(field 11 "$f6")" && -z "$(field 2 "$f7")" && "$(field 7 "$f7")" == "null fp" ]] \
    && pass "no or null fingerprint: no id printed, a note" || fail "no fp: '$f6' '$f7'"
[[ -z "$(field 2 "$f8")" && "$(field 7 "$f8")" == "bidi id" ]] && pass "an id with a bidi character is not printed" || fail "bidi id: '$f8'"
f9="$(line background_finding | sed -n 9p)"
[[ "$(field 7 "$f9")" == "fp newline" && -z "$(field 2 "$f9")" && -z "$(field 11 "$f9")" ]] \
    && pass "a fingerprint with a trailing newline: neither printed" || fail "fp newline: '$f9'"
[[ "$(line background_finding | cut -f9 | sed -n '10,12p' | tr '\n' '|')" == '|||' ]] \
    && pass "http, javascript and spaced urls are not printed" || fail "urls: '$(line background_finding | cut -f7,9 | sed -n '10,12p')'"

echo "TEST: the script never writes and calls no network tool"
before="$(cd "$SB" && find . \( -path ./calls -o -path ./err \) -prune -o -print0 | sort -z | xargs -0 ls -ld --time-style=+%s.%N 2>/dev/null
    cd "$SB" && find . \( -path ./calls -o -path ./err \) -prune -o -type f -readable -print0 | sort -z | xargs -0 sha256sum)"
bg "$WS"; bg "$WS" --finding acme/ws#1; bg "$R/proj"; bg "$R/fam"
after="$(cd "$SB" && find . \( -path ./calls -o -path ./err \) -prune -o -print0 | sort -z | xargs -0 ls -ld --time-style=+%s.%N 2>/dev/null
    cd "$SB" && find . \( -path ./calls -o -path ./err \) -prune -o -type f -readable -print0 | sort -z | xargs -0 sha256sum)"
[[ "$before" == "$after" ]] && pass "the sandbox tree is unchanged" || fail "the sandbox tree changed: $(diff <(echo "$before") <(echo "$after"))"
[[ ! -s "$CALLS" ]] && pass "no gh or curl call" || fail "calls: $(cat "$CALLS")"

echo "TEST: the test_suite check's finding and its skip read plainly (issues #693, #700)"
settings background_checks=test_suite
SHA=d4531b211af1474e144c835a4c1b64691da378c4
TSF="$(jq -nc --arg sha "$SHA" '{id: $sha, title: "Nightly tests on main failed at d4531b211af1",
    verdict: "tests failed", summary: "Failed: test_alpha.sh (FAIL: alpha broke); test_beta.sh (beta exploded)",
    evidence: [{repo: "agent_workspace", ref: $sha, note: "log: /s/last_tests.log"}], first_seen: "2026-12-03"}')"
put _workspace "$(file "{\"test_suite\": $(ran "[$TSF]")}")"
bg "$WS"
f="$(line background_finding)"
[[ "$(field 1 "$f")" == test_suite && "$(field 3 "$f")" == "tests failed" ]] && pass "the finding reaches Problems with its verdict" || fail "finding: '$f'"
[[ "$(field 7 "$f")" == "Nightly tests on main failed at d4531b211af1" ]] && pass "title whole" || fail "title: '$(field 7 "$f")'"
[[ "$(field 8 "$f")" == "Failed: test_alpha.sh (FAIL: alpha broke); test_beta.sh (beta exploded)" ]] \
    && pass "summary whole" || fail "summary: '$(field 8 "$f")'"
[[ "$(field 10 "$f")" == "agent_workspace@$SHA: log: /s/last_tests.log" ]] && pass "evidence names the sha" || fail "evidence: '$(field 10 "$f")'"
[[ "$(line background_finding_note)" == "no mark-wrong offer: no fingerprint" ]] && pass "no mark-wrong offer, as documented" || fail "note: '$(line background_finding_note)'"
put _workspace "$(file "{\"test_suite\": {\"status\": \"skipped\", \"reason\": \"no public https address known for agent_workspace (origin is not a github.com URL)\", \"started\": \"2026-12-04T02:30:00-05:00\", \"seconds\": 1, \"findings\": [], \"counts\": {}}}")"
bg "$WS"
[[ "$(line background_check)" == $'test_suite\tskipped\t2026-12-04T02:30:00-05:00\t4\tno public https address known for agent_workspace (origin is not a github.com URL)' ]] \
    && pass "the skip reason shows whole on the check line" || fail "check: '$(line background_check)'"
# Issue #717: a check skipped for a card with no driver shows the
# probe's words whole, not three model timeouts.
DRV="card not usable (exit 9): NVIDIA-SMI has failed because it couldn't communicate with the NVIDIA driver. Make sure that the latest NVIDIA driver is installed and running."
put _workspace "$(file "{\"test_suite\": {\"status\": \"skipped\", \"reason\": $(jq -n --arg r "$DRV" '$r'), \"started\": \"2026-12-04T02:30:00-05:00\", \"seconds\": 0, \"findings\": [], \"counts\": {}, \"card\": \"card probe failed (exit 9): x\"}}")"
bg "$WS"
[[ "$(line background_check)" == "test_suite"$'\t'"skipped"$'\t'"2026-12-04T02:30:00-05:00"$'\t'"4"$'\t'"$DRV" ]] \
    && pass "a card with no driver: the skip reason shows whole" || fail "check: '$(line background_check)'"
settings background_checks=dnc

echo "TEST: a project root's test_suite: its finding, a failed run's reason, a pass as ran (issue #694)"
echo "background_checks=test_suite" > "$WS/.agent/projects.d/proj"
PKEY="$SHA-0123456789ab"
PTF="$(jq -nc --arg key "$PKEY" --arg sha "$SHA" '{id: $key, title: "Nightly tests on rolling: setup or build failed at d4531b211af1",
    verdict: "setup or build failed", summary: "Setup or build failed. rolling error; jazzy pass",
    evidence: [{repo: "owner/example", ref: $sha, note: "log: /s/failing.log; summary: /s/failing.summary.json"}], first_seen: "2026-12-03"}')"
put proj "$(file "{\"test_suite\": $(ran "[$PTF]")}")"
bg "$R/proj"
f="$(line background_finding)"
[[ "$(field 1 "$f")" == test_suite && "$(field 3 "$f")" == "setup or build failed" ]] && pass "the project's finding with its verdict" || fail "finding: '$f'"
[[ "$(line background_finding_note)" == "no mark-wrong offer: no fingerprint" ]] && pass "no mark-wrong offer (the key stays in the file)" || fail "note: '$(line background_finding_note)'"
[[ "$(field 7 "$f")" == "Nightly tests on rolling: setup or build failed at d4531b211af1" ]] && pass "its title" || fail "title: '$(field 7 "$f")'"
[[ "$(field 8 "$f")" == "Setup or build failed. rolling error; jazzy pass" ]] && pass "per-distro summary" || fail "summary: '$(field 8 "$f")'"
PREASON="exit 1: the test command could not run (exit 4); distros: rolling fail, jazzy error; lock held by another run; rolling was failing at d4531b211af1 since 2026-12-03, last tested 2026-12-03"
put proj "$(file "{\"test_suite\": {\"status\": \"failed\", \"reason\": $(jq -n --arg r "$PREASON" '$r'), \"started\": \"2026-12-04T02:30:00-05:00\", \"seconds\": 9, \"findings\": [], \"counts\": {}}}")"
bg "$R/proj"
[[ "$(line background_check)" == $'test_suite\tfailed\t2026-12-04T02:30:00-05:00\t4\t'"$PREASON" ]] \
    && pass "a failed run: its reason, each distro and the known failure" || fail "check: '$(line background_check)'"
put proj "$(file "{\"test_suite\": $(ran "[]")}")"
bg "$R/proj"
[[ "$(line background_check)" == $'test_suite\tran\t2026-12-04T02:30:00-05:00\t4\t' ]] && pass "a pass: ran, nothing more" \
    || fail "check: '$(line background_check)'"
[[ -z "$(line background_finding)" ]] && pass "a pass: no finding" || fail "finding: '$(line background_finding)'"
echo "background_checks=dnc" > "$WS/.agent/projects.d/proj"

# --- the sit-rep skill's own blocks ---------------------------------------------
skill_step() {  # <n> [k]: the k-th (default first) bash block of step n
    awk -v n="$1" -v k="${2:-1}" '
        $0 ~ "^### " n "\\. " { s = 1; next }
        s && /^### / { exit }
        s && !b && /^```bash/ { if (++c == k) b = 1; next }
        b && /^```/ { exit }
        b { print }' "$SKILL"
}
blk6="$(skill_step 6 2)"
[[ "$blk6" == *sitrep_background.sh* ]] || fail "step 6's second block does not call sitrep_background.sh"

echo "TEST: skill step 6 builds the mark-wrong offer from the exact id and fingerprint"
# A stub runner in the main checkout's place records its arguments.
cat > "$RUNNER" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" > "$SB/args"
EOF
chmod +x "$RUNNER"
RID="roadmap:ws:it's \$HOME and \`id\` and \`\`two\`\` a\\nb\\c ~2"
put _workspace "$(file "{\"dnc\": $(ran "$(jq -nc --arg id "$RID" --arg fp "$FP2" '[
    {id: $id, title: "Quoted", verdict: "done", summary: "s", first_seen: "2026-12-04", evidence: [], fingerprint: $fp},
    {id: "acme/ws#3\tx", title: "tab id", verdict: "done", summary: "s", first_seen: "2026-12-04", evidence: [], fingerprint: $fp},
    {id: "acme/ws#4", title: "no fp", verdict: "done", summary: "s", first_seen: "2026-12-04", evidence: []}]')")}")"
RC=0
# xpg_echo: an echo that reads backslash escapes must not touch the offer.
OUT6="$(cd "$WS" && bash -O xpg_echo -c "$blk6" 2>"$SB/err6")" || RC=$?
[[ $RC -eq 0 && ! -s "$SB/err6" ]] && pass "step 6 block runs cleanly" || fail "step 6: rc=$RC $(cat "$SB/err6")"
offers="$(sed -n 's/^background_offer=//p' <<< "$OUT6")"
[[ "$(grep -c . <<< "$offers")" == 1 ]] && pass "one offer: none for the id with a tab or the finding with no fingerprint" || fail "offers: '$offers'"
[[ "$(grep -A1 '^background_finding=.*no fp' <<< "$OUT6" | tail -n1)" == "background_finding_note=no mark-wrong offer: no fingerprint" ]] \
    && pass "no fingerprint: a note, no offer" || fail "no fp offer: '$OUT6'"
# The offer as the report shows it: a Markdown code span (CommonMark: a run
# of k backticks, content holding no run of exactly k, one space stripped
# from each side when both are there) must read back as the command.
shown="$(sed -n 's/^background_offer_shown=//p' <<< "$OUT6")"
python3 -c '
import re, sys
shown, cmd = sys.argv[1], sys.argv[2]
k = len(re.match(r"`+", shown).group(0))
assert shown.endswith("`" * k) and not shown.endswith("`" * (k + 1)), "fence"
inner = shown[k:-k]
assert all(len(r) != k for r in re.findall(r"`+", inner)), "a run of the fence length inside"
if inner.startswith(" ") and inner.endswith(" ") and inner.strip():
    inner = inner[1:-1]
assert inner == cmd, "content"
' "$shown" "$offers" && pass "the shown offer is one code span that reads back as the command (backtick runs inside)" \
    || fail "shown: '$shown'"
[[ "$(grep -A1 '^background_finding=.*Quoted' <<< "$OUT6" | tail -n1)" == background_offer=* ]] \
    && pass "the offer follows its finding" || fail "offer order: '$OUT6'"
rm -f "$SB/args"
(cd "$SB" && bash -c "$offers")
printf -v want_args '%s\n' mark-wrong _workspace dnc "$RID" "$FP2"
[[ "$(cat "$SB/args" 2>/dev/null)"$'\n' == "$want_args" ]] && pass "the offer passes the exact id (', \$, backtick) and fingerprint" \
    || fail "args: '$(cat "$SB/args" 2>/dev/null)'"
[[ "$(sed -n 's/^background_finding_note=//p' <<< "$OUT6")" == $'no mark-wrong offer: id has a control character\nno mark-wrong offer: no fingerprint' ]] \
    && pass "the note is passed through" || fail "note: '$OUT6'"
settings
RC=0; OUT6="$(cd "$WS" && bash -c "$blk6" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT6" == background=off ]] && pass "step 6 with nothing on: off" || fail "step 6 off: '$OUT6'"
mv "$SUT" "$SB/sut.saved"
RC=0; OUT6="$(cd "$WS" && bash -c "$blk6" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT6" == "background=unknown (the check did not run)" ]] && pass "step 6 without the script: unknown" || fail "step 6 missing: '$OUT6'"
mv "$SB/sut.saved" "$SUT"

echo "TEST: skill step 5 notes the nightly finding on the next step's issue"
settings background_checks=dnc
put _workspace "$(file "{\"dnc\": $(ran "[$F1]")}")"
blk5="$(skill_step 5 | sed 's/^<item of the first line row whose result is not true>$/Add the widget (#7, #8)/')"
[[ "$blk5" == *sitrep_background.sh* ]] || fail "step 5's block does not call sitrep_background.sh"
: > "$CALLS"
RC=0
OUT5="$(cd "$WS" && bash -c "$blk5" 2>/dev/null)" || RC=$?
[[ "$(grep $'^nightly\t' <<< "$OUT5")" == $'nightly\t7\tdnc\tpartly done\t2026-12-04\tHalf of it shipped.' ]] \
    && pass "a nightly row for issue 7, none for 8" || fail "step 5: rc=$RC '$OUT5'"
mkroot nogh
g -C "$R/nogh" remote set-url origin https://gitlab.com/acme/nogh.git
echo "nogh single_project $R/nogh" >> "$WS/.agent/projects.local"
echo "background_checks=dnc" > "$WS/.agent/projects.d/nogh"
put nogh "$(file "{\"dnc\": $(ran "[$F1]")}")"
RC=0
OUT5="$(cd "$R/nogh" && bash -c "$blk5" 2>&1)" || RC=$?
[[ "$OUT5" != *nightly* && "$OUT5" != *usage* ]] && pass "no pr_source: no lookup, no usage error" || fail "step 5 nogh: '$OUT5'"

echo
echo "Results: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
