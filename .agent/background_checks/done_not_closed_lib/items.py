"""Items to judge: open issues and roadmap notes.

ItemsReader is the one interface the state, loop and output code see:
list(repos) returns an ItemList of items and the repos whose list is
complete (an item missing from a complete list has left the open list; one
missing from an incomplete list is left as it was). Readers shipped:
GitHubIssuesReader (gh) and RoadmapReader (the roadmap at the default ref).
A GitBugIssuesReader is the named next reader (ADR-0010); a reader over a
local file needs no change outside this module.
"""

import datetime as dt
import hashlib
import json
import re
import time

import readonly_exec as rx

ISSUE_LIMIT = 1000
# One `gh issue list` (1000 issues with their comments, many API pages) may
# take this long; the run's deadline cuts it shorter.
LIST_TIMEOUT = 180
TEXT_CHARS = 12000
UTC = dt.timezone.utc

# Copied whole from sitrep_carried.sh (FINISHED): markup and symbols around
# the word are not the word, and a letter or digit right after it makes
# another word (`doneness`). The unit test runs one status table through
# both.
FINISHED = re.compile(r"(?i)^[\W_]*(done|declined|subsumed)(?![^\W_])")
SIGNATURE = re.compile(r"\n---\s*\n\*\*Authored-By\*\*")
CONSIDER_HEADING = re.compile(r"^(#{1,6})\s+(?:to consider|unphased)\b", re.I)
HEADING = re.compile(r"^(#{1,6})\s")
BULLET = re.compile(r"^[-*]\s+(.*)$")
BOLD_LEAD = re.compile(r"^\*\*(.+?)\*\*")
# A code fence: three or more backticks or tildes. It closes only on a line
# of the same character, at least as long, with nothing after it. A
# backtick run with another backtick later on its line is inline code
# (```x```), not a fence: a fence's info string holds none (CommonMark, and
# _roadmap_issue_rows.sh's rule).
FENCE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")
ISSUE_REF = re.compile(r"#\d")


class Item:  # pylint: disable=too-few-public-methods,too-many-instance-attributes
    """One thing to judge."""

    # pylint: disable-next=too-many-arguments
    def __init__(self, item_id, repo, title, text, fp, url="", since=None):
        self.id = item_id
        self.repo = repo
        self.title = title
        self.text = text
        self.fingerprint = fp
        self.url = url
        self.since = since
        self.hint = ""


class ItemList:  # pylint: disable=too-few-public-methods
    """Items read, the repos read whole, and the reader's counts."""

    def __init__(self, items=None, complete_repos=None, counts=None, errors=None):
        self.items = items or []
        self.complete_repos = set(complete_repos or ())
        self.counts = counts or {}
        self.errors = errors or []


class ItemsReader:  # pylint: disable=too-few-public-methods
    """The interface: list(repos) -> ItemList.

    deadline: the epoch second by which a reader that starts processes must
    be done (set by the run from BG_DEADLINE, less the time to write the
    files); None is no deadline."""

    deadline = None

    def list(self, repos):
        """Items of the given repos (slugs or repo names, as the reader uses)."""
        raise NotImplementedError


def fingerprint(title, body):
    """sha256 of title and body: labels and comments are not in it."""
    return hashlib.sha256(("%s\n%s" % (title or "", body or "")).encode("utf-8")).hexdigest()


def strip_signature(text):
    """The text without the AI signature block."""
    return SIGNATURE.split(text or "")[0]


def parse_time(value):
    """An ISO time from gh, as an aware UTC datetime; None when absent."""
    if not value:
        return None
    try:
        t = dt.datetime.fromisoformat(str(value).replace("Z", "+00:00"))
    except ValueError:
        return None
    if t.tzinfo is None:
        t = t.replace(tzinfo=UTC)
    return t.astimezone(UTC)


