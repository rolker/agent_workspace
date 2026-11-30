#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_ci_main.sh
# Tests for .agent/scripts/sitrep_ci_main.sh (issue #550, part 1): the CI
# state of a root's default branch, per workflow, for the sit-rep's
# Problems step. One case per state: green, red (and what does not hide
# it, a re-run included), running over red, the conclusion mapping, none,
# all cancelled or skipped, every active workflow read or named as not
# read (a quiet workflow behind a busy one, a window of runs with no
# result, too many workflows), gh failing or timing out, an answer that
# does not parse, no GitHub repository, workflows no longer active, and
# pull-request runs.
#
# Hermetic: gh is a stub on PATH that answers from files in the sandbox
# and logs every call; all under one `mktemp -d` sandbox (honours TMPDIR).
# TZ=UTC so run dates are the dates written below. No network, no real
# repository. Every run is checked for exit 0 and an empty stderr.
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
# Answers from $STUB: branch (repo view), workflows.json (workflow list,
# cut to --limit, then, without --all, only the active ones, as gh does;
# an empty list prints nothing, as gh does), runs.json (run list: the runs of --workflow, newest
# first, of --event only when given, cut to --limit; every workflow's without
# --workflow; an empty list prints [], as gh does), attempt_<run>_<n>.json (api .../attempts/<n>),
# head (api .../branches/<branch>). A file fail_<repo|workflow|run|attempt|api>
# makes that call fail with its content on stderr; fail_run_<workflow id>
# fails one workflow's run list; sleep_run makes run lists sleep 10 s.
# Every call is logged, one line each, to $SB/calls.
STUB="$SB/stub"
BIN="$SB/bin"
mkdir -p "$STUB" "$BIN"
cat > "$BIN/gh" <<'GH'
#!/usr/bin/env python3
import json, os, sys, time
a = sys.argv[1:]
d = os.environ["GH_STUB"]
with open(os.environ["GH_STUB_CALLS"], "a") as f:
    f.write(" ".join(a) + "\n")
def opt(name):
    return a[a.index(name) + 1] if name in a else None
def failed(key):
    p = os.path.join(d, "fail_" + key)
    if os.path.exists(p):
        sys.stderr.write(open(p).read())
        sys.exit(1)
def cat(name):
    sys.stdout.write(open(os.path.join(d, name)).read())
key = a[0]
if key == "repo":
    failed("repo"); cat("branch")
elif key == "workflow":
    failed("workflow")
    text = open(os.path.join(d, "workflows.json")).read()
    try:
        got = json.loads(text)[:int(opt("--limit"))]
        if "--all" not in a:  # as gh: the page is cut, then disabled ones hidden
            got = [w for w in got if w.get("state") == "active"]
        if got:  # as gh off a terminal: no workflows prints nothing, exit 0
            print(json.dumps(got))
    except ValueError:
        sys.stdout.write(text)
elif key == "run":
    wf = opt("--workflow")
    failed("run")
    if wf is not None:
        failed("run_" + wf)
    if os.path.exists(os.path.join(d, "sleep_run")):
        time.sleep(10)
    text = open(os.path.join(d, "runs.json")).read()
    try:
        runs = json.loads(text)
        ev = opt("--event")  # as gh: GitHub filters by event before --limit cuts
        mine = [r for r in runs if (wf is None or str(r.get("workflowDatabaseId")) == wf)
                and (ev is None or r.get("event") == ev)]
        mine.sort(key=lambda r: (r.get("createdAt", ""), r.get("databaseId", 0)), reverse=True)
        fields = opt("--json").split(",")  # as gh: only the fields asked for
        print(json.dumps([{f: r.get(f) for f in fields} for r in mine[:int(opt("--limit"))]]))
    except (ValueError, AttributeError, TypeError):
        sys.stdout.write(text)
elif key == "api":
    path = a[3]
    if "/attempts/" in path:
        failed("attempt")
        parts = path.split("/")
        cat("attempt_%s_%s.json" % (parts[-3], parts[-1]))
    else:
        failed("api"); cat("head")
else:
    sys.stderr.write("stub: unexpected gh %s\n" % " ".join(a)); sys.exit(99)
GH
chmod +x "$BIN/gh"
export GH_STUB="$STUB" GH_STUB_CALLS="$SB/calls"
export PATH="$BIN:$PATH"

SLUG=acme/ws
HEAD_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
OTHER_SHA=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

