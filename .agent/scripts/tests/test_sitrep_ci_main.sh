#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_ci_main.sh
# Tests for .agent/scripts/sitrep_ci_main.sh (issue #550, part 1): the CI
# state of a root's default branch, per workflow, for the sit-rep's
# Problems step. One case per state: green, red (and what does not hide
# it), running over red, the conclusion mapping, none, all cancelled or
# skipped, gh failing, an answer that does not parse, no GitHub
# repository, workflows no longer active, and pull-request runs.
#
# Hermetic: gh is a stub on PATH that answers from files in the sandbox
# and logs every call; all under one `mktemp -d` sandbox (honours TMPDIR).
# TZ=UTC so run dates are the dates written below. No network, no real
# repository.
#
# Run: bash .agent/scripts/tests/test_sitrep_ci_main.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUT="$(cd "$SCRIPT_DIR/.." && pwd)/sitrep_ci_main.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

[[ -f "$SUT" ]] || { echo "FATAL: script under test missing: $SUT" >&2; exit 1; }

SB="$(mktemp -d)"
SB="$(cd "$SB" && pwd -P)"
trap 'rm -rf "$SB"' EXIT
GIT_CEILING_DIRECTORIES="$(dirname "$SB")"
export GIT_CEILING_DIRECTORIES
export HOME="$SB/home" TZ=UTC
mkdir -p "$HOME"
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

# --- the gh stub ------------------------------------------------------------
# Answers from $STUB: branch (repo view), workflows.json (workflow list),
# runs.json (run list), head (api). A file fail_<repo|workflow|run|api>
# makes that call fail with its content on stderr. Every call is logged,
# one line each, to $SB/calls.
STUB="$SB/stub"
BIN="$SB/bin"
mkdir -p "$STUB" "$BIN"
cat > "$BIN/gh" <<'GH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_STUB_CALLS"
key="$1"
if [[ -f "$GH_STUB/fail_$key" ]]; then cat "$GH_STUB/fail_$key" >&2; exit 1; fi
case "$key" in
    repo) cat "$GH_STUB/branch" ;;
    workflow) cat "$GH_STUB/workflows.json" ;;
    run) cat "$GH_STUB/runs.json" ;;
    api) cat "$GH_STUB/head" ;;
    *) echo "stub: unexpected gh $*" >&2; exit 99 ;;
esac
GH
chmod +x "$BIN/gh"
export GH_STUB="$STUB" GH_STUB_CALLS="$SB/calls"
export PATH="$BIN:$PATH"

SLUG=acme/ws
HEAD_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
OTHER_SHA=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

# run <id> <workflow id> <status> <conclusion> <event> <day> [sha]
run() {
    printf '{"databaseId":%s,"workflowName":"%s","workflowDatabaseId":%s,"status":"%s","conclusion":"%s","event":"%s","headSha":"%s","createdAt":"2026-11-%sT12:00:00Z","url":"https://github.com/%s/actions/runs/%s"}' \
        "$1" "$(wfname "$2")" "$2" "$3" "$4" "$5" "${7:-$OTHER_SHA}" "$6" "$SLUG" "$1"
}
wfname() { case "$1" in 1) echo Validate ;; 2) echo Lint ;; 3) echo Old ;; 9) echo "Code review" ;; *) echo "W$1" ;; esac; }
runs() { local IFS=,; printf '[%s]\n' "$*" > "$STUB/runs.json"; }

# reset: branch main, workflows 1, 2 and 9 active, 3 disabled, head HEAD_SHA,
# no failures, empty call log.
reset() {
    rm -f "$STUB"/fail_* "$SB/calls"
    echo main > "$STUB/branch"
    echo "$HEAD_SHA" > "$STUB/head"
    printf '%s\n' '[{"id":1,"name":"Validate","state":"active"},{"id":2,"name":"Lint","state":"active"},{"id":3,"name":"Old","state":"disabled_manually"},{"id":9,"name":"Code review","state":"active"}]' > "$STUB/workflows.json"
    echo '[]' > "$STUB/runs.json"
}

