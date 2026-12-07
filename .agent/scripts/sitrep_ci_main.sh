#!/usr/bin/env bash
# .agent/scripts/sitrep_ci_main.sh
# Summary: Print the CI state of a root's default branch on GitHub, per workflow, for the sit-rep
#
# The CI state of a root's default branch on GitHub, per workflow, for the
# sit-rep's Problems step (issue #550, part 1). Read-only. A run on the
# default branch can fail after its merge, which waits for no such run, so
# this is where that failure is seen.
#
#   sitrep_ci_main.sh --repo <owner/repo|none>
#       The repository the caller already decided (the sit-rep passes
#       sitrep_root.sh's pr_source; `none` means the root has none). An
#       empty value is `unknown`, never skipped: the caller lost the name.
#   sitrep_ci_main.sh [--dir <dir>]
#       The repository is read from <dir>'s origin (default: the current
#       directory), only when <dir> is the top of a git repository of its
#       own, with extract_gh_slug (_issue_helpers.sh): only a github.com
#       origin names a GitHub repository.
#
# Prints one line, `ci_main=<state> (<detail>)`; once the default branch is
# read, a second line `ci_main_branch=<branch>`; then one line per red
# workflow and one per workflow whose result could not be read:
#   ci_main=skipped (<why>)   no GitHub repository for this root (hosting is
#                             optional; the sit-rep prints nothing for it)
#   ci_main=unknown (<why>)   the run could not read every active workflow:
#                             gh missing or failing, an answer that does not
#                             parse, too many workflows to list, or one
#                             `ci_main_unknown=` line per workflow it could
#                             not tell. Never a guess, never green.
#   ci_main=none (<detail>)   no active workflow has run as a check of the
#                             branch
#   ci_main=running (<n> in progress, none finished[; <more>])
#   ci_main=green (<k> workflows; latest finished run <date>[; ...][; <more>])
#   ci_main=red (<k> of <n> active workflows)
#   ci_main_red=<workflow>: <conclusion>; <since>; latest failed run
#       <date>, commit <sha7>, <event>, <head words>[; it is being re-run]
#       [; a newer run is in progress]; <url>
#   ci_main_unknown=<workflow>: <why in words>[; <url>]   (beside red, or
#       the reason for unknown)
# where <since> is one of
#   failing since <date> (the first failed run after the last passing one)
#   failing since at least <date> (no passing run among the runs read |
#       the run before it ended <c> | the run before it could not be read
#       | the run before it has not finished | an earlier attempt of its
#       run was not read)
# <more> is "<m> more has (have) never run as a check of <branch>": the
# active workflows that are not a check of the branch (below), counted so
# none is hidden, and given no line of their own;
# and <head words> is "still the newest commit on <branch>", "<branch>'s
# head is now another commit" or "cannot tell whether <branch>'s head has
# moved" (the head is read from the branch, `branches/<branch>`).
# Every value from GitHub (names, events, conclusions, links, gh's error
# lines) is printed with newlines and other control characters replaced
# by a space, so it cannot split a line or add a record.
#
# The rule: green, none and running are answered only when a finished
# result, or the whole run history on the branch, was read for every
# active workflow that is a check of the branch, and every other active
# workflow was read to have no run as one. Whatever was not read is
# `ci_main_unknown=`, by name.
#
# How it reads:
#   - The branch is the repository's default branch as GitHub names it
#     (`gh repo view`), not the local one.
#   - The active workflows: `gh workflow list --all` (state `active`), leaving
#     out the hosting service's own (`dynamic/` paths, such as its code
#     review). A list as long as the limit asked (500), disabled ones
#     counted, is unknown: more may exist. An empty answer with exit 0 is
#     no workflows (gh prints nothing then); the run lists print `[]` for
#     no runs, so an empty answer there does not parse.
#   - Per active workflow and counted event, its own last 50 runs on the
#     branch (`gh run list --workflow <id> --branch <branch> --event <e>`,
#     which GitHub filters), so neither a busy workflow nor runs of events
#     left out push a run out of the window. The lists are merged newest
#     first by creation; when one is full, the merge stops at its oldest
#     run, since that event's older runs were not read. Counted: only runs
#     with event `push`, `schedule` or `workflow_dispatch`, the events that
#     run the branch's own commit as a check of it (the pushed commit, or
#     the branch's latest one for a scheduled or manual run). Every other
#     event is left out: pull requests (one whose head branch carries the
#     default branch's name, e.g. from a fork), issues and comments,
#     `workflow_run`, `repository_dispatch`, the hosting service's
#     `dynamic` runs; they run on the branch for something else's sake.
#   - A workflow's verdict is its newest run with a result: completed and
#     not `cancelled` or `skipped`. A run with no result of its own whose
#     attempt is above 1 (a re-run queued, running, or itself cancelled)
#     takes its earlier attempt's result (`gh api .../attempts/<n>`), so
#     re-running a failed run does not hide the red while it runs.
#     `success` and `neutral` are green; `failure`, `timed_out`,
#     `startup_failure`, `action_required` and `stale` are red; anything
#     else is a result it cannot tell.
#   - A workflow with no verdict: a full list and no run with one is
#     "could not tell" (older runs were not read); fewer, with one in
#     progress, is running; fewer, all cancelled or skipped, is "could not
#     tell"; no run at all of a counted event is not a check of the branch
#     (an issue bot, say, or one never run on it): it is left out of the
#     verdict and gets no line, and is counted as <more>.
#   - Overall: red when any workflow is red (a newer green run of another
#     workflow does not hide it, nor does a newer run of the same workflow
#     in progress: that is noted); else unknown when any workflow could not
#     be told; else green when one has a verdict; else running; else none.
#   - "Failing since", one rule: walk back from the newest red result,
#     past cancelled and skipped runs, through the consecutive red results
#     read. A red result from an attempt above 1 is the last one walked
#     (the attempt before it was not read). The date is the earliest
#     attempt start among those red results, so never after the latest
#     failed run's. It is plain "failing since" only when the walk ended at
#     a passing result it read; otherwise "failing since at least", with
#     the one reason the walk ended. "The runs read" are those of the
#     counted events.
#   - Dates are local calendar dates of when the attempt that gave the
#     result started: the run's `startedAt` (its current attempt), or the
#     earlier attempt's `run_started_at`. Never the run's `createdAt`, which
#     a re-run keeps from its first attempt.
#
# Every gh call names the repository on github.com: `-R github.com/<repo>`
# for workflow and run lists, `gh repo view github.com/<repo>`, and
# `gh api --hostname github.com repos/<repo>/...` (the branch is
# percent-encoded in the path). Each call is bounded at 30 seconds
# (SITREP_CI_GH_TIMEOUT overrides) and the whole check at 60
# (SITREP_CI_DEADLINE overrides), both whole seconds above 0: a workflow
# not read by then is named as not told. gh's stderr is kept apart from
# its answer.
#
# Exit: 0 whenever a line is printed (every state above); 2 on usage.
#
# user-tier: inert -- read-only: prints on stdout and writes nothing, no
# temporary file either; its gh calls only read (repo view, workflow list,
# run lists, api GETs of run attempts and of the branch).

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
    if [[ "$REPO" == none ]]; then
        echo "ci_main=skipped (no GitHub repository for this root)"; exit 0
    fi
    if [[ -z "$REPO" ]]; then
        echo "ci_main=unknown (no repository was named)"; exit 0
    fi
    # . and .. name no repository (owner/.. would be the owner's parent).
    [[ "$REPO" =~ $SLUG_RE && "${REPO#*/}" != . && "${REPO#*/}" != .. ]] \
        || usage "--repo takes owner/repo or none (got '$REPO')"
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