# run <id> <workflow id> <status> <conclusion> <event> <day> [sha] [attempt] [start day]
# As gh: createdAt is the run's creation (its first attempt), startedAt the
# start of its current attempt (default: the day it was created).
run() {
    printf '{"databaseId":%s,"workflowName":"%s","workflowDatabaseId":%s,"attempt":%s,"status":"%s","conclusion":"%s","event":"%s","headSha":"%s","createdAt":"2026-11-%sT12:00:00Z","startedAt":"2026-11-%sT12:00:00Z","url":"https://github.com/%s/actions/runs/%s"}' \
        "$1" "$(wfname "$2")" "$2" "${8:-1}" "$3" "$4" "$5" "${7:-$OTHER_SHA}" "$6" "${9:-$6}" "$SLUG" "$1"
}
wfname() { case "$1" in 1) echo Validate ;; 2) echo Lint ;; 3) echo Old ;; 9) echo "Code review" ;; *) echo "W$1" ;; esac; }
runs() { local IFS=,; printf '[%s]\n' "$*" > "$STUB/runs.json"; }
attempt() {  # <run id> <n> <status> <conclusion> <day>: the run's earlier attempt n, started that day
    printf '{"run_attempt":%s,"status":"%s","conclusion":"%s","created_at":"2026-11-%sT12:00:00Z","run_started_at":"2026-11-%sT12:00:00Z"}\n' \
        "$2" "$3" "$4" "$5" "$5" > "$STUB/attempt_$1_$2.json"
}

# reset: branch main; Validate (1) and Lint (2) active, Old (3) disabled,
# Code review (9) the hosting service's own (a dynamic/ path); head
# HEAD_SHA; no failures; empty call log.
reset() {
    rm -f "$STUB"/fail_* "$STUB"/attempt_* "$STUB/sleep_run" "$SB/calls"
    echo main > "$STUB/branch"
    echo "$HEAD_SHA" > "$STUB/head"
    printf '%s\n' '[{"id":1,"name":"Validate","path":".github/workflows/validate.yml","state":"active"},{"id":2,"name":"Lint","path":".github/workflows/lint.yml","state":"active"},{"id":3,"name":"Old","path":".github/workflows/old.yml","state":"disabled_manually"},{"id":9,"name":"Code review","path":"dynamic/copilot-pull-request-reviewer/copilot-pull-request-reviewer","state":"active"}]' > "$STUB/workflows.json"
    echo '[]' > "$STUB/runs.json"
}