OUT=""
go() { OUT="$(bash "$SUT" --repo "$SLUG" 2>&1)"; }
expect() {  # <label> <fixed text>...: every text is in OUT
    local label="$1" t; shift
    for t in "$@"; do
        grep -qF -- "$t" <<< "$OUT" || { fail "$label: no '$t' in: $OUT"; return; }
    done
    pass "$label"
}
lacks() {  # <label> <fixed text>: the text is not in OUT
    if grep -qF -- "$2" <<< "$OUT"; then fail "$1: '$2' found in: $OUT"; else pass "$1"; fi
}
first_line() {  # <label> <exact first line>
    if [[ "$(head -n1 <<< "$OUT")" == "$2" ]]; then pass "$1"; else fail "$1: first line is '$(head -n1 <<< "$OUT")', want '$2'"; fi
}

echo "=== sitrep_ci_main.sh ==="

# --- green --------------------------------------------------------------------
reset
runs "$(run 20 1 completed success push 20 "$HEAD_SHA")" "$(run 19 2 completed neutral push 20)" "$(run 10 1 completed failure push 10)"
go
first_line "all green: every workflow's latest verdict is green (neutral counts)" \
    "ci_main=green (2 workflows; latest finished run 2026-11-20)"

reset
runs "$(run 21 1 in_progress '' push 21)" "$(run 20 1 completed success push 20)"
go
first_line "green with a newer run in progress stays green" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20)"

# --- red ------------------------------------------------------------------------
reset
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")" "$(run 18 1 completed failure schedule 18)" "$(run 15 1 completed success push 15)"
go
first_line "red: the latest verdict failed" "ci_main=red (1 of 1 workflows with a finished run)"
expect "red: names the workflow, conclusion, the streak's first red run, the latest red run, commit, event and URL" \
    "ci_main_red=Validate: failure; failing since 2026-11-18 (the first failed run after the last passing one); latest failed run 2026-11-20, commit aaaaaaa, push, still the newest commit on main; https://github.com/acme/ws/actions/runs/20"
lacks "red: no in-progress note without a newer run" "a newer run is in progress"

reset
runs "$(run 21 2 completed success push 21)" "$(run 20 1 completed failure push 20)" "$(run 15 1 completed success push 15)"
go
first_line "red with a newer green run of a second workflow stays red" "ci_main=red (1 of 2 workflows with a finished run)"
expect "red beside green: main has moved on" "main has newer commits"

reset
runs "$(run 21 1 completed cancelled push 21)" "$(run 22 1 completed skipped push 21)" "$(run 20 1 completed failure push 20)"
go
first_line "red then a newer cancelled or skipped run stays red" "ci_main=red (1 of 1 workflows with a finished run)"
expect "red with no green in the window says so, never 'since'" \
    "failing in every finished run read, back to 2026-11-20 (no passing run among the last 3 runs)"

reset
runs "$(run 21 1 queued '' push 21 "$HEAD_SHA")" "$(run 20 1 completed timed_out push 20)" "$(run 15 1 completed success push 15)"
go
first_line "running over red: the workflow's newest run in progress, the last finished one red" \
    "ci_main=red (1 of 1 workflows with a finished run)"
expect "running over red: noted, and timed_out is red and named" \
    "ci_main_red=Validate: timed_out;" "; a newer run is in progress;"

reset
runs "$(run 20 1 completed failure push 20)" "$(run 19 1 completed bogus push 19)" "$(run 15 1 completed success push 15)"
go
expect "a streak stopped by an unmapped conclusion claims 'at least'" \
    "failing since at least 2026-11-20 (the run before it ended bogus)"

for c in startup_failure action_required stale; do
    reset
    runs "$(run 20 1 completed "$c" push 20)"
    go
    expect "conclusion $c is red" "ci_main=red (" "ci_main_red=Validate: $c;"
done

# --- runs left out ----------------------------------------------------------------
reset
runs "$(run 21 9 completed success dynamic 21)" "$(run 20 1 completed failure push 20)"
go
first_line "a dynamic green run beside a red one: the dynamic run is left out" \
    "ci_main=red (1 of 1 workflows with a finished run)"

reset
runs "$(run 21 9 completed failure dynamic 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red dynamic run does not make main red" "ci_main=green (1 workflow; latest finished run 2026-11-20)"

