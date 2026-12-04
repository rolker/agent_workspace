"""The done-and-never-closed check (issue #644, part (b)).

For each open issue and roadmap note of a root, the local model, with the
read-only tools of tools.py, reads the root's repos at their default refs
and answers done, partly done or not done. Only "done" and "partly done"
with a verified citation become findings. The shim
(.agent/background_checks/done_not_closed) prepares $BG_OUT/work/ and runs
`main.py run`, or `main.py mark-wrong <id> [<fingerprint>]`.

Exit codes: 0 ran (an empty findings.jsonl is nothing found); 75 skipped,
the reason in $BG_OUT/reason (no model set, no repo list, no repo
searchable (each repo and why), no items, no issue list); 1 failed (a
state that cannot be read, every issue list failed with no roadmap items,
three transport errors in a row), with a line on stderr, after writing
what it has.
"""

import glob
import json
import os
import shutil
import sys
import time

# -I drops the script's directory from the path; -B (and this) keep
# bytecode out of the workspace repo.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# pylint: disable=wrong-import-position
import evidence as ev  # noqa: E402
import items as it  # noqa: E402
import judge as jd  # noqa: E402
import readonly_exec as rx  # noqa: E402
import state as st  # noqa: E402

# The check's name: its key under `checks` in the root's result file.
CHECK_NAME = "done_not_closed"
DEFAULT_TIMEOUT = 3000
DEFAULT_MAX_ITEMS = 60
TRANSPORT_STOP = 3
# No item starts with less than this before BG_DEADLINE: the worst an item
# can take, and the time to write the files (judge.py says how it is made).
MARGIN = jd.MARGIN

COUNT_NAMES = (
    "items_read judged reused settled_by_script not_judged_cap malformed uncited item_errors "
    "no_change_since issue_lists_failed carried_unknown carried_incomplete slug_unchecked "
    "not_judged_time context_full budget_spent partial_repos short_answers repos_not_searched "
    "slug_no_time carried_no_time"
).split()


class Skip(Exception):
    """Exit 75 with a reason."""


class Fail(Exception):
    """Exit 1 with a line on stderr."""


def read_tsv(path):
    """TAB-separated lines of a file, [] when absent."""
    try:
        with open(path, encoding="utf-8") as f:
            return [line.rstrip("\n").split("\t") for line in f if line.strip()]
    except FileNotFoundError:
        return []


def read_text(path):
    """A file's text, "" when absent."""
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        return ""


def load_repos(work, dropped=None, end=None):
    """Repos from repos.tsv with their default ref resolved to a sha, except
    the repo that holds the roadmap: the shim resolved its ref once, read
    the roadmap at that sha and wrote it in roadmap_repo.tsv with the repo's
    name and path, so the entry of that name at that path (never another
    entry of the same name) is read at that sha (checked to be one of its
    commits) and its ref is not resolved again. A name is searched once:
    a second entry of a name already taken (the roadmap's entry wins its
    name) is dropped. A repo that cannot be read is dropped with a line on
    stderr, and `<name>: <why>` added to `dropped` when given. Git runs with
    no global config, so a safe.directory entry there is not read: a repo
    another user owns is refused by git and dropped with that reason (the
    isolation stays). Each git call is capped at the time left before `end`
    (a time.monotonic() value; None: the per-call cap only), and one with no
    time left is not started: its repo is dropped, saying so."""

    def left():
        return rx.CALL_TIMEOUT if end is None else end - time.monotonic()

    rows = read_tsv(os.path.join(work, "repos.tsv"))
    rx.allow_repos([r[1] for r in rows if len(r) >= 3])
    pinned = {
        (r[0], _real(r[3])): r[2]
        for r in read_tsv(os.path.join(work, "roadmap_repo.tsv"))[:1]
        if len(r) >= 4 and rx.SHA_RE.match(r[2])
    }
    rows = [r for r in rows if len(r) >= 3]

    def drop(name, path, why):
        print("repo %s (%s): %s; not searched" % (name, path, why), file=sys.stderr)
        if dropped is not None:
            dropped.append("%s: %s" % (name, why))

    resolved = []  # (row, sha, pinned) of each entry that resolved
    for r in rows:
        name, path, ref = r[0], r[1], r[2]
        key = (name, _real(path))
        want = pinned.get(key, ref)
        why = ""
        try:
            res = rx.run(rx.argv_resolve_commit(path, want), timeout=left())
            sha = res.out.strip()
            if res.rc != 0 or not rx.SHA_RE.match(sha) or key in pinned and sha != want:
                why = _unreadable(res, want)
        except (rx.Refused, rx.TimeUp) as e:
            why = str(e)
        if why:
            drop(name, path, why)
        else:
            resolved.append((r, sha, key in pinned))
    # One entry per name: the evidence, the model's tools and the state key
    # repos by name. Among the entries that resolved, the one the roadmap
    # was read from wins its name, or else the first; any other is dropped,
    # naming the one searched.
    keep = {}
    for i, (r, _, is_pinned) in enumerate(resolved):
        if r[0] not in keep or is_pinned:
            keep[r[0]] = i
    repos = []
    for i, (r, sha, _) in enumerate(resolved):
        name, path, ref = r[0], r[1], r[2]
        if keep[name] != i:
            drop(
                name,
                path,
                "another repo has the name %s (%s), which is searched; names must be unique"
                % (name, resolved[keep[name]][0][1]),
            )
            continue
        slug = r[3] if len(r) > 3 else ""
        repos.append(ev.Repo(name, path, ref, sha, slug, partial=is_partial(path, left())))
    return repos


