#!/usr/bin/env bash
# .agent/scripts/sitrep_ci_main.sh
# The CI state of a root's default branch on GitHub, per workflow, for the
# sit-rep's Problems step (issue #550, part 1). Read-only: a merge no longer
# has to wait on CI for a red main to be seen.
#
#   sitrep_ci_main.sh --repo <owner/repo|none>
#       The repository the caller already decided (the sit-rep passes
#       sitrep_root.sh's pr_source; `none` means the root has none).
#   sitrep_ci_main.sh [--dir <dir>]
#       The repository is read from <dir>'s origin (default: the current
#       directory), only when <dir> is the top of a git repository of its
#       own, with extract_gh_slug (_issue_helpers.sh): only a github.com
#       origin names a GitHub repository.
#
# Prints one line, `ci_main=<state> (<detail>)`, and for a red state one
# more line per red workflow:
#   ci_main=skipped (<why>)   no GitHub repository for this root (hosting is
#                             optional; the sit-rep prints nothing for it)
#   ci_main=unknown (<why>)   gh missing or failing, an answer that does not
#                             parse, a conclusion not mapped below, or runs
#                             that were all cancelled or skipped. Never a
#                             guess, never green.
#   ci_main=none (<detail>)   no run of a current workflow on the branch
#   ci_main=running (<n> in progress, none finished)
#   ci_main=green (<k> workflows; latest finished run <date>)
#   ci_main=red (<k> of <n> workflows with a finished run)
#   ci_main_red=<workflow>: <conclusion>; <since>; latest failed run
#       <date>, commit <sha7>, <event>, <head words>[; a newer run is in
#       progress]; <url>
#   ci_main_unknown=<workflow>: unmapped conclusion <c>; <url>   (beside red)
# where <since> is one of
#   failing since <date> (the first failed run after the last passing one)
#   failing in every finished run read, back to <date> (no passing run
#       among the last 50 runs)
#   failing since at least <date> (the run before it ended <c>)
# and <head words> is "still the newest commit on <branch>", "<branch> has
# newer commits" or "cannot tell whether <branch> has newer commits".
#
# How the verdict is read:
#   - The branch is the repository's default branch as GitHub names it
#     (`gh repo view`), not the local one.
#   - `gh run list -R <repo> --branch <branch> --limit 50`. Left out:
#     runs with event `dynamic` (the hosting service's own runs, such as a
#     code review it runs), and `pull_request` and `pull_request_target`
#     runs (a pull request whose head branch carries the default branch's
#     name, e.g. from a fork, is not the default branch's verdict).
#   - Only workflows still active (`gh workflow list -R <repo> --all`,
#     state `active`) are read: a workflow deleted or disabled after a red
#     run would otherwise stay red until it aged out of the 50 runs.
#   - Per workflow, the verdict is its latest completed run whose
#     conclusion is not `cancelled` or `skipped` (a run cancelled by a
#     newer push is no verdict). `success` and `neutral` are green;
#     `failure`, `timed_out`, `startup_failure`, `action_required` and
#     `stale` are red; anything else is unknown.
#   - Overall: red when any workflow is red (a newer green run of another
#     workflow does not hide it, nor does a newer run of the same workflow
#     still in progress: that is noted); else unknown when any is unmapped;
#     else green when at least one workflow has a verdict; else running
#     when a run is in progress; else, with runs read, unknown (all
#     cancelled or skipped); with none, none.
#   - "Failing since" walks the red workflow's finished runs back from the
#     verdict run, skipping cancelled and skipped ones, to the first red run
#     after the last green one. It never claims more than the window shows.
#   - Dates are local calendar dates of the run's creation time.
#
# Every gh call names the repository: `-R <repo>` for run and workflow
# lists; `gh repo view <repo>` and `gh api repos/<repo>/...` take it as
# their argument (neither has -R). Each call is bounded by `timeout` when
# the machine has it (30 seconds).
#
# Exit: 0 whenever a line is printed (every state above); 2 on usage.
#
# user-tier: inert -- read-only: prints on stdout and writes nothing, no
# temporary file either; its gh calls only read (repo view, workflow list,
# run list, one api GET).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_issue_helpers.sh
source "$SCRIPT_DIR/_issue_helpers.sh"

usage() {
    echo "usage: sitrep_ci_main.sh [--repo <owner/repo|none> | --dir <dir>]" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 2
}