for knob in SITREP_CI_GH_TIMEOUT SITREP_CI_DEADLINE; do
    [[ -z "${!knob:-}" || "${!knob}" =~ ^[1-9][0-9]{0,3}$ ]] \
        || usage "$knob takes a whole number of seconds above 0 (got '${!knob}')"
done

command -v gh >/dev/null 2>&1 || { echo "ci_main=unknown (gh is not installed)"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "ci_main=unknown (python3 is not installed)"; exit 0; }

read -r -d '' CI_PY <<'PY'
import concurrent.futures, datetime, json, os, re, subprocess, sys, time, urllib.parse

REPO = os.environ["CI_REPO"]
HOST = "github.com"
FULL = HOST + "/" + REPO
TIMEOUT = int(os.environ["CI_TIMEOUT"])
LIMIT = int(os.environ["CI_DEADLINE"])
DEADLINE = time.monotonic() + LIMIT
PER_WORKFLOW = 50
WORKFLOW_LIMIT = 500
ATTEMPT_LOOKUPS = 5
GREEN = {"success", "neutral"}
RED = {"failure", "timed_out", "startup_failure", "action_required", "stale"}
NO_RESULT = {"cancelled", "skipped"}
COUNTED_EVENTS = ("push", "schedule", "workflow_dispatch")
RUN_FIELDS = "databaseId,attempt,conclusion,status,event,headSha,createdAt,startedAt,url"


