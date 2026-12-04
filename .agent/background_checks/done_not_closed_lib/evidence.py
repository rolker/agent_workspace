"""Evidence for the done-and-never-closed check: git only.

EvidenceReader is the interface the tools and the citation check use;
GitEvidence answers it from each repo's default ref (resolved to a sha once
at the start of the run), through readonly_exec. A pull request's text is
its squash or merge commit's message on the default ref's first-parent
line, so the evidence needs no forge.

Every method takes the time it may use from `self.deadline` (a
time.monotonic() value the caller sets per item): each git call is capped
at the time left before it, and a call with no time left is not started
(readonly_exec.TimeUp).

Output past readonly_exec.OUTPUT_LIMIT is cut (git is stopped there): the
whole lines before the cut are a partial answer, and it says so with a
marker the model sees ("cut at 200 KB"). A cut is never "the search
failed", and a file read that was cut never claims a line count.

A search over every repo answers for each repo on its own: one that
failed, ran out of time or could not read some files says so on its own
line beside what the other repos matched.

A repo that is a partial clone (a promisor pack: some objects were never
downloaded) is read without fetching (readonly_exec sets no lazy fetch), so
a file whose content is not on this machine cannot be read or searched.
Such an answer says so ("may be short", or "a partial clone"), and each
one is counted in short_answers, so a short answer is never read as "not
there".
"""

import re
import time

import readonly_exec as rx