def issue_item(slug, issue):
    """An Item from one issue of `gh issue list --json`."""
    n = issue.get("number")
    title = str(issue.get("title") or "")
    body = strip_signature(str(issue.get("body") or ""))
    text = "Issue #%s: %s\n\n%s" % (n, title, body)
    comments = issue.get("comments") or []
    if isinstance(comments, list) and comments:
        parts = []
        for c in comments:
            if isinstance(c, dict):
                author = (
                    (c.get("author") or {}).get("login", "")
                    if isinstance(c.get("author"), dict)
                    else ""
                )
                parts.append(
                    "- %s: %s" % (author or "someone", strip_signature(str(c.get("body") or "")))
                )
        text += "\n\nComments:\n" + "\n".join(parts)
    return Item(
        "%s#%s" % (slug, n),
        slug,
        title,
        text[:TEXT_CHARS],
        fingerprint(title, str(issue.get("body") or "")),
        url=str(issue.get("url") or ""),
        since=parse_time(issue.get("createdAt")),
    )


class GitHubIssuesReader(ItemsReader):  # pylint: disable=too-few-public-methods
    """Open issues of each slug, through `gh issue list` (readonly_exec)."""

    def __init__(self, limit=ISSUE_LIMIT, runner=None):
        self.limit = limit
        self.runner = runner or rx.run_fixed_gh_issue_list

    def list(self, repos):
        result = ItemList(counts={"issue_lists_failed": 0})
        for slug in repos:
            timeout = LIST_TIMEOUT
            if self.deadline is not None:
                timeout = min(timeout, self.deadline - time.time())
            if timeout <= 0:
                result.counts["issue_lists_failed"] += 1
                result.errors.append("gh issue list for %s not started: no time left" % slug)
                continue
            res = self.runner(slug, self.limit, timeout=timeout)
            try:
                if res.timed_out:
                    raise ValueError("no answer within %ds" % timeout)
                if res.rc != 0 or res.cut:
                    raise ValueError(_first_line(res.err) or "gh exited %s" % res.rc)
                data = json.loads(res.out)
                if not isinstance(data, list):
                    raise ValueError("gh did not print a list")
            except ValueError as e:
                result.counts["issue_lists_failed"] += 1
                result.errors.append("gh issue list for %s failed: %s" % (slug, e))
                continue
            for issue in data:
                if isinstance(issue, dict) and isinstance(issue.get("number"), int):
                    result.items.append(issue_item(slug, issue))
            if len(data) < self.limit:
                result.complete_repos.add(slug)
        return result


def normalise_key(title):
    """Lower case, blanks collapsed, 80 characters."""
    return " ".join((title or "").lower().split())[:80]


def roadmap_key(title, line):
    """A roadmap item's id key: its normalised title with each `~` doubled,
    or `~line <n>` for an untitled row. The run of `~` before a repeat's
    "~<n>" is then odd, and in a title's key always even, so a repeat
    ("x", "x~2") never takes the id of another title ("x~2" is "x~~2"), and
    an untitled row's never that of a note titled "line <n>"."""
    key = normalise_key(title).replace("~", "~~")
    return key or "~line %d" % line