class GhError(Exception):
    pass


class BadAnswer(Exception):
    pass


def gh(*args):
    """gh's stdout; GhError with its first stderr line, the call's timeout,
    or the whole check's limit."""
    left = DEADLINE - time.monotonic()
    out_of_time = "the check's limit of %d seconds ran out" % LIMIT
    if left <= 0:
        raise GhError(out_of_time)
    try:
        p = subprocess.run(["gh", *args], stdin=subprocess.DEVNULL, capture_output=True,
                           text=True, timeout=min(TIMEOUT, left))
    except subprocess.TimeoutExpired:
        raise GhError("timed out after %d seconds" % TIMEOUT if TIMEOUT <= left else out_of_time)
    except OSError as e:
        raise GhError("could not run gh: %s" % (e.strerror or e))
    if p.returncode != 0:
        why = next((l.strip() for l in p.stderr.splitlines() if l.strip()), "")
        raise GhError(why or "exit %d" % p.returncode)
    return p.stdout


def gh_json(*args, nothing=None):
    """gh's answer parsed. nothing: what an empty answer with exit 0 means,
    for a call where gh prints nothing for an empty list; otherwise an empty
    answer, like any text that does not parse, is BadAnswer."""
    out = gh(*args)
    if nothing is not None and out == "":
        return nothing
    try:
        return json.loads(out)
    except ValueError:
        raise BadAnswer()


# Newlines, other control characters and line separators in a value from
# GitHub would split a line or start a record of their own.
UNSAFE = re.compile(r"[\x00-\x1f\x7f-\x9f\u2028\u2029]+")


def safe(line):
    return UNSAFE.sub(" ", line).rstrip()


def done(first, branch=None, rest=()):
    """Prints the record lines, each made safe, and ends the run."""
    print(safe(first))
    if branch is not None:
        print("ci_main_branch=" + safe(branch))
    for line in rest:
        print(safe(line))
    sys.exit(0)


def day(when):
    return when.astimezone().date().isoformat()


def kind(c):
    if c in GREEN:
        return "green"
    if c in RED:
        return "red"
    return "unknown"


def ended(c):
    return "ended %s" % c if c else "finished with no result named"


def stamp(v, f):
    t = datetime.datetime.fromisoformat(str(v).replace("Z", "+00:00"))
    if t.tzinfo is None:
        raise ValueError(f)
    return t


def parse_run(r):
    when = stamp(r["createdAt"], "createdAt")
    if r["status"] == "completed":  # its own result is dated by its attempt's start
        r["startedAt"] = stamp(r["startedAt"], "startedAt")
    for f in ("status", "event", "headSha", "url"):
        if not isinstance(r[f], str):
            raise ValueError(f)
    c = r.get("conclusion")
    if c is None:
        r["conclusion"] = ""
    elif not isinstance(c, str):
        raise ValueError("conclusion")
    if isinstance(r["attempt"], bool) or not isinstance(r["attempt"], int):
        raise ValueError("attempt")
    return (when, int(r["databaseId"]), r)