reset
runs "$(run 21 1 completed failure pull_request 21)" "$(run 22 2 completed failure pull_request_target 21)" "$(run 20 1 completed success push 20)"
go
first_line "a pull request run whose head branch is named main is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20)"

reset
runs "$(run 21 3 completed failure push 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red run of a workflow no longer active is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20)"

reset
printf '%s\n' '[{"id":1,"name":"Validate","state":"active"}]' > "$STUB/workflows.json"
runs "$(run 21 2 completed failure push 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red run of a workflow deleted since (not in the list) is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20)"

reset
runs "$(run 21 3 completed failure push 21)" "$(run 20 9 completed success dynamic 20)"
go
first_line "only runs left out: none, saying what was left out" \
    "ci_main=none (no run of a current workflow among the last 2 runs on main; left out: 1 run of workflows no longer active, 1 run of the hosting service's own or of pull requests)"

# --- unknown, none, running ---------------------------------------------------------
reset
runs "$(run 20 1 completed bogus push 20)" "$(run 19 2 completed success push 19)"
go
first_line "an unmapped conclusion is unknown, never green" "ci_main=unknown (Validate: unmapped conclusion bogus)"

reset
runs "$(run 20 1 completed bogus push 20)" "$(run 19 2 completed failure push 19)"
go
first_line "red beside an unmapped conclusion is red" "ci_main=red (1 of 2 workflows with a finished run)"
expect "red beside unmapped: the unmapped workflow gets its own line" \
    "ci_main_unknown=Validate: unmapped conclusion bogus; https://github.com/acme/ws/actions/runs/20"

reset
runs
go
first_line "an empty run list is none" "ci_main=none (no runs on main)"

reset
runs "$(run 21 1 completed cancelled push 21)" "$(run 20 2 completed skipped push 20)" "$(run 19 1 completed cancelled schedule 19)"
go
first_line "runs that were all cancelled or skipped are unknown, not none" \
    "ci_main=unknown (the last 3 runs were all cancelled or skipped)"

reset
runs "$(run 21 1 in_progress '' push 21)" "$(run 20 1 completed cancelled push 20)"
go
first_line "no finished verdict and a run in progress is running" "ci_main=running (1 in progress, none finished)"

# --- the branch's head ----------------------------------------------------------------
reset
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")"
echo "gh: HTTP 502" > "$STUB/fail_api"
go
expect "a failed head lookup says it cannot tell, the line stays red" \
    "ci_main=red (" "cannot tell whether main has newer commits"

reset
echo trunk > "$STUB/branch"
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")"
go
expect "the default branch is GitHub's: runs and head are read for it" "still the newest commit on trunk"
if grep -q -- '--branch trunk' "$SB/calls" && grep -qF 'api repos/acme/ws/commits/trunk' "$SB/calls"; then
    pass "the run list and the head lookup name the default branch GitHub gave"
else
    fail "the run list or head lookup did not name trunk: $(cat "$SB/calls")"
fi

# --- gh failing, unparseable ----------------------------------------------------------
reset
echo "gh: not logged in" > "$STUB/fail_run"
go
first_line "gh failing on the run list is unknown with gh's reason" \
    "ci_main=unknown (gh could not list the runs on main: gh: not logged in)"

reset
echo "HTTP 404" > "$STUB/fail_repo"
go
first_line "gh failing on the default branch is unknown" \
    "ci_main=unknown (gh could not read acme/ws's default branch: HTTP 404)"

reset
echo "HTTP 403" > "$STUB/fail_workflow"
go
first_line "gh failing on the workflow list is unknown" \
    "ci_main=unknown (gh could not list acme/ws's workflows: HTTP 403)"

reset
printf 'not json\n' > "$STUB/runs.json"
go
first_line "an answer that does not parse is unknown" "ci_main=unknown (the answer from GitHub did not parse)"

reset
printf '[{"databaseId":1}]\n' > "$STUB/runs.json"
go
first_line "a run missing its fields is unknown" "ci_main=unknown (the answer from GitHub did not parse)"

