"""State between runs: items.json and the append-only marked_wrong.log.

items.json is written to a temporary name in the same directory and
os.replace()d after every judged item, so a run cut short loses nothing; a
file that does not parse is an error (StateError), never an empty state.
mark-wrong only appends one line to marked_wrong.log with one O_APPEND
write, so it is safe while a run holds the state. The line is `<epoch>
<fingerprint> <id>`: the fingerprint of the text whose finding the owner
marked, taken from that finding in the published result file, never from
items.json, which a run in progress may already have re-judged (a line
without one, `<epoch> <id>`, is taken as made on the current text). A mark
made on text that has since changed (the run re-judged the edited item
meanwhile) counts in the measure but hides nothing: the new verdict is one
the owner has not seen. The run applies new lines at load and again just
before its last save, keeping the byte offset it has read, a hash of the
bytes before it, and the time of the last line it applied. A log that no
longer fits them (truncated, or replaced by other text) is read from the
start, skipping lines older than the last one applied; a mark on a finding
already marked on its current text is not counted again.
"""

import datetime as dt
import hashlib
import json
import os
import re
import tempfile
import time

ITEMS = "items.json"
LOG = "marked_wrong.log"
STANDING = ("done", "partly done")
FINGERPRINT = re.compile(r"^[0-9a-f]{64}$")
# Every verdict is judged again once a repo it was judged against has moved
# ("checked again only when it or the repo changed", the issue's part 5): a
# not done or partly done item may have shipped since, and a done one may
# have been reverted. A finding already shown keeps its first_seen and a
# mark wrong on the same text keeps hiding it. A standing done or partly
# done is held while a repo it was judged against is dropped tonight (listed
# but unreadable): judged without the repo that may hold the work, it would
# drop out and come back when the repo returns. A repo no longer listed
# (removed or renamed) holds nothing.


class StateError(Exception):
    """The state cannot be read or written."""


def today():
    """The local date, YYYY-MM-DD."""
    return dt.date.today().isoformat()