REPO="" REPO_SET=0 DIR="."
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) [[ $# -ge 2 ]] || usage "--repo needs a value"; REPO="$2"; REPO_SET=1; shift 2 ;;
        --dir) [[ $# -ge 2 ]] || usage "--dir needs a value"; DIR="$2"; shift 2 ;;
        -h|--help) usage ;;
        *) usage "unknown argument: $1" ;;
    esac
done

SLUG_RE='^[A-Za-z0-9][A-Za-z0-9_-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*$'
if [[ "$REPO_SET" -eq 1 ]]; then
    if [[ "$REPO" == none || -z "$REPO" ]]; then
        echo "ci_main=skipped (no GitHub repository for this root)"; exit 0
    fi
    [[ "$REPO" =~ $SLUG_RE ]] || usage "--repo takes owner/repo or none (got '$REPO')"
else
    top="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" || top=""
    here="$(cd "$DIR" 2>/dev/null && pwd -P)" || here=""
    [[ -n "$top" ]] && top="$(cd "$top" && pwd -P)"
    if [[ -z "$top" || "$top" != "$here" ]]; then
        echo "ci_main=skipped (this root is not a git repository of its own)"; exit 0
    fi
    url="$(git -C "$top" remote get-url origin 2>/dev/null)" || {
        echo "ci_main=skipped (no origin remote)"; exit 0; }
    REPO="$(extract_gh_slug "$url")"
    [[ -n "$REPO" ]] || { echo "ci_main=skipped (origin is not a GitHub repository)"; exit 0; }
fi

command -v gh >/dev/null 2>&1 || { echo "ci_main=unknown (gh is not installed)"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "ci_main=unknown (python3 is not installed)"; exit 0; }
TIMEOUT_BIN="$(command -v timeout 2>/dev/null || true)"

# run_gh <args...>: gh under the timeout, stdin from /dev/null. Sets
# GH_OUT to its stdout and GH_WHY to the reason when it fails (its first
# error line, or the timeout); returns gh's status. stderr is told from
# stdout by a prefix on each of its lines, so nothing is written to disk.
MARK='gh-stderr: '
run_gh() {
    local all rc=0
    all="$( { { if [[ -n "$TIMEOUT_BIN" ]]; then "$TIMEOUT_BIN" -k 5 30 gh "$@"; else gh "$@"; fi; } \
        </dev/null 2>&1 1>&3 3>&- | sed "s/^/$MARK/"; exit "${PIPESTATUS[0]}"; } 3>&1 )" || rc=$?
    GH_OUT="$(grep -v "^$MARK" <<< "$all")"
    GH_WHY=""
    if [[ "$rc" -ne 0 ]]; then
        if [[ "$rc" -eq 124 ]]; then
            GH_WHY="timed out after 30 seconds"
        else
            GH_WHY="$(grep -m1 "^$MARK." <<< "$all")"
            GH_WHY="${GH_WHY#"$MARK"}"
            GH_WHY="${GH_WHY:-exit $rc}"
        fi
    fi
    return "$rc"
}

run_gh repo view "$REPO" --json defaultBranchRef --jq .defaultBranchRef.name || {
    echo "ci_main=unknown (gh could not read $REPO's default branch: $GH_WHY)"; exit 0; }
BRANCH="${GH_OUT//$'\n'/}"
if [[ -z "$BRANCH" ]]; then
    echo "ci_main=unknown (gh named no default branch for $REPO)"; exit 0
fi

run_gh workflow list -R "$REPO" --all --limit 200 --json id,name,state || {
    echo "ci_main=unknown (gh could not list $REPO's workflows: $GH_WHY)"; exit 0; }
WORKFLOWS="$GH_OUT"

run_gh run list -R "$REPO" --branch "$BRANCH" --limit 50 \
    --json databaseId,workflowName,workflowDatabaseId,conclusion,status,event,headSha,createdAt,url || {
    echo "ci_main=unknown (gh could not list the runs on $BRANCH: $GH_WHY)"; exit 0; }
RUNS="$GH_OUT"

# The verdict. HEAD_SHA is empty on the first pass; a red verdict asks for
# the branch's head and runs it again, so the head is looked up only then.
read -r -d '' VERDICT_PY <<'PY'
import datetime, json, os, sys

GREEN = {"success", "neutral"}
RED = {"failure", "timed_out", "startup_failure", "action_required", "stale"}
NO_VERDICT = {"cancelled", "skipped"}
LEFT_OUT_EVENTS = {"dynamic", "pull_request", "pull_request_target"}
branch = os.environ["CI_BRANCH"]
head = os.environ.get("CI_HEAD", "")
head_looked = os.environ.get("CI_HEAD_LOOKED", "") == "1"

def bad():
    print("ci_main=unknown (the answer from GitHub did not parse)")
    sys.exit(0)

try:
    runs = json.loads(os.environ["CI_RUNS"])
    wfs = json.loads(os.environ["CI_WORKFLOWS"])
except Exception:
    bad()
if not isinstance(runs, list) or not isinstance(wfs, list):
    bad()
try:
    active = {int(w["id"]) for w in wfs if w.get("state") == "active"}
    keyed = []
    for r in runs:
        when = datetime.datetime.fromisoformat(str(r["createdAt"]).replace("Z", "+00:00"))
        keyed.append((when, int(r["databaseId"]), r))
        int(r["workflowDatabaseId"])
        for f in ("status", "conclusion", "event", "workflowName", "headSha", "url"):
            if not isinstance(r[f], str):
                raise ValueError(f)
except Exception:
    bad()

def runs_word(n):
    return "%d run%s" % (n, "" if n == 1 else "s")

def day(when):
    return when.astimezone().date().isoformat()

keyed.sort(key=lambda k: (k[0], k[1]), reverse=True)
shown = [k for k in keyed if k[2]["event"] not in LEFT_OUT_EVENTS]
current = [k for k in shown if int(k[2]["workflowDatabaseId"]) in active]
past = len(shown) - len(current)

if not current:
    if not keyed:
        print("ci_main=none (no runs on %s)" % branch)
    else:
        extra = []
        if past:
            extra.append("%s of workflows no longer active" % runs_word(past))
        if len(keyed) - len(shown):
            extra.append("%s of the hosting service's own or of pull requests"
                         % runs_word(len(keyed) - len(shown)))
        print("ci_main=none (no run of a current workflow among the last %d runs on %s; left out: %s)"
              % (len(keyed), branch, ", ".join(extra)))
    sys.exit(0)

groups = {}
order = []
for k in current:
    wid = int(k[2]["workflowDatabaseId"])
    if wid not in groups:
        groups[wid] = []
        order.append(wid)
    groups[wid].append(k)

def kind(c):
    if c in GREEN:
        return "green"
    if c in RED:
        return "red"
    return "unknown"

red, unknown, green, running = [], [], [], 0
latest_finished = None
for wid in order:
    ks = groups[wid]
    vi = None
    for i, (_, _, r) in enumerate(ks):
        if r["status"] == "completed" and r["conclusion"] not in NO_VERDICT:
            vi = i
            break
    newer = ks if vi is None else ks[:vi]
    in_progress = any(r["status"] != "completed" for _, _, r in newer)
    if vi is None:
        if in_progress:
            running += 1
        continue
    when, _, r = ks[vi]
    if latest_finished is None or when > latest_finished:
        latest_finished = when
    k = kind(r["conclusion"])
    name = r["workflowName"] or "workflow %d" % wid
    if k == "green":
        green.append(name)
    elif k == "unknown":
        unknown.append((name, r["conclusion"] or "(none)", r["url"]))
    else:
        # The streak: back from the verdict run, finished runs with a
        # verdict only, while red.
        first = ks[vi]
        stop = None
        for k2 in ks[vi + 1:]:
            r2 = k2[2]
            if r2["status"] != "completed" or r2["conclusion"] in NO_VERDICT:
                continue
            if kind(r2["conclusion"]) == "red":
                first = k2
                continue
            stop = r2["conclusion"] or "(none)"
            break
        if stop is None:
            since = ("failing in every finished run read, back to %s "
                     "(no passing run among the last %d runs)" % (day(first[0]), len(keyed)))
        elif kind(stop) == "green":
            since = ("failing since %s (the first failed run after the last passing one)"
                     % day(first[0]))
        else:
            since = "failing since at least %s (the run before it ended %s)" % (day(first[0]), stop)
        if not head_looked:
            print("ci_main=red")
            sys.exit(0)
        if not head:
            hw = "cannot tell whether %s has newer commits" % branch
        elif head == r["headSha"]:
            hw = "still the newest commit on %s" % branch
        else:
            hw = "%s has newer commits" % branch
        line = "ci_main_red=%s: %s; %s; latest failed run %s, commit %s, %s, %s" % (
            name, r["conclusion"], since, day(when), r["headSha"][:7], r["event"], hw)
        if in_progress:
            line += "; a newer run is in progress"
        red.append(line + "; " + r["url"])

if red:
    print("ci_main=red (%d of %d workflows with a finished run)"
          % (len(red), len(red) + len(green) + len(unknown)))
    for line in red:
        print(line)
    for name, c, url in unknown:
        print("ci_main_unknown=%s: unmapped conclusion %s; %s" % (name, c, url))
elif unknown:
    print("ci_main=unknown (%s)" % "; ".join(
        "%s: unmapped conclusion %s" % (n, c) for n, c, _ in unknown))
elif green:
    print("ci_main=green (%d workflow%s; latest finished run %s)" % (
        len(green), "" if len(green) == 1 else "s", day(latest_finished)))
elif running:
    print("ci_main=running (%d in progress, none finished)" % running)
else:
    print("ci_main=unknown (the last %d runs were all cancelled or skipped)" % len(current))
PY

verdict() {  # <head sha> <looked 0|1>
    CI_RUNS="$RUNS" CI_WORKFLOWS="$WORKFLOWS" CI_BRANCH="$BRANCH" CI_HEAD="$1" CI_HEAD_LOOKED="$2" \
        python3 -I -c "$VERDICT_PY"
}

out="$(verdict "" 0)" || { echo "ci_main=unknown (the verdict could not be computed)"; exit 0; }
if [[ "$out" != "ci_main=red" ]]; then
    printf '%s\n' "$out"
    exit 0
fi
HEAD_SHA=""
run_gh api "repos/$REPO/commits/$BRANCH" --jq .sha && HEAD_SHA="${GH_OUT//$'\n'/}"
[[ "$HEAD_SHA" =~ ^[0-9a-f]{40}$ ]] || HEAD_SHA=""
verdict "$HEAD_SHA" 1 || echo "ci_main=unknown (the verdict could not be computed)"