class Workflow:
    """One active workflow's read: state is green, red, unknown, running or never."""

    def __init__(self, wid, name):
        self.wid, self.name = wid, name
        self.state, self.why, self.url = "unknown", "", None
        self.verdict = None      # (when, id, run, conclusion)
        self.att, self.at = 0, None  # the verdict's attempt and its start
        self.day = ""            # the verdict attempt's date
        self.since = ""
        self.notes = []
        self.read = 0

    def result(self, r):
        """(conclusion, from an earlier attempt, attempt, its start) or None:
        the run's own result, else its newest earlier attempt's. GhError/
        BadAnswer when one could not be read."""
        if r["status"] == "completed" and r["conclusion"] not in NO_RESULT:
            return r["conclusion"], False, r["attempt"], r["startedAt"]
        a = r["attempt"] - 1
        lookups = 0
        while a >= 1:
            if lookups == ATTEMPT_LOOKUPS:
                raise GhError("more than %d earlier attempts" % ATTEMPT_LOOKUPS)
            lookups += 1
            got = gh_json("api", "--hostname", HOST,
                          "repos/%s/actions/runs/%d/attempts/%d" % (REPO, int(r["databaseId"]), a))
            if not isinstance(got, dict) or not isinstance(got.get("status"), str):
                raise BadAnswer()
            c = got.get("conclusion") or ""
            if not isinstance(c, str):
                raise BadAnswer()
            if got["status"] == "completed" and c not in NO_RESULT:
                try:
                    return c, True, a, stamp(got.get("run_started_at"), "run_started_at")
                except ValueError:
                    raise BadAnswer()
            a -= 1
        return None

    def judge(self, branch):
        """evaluate, with anything unexpected making this workflow not told
        rather than losing the other workflows' lines."""
        try:
            self.evaluate(branch)
        except Exception as e:
            self.state, self.url, self.notes = "unknown", None, []
            self.why = "its runs could not be judged (%s)" % type(e).__name__

    def evaluate(self, branch):
        lists = []
        try:
            for ev in COUNTED_EVENTS:
                raw = gh_json("run", "list", "-R", FULL, "--workflow", str(self.wid), "--branch", branch,
                              "--event", ev, "--limit", str(PER_WORKFLOW), "--json", RUN_FIELDS)
                if not isinstance(raw, list):
                    raise BadAnswer()
                try:
                    lists.append([parse_run(r) for r in raw])
                except Exception:
                    raise BadAnswer()
        except GhError as e:
            self.why = "gh could not list its runs: %s" % e
            return
        except BadAnswer:
            self.why = "GitHub's answer for its runs did not parse"
            return
        # A full list's older runs were not read: the merge stops at its oldest.
        edge = max((min(k[:2] for k in runs) for runs in lists if len(runs) >= PER_WORKFLOW),
                   default=None)
        keyed = [k for runs in lists for k in runs if edge is None or k[:2] >= edge]
        full = edge is not None
        self.read = len(keyed)
        keyed.sort(key=lambda k: (k[0], k[1]), reverse=True)
        shown = [k for k in keyed if k[2]["event"] in COUNTED_EVENTS]
        vi = None
        for i, (when, rid, r) in enumerate(shown):
            rerun = "is being re-run" if r["status"] != "completed" else "was re-run with no result"
            try:
                res = self.result(r)
            except GhError as e:
                self.why = ("its run of %s %s and its earlier result could not be read (%s)"
                            % (day(when), rerun, e))
                self.url = r["url"]
                return
            except BadAnswer:
                self.why = ("its run of %s %s and GitHub's answer for its earlier result did not parse"
                            % (day(when), rerun))
                self.url = r["url"]
                return
            if res is not None:
                vi = i
                conclusion, earlier, self.att, self.at = res
                self.verdict = (when, rid, r, conclusion)
                if earlier and r["status"] != "completed":
                    self.notes.append("it is being re-run")
                break
        if vi is None:
            if full:
                self.why = "no finished result among its last %d runs on %s" % (len(keyed), branch)
            elif any(r["status"] != "completed" for _, _, r in shown):
                self.state = "running"
            elif shown:
                self.why = "its runs on %s were all cancelled or skipped" % branch
            else:
                self.state = "never"
            return
        if any(r["status"] != "completed" for _, _, r in shown[:vi]):
            self.notes.append("a newer run is in progress")
        _, _, r, c = self.verdict
        self.day = day(self.at)
        self.state = kind(c)
        if self.state == "unknown":
            self.why = ("its latest run ended '%s', a result the sit-rep does not know" % c if c
                        else "its latest run finished with no result named")
            self.url = r["url"]
            return
        if self.state != "red":
            return
        # The streak: consecutive red results read, back from the newest. A
        # red result from an attempt above 1 ends it, since the attempt
        # before it was not read. The start is the earliest attempt start in
        # it, plain only when the walk ended at a passing result it read.
        starts, why = [self.at], None
        if self.att > 1:
            why = "an earlier attempt of its run was not read"
        for k2 in ([] if why else shown[vi + 1:]):
            try:
                res = self.result(k2[2])
            except (GhError, BadAnswer):
                why = "the run before it could not be read"
                break
            if res is None:
                if k2[2]["status"] != "completed":
                    why = "the run before it has not finished"
                    break
                continue
            if kind(res[0]) == "red":
                starts.append(res[3])
                if res[2] > 1:
                    why = "an earlier attempt of its run was not read"
                    break
                continue
            why = "" if kind(res[0]) == "green" else "the run before it " + ended(res[0])
            break
        else:
            why = why or "no passing run among the runs read"
        since = day(min(starts))
        if why == "":
            self.since = "failing since %s (the first failed run after the last passing one)" % since
        else:
            self.since = "failing since at least %s (%s)" % (since, why)