def _real(path):
    """A repo path with its symlinks resolved, as the shim writes it."""
    return os.path.realpath(path)


def _unreadable(res, ref):
    """Why a repo's default ref did not resolve, from git's message."""
    if res.timed_out:
        return "ran out of time resolving default ref %s" % ref
    if "dubious ownership" in res.err:
        return (
            "owned by another user; git refuses it without a safe.directory entry, and "
            "this check reads no global config"
        )
    first = next((line.strip() for line in res.err.splitlines() if line.strip()), "")
    return "default ref %s does not resolve%s" % (ref, ": " + first[:200] if first else "")


def is_partial(path, timeout=rx.CALL_TIMEOUT):
    """True when the repo is a partial clone: a promisor pack in its objects
    (False when that cannot be told in the time given)."""
    try:
        res = rx.run(rx.argv_common_dir(path), timeout=timeout)
    except (rx.Refused, rx.TimeUp):
        return False
    common = res.out.strip()
    if res.rc != 0 or not common:
        return False
    pack = os.path.join(path, common, "objects", "pack")
    return bool(glob.glob(os.path.join(glob.escape(pack), "*.promisor")))


def repo_of(item_id):
    """The repo (slug or roadmap repo name) an item id belongs to."""
    if item_id.startswith("roadmap:"):
        return item_id.split(":", 2)[1]
    return item_id.rsplit("#", 1)[0]