# go [args]: runs the script (default --repo $SLUG); OUT is stdout, ERR
# stderr, RC the exit status. Every check below also fails on RC != 0 or
# any stderr.
OUT="" ERR="" RC=0
go() {
    [[ $# -gt 0 ]] || set -- --repo "$SLUG"
    RC=0; OUT="$(bash "$SUT" "$@" 2> "$SB/err")" || RC=$?
    ERR="$(cat "$SB/err")"
}
clean() {  # <label>: 0 when the run exited 0 with no stderr
    if [[ "$RC" -ne 0 || -n "$ERR" ]]; then fail "$1: exit $RC, stderr '$ERR'"; return 1; fi
}
expect() {  # <label> <fixed text>...: every text is in OUT
    local label="$1" t; shift
    clean "$label" || return
    for t in "$@"; do
        grep -qF -- "$t" <<< "$OUT" || { fail "$label: no '$t' in: $OUT"; return; }
    done
    pass "$label"
}
lacks() {  # <label> <fixed text>: the text is not in OUT
    clean "$1" || return
    if grep -qF -- "$2" <<< "$OUT"; then fail "$1: '$2' found in: $OUT"; else pass "$1"; fi
}
first_line() {  # <label> <exact first line>
    clean "$1" || return
    if [[ "$(head -n1 <<< "$OUT")" == "$2" ]]; then pass "$1"; else fail "$1: first line is '$(head -n1 <<< "$OUT")', want '$2'"; fi
}

echo "=== sitrep_ci_main.sh ==="

# --- green --------------------------------------------------------------------
reset
runs "$(run 20 1 completed success push 20 "$HEAD_SHA")" "$(run 19 2 completed neutral push 20)" "$(run 10 1 completed failure push 10)"
go
first_line "all green: every workflow's latest verdict is green (neutral counts)" \
    "ci_main=green (2 workflows; latest finished run 2026-11-20)"
expect "the second line names the branch read" "$(printf 'ci_main=green (2 workflows; latest finished run 2026-11-20)\nci_main_branch=main')"

reset
runs "$(run 21 1 in_progress '' push 21)" "$(run 20 1 completed success push 20)"
go
first_line "green with a newer run in progress stays green; a workflow never run as a check of the branch is counted" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
runs "$(run 21 2 in_progress '' push 21)" "$(run 20 1 completed success push 20)"
go
first_line "green beside a workflow whose first run is in progress" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 with a first run in progress)"

# --- red ------------------------------------------------------------------------
reset
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")" "$(run 18 1 completed failure schedule 18)" "$(run 15 1 completed success push 15)" "$(run 14 2 completed success push 14)"
go
first_line "red: the latest verdict failed" "ci_main=red (1 of 2 active workflows)"
expect "red: names the workflow, conclusion, the streak's first red run, the latest red run, commit, event and URL" \
    "ci_main_red=Validate: failure; failing since 2026-11-18 (the first failed run after the last passing one); latest failed run 2026-11-20, commit aaaaaaa, push, still the newest commit on main; https://github.com/acme/ws/actions/runs/20"
lacks "red: no in-progress note without a newer run" "a newer run is in progress"

reset
runs "$(run 21 2 completed success push 21)" "$(run 20 1 completed failure push 20)" "$(run 15 1 completed success push 15)"
go
first_line "red with a newer green run of a second workflow stays red" "ci_main=red (1 of 2 active workflows)"
expect "red beside green: main's head moved, said without claiming newer commits" "main's head is now another commit"

reset
runs "$(run 21 1 completed cancelled push 21)" "$(run 22 1 completed skipped push 21)" "$(run 20 1 completed failure push 20)"
go
first_line "red then a newer cancelled or skipped run stays red" "ci_main=red (1 of 2 active workflows)"
expect "red with no green in the window: 'at least', never the plain 'since'" \
    "failing since at least 2026-11-20 (no passing run among the runs read)"

reset
runs "$(run 21 1 queued '' push 21 "$HEAD_SHA")" "$(run 20 1 completed timed_out push 20)" "$(run 15 1 completed success push 15)"
go
first_line "running over red: the workflow's newest run in progress, the last finished one red" \
    "ci_main=red (1 of 2 active workflows)"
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

# --- a re-run does not hide the red ----------------------------------------------------
reset
runs "$(run 20 1 in_progress '' push 20 "$HEAD_SHA" 2)" "$(run 19 1 completed success push 19)"
attempt 20 1 completed failure 20
go
first_line "a failed run being re-run stays red, not the older green run" "ci_main=red (1 of 2 active workflows)"
expect "a re-run: the earlier attempt's result, said to be re-run" \
    "ci_main_red=Validate: failure; failing since 2026-11-20 (the first failed run after the last passing one); latest failed run 2026-11-20, commit aaaaaaa, push, still the newest commit on main; it is being re-run; https://github.com/acme/ws/actions/runs/20"
if grep -qF 'api --hostname github.com repos/acme/ws/actions/runs/20/attempts/1' "$SB/calls"; then
    pass "the earlier attempt is read from the run's attempts"
else
    fail "no attempts lookup: $(cat "$SB/calls")"
fi

reset
runs "$(run 20 1 queued '' push 20 "$HEAD_SHA" 3)" "$(run 19 1 completed success push 19)"
attempt 20 2 completed cancelled 20
attempt 20 1 completed failure 20
go
expect "a queued third attempt after a cancelled second: the first attempt's failure" \
    "ci_main=red (" "ci_main_red=Validate: failure;" "it is being re-run"

reset
runs "$(run 20 1 completed cancelled push 20 "$HEAD_SHA" 2)" "$(run 19 1 completed success push 19)"
attempt 20 1 completed failure 20
go
expect "a re-run cancelled: the earlier attempt's failure still counts" "ci_main=red (" "ci_main_red=Validate: failure;"
lacks "a cancelled re-run is not said to be running" "it is being re-run"

reset
runs "$(run 20 1 in_progress '' push 20 "$HEAD_SHA" 2)" "$(run 19 1 completed failure push 19)"
attempt 20 1 completed success 20
go
first_line "a green run being re-run stays green" "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
runs "$(run 20 1 in_progress '' push 20 "$HEAD_SHA" 2)" "$(run 19 1 completed success push 19)"
echo "HTTP 502" > "$STUB/fail_attempt"
go
first_line "a re-run whose earlier result cannot be read is unknown, never the older green" \
    "ci_main=unknown (could not tell the result of 1 of 2 active workflows)"
expect "the workflow not read is named, with why and its run" \
    "ci_main_unknown=Validate: its run of 2026-11-20 is being re-run and its earlier result could not be read (HTTP 502); https://github.com/acme/ws/actions/runs/20"

reset
runs "$(run 21 1 completed failure push 21)" "$(run 20 1 in_progress '' push 20 '' 2)" "$(run 19 1 completed success push 19)"
echo "HTTP 502" > "$STUB/fail_attempt"
go
expect "a streak reaching a re-run that cannot be read claims 'at least'" \
    "failing since at least 2026-11-21 (the run before it could not be read)"

# A re-run's dates are its attempt's start, never the run's creation.
reset
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA" 2 30)" "$(run 15 1 completed success push 15)"
attempt 20 1 completed success 20
go
expect "a re-run that failed after its first attempt passed is dated by the failing attempt, 'at least'" \
    "ci_main_red=Validate: failure; failing since at least 2026-11-30 (an earlier attempt of its run was not read); latest failed run 2026-11-30, commit aaaaaaa"
lacks "and never by the run's creation" "2026-11-20"

reset
runs "$(run 20 1 in_progress '' push 20 "$HEAD_SHA" 3 29)" "$(run 15 1 completed success push 15)"
attempt 20 2 completed failure 25
go
expect "a verdict from an earlier attempt above 1 is dated by that attempt" \
    "failing since at least 2026-11-25 (an earlier attempt of its run was not read); latest failed run 2026-11-25," "it is being re-run"

reset
runs "$(run 20 1 completed success push 20 "$HEAD_SHA" 2 28)"
go
first_line "a re-run that passed is dated by its attempt" \
    "ci_main=green (1 workflow; latest finished run 2026-11-28; 1 more has never run as a check of main)"

# A re-run inside the streak ends the walk: its earlier attempt was not read.
for p in failure success; do
    reset
    runs "$(run 28 1 completed failure push 28 "$HEAD_SHA")" "$(run 26 1 completed failure push 26 '' 2 29)" \
        "$(run 25 1 completed "$p" push 25)" "$(run 24 1 completed success push 24)" "$(run 19 2 completed success push 19)"
    go
    expect "a re-run inside the streak (the run before it $p) ends the walk: 'at least', never after the latest failure" \
        "ci_main_red=Validate: failure; failing since at least 2026-11-28 (an earlier attempt of its run was not read); latest failed run 2026-11-28,"
done

reset
runs "$(run 28 1 completed failure push 28 "$HEAD_SHA")" "$(run 25 1 completed failure push 25)" \
    "$(run 24 1 completed success push 24)" "$(run 19 2 completed success push 19)"
go
expect "a streak of first attempts that ends at a passing run read keeps the plain wording" \
    "ci_main_red=Validate: failure; failing since 2026-11-25 (the first failed run after the last passing one); latest failed run 2026-11-28,"

# --- which events count: those that run the branch's own code as a check of it -----------
reset
runs "$(run 21 1 completed failure issue_comment 21)" "$(run 22 1 completed failure workflow_run 22)" \
    "$(run 23 1 completed failure repository_dispatch 23)" "$(run 20 1 completed success push 20)" "$(run 19 2 completed success push 19)"
go
first_line "failed runs of issue_comment, workflow_run and repository_dispatch do not make the branch red" \
    "ci_main=green (2 workflows; latest finished run 2026-11-20)"

reset
runs "$(run 21 1 completed failure workflow_dispatch 21)" "$(run 20 1 completed success push 20)" "$(run 19 2 completed success push 19)"
go
expect "a manual run (workflow_dispatch) counts" "ci_main=red (1 of 2 active workflows)" "ci_main_red=Validate: failure; failing since 2026-11-21"

reset
runs "$(run 21 1 completed failure issues 21)" "$(run 19 2 completed success push 19)"
go
first_line "a workflow whose only runs are left-out events is not a check: counted, never green, no line" \
    "ci_main=green (1 workflow; latest finished run 2026-11-19; 1 more has never run as a check of main)"
lacks "a workflow that is not a check of the branch gets no line" "Validate"

reset
bot=()
for i in $(seq 100 159); do bot+=("$(run "$i" 1 completed success issue_comment 25)"); done
runs "${bot[@]}" "$(run 20 1 completed failure push 20 "$HEAD_SHA")" "$(run 19 2 completed success push 19)"
go
first_line "a failed push run behind 60 issue_comment runs of the same workflow is still red" \
    "ci_main=red (1 of 2 active workflows)"
expect "and named" "ci_main_red=Validate: failure;"
for e in push schedule workflow_dispatch; do
    if grep -qF -- "run list -R github.com/acme/ws --workflow 1 --branch main --event $e --limit 50 " "$SB/calls"; then
        pass "the runs of event $e are listed on their own"
    else
        fail "no run list for event $e: $(cat "$SB/calls")"
    fi
done

reset
long=()
for i in $(seq 100 149); do long+=("$(run "$i" 1 completed failure push 25)"); done
runs "${long[@]}" "$(run 20 1 completed success schedule 01)" "$(run 19 2 completed success push 19)"
go
expect "a full list stops the merge: an older run of another event is not the last passing one" \
    "ci_main_red=Validate: failure; failing since at least 2026-11-25 (no passing run among the runs read)"

# --- every active workflow is read, or named as not read ----------------------------------
reset
busy=()
for i in $(seq 100 159); do busy+=("$(run "$i" 1 completed success push 25)"); done
runs "${busy[@]}" "$(run 20 2 completed failure schedule 01)"
go
first_line "a quiet workflow's red run behind 60 runs of a busy one is read" "ci_main=red (1 of 2 active workflows)"
expect "the quiet workflow's failure is named" "ci_main_red=Lint: failure;"

reset
prs=()
for i in $(seq 100 149); do prs+=("$(run "$i" 1 completed success pull_request 25)"); done
runs "${prs[@]}" "$(run 20 1 completed failure push 01)" "$(run 19 2 completed success push 01)"
go
first_line "50 newer pull_request runs do not hide a failed push run: red" \
    "ci_main=red (1 of 2 active workflows)"
expect "and named" "ci_main_red=Validate: failure;"

reset
can=()
for i in $(seq 100 149); do can+=("$(run "$i" 1 completed cancelled push 25)"); done
runs "${can[@]}" "$(run 20 1 completed failure push 01)"
go
expect "50 cancelled runs hide the older result: unknown" "ci_main=unknown (" \
    "ci_main_unknown=Validate: no finished result among its last 50 runs on main"

reset
python3 -c 'import json; print(json.dumps([{"id": i, "name": "W%d" % i, "path": ".github/workflows/w%d.yml" % i, "state": "active"} for i in range(1, 501)]))' > "$STUB/workflows.json"
runs "$(run 20 1 completed success push 20)"
go
first_line "a workflow list as long as the limit is unknown: more may exist" \
    "ci_main=unknown (acme/ws lists 500 workflows or more; not every one could be read)"

reset
runs "$(run 20 1 completed success push 20)"
echo "HTTP 502" > "$STUB/fail_run_2"
go
first_line "one workflow's runs that cannot be listed: unknown, never green" \
    "ci_main=unknown (could not tell the result of 1 of 2 active workflows)"
expect "the workflow is named with gh's reason" "ci_main_unknown=Lint: gh could not list its runs: HTTP 502"

reset
runs "$(run 20 1 completed failure push 20)"
echo "HTTP 502" > "$STUB/fail_run_2"
go
first_line "red beside a workflow not read: red" "ci_main=red (1 of 2 active workflows)"
expect "red beside a workflow not read: both named" "ci_main_red=Validate: failure;" "ci_main_unknown=Lint: gh could not list its runs: HTTP 502"

reset
runs "$(run 20 1 completed success push 20)"
touch "$STUB/sleep_run"
RC=0; OUT="$(SITREP_CI_GH_TIMEOUT=2 bash "$SUT" --repo "$SLUG" 2> "$SB/err")" || RC=$?; ERR="$(cat "$SB/err")"
expect "a gh call that times out is said to have timed out" "ci_main=unknown (" "gh could not list its runs: timed out after 2 seconds"


reset
python3 -c 'import json; print(json.dumps([{"id": i, "name": "W%d" % i, "path": ".github/workflows/w%d.yml" % i, "state": "active" if i > 1 else "disabled_manually"} for i in range(1, 501)]))' > "$STUB/workflows.json"
runs "$(run 20 2 completed success push 20)"
go
first_line "the workflow cap counts disabled workflows too (the list is read with --all)" \
    "ci_main=unknown (acme/ws lists 500 workflows or more; not every one could be read)"

reset
python3 -c 'import json; print(json.dumps([{"id": i, "name": "W%d" % i, "path": ".github/workflows/w%d.yml" % i, "state": "active"} for i in range(1, 7)]))' > "$STUB/workflows.json"
runs "$(run 20 1 completed success push 20)"
touch "$STUB/sleep_run"
start=$SECONDS
RC=0; OUT="$(SITREP_CI_DEADLINE=2 bash "$SUT" --repo "$SLUG" 2> "$SB/err")" || RC=$?; ERR="$(cat "$SB/err")"
took=$((SECONDS - start))
first_line "past the check's limit: the workflows not read are unknown" \
    "ci_main=unknown (could not tell the result of 6 of 6 active workflows)"
expect "each named with the limit" "ci_main_unknown=W1: gh could not list its runs: the check's limit of 2 seconds ran out" \
    "ci_main_unknown=W6: gh could not list its runs: the check's limit of 2 seconds ran out"
[[ "$took" -le 5 ]] && pass "the limit bounds the whole check (${took}s)" || fail "the check took ${took}s past a 2-second limit"

# --- values from GitHub cannot split a line or add a record -------------------------------
reset
printf '%s\n' '[{"id":1,"name":"Validate\n","path":".github/workflows/validate.yml","state":"active"},{"id":2,"name":"Lint","path":".github/workflows/lint.yml","state":"active"}]' > "$STUB/workflows.json"
runs "$(run 20 1 completed failure push 20)" "$(run 19 2 completed success push 19)"
go
first_line "a workflow name ending in a newline: still red" "ci_main=red (1 of 2 active workflows)"
if [[ "$(wc -l <<< "$OUT")" -eq 3 && "$(sed -n 3p <<< "$OUT")" == "ci_main_red=Validate : failure; "* ]]; then
    pass "a workflow name ending in a newline stays on its line"
else
    fail "a newline in a name split the output: $OUT"
fi

reset
printf '%s\n' '[{"id":1,"name":"X\nci_main=green (2 workflows) ci_main=none (x)","path":".github/workflows/x.yml","state":"active"},{"id":2,"name":"Lint","path":".github/workflows/lint.yml","state":"active"}]' > "$STUB/workflows.json"
runs "$(run 20 1 completed failure push 20)" "$(run 19 2 completed success push 19)"
go
if [[ "$(grep -c '^ci_main=' <<< "$OUT")" -eq 1 && "$(head -n1 <<< "$OUT")" == "ci_main=red (1 of 2 active workflows)" \
    && "$OUT" == *"ci_main_red=X ci_main=green (2 workflows) ci_main=none (x): failure;"* ]]; then
    pass "a name that tries to add a ci_main= record stays inside its own line"
else
    fail "a crafted name added a record: $OUT"
fi
clean "a crafted name: exit 0, no stderr" && pass "a crafted name: exit 0, no stderr"

# --- one workflow that cannot be judged keeps the others' lines ----------------------------
reset
runs "$(run 20 1 completed failure push 20 | sed 's/2026-11-20T12/0001-01-01T00/g')" "$(run 19 2 completed failure push 19)"
RC=0; OUT="$(TZ=America/New_York bash "$SUT" --repo "$SLUG" 2> "$SB/err")" || RC=$?; ERR="$(cat "$SB/err")"
first_line "a workflow whose runs break the judging: the others' red stays" "ci_main=red (1 of 2 active workflows)"
expect "the broken one is named, the branch line kept" "ci_main_branch=main" "ci_main_red=Lint: failure;" \
    "ci_main_unknown=Validate: its runs could not be judged (OverflowError)"

# --- the "failing since" walk and empty results ----------------------------------------------
reset
runs "$(run 21 1 completed failure push 21)" "$(run 20 1 in_progress '' push 20)" "$(run 19 1 completed failure push 19)" "$(run 15 1 completed success push 15)"
go
expect "the walk stops with 'at least' at a run not finished" \
    "failing since at least 2026-11-21 (the run before it has not finished)"

reset
runs "$(run 21 1 completed failure push 21)" "$(run 20 1 completed '' push 20)"
go
expect "a run before it with an empty result: named so, never 'ended' with no word" \
    "failing since at least 2026-11-21 (the run before it finished with no result named)"

reset
runs "$(run 21 1 completed '' push 21)" "$(run 19 2 completed success push 19)"
go
expect "a latest run with an empty result is not told" "ci_main=unknown (" \
    "ci_main_unknown=Validate: its latest run finished with no result named; https://github.com/acme/ws/actions/runs/21"

reset
prs=()
for i in $(seq 100 104); do prs+=("$(run "$i" 1 completed success pull_request 25)"); done
runs "${prs[@]}" "$(run 20 1 completed failure push 20)"
go
expect "passing pull_request runs are not passing runs read" \
    "failing since at least 2026-11-20 (no passing run among the runs read)"

reset
runs "$(run 20 1 completed cancelled push 20 "$HEAD_SHA" 2)" "$(run 19 1 completed success push 19)"
echo "HTTP 502" > "$STUB/fail_attempt"
go
expect "a finished re-run whose earlier result cannot be read is not said to be running" \
    "ci_main_unknown=Validate: its run of 2026-11-20 was re-run with no result and its earlier result could not be read (HTTP 502)"
lacks "no 'is being re-run' for a finished re-run" "is being re-run"

# --- runs and workflows left out ----------------------------------------------------------
reset
runs "$(run 21 9 completed success dynamic 21)" "$(run 20 1 completed failure push 20)"
go
first_line "the hosting service's own workflow is not read" "ci_main=red (1 of 2 active workflows)"
if ! grep -q -- '--workflow 9 ' "$SB/calls"; then pass "no run list for a dynamic/ workflow"; else fail "a dynamic/ workflow was read"; fi

reset
runs "$(run 21 1 completed failure dynamic 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red dynamic run does not make main red" "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
runs "$(run 21 1 completed failure pull_request 21)" "$(run 22 2 completed failure pull_request_target 21)" "$(run 20 1 completed success push 20)"
go
first_line "a pull request run whose head branch is named main is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
runs "$(run 21 3 completed failure push 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red run of a workflow no longer active is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
printf '%s\n' '[{"id":1,"name":"Validate","path":".github/workflows/validate.yml","state":"active"}]' > "$STUB/workflows.json"
runs "$(run 21 2 completed failure push 21)" "$(run 20 1 completed success push 20)"
go
first_line "a red run of a workflow deleted since (not in the list) is left out" \
    "ci_main=green (1 workflow; latest finished run 2026-11-20)"

reset
runs "$(run 21 3 completed failure push 21)" "$(run 20 9 completed success dynamic 20)"
go
first_line "only runs left out: none" "ci_main=none (no active workflow has run as a check of main)"

reset
printf '%s\n' '[{"id":3,"name":"Old","path":".github/workflows/old.yml","state":"disabled_manually"},{"id":9,"name":"Code review","path":"dynamic/x","state":"active"}]' > "$STUB/workflows.json"
go
first_line "no active workflow of the repository's own: none" "ci_main=none (acme/ws has no active workflow of its own)"

reset
echo '[]' > "$STUB/workflows.json"  # the stub then prints nothing, exit 0, as gh does
go
first_line "a repository with no workflows (gh prints nothing, exit 0) is none" \
    "ci_main=none (acme/ws has no active workflow of its own)"
expect "no workflows: the branch is still named" "ci_main_branch=main"

reset
: > "$STUB/fail_workflow"  # exit 1 with nothing on stdout or stderr
go
first_line "an empty workflow list with a failing exit stays unknown" \
    "ci_main=unknown (gh could not list acme/ws's workflows: exit 1)"

reset
: > "$STUB/runs.json"  # gh prints [] for no runs; an empty run list answer is not one
go
first_line "an empty answer for the runs is unknown, not none" \
    "ci_main=unknown (could not tell the result of 2 of 2 active workflows)"
expect "and named" "ci_main_unknown=Validate: GitHub's answer for its runs did not parse"

# --- unknown, none, running ---------------------------------------------------------
reset
runs "$(run 20 1 completed bogus push 20)" "$(run 19 2 completed success push 19)"
go
first_line "an unmapped conclusion is unknown, never green" "ci_main=unknown (could not tell the result of 1 of 2 active workflows)"
expect "an unmapped conclusion alone keeps its workflow and run link" \
    "ci_main_unknown=Validate: its latest run ended 'bogus', a result the sit-rep does not know; https://github.com/acme/ws/actions/runs/20"

reset
runs "$(run 20 1 completed bogus push 20)" "$(run 19 2 completed failure push 19)"
go
first_line "red beside an unmapped conclusion is red" "ci_main=red (1 of 2 active workflows)"
expect "red beside unmapped: the unmapped workflow gets its own line" \
    "ci_main_unknown=Validate: its latest run ended 'bogus', a result the sit-rep does not know; https://github.com/acme/ws/actions/runs/20"

reset
runs
go
first_line "an empty run list is none" "ci_main=none (no active workflow has run as a check of main)"

reset
runs "$(run 21 1 completed cancelled push 21)" "$(run 20 2 completed skipped push 20)" "$(run 19 1 completed cancelled schedule 19)"
go
first_line "runs that were all cancelled or skipped are unknown, not none" \
    "ci_main=unknown (could not tell the result of 2 of 2 active workflows)"
expect "each named: all cancelled or skipped" "ci_main_unknown=Validate: its runs on main were all cancelled or skipped" \
    "ci_main_unknown=Lint: its runs on main were all cancelled or skipped"

reset
runs "$(run 21 1 in_progress '' push 21)" "$(run 20 1 completed cancelled push 20)"
go
first_line "no finished verdict and a run in progress is running; a workflow not a check is counted" \
    "ci_main=running (1 in progress, none finished; 1 more has never run as a check of main)"

# --- the branch's head ----------------------------------------------------------------
reset
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")"
echo "gh: HTTP 502" > "$STUB/fail_api"
go
expect "a failed head lookup says it cannot tell, the line stays red" \
    "ci_main=red (" "cannot tell whether main's head has moved"

reset
echo trunk > "$STUB/branch"
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")"
go
expect "the default branch is GitHub's: runs and head are read for it, and named" "still the newest commit on trunk" "ci_main_branch=trunk"
if grep -q -- '--branch trunk' "$SB/calls" && grep -qF 'api --hostname github.com repos/acme/ws/branches/trunk --jq .commit.sha' "$SB/calls"; then
    pass "the run lists and the head lookup name the default branch GitHub gave"
else
    fail "the run list or head lookup did not name trunk: $(cat "$SB/calls")"
fi

reset
printf '%s\n' 'rel/1#a?b%c d' > "$STUB/branch"
runs "$(run 20 1 completed failure push 20 "$HEAD_SHA")"
go
if grep -qF 'api --hostname github.com repos/acme/ws/branches/rel/1%23a%3Fb%25c%20d --jq .commit.sha' "$SB/calls" \
    && grep -qF -- '--branch rel/1#a?b%c d ' "$SB/calls"; then
    pass "the branch is percent-encoded in the API path, passed as is to the run list"
else
    fail "branch not encoded: $(cat "$SB/calls")"
fi

# --- gh failing, unparseable ----------------------------------------------------------
reset
echo "gh: not logged in" > "$STUB/fail_run"
go
first_line "gh failing on the run lists is unknown" \
    "ci_main=unknown (could not tell the result of 2 of 2 active workflows)"
expect "gh's reason is kept" "ci_main_unknown=Validate: gh could not list its runs: gh: not logged in"

reset
echo "HTTP 404" > "$STUB/fail_repo"
go
first_line "gh failing on the default branch is unknown" \
    "ci_main=unknown (gh could not read acme/ws's default branch: HTTP 404)"
lacks "no branch line before the branch is read" "ci_main_branch="

reset
echo "HTTP 403" > "$STUB/fail_workflow"
go
first_line "gh failing on the workflow list is unknown" \
    "ci_main=unknown (gh could not list acme/ws's workflows: HTTP 403)"

reset
printf 'not json\n' > "$STUB/workflows.json"
go
first_line "a workflow list that does not parse is unknown" "ci_main=unknown (the answer from GitHub did not parse)"

reset
printf 'not json\n' > "$STUB/runs.json"
go
first_line "runs that do not parse are unknown" "ci_main=unknown (could not tell the result of 2 of 2 active workflows)"
expect "and named" "ci_main_unknown=Validate: GitHub's answer for its runs did not parse"

reset
printf '[{"databaseId":1,"workflowDatabaseId":1,"event":"push"}]\n' > "$STUB/runs.json"
go
expect "a run missing its fields is unknown" "ci_main=unknown (" "ci_main_unknown=Validate: GitHub's answer for its runs did not parse"

reset
printf '[%s]\n' "$(run 20 1 completed failure push 20 | sed 's/"headSha":"[a-z]*"/"headSha":null/')" > "$STUB/runs.json"
go
expect "a run whose fields are not text is unknown" "ci_main=unknown (" "ci_main_unknown=Validate: GitHub's answer for its runs did not parse"

reset
printf '[%s]\n' "$(run 20 1 completed failure push 20 | sed 's/Z"/"/')" > "$STUB/runs.json"
go
expect "a run time with no zone is unknown, no traceback" "ci_main=unknown (" "ci_main_unknown=Validate: GitHub's answer for its runs did not parse"

reset
printf '[%s,%s]\n' "$(run 21 1 in_progress x push 21 | sed 's/"conclusion":"x"/"conclusion":null/')" "$(run 20 1 completed success push 20)" > "$STUB/runs.json"
go
first_line "a null conclusion on a run in progress parses" "ci_main=green (1 workflow; latest finished run 2026-11-20; 1 more has never run as a check of main)"

reset
: > "$STUB/branch"
go
first_line "no default branch named is unknown" "ci_main=unknown (gh named no default branch for acme/ws)"

# gh not installed: a PATH with the tools the script needs, but no gh.
NOGH="$SB/nogh"
mkdir -p "$NOGH"
for t in bash dirname python3 sed grep git cat; do
    p="$(command -v "$t")" && ln -s "$p" "$NOGH/$t"
done
RC=0; OUT="$(PATH="$NOGH" bash "$SUT" --repo "$SLUG" 2> "$SB/err")" || RC=$?; ERR="$(cat "$SB/err")"
first_line "gh not installed is unknown" "ci_main=unknown (gh is not installed)"

# --- every gh call names the repository and only reads ------------------------------
reset
runs "$(run 20 1 completed failure push 20)"
go
bad=""
while IFS= read -r c; do
    case "$c" in
        "repo view github.com/acme/ws "*) ;;
        "workflow list -R github.com/acme/ws --all "*|"run list -R github.com/acme/ws --workflow "*) ;;
        "api --hostname github.com repos/acme/ws/branches/main --jq .commit.sha") ;;
        *) bad+="$c; " ;;
    esac