class State:
    """The per-item records and the measure's running total."""

    def __init__(self, directory):
        self.dir = directory
        self.items = {}
        self.marked_wrong_total = 0
        self.log_offset = 0
        self.log_hash = ""
        self.log_last = 0

    # ---- load and save ----

    def load(self):
        """Read items.json (absent is a new state) and apply new marks."""
        path = os.path.join(self.dir, ITEMS)
        if os.path.exists(path):
            try:
                with open(path, encoding="utf-8") as f:
                    data = json.load(f)
                if not isinstance(data, dict) or not isinstance(data.get("items"), dict):
                    raise ValueError("not a state object")
                self.items = data["items"]
                self.marked_wrong_total = int(data.get("marked_wrong_total", 0))
                self.log_offset = int(data.get("log_offset", 0))
                self.log_hash = str(data.get("log_hash") or "")
                self.log_last = int(data.get("log_last", 0))
            except (OSError, ValueError, TypeError) as e:
                raise StateError("cannot read %s: %s" % (path, e)) from e
        self.apply_marks()
        return self

    def save(self):
        """Write items.json under a temporary name, then rename it."""
        data = {
            "version": 1,
            "items": self.items,
            "marked_wrong_total": self.marked_wrong_total,
            "log_offset": self.log_offset,
            "log_hash": self.log_hash,
            "log_last": self.log_last,
        }
        try:
            fd, tmp = tempfile.mkstemp(prefix=".items.json.", dir=self.dir)
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(data, f, indent=1, sort_keys=True)
                f.write("\n")
            os.replace(tmp, os.path.join(self.dir, ITEMS))
        except OSError as e:
            raise StateError("cannot write the state in %s: %s" % (self.dir, e)) from e

    def apply_marks(self):
        """Apply marked_wrong.log lines past log_offset (whole lines only);
        read from the start when the saved offset no longer fits the log."""
        path = os.path.join(self.dir, LOG)
        try:
            with open(path, "rb") as f:
                data = f.read()
        except FileNotFoundError:
            return
        except OSError as e:
            raise StateError("cannot read %s: %s" % (path, e)) from e
        start = self.log_offset
        replay = not 0 <= start <= len(data) or (
            self.log_hash and _digest(data[:start]) != self.log_hash
        )
        if replay:
            start = 0
        end = data.rfind(b"\n", start)
        if end < 0:
            if replay:
                self.log_offset, self.log_hash = 0, _digest(b"")
            return
        counted = set()
        for raw in data[start : end + 1].splitlines():
            parts = raw.decode("utf-8", "replace").split(" ", 1)
            if len(parts) != 2:
                continue
            fp = None
            more = parts[1].split(" ", 1)
            if len(more) == 2 and FINGERPRINT.match(more[0]):
                fp, parts[1] = more
            try:
                when = int(parts[0])
            except ValueError:
                when = 0
            if replay and when < self.log_last:
                continue
            self.log_last = max(self.log_last, when)
            rec = self.items.get(parts[1])
            if rec is None:
                continue
            if fp is not None and fp != rec.get("fingerprint"):
                # Made on text since edited: the owner's mark counts, but
                # the new text's verdict is not the one he saw.
                if (parts[1], fp) not in counted:
                    self.marked_wrong_total += 1
                    counted.add((parts[1], fp))
                continue
            if rec.get("wrong_fingerprint") != rec.get("fingerprint"):
                self.marked_wrong_total += 1
            rec["wrong_fingerprint"] = rec.get("fingerprint")
        self.log_offset = end + 1
        self.log_hash = _digest(data[: end + 1])

    # ---- the rules ----

    def needs_judging(self, item, repo_shas, version, dropped=()):
        """New; fingerprint or check version changed; or a repo's default
        ref moved since it was judged, whatever its verdict (a repo added
        counts as moved). A standing done or partly done is held, not
        judged again for a move, while a repo of its judged_at is in
        `dropped` (listed tonight but not read); a repo no longer listed is
        ignored. Nor is an item marked wrong on its current text."""
        rec = self.items.get(item.id)
        if rec is None or rec.get("verdict") is None and not rec.get("judged_at"):
            return True
        if rec.get("fingerprint") != item.fingerprint or rec.get("check_version") != version:
            return True
        if self.is_hidden(rec):
            # Marked wrong on this text: hidden whatever a new verdict says
            # until the text changes, so a move spends no item time on it.
            return False
        judged = rec.get("judged_at") or {}
        if rec.get("verdict") in STANDING and any(name in dropped for name in judged):
            return False
        return any(judged.get(name) != sha for name, sha in repo_shas.items())

    def order_key(self, item):
        """Never tried first, then the longest since it was tried."""
        rec = self.items.get(item.id) or {}
        return (rec.get("tried") or 0, item.id)

    def record(self, item, outcome, repo_shas, version, tried=None):
        """Store a judged outcome (or only the try, for an unjudged one)."""
        rec = self.items.setdefault(item.id, {})
        rec["tried"] = tried if tried is not None else time.time()
        rec["title"] = item.title
        rec["url"] = item.url
        rec.pop("gone", None)
        if outcome.get("status") != "judged":
            # Why it was not judged (a transport or item error), for whoever
            # reads the state; the try time above puts it behind the items
            # not tried as long, so it does not go first every night.
            rec["error"] = str(outcome.get("error") or outcome.get("status") or "")[:300]
            return
        rec.pop("error", None)
        if rec.get("fingerprint") not in (None, item.fingerprint):
            # The title or body changed: a mark made on the old text no
            # longer holds.
            rec.pop("wrong_fingerprint", None)
        rec["fingerprint"] = item.fingerprint
        rec["verdict"] = outcome["verdict"]
        rec["model_verdict"] = outcome.get("model_verdict")
        rec["evidence"] = outcome.get("evidence", "")
        rec["cited"] = outcome.get("cited", [])
        rec["judged_at"] = dict(repo_shas)
        rec["check_version"] = version

    def touch(self, item):
        """A current item not judged this run: keep its title and URL."""
        rec = self.items.get(item.id)
        if rec is not None:
            rec["title"] = item.title
            rec["url"] = item.url
            rec.pop("gone", None)

    def mark_gone(self, item_list, repo_of):
        """Items absent from a complete list get `gone` (which clears a mark)."""
        current = {i.id for i in item_list.items}
        for item_id, rec in self.items.items():
            if item_id in current or rec.get("gone"):
                continue
            if repo_of(item_id) in item_list.complete_repos:
                rec["gone"] = today()
                rec.pop("wrong_fingerprint", None)

    def is_hidden(self, rec):
        """Marked wrong on its current text."""
        return bool(rec.get("wrong_fingerprint")) and rec.get("wrong_fingerprint") == rec.get(
            "fingerprint"
        )

    def shown(self, current):
        """The findings to show now: (id, record) of every current item with
        a standing done or partly done, judged on its current text, and not
        marked wrong. Sets shown_first the first time."""
        out = []
        for item in current:
            rec = self.items.get(item.id)
            if not rec or rec.get("gone") or rec.get("verdict") not in STANDING:
                continue
            if rec.get("fingerprint") != item.fingerprint or self.is_hidden(rec):
                continue
            rec.setdefault("shown_first", today())
            out.append((item, rec))
        return out

    def measure(self):
        """shown, marked_wrong and closed_after."""
        shown = [r for r in self.items.values() if r.get("shown_first")]
        return {
            "shown": len(shown),
            "marked_wrong": self.marked_wrong_total,
            "closed_after": sum(1 for r in shown if r.get("gone")),
        }


def _digest(data):
    return hashlib.sha256(data).hexdigest()


def append_mark(directory, item_id, now=None, fingerprint=None):
    """One O_APPEND write of `<epoch> <fingerprint> <id>` (`<epoch> <id>`
    with no fingerprint)."""
    when = int(now if now is not None else time.time())
    if fingerprint is not None:
        if not FINGERPRINT.match(str(fingerprint)):
            raise StateError("not a fingerprint: %r" % (fingerprint,))
        line = ("%d %s %s\n" % (when, fingerprint, item_id)).encode("utf-8")
    else:
        line = ("%d %s\n" % (when, item_id)).encode("utf-8")
    fd = os.open(os.path.join(directory, LOG), os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o644)
    try:
        os.write(fd, line)
    finally:
        os.close(fd)