class Run:  # pylint: disable=too-many-instance-attributes
    """One run of the check over a prepared work directory."""

    def __init__(self, environ, issues_reader=None, judge_factory=None, clock=time.time):
        self.env = environ
        self.out = environ["BG_OUT"]
        self.work = os.path.join(self.out, "work")
        self.state_dir = environ["BG_STATE"]
        self.model = environ.get("BG_MODEL", "")
        self.url = environ.get("BG_MODEL_URL", "")
        self.clock = clock
        start = clock()
        try:
            self.deadline = float(environ["BG_DEADLINE"])
        except (KeyError, ValueError):
            self.deadline = start + DEFAULT_TIMEOUT
        try:
            self.max_items = max(0, int(environ.get("BG_MAX_ITEMS") or DEFAULT_MAX_ITEMS))
        except ValueError:
            self.max_items = DEFAULT_MAX_ITEMS
        self.issues_reader = issues_reader
        self.judge_factory = judge_factory or (lambda e: jd.Judge(self.url, self.model, e))
        self.counts = dict.fromkeys(COUNT_NAMES, 0)
        self.state = None
        self.evidence = None
        self.items = []
        self.lists = []

    # ---- reading ----

    def read_items(self, evidence):
        """Issues and roadmap items; Skip or Fail when there is nothing."""
        slugs = read_tsv(os.path.join(self.work, "slugs.tsv"))
        pushable = [s[0] for s in slugs if len(s) > 1 and s[1] == "ok"]
        self.counts["slug_unchecked"] = sum(1 for s in slugs if len(s) > 1 and s[1] == "unchecked")
        # The shim had no time left for these (a lookup not started).
        self.counts["slug_no_time"] = sum(1 for s in slugs if len(s) > 1 and s[1] == "no_time")
        carried, stale, hints = it.read_carried(os.path.join(self.work, "carried.txt"))
        if carried in ("unknown", "skipped", "no_time"):
            self.counts["carried_unknown"] = 1
            self.counts["carried_no_time"] = int(carried == "no_time")
        elif carried == "incomplete":
            self.counts["carried_incomplete"] = 1
        self.counts["settled_by_script"] = len(stale)

        roadmap = []
        rinfo = read_tsv(os.path.join(self.work, "roadmap_repo.tsv"))
        if (
            rinfo
            and len(rinfo[0]) >= 2
            and rinfo[0][0] in evidence.repos
            and (len(rinfo[0]) < 4 or _real(evidence.repos[rinfo[0][0]].path) == _real(rinfo[0][3]))
        ):
            rows = ["\t".join(r) for r in read_tsv(os.path.join(self.work, "roadmap.tsv"))]
            text = read_text(os.path.join(self.work, "roadmap.md"))
            evidence.deadline = self._listing_deadline()
            try:
                times = evidence.blame_times(rinfo[0][0], rinfo[0][1])
            except (rx.Refused, rx.TimeUp):
                times = {}
            evidence.deadline = None
            lst = it.RoadmapReader(rinfo[0][0], rows, text, times).list()
            roadmap = lst.items
            self.lists.append(lst)

        issues = []
        have_gh = self.issues_reader is not None or shutil.which("gh") is not None
        if pushable and have_gh:
            reader = self.issues_reader or it.GitHubIssuesReader()
            reader.deadline = self.deadline - jd.WRITE_SLACK
            lst = reader.list(pushable)
            self.lists.append(lst)
            self.counts["issue_lists_failed"] = lst.counts.get("issue_lists_failed", 0)
            for e in lst.errors:
                print(e, file=sys.stderr)
            issues = lst.items
            if lst.counts.get("issue_lists_failed", 0) == len(pushable) and not roadmap:
                raise Fail(lst.errors[-1] if lst.errors else "every issue list failed")
        pr_source = read_text(os.path.join(self.work, "pr_source.txt")).strip()
        for item in issues:
            if item.repo == pr_source:
                n = item.id.rsplit("#", 1)[1]
                if n.isdigit() and int(n) in hints:
                    item.hint = hints[int(n)]
        self.items = issues + roadmap
        self.counts["items_read"] = len(self.items)
        if not self.items:
            if not (pushable and have_gh):
                raise Skip("no issue list")
            raise Skip("no items")

    def _listing_deadline(self):
        """The evidence deadline (a time.monotonic() value) for a call made
        before any item: CALL_TIMEOUT, cut to the time left before
        BG_DEADLINE less the time to write the files."""
        left = self.deadline - self.clock() - jd.WRITE_SLACK
        return time.monotonic() + min(rx.CALL_TIMEOUT, left)

    # ---- the run ----

    def run(self):
        """The whole run; returns the exit code."""
        try:
            return self._run()
        except Skip as e:
            if self.state is not None and self.lists:
                self._mark_gone()
                self.state.save()
            with open(os.path.join(self.out, "reason"), "w", encoding="utf-8") as f:
                f.write("%s\n" % e)
            return 75
        except (Fail, st.StateError) as e:
            print("done_not_closed: %s" % e, file=sys.stderr)
            return 1

    def _run(self):
        if not self.model:
            raise Skip("no model set")
        dropped = []
        repos = load_repos(
            self.work,
            dropped,
            end=time.monotonic() + self.deadline - self.clock() - jd.WRITE_SLACK,
        )
        self.counts["repos_not_searched"] = len(dropped)
        if not repos and dropped:
            raise Skip("no repo searchable (%s)" % "; ".join(dropped))
        if not repos:
            raise Skip("no repo list")
        evidence = ev.GitEvidence(repos)
        self.evidence = evidence
        self.counts["partial_repos"] = sum(1 for r in repos if r.partial)
        self.state = st.State(self.state_dir).load()
        self.read_items(evidence)
        shas = {r.name: r.sha for r in repos}
        # Names listed tonight but not read (a name searched through another
        # entry of it is not one).
        unread = {d.split(": ", 1)[0] for d in dropped} - set(shas)
        due = []
        for item in self.items:
            if self.state.needs_judging(item, shas, jd.CHECK_VERSION, unread):
                due.append(item)
            else:
                self.state.touch(item)
        self.counts["reused"] = len(self.items) - len(due)
        due.sort(key=self.state.order_key)
        self.counts["not_judged_cap"] = max(0, len(due) - self.max_items)
        due = due[: self.max_items]
        newest = {}
        for r in repos:
            evidence.deadline = self._listing_deadline()
            try:
                newest[r.name] = evidence.newest_time(r.name)
            except rx.TimeUp:
                newest[r.name] = None
        evidence.deadline = None
        judge = self.judge_factory(evidence)
        transport_run = 0
        last_error = ""
        for idx, item in enumerate(due):
            if self.deadline - self.clock() < MARGIN:
                self.counts["not_judged_time"] = len(due) - idx
                break
            outcome = self._judge_safely(judge, evidence, repos, newest, item)
            if outcome["status"] == "transport":
                transport_run += 1
                last_error = outcome.get("error", "")
            else:
                transport_run = 0
            self.state.record(item, outcome, shas, jd.CHECK_VERSION)
            self.state.save()
            if transport_run >= TRANSPORT_STOP:
                self._finish()
                raise Fail(
                    "%d transport errors in a row, the last: %s" % (TRANSPORT_STOP, last_error)
                )
        self._finish()
        return 0

    def _judge_safely(self, judge, evidence, repos, newest, item):
        """_judge_one, with anything it raises (a shape nobody foresaw in
        the model's or the server's output) made an item error: the item is
        recorded as tried with the reason, and the run goes on. An interrupt
        (KeyboardInterrupt, SystemExit) is not an Exception and still ends
        the run."""
        try:
            return self._judge_one(judge, evidence, repos, newest, item)
        except Exception as e:  # pylint: disable=broad-exception-caught
            evidence.deadline = None
            self.counts["item_errors"] += 1
            reason = "%s: %s" % (type(e).__name__, e)
            print("done_not_closed: %s: %s" % (item.id, reason[:300]), file=sys.stderr)
            return {"status": "error", "error": reason[:300]}

    def _judge_one(self, judge, evidence, repos, newest, item):
        since = item.since.timestamp() if item.since else None
        if since is not None and all(
            newest.get(r.name) is not None and newest[r.name] < since for r in repos
        ):
            self.counts["no_change_since"] += 1
            return {
                "status": "judged",
                "verdict": "not done",
                "model_verdict": None,
                "evidence": "nothing was merged since the item was written",
                "cited": [],
            }
        evidence.deadline = time.monotonic() + jd.PREP_BUDGET
        lines = []
        for r in repos:
            try:
                n = evidence.recent_changes(r.name, jd.since_text(item))
            except rx.TimeUp:
                n = None
            lines.append(
                "- %s: %s%s"
                % (
                    r.name,
                    "%d changes" % n if n is not None else "changes not counted",
                    (
                        " (a partial clone: some files' content is not on this machine, so a "
                        "search there may come back short)"
                        if r.partial
                        else ""
                    ),
                )
            )
        evidence.deadline = None
        outcome = judge.judge(item, jd.build_prompt(item, lines, item.hint))
        status = outcome["status"]
        if status == "judged":
            self.counts["judged"] += 1
            if outcome.get("verdict") == "uncited":
                self.counts["uncited"] += 1
        elif status == "malformed":
            self.counts["malformed"] += 1
        elif status == "context_full":
            self.counts["context_full"] += 1
        else:
            self.counts["item_errors"] += 1
        if outcome.get("budget_spent"):
            self.counts["budget_spent"] += 1
        return outcome

    def _mark_gone(self):
        merged = it.ItemList(items=self.items)
        for lst in self.lists:
            merged.complete_repos |= lst.complete_repos
        self.state.mark_gone(merged, repo_of)

    def _finish(self):
        """Apply new marks, mark gone items, write the three files and save."""
        self.state.apply_marks()
        self._mark_gone()
        if self.evidence is not None:
            self.counts["short_answers"] = self.evidence.short_answers
        with open(os.path.join(self.out, "findings.jsonl"), "w", encoding="utf-8") as f:
            for item, rec in self.state.shown(self.items):
                # Cleaned again here: a state written before the judge
                # cleaned them may still hold control characters.
                finding = {
                    "id": item.id,
                    "title": jd.clean_text(item.title),
                    "verdict": rec["verdict"],
                    "summary": jd.clean_text(rec.get("evidence"))[: jd.SUMMARY_CHARS],
                    "evidence": [
                        {"repo": c["repo"], "ref": c["ref"], "note": jd.clean_text(c["note"])}
                        for c in rec.get("cited") or []
                    ],
                    "first_seen": rec["shown_first"],
                    # The text the verdict was made on: mark-wrong logs the
                    # mark against it (the owner marks what he was shown).
                    "fingerprint": rec["fingerprint"],
                }
                if item.url:
                    finding["url"] = item.url
                f.write(json.dumps(finding, sort_keys=True) + "\n")
        with open(os.path.join(self.out, "measure.json"), "w", encoding="utf-8") as f:
            json.dump(self.state.measure(), f, sort_keys=True)
        with open(os.path.join(self.out, "counts.json"), "w", encoding="utf-8") as f:
            json.dump(self.counts, f, sort_keys=True)
        self.state.save()