done < "$SB/calls"
if [[ -z "$bad" && "$(wc -l < "$SB/calls")" -eq 9 ]]; then
    pass "every gh call names the repository on github.com and is a read (repo view, workflow list, a run list per counted event per active workflow, one api GET)"
else
    fail "gh calls not naming github.com/acme/ws, not reads, or not nine: ${bad:-$(cat "$SB/calls")}"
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
go --repo none
first_line "--repo none is skipped" "ci_main=skipped (no GitHub repository for this root)"
if [[ ! -e "$SB/calls" ]]; then pass "skipped makes no gh call"; else fail "skipped called gh: $(cat "$SB/calls")"; fi

go --repo ""
first_line "an empty --repo is unknown, not the silent skipped" "ci_main=unknown (no repository was named)"
if [[ ! -e "$SB/calls" ]]; then pass "an empty --repo makes no gh call"; else fail "empty --repo called gh: $(cat "$SB/calls")"; fi

mkdir -p "$SB/r/noorigin" "$SB/r/gitlab" "$SB/r/gh/sub"
g -C "$SB/r/noorigin" init -q
g -C "$SB/r/gitlab" init -q
g -C "$SB/r/gitlab" remote add origin git@gitlab.com:acme/ws.git
g -C "$SB/r/gh" init -q
g -C "$SB/r/gh" remote add origin https://github.com/acme/ws.git
go --dir "$SB/r/noorigin"
first_line "a root with no origin is skipped" "ci_main=skipped (no origin remote)"
go --dir "$SB/r/gitlab"
first_line "a root whose origin is not on GitHub is skipped" "ci_main=skipped (origin is not a GitHub repository)"
go --dir "$SB/r/gh/sub"
first_line "a folder inside another repository is skipped, never read as that repository" \
    "ci_main=skipped (this root is not a git repository of its own)"