reset
printf '[%s]\n' "$(run 20 1 completed failure push 20 | sed 's/"headSha":"[a-z]*"/"headSha":null/')" > "$STUB/runs.json"
go
first_line "a run whose fields are not text is unknown" "ci_main=unknown (the answer from GitHub did not parse)"

reset
: > "$STUB/branch"
go
first_line "no default branch named is unknown" "ci_main=unknown (gh named no default branch for acme/ws)"

# gh not installed: a PATH with the tools the script needs, but no gh.
NOGH="$SB/nogh"
mkdir -p "$NOGH"
for t in bash dirname python3 sed grep timeout git cat; do
    p="$(command -v "$t")" && ln -s "$p" "$NOGH/$t"
done
OUT="$(PATH="$NOGH" bash "$SUT" --repo "$SLUG" 2>&1)"
first_line "gh not installed is unknown" "ci_main=unknown (gh is not installed)"

# --- every gh call names the repository and only reads ------------------------------
reset
runs "$(run 20 1 completed failure push 20)"
go
bad=""
while IFS= read -r c; do
    case "$c" in
        "repo view acme/ws "*) ;;
        "workflow list -R acme/ws "*|"run list -R acme/ws "*) ;;
        "api repos/acme/ws/commits/main --jq .sha") ;;
        *) bad+="$c; " ;;
    esac
done < "$SB/calls"
if [[ -z "$bad" && "$(wc -l < "$SB/calls")" -eq 4 ]]; then
    pass "every gh call names the repository and is a read (repo view, workflow list, run list, one api GET)"
else
    fail "gh calls not naming acme/ws, not reads, or not four: ${bad:-$(cat "$SB/calls")}"
fi

reset
runs "$(run 20 1 completed success push 20)"
go
if ! grep -q '^api ' "$SB/calls"; then
    pass "the head is looked up only for a red verdict"
else
    fail "a green verdict looked up the head"
fi

# --- no GitHub repository -------------------------------------------------------------
reset
go_dir() { OUT="$(bash "$SUT" "$@" 2>&1)"; }
OUT="$(bash "$SUT" --repo none 2>&1)"
first_line "--repo none is skipped" "ci_main=skipped (no GitHub repository for this root)"
if [[ ! -e "$SB/calls" ]]; then pass "skipped makes no gh call"; else fail "skipped called gh: $(cat "$SB/calls")"; fi

mkdir -p "$SB/r/noorigin" "$SB/r/gitlab" "$SB/r/gh/sub"
g -C "$SB/r/noorigin" init -q
g -C "$SB/r/gitlab" init -q
g -C "$SB/r/gitlab" remote add origin git@gitlab.com:acme/ws.git
g -C "$SB/r/gh" init -q
g -C "$SB/r/gh" remote add origin https://github.com/acme/ws.git
go_dir --dir "$SB/r/noorigin"
first_line "a root with no origin is skipped" "ci_main=skipped (no origin remote)"
go_dir --dir "$SB/r/gitlab"
first_line "a root whose origin is not on GitHub is skipped" "ci_main=skipped (origin is not a GitHub repository)"
go_dir --dir "$SB/r/gh/sub"
first_line "a folder inside another repository is skipped, never read as that repository" \
    "ci_main=skipped (this root is not a git repository of its own)"
go_dir --dir "$SB/r"
first_line "a folder that is no git repository is skipped" "ci_main=skipped (this root is not a git repository of its own)"
runs "$(run 20 1 completed success push 20)"
go_dir --dir "$SB/r/gh"
first_line "--dir reads the repository from a github.com origin" "ci_main=green (1 workflow; latest finished run 2026-11-20)"
(cd "$SB/r/gh" && bash "$SUT" > "$SB/out" 2>&1); OUT="$(cat "$SB/out")"
first_line "with no argument, the current directory is the root" "ci_main=green (1 workflow; latest finished run 2026-11-20)"

# --- usage ----------------------------------------------------------------------------
rc=0; bash "$SUT" --repo 'not a slug' >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] && pass "a malformed --repo is a usage error (exit 2)" || fail "malformed --repo exited $rc"
rc=0; bash "$SUT" --bogus >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] && pass "an unknown argument is a usage error (exit 2)" || fail "unknown argument exited $rc"

echo
echo "Results: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