def published_finding(path, item_id):
    """The finding `item_id` in the root's result file (`path`, the
    runner's BG_RESULTS), or None when the file, the check or the finding
    is not there."""
    if not path:
        return None
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        findings = data["checks"][CHECK_NAME]["findings"]
    except (OSError, ValueError, KeyError, TypeError):
        return None
    for finding in findings if isinstance(findings, list) else ():
        if isinstance(finding, dict) and finding.get("id") == item_id:
            return finding
    return None


def mark_wrong(environ, item_id, seen=None):
    """Record that the owner judged a published finding wrong, against the
    text that finding was made on. The fingerprint comes from the result
    file the owner reads, never from the state: a run in progress saves the
    state after every judgment, so the state may already hold a newer
    verdict, on newer text, that the owner has not seen. `seen`, the
    fingerprint of the finding as the owner read it (the result file's
    `fingerprint`), is checked against the published one: a run that has
    published the item on newer text since is refused, never marked."""
    finding = published_finding(environ.get("BG_RESULTS"), item_id)
    if finding is None:
        print(
            "done_not_closed: %s is not a finding in the published results" % item_id,
            file=sys.stderr,
        )
        return 1
    fingerprint = finding.get("fingerprint")
    if not isinstance(fingerprint, str) or not st.FINGERPRINT.match(fingerprint):
        print(
            "done_not_closed: the published finding %s names no text fingerprint (published "
            "before it did); mark it after the next run" % item_id,
            file=sys.stderr,
        )
        return 1
    if seen is not None and seen != fingerprint:
        print(
            "done_not_closed: the finding %s was published again on other text since the one "
            "you read (fingerprint %s, now %s); read it again before marking it"
            % (item_id, str(seen)[:12], fingerprint[:12]),
            file=sys.stderr,
        )
        return 1
    try:
        state = st.State(environ["BG_STATE"]).load()
    except st.StateError as e:
        print("done_not_closed: %s" % e, file=sys.stderr)
        return 1
    rec = state.items.get(item_id) or {}
    if rec.get("wrong_fingerprint") == fingerprint:
        print("done_not_closed: %s is already marked wrong" % item_id, file=sys.stderr)
        return 1
    try:
        st.append_mark(environ["BG_STATE"], item_id, fingerprint=fingerprint)
    except (st.StateError, OSError) as e:
        print("done_not_closed: %s" % e, file=sys.stderr)
        return 1
    print("marked wrong: %s" % item_id)
    return 0


def main(argv):
    """Entry point."""
    rx.stop_calls_on_signal()
    if len(argv) >= 2 and argv[1] == "run":
        return Run(os.environ).run()
    if len(argv) in (3, 4) and argv[1] == "mark-wrong":
        return mark_wrong(os.environ, argv[2], argv[3] if len(argv) == 4 else None)
    print("usage: main.py run | mark-wrong <id> [<fingerprint>]", file=sys.stderr)
    return 64


if __name__ == "__main__":
    sys.exit(main(sys.argv))