def main():
    try:
        branch = gh("repo", "view", FULL, "--json", "defaultBranchRef",
                    "--jq", ".defaultBranchRef.name").strip()
    except GhError as e:
        done("ci_main=unknown (gh could not read %s's default branch: %s)" % (REPO, e))
    if not branch or "\n" in branch:
        done("ci_main=unknown (gh named no default branch for %s)" % REPO)

    try:
        # gh prints nothing (exit 0) for a repository with no workflows.
        wfs = gh_json("workflow", "list", "-R", FULL, "--all", "--limit", str(WORKFLOW_LIMIT),
                      "--json", "id,name,path,state", nothing=[])
        if not isinstance(wfs, list):
            raise BadAnswer()
        listed = []
        for w in wfs:
            for f in ("name", "path", "state"):
                if not isinstance(w[f], str):
                    raise BadAnswer()
            listed.append((int(w["id"]), w["name"], w["path"], w["state"]))
    except GhError as e:
        done("ci_main=unknown (gh could not list %s's workflows: %s)" % (REPO, e), branch)
    except Exception:
        done("ci_main=unknown (the answer from GitHub did not parse)", branch)
    if len(listed) >= WORKFLOW_LIMIT:
        done("ci_main=unknown (%s lists %d workflows or more; not every one could be read)"
             % (REPO, WORKFLOW_LIMIT), branch)
    active = [Workflow(wid, name or "workflow %d" % wid) for wid, name, path, state in listed
              if state == "active" and not path.startswith("dynamic/")]
    if not active:
        done("ci_main=none (%s has no active workflow of its own)" % REPO, branch)

    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(lambda w: w.judge(branch), active))

    red = [w for w in active if w.state == "red"]
    unknown = [w for w in active if w.state == "unknown"]
    green = [w for w in active if w.state == "green"]
    running = [w for w in active if w.state == "running"]
    never = [w for w in active if w.state == "never"]  # not a check of the branch
    more = ("; %d more %s never run as a check of %s" % (len(never), "has" if len(never) == 1 else "have", branch)
            if never else "")
    unknown_lines = ["ci_main_unknown=%s: %s%s" % (w.name, w.why, "; " + w.url if w.url else "")
                     for w in unknown]

    if red:
        head = ""
        try:
            path = "repos/%s/branches/%s" % (REPO, urllib.parse.quote(branch, safe="/"))
            head = gh("api", "--hostname", HOST, path, "--jq", ".commit.sha").strip()
        except GhError:
            pass
        if len(head) != 40 or any(ch not in "0123456789abcdef" for ch in head):
            head = ""
        lines = []
        for w in red:
            _, _, r, c = w.verdict
            if not head or not r["headSha"]:
                hw = "cannot tell whether %s's head has moved" % branch
            elif head == r["headSha"]:
                hw = "still the newest commit on %s" % branch
            else:
                hw = "%s's head is now another commit" % branch
            line = "ci_main_red=%s: %s; %s; latest failed run %s, commit %s, %s, %s" % (
                w.name, c, w.since, w.day, r["headSha"][:7] or "(none)", r["event"], hw)
            for note in w.notes:
                line += "; " + note
            lines.append(line + "; " + r["url"])
        done("ci_main=red (%d of %d active workflows)" % (len(red), len(active)), branch,
             lines + unknown_lines)
    if unknown:
        done("ci_main=unknown (could not tell the result of %d of %d active workflows)"
             % (len(unknown), len(active)), branch, unknown_lines)
    if green:
        latest = max(green, key=lambda w: w.at).day
        extra = ""
        if running:
            extra += "; %d with a first run in progress" % len(running)
        extra += more
        done("ci_main=green (%d workflow%s; latest finished run %s%s)"
             % (len(green), "" if len(green) == 1 else "s", latest, extra), branch)
    if running:
        done("ci_main=running (%d in progress, none finished%s)" % (len(running), more), branch)
    done("ci_main=none (no active workflow has run as a check of %s)" % branch, branch)


try:
    main()
except SystemExit:
    raise
except Exception as e:
    print("ci_main=unknown (the verdict could not be computed: %s)" % type(e).__name__)
PY

if out="$(CI_REPO="$REPO" CI_TIMEOUT="${SITREP_CI_GH_TIMEOUT:-30}" \
    CI_DEADLINE="${SITREP_CI_DEADLINE:-60}" python3 -I -c "$CI_PY")" \
    && [[ "$out" == ci_main=* ]]; then
    printf '%s\n' "$out"
else
    echo "ci_main=unknown (the verdict could not be computed)"
fi