class RoadmapReader(ItemsReader):  # pylint: disable=too-few-public-methods
    """Roadmap rows with no issue and not finished, and bullets under a
    `To Consider` or `Unphased` heading (any level, any case).

    rows: lines of roadmap_issue_rows (_roadmap_issue_rows.sh), TAB
    separated: line, issue field, status field, item, issue cell, status,
    bare issue numbers. text: the roadmap at the default ref. times: line
    number to author time (epoch seconds), from blame. A row whose Issue
    cell names any issue (a bare #N, or owner/repo#N) is never an item: its
    issue is read by the issues reader when it is one of the root's and
    open; a closed one is a stale row the sit-rep shows; another
    repository's issue is not the root's to judge.

    An item's id is `roadmap:<repo>:<key>` (roadmap_key), from its title,
    never its line or body: an edit to the body keeps the id (the
    fingerprint changes, so the item is judged again); an edit to the
    title is a new id, and the old one is gone at the next run (a shown
    finding then counts as closed after). Items that share a title are
    numbered in file order ("~2", "~3"), so moving one past another swaps
    their ids, and each is judged again on its own text.
    """

    def __init__(self, repo_name, rows, text, times=None):
        self.repo_name = repo_name
        self.rows = rows or []
        self.text = text or ""
        self.times = times or {}

    def _since(self, line):
        t = self.times.get(line)
        return dt.datetime.fromtimestamp(t, UTC) if t else None

    def list(self, repos=None):
        result = ItemList(complete_repos=[self.repo_name])
        seen = {}

        def add(title, body, line):
            key = roadmap_key(title, line)
            seen[key] = seen.get(key, 0) + 1
            if seen[key] > 1:
                key = "%s~%d" % (key, seen[key])
            result.items.append(
                Item(
                    "roadmap:%s:%s" % (self.repo_name, key),
                    self.repo_name,
                    title,
                    body[:TEXT_CHARS],
                    fingerprint(title, body),
                    since=self._since(line),
                )
            )

        for row in self.rows:
            f = row.split("\t")
            if len(f) < 7 or not f[0].isdigit():
                continue
            line, item, cell, status = int(f[0]), f[3], f[4], f[5]
            if FINISHED.match(status.strip()):
                continue
            if ISSUE_REF.search(cell):
                continue
            add(item, "Roadmap row: %s | status: %s" % (item, status), line)
        for line, title, body in self._bullets():
            add(title, "Roadmap note: " + body, line)
        return result

    def _bullets(self):
        out = []
        level = 0
        fence = None  # the open fence's delimiter
        cur = None
        # Lines end at "\n" only, as git and the shim's row numbers count
        # them (str.splitlines also breaks at \x0c, U+2028 and more).
        for n, raw in enumerate(self.text.split("\n"), 1):
            f = FENCE.match(raw)
            if fence:
                if (
                    f
                    and f.group(1)[0] == fence[0]
                    and len(f.group(1)) >= len(fence)
                    and not f.group(2).strip()
                ):
                    fence = None
                continue
            if f and not (f.group(1)[0] == "`" and "`" in f.group(2)):
                fence = f.group(1)
                continue
            h = HEADING.match(raw)
            if h:
                _flush(cur, out)
                cur = None
                m = CONSIDER_HEADING.match(raw)
                if m:
                    level = len(m.group(1))
                elif level and len(h.group(1)) <= level:
                    level = 0
                continue
            if not level:
                continue
            b = BULLET.match(raw)
            if b:
                _flush(cur, out)
                cur = None
                text = b.group(1).strip()
                lead = BOLD_LEAD.match(text)
                title = lead.group(1).strip() if lead else text[:80]
                cur = [n, title, [text]]
            elif cur is not None and raw.strip():
                cur[2].append(raw.strip())
            elif not raw.strip():
                _flush(cur, out)
                cur = None
        _flush(cur, out)
        return out


def _flush(cur, out):
    if cur is not None:
        out.append((cur[0], cur[1], " ".join(cur[2])))


def _first_line(text):
    for line in (text or "").splitlines():
        if line.strip():
            return line.strip()[:300]
    return ""


def read_carried(path):
    """sitrep_carried.sh output: (state, stale rows, part-merged hints by
    issue number)."""
    state, stale, hints = "unknown", [], {}
    try:
        with open(path, encoding="utf-8") as f:
            lines = f.read().splitlines()
    except OSError:
        return state, stale, hints
    for line in lines:
        if line.startswith("carried="):
            state = line[len("carried=") :].split(" ", 1)[0]
        elif line.startswith("stale_row="):
            stale.append(line[len("stale_row=") :])
        elif line.startswith("part_merged_issue=#"):
            f = line[len("part_merged_issue=#") :].split("\t")
            num = f[0].split(" ", 1)[0]
            if num.isdigit():
                prs = f[1] if len(f) > 1 else ""
                left = f[2] if len(f) > 2 else ""
                hint = "Merged pull requests call themselves part of this issue: %s." % prs
                if left:
                    hint += " The latest says: %s" % left
                hints[int(num)] = hint
    return state, stale, hints