go --dir "$SB/r"
first_line "a folder that is no git repository is skipped" "ci_main=skipped (this root is not a git repository of its own)"
runs "$(run 20 1 completed success push 20)" "$(run 19 2 completed success push 19)"
go --dir "$SB/r/gh"
first_line "--dir reads the repository from a github.com origin" "ci_main=green (2 workflows; latest finished run 2026-11-20)"
RC=0; OUT="$(cd "$SB/r/gh" && bash "$SUT" 2> "$SB/err")" || RC=$?; ERR="$(cat "$SB/err")"
first_line "with no argument, the current directory is the root" "ci_main=green (2 workflows; latest finished run 2026-11-20)"

# --- usage ----------------------------------------------------------------------------
for bad_repo in 'not a slug' 'acme/..' 'acme/.'; do
    rc=0; bash "$SUT" --repo "$bad_repo" >/dev/null 2>&1 || rc=$?
    [[ "$rc" -eq 2 ]] && pass "--repo '$bad_repo' is a usage error (exit 2)" || fail "--repo '$bad_repo' exited $rc"
done
for knob in SITREP_CI_GH_TIMEOUT=0 SITREP_CI_GH_TIMEOUT=-1 SITREP_CI_GH_TIMEOUT=abc SITREP_CI_GH_TIMEOUT=1.5 SITREP_CI_DEADLINE=0; do
    rc=0; env "$knob" bash "$SUT" --repo "$SLUG" >/dev/null 2>&1 || rc=$?
    [[ "$rc" -eq 2 ]] && pass "$knob is a usage error (exit 2)" || fail "$knob exited $rc"
done
rc=0; bash "$SUT" --bogus >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] && pass "an unknown argument is a usage error (exit 2)" || fail "unknown argument exited $rc"

echo
echo "Results: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