SEARCH_LINES = 40
CUT_TEXT = "%d KB" % (rx.OUTPUT_LIMIT // 1024)
READ_LINES = 120
# Files that record an idea rather than do the work: a work plan names the
# item it plans (and the review loop writes these records itself), so a
# search hit or a citation there is never evidence.
IGNORED_PREFIXES = (".agent/work-plans/",)
# A cited commit is named by its id (as search_changes prints it), never by
# a ref name such as HEAD or a branch.
COMMIT_ID = re.compile(r"^[0-9a-f]{7,64}$")


class EvidenceError(Exception):
    """A question the evidence cannot answer (an error text for the model)."""


class Repo:  # pylint: disable=too-few-public-methods
    """One repo of the root: its name, path, default ref and that ref's sha."""

    # pylint: disable-next=too-many-arguments
    def __init__(self, name, path, ref, sha, slug="", partial=False):
        self.name = name
        self.path = path
        self.ref = ref
        self.sha = sha
        self.slug = slug
        self.partial = partial


class EvidenceReader:
    """What the model's tools and the citation check may ask."""

    def recent_changes(self, repo, since):
        """Count of changes merged on repo's default ref since a date."""
        raise NotImplementedError

    def search_changes(self, pattern, since, repo=None):
        """Changes whose message matches pattern, in one repo or all."""
        raise NotImplementedError

    def change_text(self, repo, ref):
        """A change's message and the files it touched."""
        raise NotImplementedError

    def change_diff(self, repo, ref, path=None):
        """A change's diff."""
        raise NotImplementedError

    def search_files(self, pattern, repo=None):
        """Lines of the files at the default refs that match pattern."""
        raise NotImplementedError

    def read_file(self, repo, path, start=1):
        """Lines of a file at the default ref."""
        raise NotImplementedError

    def exists(self, repo, kind, ref, since):
        """The citation's verified form (commit: its sha; file: its path),
        or None when it names no change made since `since` (epoch seconds,
        the item's written time; None: nothing verifies)."""
        raise NotImplementedError


class GitEvidence(EvidenceReader):
    """EvidenceReader over git, at each repo's default ref."""

    def __init__(self, repos):
        self.repos = {r.name: r for r in repos}
        self.order = [r.name for r in repos]
        rx.allow_repos([r.path for r in repos])
        self.deadline = None
        # Answers that may be short because a partial clone lacks content.
        self.short_answers = 0
        # What the last tool calls showed, as (repo, kind, value, marker):
        # the commit (its full sha) or file (its path) a result named, and
        # the text that names it there. The judge clears it before each
        # tool call and keeps an entry only when its marker is in the text
        # the model was given (a cut result shows less); "" is the whole
        # result being about it (a read of that file, a change asked for).
        self.shown = []

    # ---- helpers ----

    def _left(self):
        if self.deadline is None:
            return rx.CALL_TIMEOUT
        return self.deadline - time.monotonic()

    def _run(self, argv):
        return rx.run(argv, timeout=self._left())

    def _repo(self, name):
        if not isinstance(name, str) or name not in self.repos:
            raise EvidenceError(
                "no repo named %r; the repos are: %s" % (name, ", ".join(self.order))
            )
        return self.repos[name]

    def _saw(self, repo, kind, value, marker=""):
        self.shown.append((repo, kind, value, marker))

    def _targets(self, name):
        return [self._repo(name)] if name else [self.repos[n] for n in self.order]

    def resolve(self, repo, value):
        """The model's ref resolved once to a sha reachable from repo's default
        ref; that sha is what every later call uses. EvidenceError otherwise."""
        r = self._repo(repo)
        res = self._run(rx.argv_resolve_commit(r.path, value))
        sha = res.out.strip()
        if res.rc != 0 or not rx.SHA_RE.match(sha):
            raise EvidenceError("%s has no commit %r" % (repo, value))
        reach = self._run(rx.argv_is_reachable(r.path, sha, r.sha))
        if reach.rc != 0 or reach.timed_out or reach.out.strip():
            raise EvidenceError(
                "commit %s is not on %s's default branch (%s)" % (sha[:12], repo, r.ref)
            )
        return sha

    def _search(self, r, argv, lines, no_match_rc, probe=None):
        """One repo's part of a search: its Result, or None (a line added)
        when it had no time to run or ran out of time. `probe` is given
        only for a search that reads files' content (the one a partial
        clone can make short): a call that compiles the same pattern and
        reads no file, so a failure there is the pattern's, not a missing
        file's. A commit-message search (search_changes, git log --grep)
        gets no probe and no "may be short": it reads only commits, and a
        partial clone's filters (blob:none, blob:limit, tree:0) never leave
        a commit out, so its failure is not the partial clone's."""
        try:
            res = self._run(argv)
        except rx.TimeUp:
            lines.append("[%s: not searched: no time left]" % r.name)
            return None
        if res.timed_out:
            lines.append("[%s: the search ran out of time]" % r.name)
            return None
        if res.cut:
            # git was stopped at the limit (so its exit code says nothing):
            # what came before the cut is a partial answer.
            lines.append(
                "[%s: the output was cut at %s; only the matches before the cut are shown]"
                % (r.name, CUT_TEXT)
            )
            res.out = _whole_lines(res.out)
            return res
        # Decided from facts (the repo is a partial clone, git's exit code,
        # whether git wrote anything on stderr), never from the wording of
        # git's message, which changes between git versions: git's first
        # line is only shown.
        failed = res.rc not in (0, no_match_rc)
        if failed and probe is not None and r.partial and not self._pattern_ok(probe):
            # The pattern itself is refused (git exits non-zero on it with
            # no file read): the search failed, whatever the clone.
            probe = None
        if r.partial and probe is not None and (failed or res.err.strip()):
            # A partial clone lacks some files' content, so a failed or
            # warned search there may be short, never "not there"; what git
            # printed before it stopped is still shown.
            self.short_answers += 1
            lines.append(
                "[%s: some files could not be read (a partial clone: their content is not "
                "on this machine; git said: %s), so this search may be short]"
                % (r.name, _first(res.err))
            )
            return res
        if failed:
            # One repo's failure never drops what the others matched: it is
            # reported beside them.
            lines.append("[%s: the search failed: %s]" % (r.name, _first(res.err)))
            return None
        if res.err.strip():
            # git finished but warned: what it matched is shown, and may be
            # short.
            lines.append(
                "[%s: git warned (%s), so this search may be short]" % (r.name, _first(res.err))
            )
        return res

    def _pattern_ok(self, probe):
        """False only when git refused the probe (the pattern does not
        compile); no time, or a probe that ran out of it, cannot tell and
        counts as ok, so the answer stays "may be short"."""
        try:
            res = self._run(probe)
        except rx.TimeUp:
            return True
        return res.timed_out or res.rc == 0

    def _failed(self, r, res, what):
        """EvidenceError for a git call that failed, naming a partial clone."""
        if r.partial:
            self.short_answers += 1
            return EvidenceError(
                "%s in %s, which is a partial clone: its content may not be on this machine "
                "(%s)" % (what, r.name, _first(res.err))
            )
        return EvidenceError("%s in %s: %s" % (what, r.name, _first(res.err)))

    # ---- the interface ----

    def newest_time(self, repo):
        """The commit time (epoch seconds) of the default ref's newest change."""
        r = self._repo(repo)
        res = self._run(rx.argv_newest_time(r.path, r.sha))
        try:
            return int(res.out.strip())
        except ValueError:
            return None

    def recent_changes(self, repo, since):
        r = self._repo(repo)
        res = self._run(rx.argv_count_since(r.path, r.sha, since))
        try:
            return int(res.out.strip())
        except ValueError:
            return None

    def search_changes(self, pattern, since, repo=None):
        lines = []
        for r in self._targets(repo):
            res = self._search(
                r, rx.argv_log(r.path, r.sha, SEARCH_LINES, since=since, pattern=pattern), lines, 0
            )
            if res is None:
                continue
            for line in _lines(res.out):
                parts = line.split("\t", 2)
                if len(parts) == 3:
                    line = "%s %s %s %s" % (r.name, parts[0][:12], parts[1], parts[2])
                    lines.append(line)
                    if rx.SHA_RE.match(parts[0]):
                        self._saw(r.name, "commit", parts[0], line)
        if not lines:
            return "no change matches %r" % pattern
        more = len(lines) - SEARCH_LINES
        return "\n".join(lines[:SEARCH_LINES]) + ("\n[%d more]" % more if more > 0 else "")

    def change_text(self, repo, ref):
        r = self._repo(repo)
        sha = self.resolve(repo, ref)
        res = self._run(rx.argv_show_commit(r.path, sha))
        if res.rc != 0 and not (res.cut or res.timed_out):
            raise self._failed(r, res, "change %s could not be read" % sha[:12])
        self._saw(repo, "commit", sha, "commit " + sha)
        for line in _lines(res.out):
            # A --stat line, ` <path> | <count> +-`, indented one space (the
            # message is indented four, so a message line `x | 1 +` is
            # none); a path git shortened (`.../x`) or a rename (`a => b`)
            # names no file as it is.
            stat = line.startswith(" ") and not line.startswith("  ") and " | " in line
            # The count part holds no ` | `; a path may.
            name = line.rsplit(" | ", 1)[0].strip() if stat else ""
            if name and not name.startswith("...") and "=>" not in name:
                self._saw(repo, "file", name, line)
        return res.out + _partial_note(res, "the change's text")

    def change_diff(self, repo, ref, path=None):
        r = self._repo(repo)
        sha = self.resolve(repo, ref)
        res = self._run(rx.argv_show_diff(r.path, sha, path))
        if res.rc != 0 and not (res.cut or res.timed_out):
            raise self._failed(r, res, "the diff of %s could not be read" % sha[:12])
        if "\n" in res.out:
            # Shown only when at least one whole line of the diff came, as
            # for read_file: an empty diff (no change to the path) or a
            # call cut before its first line ended shows nothing of it; the
            # marker is that first line, for a result cut by the budget.
            self._saw(repo, "commit", sha, res.out.split("\n", 1)[0] + "\n")
        for name, line in diff_new_paths(res.out):
            self._saw(repo, "file", name, line)
        if res.cut or res.timed_out:
            return res.out + _partial_note(res, "the diff")
        return res.out or "no changes%s in %s" % (" to " + path if path else "", sha[:12])

    def search_files(self, pattern, repo=None):
        lines = []
        for r in self._targets(repo):
            # The probe: git log compiles the same -i -E pattern and,
            # with --max-count=0, reads no commit and no file.
            res = self._search(
                r,
                rx.argv_grep(r.path, r.sha, pattern),
                lines,
                1,
                probe=rx.argv_log(r.path, r.sha, 0, pattern=pattern),
            )
            if res is None:
                continue
            for path, number, text in grep_records(res.out, r.sha + ":"):
                if path.startswith(IGNORED_PREFIXES):
                    continue
                line = "%s:%s:%s" % (_shown_path(path), number, text)
                lines.append("%s:%s" % (r.name, line[:240]))
                self._saw(r.name, "file", path, "%s:%s:" % (r.name, _shown_path(path)))
        if not lines:
            return "no line matches %r" % pattern
        more = len(lines) - SEARCH_LINES
        return "\n".join(lines[:SEARCH_LINES]) + ("\n[%d more lines]" % more if more > 0 else "")

    def read_file(self, repo, path, start=1):
        r = self._repo(repo)
        path = rx.check_path(path)
        kind = self._run(rx.argv_object_type(r.path, r.sha, path))
        if kind.rc != 0 and r.partial:
            # No such file, or a blob that was never downloaded: git cannot
            # tell them apart without fetching.
            raise self._failed(r, kind, "%s could not be read" % path)
        if kind.rc != 0 or kind.out.strip() != "blob":
            raise EvidenceError("%s has no file %s on its default branch" % (repo, path))
        res = self._run(rx.argv_show_blob(r.path, r.sha, path))
        if res.rc != 0 and not (res.cut or res.timed_out):
            raise self._failed(r, res, "%s could not be read" % path)
        partial = res.cut or res.timed_out
        text = _lines(_whole_lines(res.out) if partial else res.out)
        try:
            s = min(max(1, int(start or 1)), 10**9)
        except (TypeError, ValueError, OverflowError):
            s = 1
        why = "the file is larger than %s" % CUT_TEXT if res.cut else "the read ran out of time"
        if partial and s > len(text):
            return "line %d is past the part that could be read (the first %d lines; %s)" % (
                s,
                len(text),
                why,
            )
        shown = text[s - 1 : s - 1 + READ_LINES]
        if shown:
            # Shown only when at least one whole line was returned: a start
            # past the end, or a read cut before its first line ended,
            # shows nothing of the file. The marker is that first line, so
            # a result cut before it ends (the item's character budget)
            # does not count the file as shown either.
            self._saw(repo, "file", path, "%d: %s\n" % (s, shown[0]))
        body = "\n".join("%d: %s" % (n, line) for n, line in enumerate(shown, s))
        if partial:
            return body + "\n[%s: only its first %d lines could be read]" % (why, len(text))
        return body + "\n[%d lines in the file]" % len(text)

    def exists(self, repo, kind, ref, since):
        """Whether a citation names a change made since the item was
        written (not whether that change did the item's work: the judge
        also requires that the item's own tool results showed it). A
        commit: an id (hex, 7 or more digits) reachable from the default
        ref, committed after `since`. A file: a path that is a file at the
        default ref, not under IGNORED_PREFIXES, last changed (on the
        default ref's history) after `since`. With no `since` nothing
        verifies. Returns the verified form (12 digits of the sha, or the
        path) or None."""
        if since is None:
            return None
        try:
            r = self._repo(repo)
            if kind == "commit":
                if not isinstance(ref, str) or not COMMIT_ID.match(ref):
                    return None
                sha = self.resolve(repo, ref)
                when = self._time(rx.argv_newest_time(r.path, sha))
                return sha[:12] if when is not None and when > since else None
            if kind == "file":
                path = rx.check_path(ref)
                if path.startswith(IGNORED_PREFIXES):
                    return None
                res = self._run(rx.argv_object_type(r.path, r.sha, path))
                if res.rc != 0 or res.out.strip() != "blob":
                    return None
                when = self._time(rx.argv_path_time(r.path, r.sha, path))
                return path if when is not None and when > since else None
        except (EvidenceError, rx.Refused, rx.TimeUp):
            return None
        return None

    def _time(self, argv):
        """The epoch seconds a %ct log prints, or None."""
        res = self._run(argv)
        if res.rc != 0:
            return None
        try:
            return int(res.out.strip())
        except ValueError:
            return None

    def blame_times(self, repo, path):
        """Line number to author time (epoch seconds) of a fixed file at the
        default ref; {} when it cannot be read. A read cut at the output
        limit or the time limit gives the lines of its whole records; the
        lines it did not reach have no time."""
        r = self._repo(repo)
        res = self._run(rx.argv_blame(r.path, r.sha, path))
        if res.rc != 0 and not (res.cut or res.timed_out):
            return {}
        return blame_record_times(res.out)


def blame_record_times(out):
    """Line number to author time of `git blame --incremental` output.
    Each record is `<sha> <orig line> <final line> <count>`, the commit's
    headers the first time that commit appears (author-time among them),
    and a `filename` line that ends it; a record counts only once that line
    ended in a line break, so a record cut short is left out."""
    times, result, group = {}, {}, None
    lines = out.split("\n")
    for text in lines[:-1]:  # the last piece has no line break: never whole
        parts = text.split(" ")
        if len(parts) == 4 and rx.SHA_RE.match(parts[0]):
            try:
                group = (parts[0], int(parts[2]), int(parts[3]))
            except ValueError:
                group = None
        elif group is None:
            continue
        elif text.startswith("author-time "):
            try:
                times[group[0]] = int(parts[1])
            except (IndexError, ValueError):
                pass
        elif text.startswith("filename "):
            sha, first, count = group
            if sha in times:
                for n in range(first, first + count):
                    result[n] = times[sha]
            group = None
    return result


def grep_records(out, prefix):
    """(path, line number, text) of each whole record of `git grep -z -n`
    output: `<prefix><path>NUL<number>NUL<text>LF`. The path is literal
    (it may hold any byte but NUL, a line break included) and the text holds
    no line break, so the fields are read in turn; a record cut short is
    left out."""
    records, pos = [], 0
    while True:
        a = out.find("\0", pos)
        if a < 0:
            break
        b = out.find("\0", a + 1)
        c = out.find("\n", b + 1) if b >= 0 else -1
        if b < 0 or c < 0:
            break
        path = out[pos:a]
        if path.startswith(prefix):
            path = path[len(prefix) :]
        records.append((path, out[a + 1 : b], out[b + 1 : c]))
        pos = c + 1
    return records


def diff_new_paths(text):
    """(path, header line) of each file a diff's headers name on the `+++`
    side. A `+++` line counts only right after the `---` line of a file's
    header (the lines from `diff --git` to the first `@@`): inside a hunk,
    an added content line `++ b/X` prints as `+++ b/X` and names nothing."""
    out, in_header, prev = [], False, ""
    for line in _lines(text):
        if line.startswith("diff --git "):
            in_header = True
        elif line.startswith("@@"):
            in_header = False
        elif in_header and prev.startswith("--- "):
            name = _diff_new_path(line)
            if name:
                out.append((name, line))
        prev = line
    return out


_C_ESCAPES = {"a": 7, "b": 8, "t": 9, "n": 10, "v": 11, "f": 12, "r": 13, '"': 34, "\\": 92}


def _diff_new_path(line):
    """The path a diff's `+++ b/<path>` header names, or None. git ends the
    path with a tab when it holds a space (`+++ b/a b.txt<TAB>`), and
    quotes a path with a `"`, a backslash or a control character
    C-style (`+++ "b/q\\"u.txt"`), with the tab after the closing quote
    when the path also holds a space (`+++ "b/a \\"b.txt"<TAB>`); each is
    read back to the path itself. The `--- a/` side is left: a path only
    there was deleted or renamed away, so it is no file at the default ref
    and exists() refuses it; `+++ /dev/null` names no file."""
    if line.startswith("+++ b/"):
        path = line[len("+++ b/") :]
        return path[:-1] if path.endswith("\t") else path
    if line.endswith("\t"):
        line = line[:-1]
    if not (line.startswith('+++ "b/') and line.endswith('"') and len(line) > len('+++ "b/')):
        return None
    body, out, i = line[len('+++ "b/') : -1], bytearray(), 0
    while i < len(body):
        c = body[i]
        if c == '"':
            return None
        if c != "\\":
            out += c.encode("utf-8")
            i += 1
            continue
        nxt = body[i + 1 : i + 2]
        if nxt in _C_ESCAPES:
            out.append(_C_ESCAPES[nxt])
            i += 2
        elif len(body[i + 1 : i + 4]) == 3 and all(d in "01234567" for d in body[i + 1 : i + 4]):
            out.append(int(body[i + 1 : i + 4], 8) & 0xFF)
            i += 4
        else:
            return None
    return out.decode("utf-8", "replace") or None


def _shown_path(path):
    """A path for the model's eyes: each control character made `?`."""
    return "".join("?" if ord(c) < 32 or ord(c) == 127 else c for c in path)


def _whole_lines(text):
    """Text cut mid-line, without its last, partial line."""
    end = text.rfind("\n")
    return text[: end + 1] if end >= 0 else ""


def _partial_note(res, what):
    """The marker for a cut or timed-out answer, "" for a whole one."""
    if res.cut:
        return "\n[%s was cut at %s; what is above is partial]" % (what, CUT_TEXT)
    if res.timed_out:
        return "\n[%s ran out of time; what is above is partial]" % what
    return ""


def _lines(text):
    """git's output split at its line ends, "\n" only: str.splitlines also
    breaks at \x0c, \x85, U+2028, \r and more, which a commit message or
    a file may hold inside one of git's lines."""
    out = text.split("\n")
    if out and out[-1] == "":
        out.pop()
    return out


def _first(text):
    for line in (text or "").splitlines():
        if line.strip():
            return line.strip()[:200]
    return "no message"
