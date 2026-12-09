"""Unit tests for the done-and-never-closed check (issue #644, part (b)).

The library is .agent/background_checks/done_not_closed_lib/. Every
fixture is synthetic, built in a temporary directory: git repos `alpha`
and `beta` (a default branch `main` while another branch is checked out),
a stub `gh` first on PATH, and a fake model (a scripted callable, or
fixtures/background_checks/fake_chat_server.py on a free local port). No
test needs a GPU, a model server, the network or systemd.

Run through test_done_not_closed_unit.sh (run_script_tests.sh runs only
test_*.sh files).
"""

# pylint: disable=too-many-public-methods,too-many-lines,attribute-defined-outside-init
# pylint: disable=too-many-instance-attributes,too-many-arguments,consider-using-with
# pylint: disable=too-few-public-methods

import datetime as dt
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
LIB = os.path.join(ROOT, ".agent", "background_checks", "done_not_closed_lib")
sys.path.insert(0, LIB)
sys.path.insert(0, os.path.join(HERE, "fixtures", "background_checks"))

import evidence as ev  # noqa: E402
import items as it  # noqa: E402
import judge as jd  # noqa: E402
import main as mn  # noqa: E402
import model as md  # noqa: E402
import readonly_exec as rx  # noqa: E402
import state as st  # noqa: E402
import tools as tl  # noqa: E402
from fake_chat_server import FakeChatServer  # noqa: E402

UTC = dt.timezone.utc
OLD = "2020-01-01T00:00:00Z"
FUTURE = "2099-01-01T00:00:00Z"
GIT_ENV = {
    "GIT_AUTHOR_NAME": "t",
    "GIT_AUTHOR_EMAIL": "t@example.invalid",
    "GIT_COMMITTER_NAME": "t",
    "GIT_COMMITTER_EMAIL": "t@example.invalid",
    "GIT_CONFIG_GLOBAL": "/dev/null",
    "GIT_CONFIG_NOSYSTEM": "1",
}


def git(repo, *args, check=True):
    env = dict(os.environ)
    env.update(GIT_ENV)
    p = subprocess.run(
        ["git", "-C", repo] + list(args), capture_output=True, text=True, env=env, check=False
    )
    if check and p.returncode != 0:
        raise RuntimeError(f"git {args}: {p.stderr}")
    return p.stdout.strip()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


ROADMAP = """# Roadmap

| Item | Issue | Status |
|---|---|---|
| Frobnicator export | | planned |
| Dash row | - | planned |
| Has an issue | #3 | planned |
| Other repo's issue | other/elsewhere#9 | planned |
| Finished row | | **Done** |
| Doneness meter | | planned |

## Later

### To Consider

- **Widget cache**: keep widgets
  between runs.
- **Widget cache**: a second note with the same title.

```
- **Not a bullet**: inside a fence
```

## Decided

- **Not considered**: under another heading.

## unphased

- plain bullet with no bold lead
"""


def make_repo(base, name, files, branch_work=True):
    """A repo with one commit per entry of files ((message, {path: text}))
    on main, then a checked-out branch `work` with one more commit."""
    repo = os.path.join(base, name)
    os.makedirs(repo)
    git(repo, "init", "-q", "-b", "main")
    for message, content in files:
        for path, text in content.items():
            write(os.path.join(repo, path), text)
        git(repo, "add", "-A")
        git(repo, "commit", "-q", "-m", message)
    if branch_work:
        git(repo, "checkout", "-q", "-b", "work")
        write(os.path.join(repo, "work-only.txt"), "only on the work branch\n")
        git(repo, "add", "-A")
        git(repo, "commit", "-q", "-m", "work branch change frobnicator")
    return repo


def sign_commit_on_main(repo, message):
    """A commit with a gpgsig header on top of main (no signing program
    needed: the object is written by hand); main moves to it."""
    parent = git(repo, "rev-parse", "main")
    tree = git(repo, "rev-parse", "main^{tree}")
    text = (
        f"tree {tree}\nparent {parent}\n"
        "author t <t@example.invalid> 1700000000 +0000\n"
        "committer t <t@example.invalid> 1900000000 +0000\n"
        "gpgsig -----BEGIN PGP SIGNATURE-----\n \n iQEzBAABCAAdFiEE\n -----END PGP SIGNATURE-----\n"
        f"\n{message}\n"
    )
    env = dict(os.environ)
    env.update(GIT_ENV)
    sha = subprocess.run(
        ["git", "-C", repo, "hash-object", "-t", "commit", "-w", "--stdin"],
        input=text,
        capture_output=True,
        text=True,
        env=env,
        check=True,
    ).stdout.strip()
    git(repo, "update-ref", "refs/heads/main", sha)
    return sha


class Fixture:
    """Two repos and a prepared work directory."""

    def __init__(self):
        self.base = tempfile.mkdtemp(prefix="dnc-test-")
        self.alpha = make_repo(
            self.base,
            "alpha",
            [
                ("init", {"README": "alpha\n", "docs/roadmap.md": ROADMAP}),
                (
                    "Add the frobnicator export (#5)\n\nCloses #5. Part of #7.",
                    {"frob.txt": "frobnicator export lives here\n"},
                ),
            ],
        )
        os.symlink("/etc/hostname", os.path.join(self.alpha, "link-out"))
        git(self.alpha, "checkout", "-q", "main")
        git(self.alpha, "add", "link-out")
        git(self.alpha, "commit", "-q", "-m", "a link")
        write(os.path.join(self.alpha, "main-later.txt"), "on main, not on work\n")
        git(self.alpha, "add", "-A")
        git(self.alpha, "commit", "-q", "-m", "main later")
        git(self.alpha, "checkout", "-q", "work")
        self.beta = make_repo(self.base, "beta", [("beta init", {"beta.txt": "widget cache\n"})])
        self.out = os.path.join(self.base, "out")
        self.work = os.path.join(self.out, "work")
        self.state = os.path.join(self.base, "state")
        self.results = os.path.join(self.base, "results.json")
        os.makedirs(self.work)
        os.makedirs(self.state)
        self.write_repos()
        self.write_work("slugs.tsv", "synth/alpha\tok\nsynth/beta\tdenied\n")
        self.write_work("carried.txt", "carried=ok\nroadmap_rows=0\nstale_rows=0\npart_merged=0\n")
        self.write_work("pr_source.txt", "synth/alpha\n")
        self.sha = {
            "alpha": git(self.alpha, "rev-parse", "main"),
            "beta": git(self.beta, "rev-parse", "main"),
        }
        self.frob = git(self.alpha, "rev-parse", "main~2")

    def write_repos(self, extra=""):
        self.write_work(
            "repos.tsv",
            f"alpha\t{self.alpha}\tmain\tsynth/alpha\nbeta\t{self.beta}\tmain\tsynth/beta\n{extra}",
        )

    def write_work(self, name, text):
        write(os.path.join(self.work, name), text)

    def evidence(self):
        repos = mn.load_repos(self.work)
        return ev.GitEvidence(repos)

    def cleanup(self):
        shutil.rmtree(self.base, ignore_errors=True)

    def reset_out(self):
        for name in ("findings.jsonl", "measure.json", "counts.json", "reason"):
            p = os.path.join(self.out, name)
            if os.path.exists(p):
                os.remove(p)


def issue(number, title, body="", created=OLD, comments=None):
    return {
        "number": number,
        "title": title,
        "body": body,
        "url": f"https://example.invalid/synth/alpha/issues/{number}",
        "createdAt": created,
        "comments": comments or [],
    }


class ListReader(it.ItemsReader):
    """GitHubIssuesReader over a stub runner (no process), changeable per night."""

    def __init__(self, issues=None, fail=False, limit=1000):
        self.issues = issues or []
        self.fail = fail
        self.limit = limit
        self.asked = []
        self.timeouts = []

    def runner(self, slug, limit, timeout=None):
        self.asked.append(slug)
        self.timeouts.append(timeout)
        if self.fail:
            return rx.Result(1, "", "gh: authentication required")
        data = self.issues if slug == "synth/alpha" else []
        return rx.Result(0, json.dumps(data), "")

    def list(self, repos):
        reader = it.GitHubIssuesReader(limit=self.limit, runner=self.runner)
        reader.deadline = self.deadline
        return reader.list(repos)


class FileItemsReader(it.ItemsReader):
    """The second reader (test only): items from a local JSON file, as
    issues kept outside GitHub would be. Nothing outside items.py changes."""

    def __init__(self, path):
        self.path = path

    @property
    def issues(self):
        with open(self.path, encoding="utf-8") as f:
            return json.load(f)

    @issues.setter
    def issues(self, value):
        write(self.path, json.dumps(value))

    def list(self, repos):
        out = it.ItemList(counts={"issue_lists_failed": 0})
        for slug in repos:
            if slug != "synth/alpha":
                out.complete_repos.add(slug)
                continue
            out.items += [it.issue_item(slug, i) for i in self.issues]
            out.complete_repos.add(slug)
        return out


class FakeChat:
    """A scripted model: entries are response dicts, or callables of the
    messages; with an oracle, answers by markers in the prompt."""

    def __init__(self, script=None, oracle=None):
        self.script = list(script or [])
        self.oracle = oracle
        self.calls = []

    def __call__(self, url, model, messages, tools=None, schema=None, timeout=0):
        self.calls.append({"messages": list(messages), "tools": tools, "schema": schema})
        if self.script:
            entry = self.script.pop(0)
            if callable(entry):
                entry = entry(messages)
            if isinstance(entry, Exception):
                raise entry
            return entry
        if self.oracle is not None:
            return self.oracle(messages, schema)
        raise md.TransportError("script exhausted")


def say(text):
    return {"message": {"role": "assistant", "content": text}, "prompt_eval_count": 50}


def tool_call(name, args):
    return {
        "message": {
            "role": "assistant",
            "content": "",
            "tool_calls": [{"function": {"name": name, "arguments": args}}],
        },
        "prompt_eval_count": 50,
    }


def verdict(v, evidence="seen", cited=None):
    return say(json.dumps({"verdict": v, "evidence": evidence, "cited": cited or []}))


def look_at(cited):
    """One round of tool calls that shows the model each citation (a file
    read, a change's text), as a citation must have been shown to count;
    None when nothing is left to look at."""
    calls = []
    for c in cited or []:
        if c["kind"] == "file":
            calls.append({"function": {"name": "read_file", "arguments": {
                "repo": c["repo"], "path": c["ref"]}}})  # fmt: skip
        elif c["kind"] == "commit":
            calls.append({"function": {"name": "change_text", "arguments": {
                "repo": c["repo"], "ref": c["ref"]}}})  # fmt: skip
    if not calls:
        return None
    return {
        "message": {"role": "assistant", "content": "", "tool_calls": calls},
        "prompt_eval_count": 50,
    }


def looked(messages):
    return any(m.get("role") == "tool" for m in messages)


def oracle_for(answers):
    """answers: marker in the prompt -> (verdict, cited). The model looks
    at what it will cite (one tool round) before it answers."""

    def answer(messages, schema):
        prompt = messages[0]["content"]
        if schema is None:
            for marker, (_, cited) in answers.items():
                if marker in prompt and not looked(messages) and look_at(cited):
                    return look_at(cited)
            return say("I have seen enough.")
        for marker, (v, cited) in answers.items():
            if marker in prompt:
                return verdict(v, f"because of {marker}", cited)
        return verdict("not done", "nothing found")

    return answer


class Base(unittest.TestCase):
    def setUp(self):
        self.fx = Fixture()
        self.addCleanup(self.fx.cleanup)
        rx.STARTED.clear()

    def run_check(self, reader, chat, deadline=None, max_items=None, wall=None, model="m1"):
        environ = {
            "BG_OUT": self.fx.out,
            "BG_STATE": self.fx.state,
            "BG_MODEL": model,
            "BG_MODEL_URL": "http://127.0.0.1:9",
        }
        if deadline is not None:
            environ["BG_DEADLINE"] = str(deadline)
        if max_items is not None:
            environ["BG_MAX_ITEMS"] = str(max_items)

        def factory(evidence):
            j = jd.Judge("http://127.0.0.1:9", model, evidence, chat=chat)
            if wall is not None:
                j.item_wall = wall
            return j

        self.fx.reset_out()
        run = mn.Run(environ, issues_reader=reader, judge_factory=factory)
        rc = run.run()
        findings = self.findings()
        self.publish(findings if rc == 0 else [])
        return rc, findings, self.read_json("counts.json"), self.read_json("measure.json")

    def publish(self, findings):
        """What the runner does after the run: the root's result file, with
        the findings the owner now sees."""
        write(
            self.fx.results,
            json.dumps({"schema": 1, "checks": {mn.CHECK_NAME: {"findings": findings or []}}}),
        )

    def findings(self):
        p = os.path.join(self.fx.out, "findings.jsonl")
        if not os.path.exists(p):
            return None
        with open(p, encoding="utf-8") as f:
            return [json.loads(line) for line in f if line.strip()]

    def read_json(self, name):
        p = os.path.join(self.fx.out, name)
        if not os.path.exists(p):
            return None
        with open(p, encoding="utf-8") as f:
            return json.load(f)

    def reason(self):
        with open(os.path.join(self.fx.out, "reason"), encoding="utf-8") as f:
            return f.read().strip()

    def no_roadmap(self):
        for name in ("roadmap_repo.tsv", "roadmap.tsv", "roadmap.md"):
            p = os.path.join(self.fx.work, name)
            if os.path.exists(p):
                os.remove(p)

    def with_roadmap(self):
        rows = subprocess.run(
            [
                "bash",
                "-c",
                'source "$1/.agent/scripts/_roadmap_issue_rows.sh"; roadmap_issue_rows "$2"',
                "_",
                ROOT,
                os.path.join(self.fx.alpha, "docs", "roadmap.md"),
            ],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        self.fx.write_work("roadmap.tsv", rows)
        self.fx.write_work("roadmap.md", ROADMAP)
        self.fx.write_work("roadmap_repo.tsv", "alpha\tdocs/roadmap.md\n")


# ---- readers ----


class ReaderTest(Base):
    def test_github_reader_complete_incomplete_failed(self):
        r = ListReader(
            [issue(1, "One", "body", comments=[{"author": {"login": "x"}, "body": "c"}])]
        )
        lst = r.list(["synth/alpha", "synth/beta"])
        self.assertEqual([i.id for i in lst.items], ["synth/alpha#1"])
        self.assertEqual(lst.complete_repos, {"synth/alpha", "synth/beta"})
        self.assertIn("Comments:", lst.items[0].text)
        self.assertEqual(lst.items[0].since, dt.datetime(2020, 1, 1, tzinfo=UTC))
        r = ListReader([issue(1, "One"), issue(2, "Two")], limit=2)
        lst = r.list(["synth/alpha"])
        self.assertEqual(len(lst.items), 2)
        self.assertEqual(lst.complete_repos, set(), "a list as long as its limit is not complete")
        lst = ListReader(fail=True).list(["synth/alpha"])
        self.assertEqual(lst.counts["issue_lists_failed"], 1)
        self.assertEqual(lst.complete_repos, set())
        self.assertIn("authentication required", lst.errors[0])

    def test_github_reader_through_stub_gh(self):
        stub = os.path.join(self.fx.base, "bin")
        os.makedirs(stub)
        write(
            os.path.join(stub, "gh"),
            f"#!/bin/sh\necho \"$@\" >> '{self.fx.base}/gh.log'\n"
            f"echo '[{json.dumps(issue(4, 'Stubbed'))}]'\n",
        )
        os.chmod(os.path.join(stub, "gh"), 0o755)
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        try:
            lst = it.GitHubIssuesReader().list(["synth/alpha"])
        finally:
            os.environ["PATH"] = old
        self.assertEqual([i.id for i in lst.items], ["synth/alpha#4"])
        with open(os.path.join(self.fx.base, "gh.log"), encoding="utf-8") as f:
            self.assertEqual(
                f.read().split(),
                "issue list -R github.com/synth/alpha --state open --limit 1000 --json "
                "number,title,body,url,createdAt,comments".split(),
            )
        with self.assertRaises(rx.Refused):
            rx.run_fixed_gh_issue_list("synth/alpha --web", 10)

    def test_comment_not_in_fingerprint(self):
        a = it.issue_item("synth/alpha", issue(1, "T", "B"))
        b = it.issue_item("synth/alpha", issue(1, "T", "B", comments=[{"body": "bot says"}]))
        c = it.issue_item("synth/alpha", issue(1, "T", "B edited"))
        self.assertEqual(a.fingerprint, b.fingerprint)
        self.assertNotEqual(a.fingerprint, c.fingerprint)

    def test_roadmap_reader(self):
        self.with_roadmap()
        evidence = self.fx.evidence()
        rows = ["\t".join(r) for r in mn.read_tsv(os.path.join(self.fx.work, "roadmap.tsv"))]
        times = evidence.blame_times("alpha", "docs/roadmap.md")
        lst = it.RoadmapReader("alpha", rows, ROADMAP, times).list()
        ids = [i.id for i in lst.items]
        self.assertEqual(
            ids,
            [
                "roadmap:alpha:frobnicator export",
                "roadmap:alpha:dash row",
                "roadmap:alpha:doneness meter",
                "roadmap:alpha:widget cache",
                "roadmap:alpha:widget cache~2",
                "roadmap:alpha:plain bullet with no bold lead",
            ],
        )
        self.assertIn("between runs.", lst.items[3].text, "continuation lines are part of a note")
        self.assertIsNotNone(lst.items[0].since, "a row's date comes from blame")
        self.assertEqual(lst.complete_repos, {"alpha"})

    def test_roadmap_fence_closes_on_its_own_delimiter(self):
        """Suggestion (round 15): any line starting with three backticks or
        tildes toggled the fence, so a four-backtick block holding a
        three-backtick example ended early and its content read as notes.
        A fence closes only on the same character, at least as long, with
        nothing after it."""
        text = (
            "## To Consider\n\n"
            "````markdown\n```\n- **Inside four**: not a note\n```\n````\n\n"
            "~~~\n```\n- **Inside tilde**: not a note\n~~~~\n\n"
            "```\n``` not a closer\n- **Inside info**: not a note\n```\n\n"
            "- **After**: a note\n"
            "```inline``` code opens no fence (round 16)\n"
            "- **After inline**: a note\n"
        )
        lst = it.RoadmapReader("alpha", [], text, {}).list()
        self.assertEqual([i.title for i in lst.items], ["After", "After inline"])

    def test_roadmap_ids_never_collide(self):
        """Suggestion (round 2): two notes "X" and a note "X~2" shared the
        id "x~2", and an untitled row's "line 7" matched a note "Line 7".
        A `~` in a title is doubled, a repeat takes "~<n>" and an untitled
        row "~line <n>", so no two items share an id; a body edit keeps it."""
        text = (
            "## To Consider\n\n- **X**: first\n- **X**: second\n- **X~2**: third\n"
            "- **x~~2**: fourth\n- **X~**: fifth\n- **X~**: sixth\n- Line 7\n"
        )
        rows = ["7\t\t\t\t\tplanned\t"]
        items = it.RoadmapReader("alpha", rows, text).list().items
        ids = [i.id.split(":", 2)[2] for i in items]
        self.assertEqual(len(set(ids)), len(ids), ids)
        self.assertEqual(ids, ["~line 7", "x", "x~2", "x~~2", "x~~~~2", "x~~", "x~~~2", "line 7"])
        edited = it.RoadmapReader("alpha", rows, text.replace("first", "first, edited")).list()
        self.assertEqual([i.id for i in edited.items], [i.id for i in items])
        self.assertNotEqual(edited.items[1].fingerprint, items[1].fingerprint)

    def test_finished_matches_sitrep_carried(self):
        statuses = [
            "done",
            "**Done**",
            "_done_",
            "✅ Done",
            "doneness",
            "declined",
            "subsumed by x",
            "planned",
            "Done-ish",
            "not done",
            "~~done~~",
            "done2",
        ]
        roadmap = "| Item | Issue | Status |\n|---|---|---|\n" + "".join(
            f"| row{n} | #1 | {s} |\n" for n, s in enumerate(statuses)
        )
        path = os.path.join(self.fx.base, "rm.md")
        write(path, roadmap)
        stub = os.path.join(self.fx.base, "ghbin")
        closed = [
            {
                "number": 1,
                "title": "t",
                "state": "CLOSED",
                "stateReason": "COMPLETED",
                "closedAt": "2026-01-01T00:00:00Z",
                "url": "u",
            }
        ]
        write(
            os.path.join(stub, "gh"),
            '#!/bin/sh\ncase "$*" in\n'
            f"  *'issue list'*) echo '{json.dumps(closed)}' ;;\n"
            "  *) echo '[]' ;;\nesac\n",
        )
        os.chmod(os.path.join(stub, "gh"), 0o755)
        env = dict(os.environ)
        env["PATH"] = stub + os.pathsep + env["PATH"]
        out = subprocess.run(
            [
                os.path.join(ROOT, ".agent", "scripts", "sitrep_carried.sh"),
                "--repo",
                "synth/alpha",
                "--roadmap",
                path,
            ],
            capture_output=True,
            text=True,
            env=env,
            check=False,
        ).stdout
        stale = {line.split("\t")[1] for line in out.splitlines() if line.startswith("stale_row=")}
        self.assertIn("carried=ok", out)
        for n, s in enumerate(statuses):
            finished_here = bool(it.FINISHED.match(s))
            finished_there = f"row{n}" not in stale
            self.assertEqual(finished_here, finished_there, s)

    def test_read_carried(self):
        p = os.path.join(self.fx.base, "carried.txt")
        write(
            p,
            "carried=incomplete (a list hit its limit)\nstale_row=3\tx\tplanned\t#1 t\t2026-01-01\t"
            "COMPLETED\npart_merged_issue=#7 Seven\t#5 #6\tThe rest stays open.\n",
        )
        state, stale, hints = it.read_carried(p)
        self.assertEqual(state, "incomplete")
        self.assertEqual(len(stale), 1)
        self.assertIn("#5 #6", hints[7])
        self.assertIn("The rest stays open.", hints[7])
        self.assertEqual(it.read_carried(os.path.join(self.fx.base, "absent"))[0], "unknown")


# ---- evidence ----


class EvidenceTest(Base):
    def test_changes_search_and_read_at_default_ref(self):
        e = self.fx.evidence()
        self.assertEqual(e.recent_changes("alpha", "2000-01-01T00:00:00Z"), 4)
        self.assertEqual(e.recent_changes("alpha", "2090-01-01T00:00:00Z"), 0)
        out = e.search_changes("frobnicator", None)
        self.assertIn(f"alpha {self.fx.frob[:12]}", out)
        self.assertNotIn("work branch", out, "only the default ref is searched")
        out = e.search_files("widget|frobnicator")
        self.assertIn("alpha:frob.txt:1:", out)
        self.assertIn("beta:beta.txt:1:", out)
        self.assertNotIn("work-only", out)
        text = e.read_file("alpha", "main-later.txt")
        self.assertIn("on main, not on work", text, "read at the default ref, though HEAD differs")
        self.assertFalse(os.path.exists(os.path.join(self.fx.alpha, "main-later.txt")))
        self.assertIn("Part of #7", e.change_text("alpha", self.fx.frob[:10]))
        self.assertIn("+frobnicator export", e.change_diff("alpha", self.fx.frob, "frob.txt"))

    def test_blame_of_a_large_roadmap(self):
        """Must-fix (round 14): blame ran with --line-porcelain, about 400
        bytes a line, under the 200 KB output limit; a 731-line roadmap gave
        406 KB, the call was cut and blame_times returned {}, so no roadmap
        item had a date. A roadmap whose --line-porcelain blame is past the
        limit now has a time for every line."""
        first = "".join(f"- **Item {n}**: first half\n" for n in range(600))
        second = "".join(f"- **Later {n}**: second half\n" for n in range(600))
        repo = make_repo(
            self.fx.base,
            "big",
            [("one", {"docs/roadmap.md": first}), ("two", {"docs/roadmap.md": first + second})],
            branch_work=False,
        )
        sha = git(repo, "rev-parse", "main")
        porcelain = git(repo, "blame", "--line-porcelain", sha, "--", "docs/roadmap.md")
        self.assertGreater(len(porcelain.encode()), rx.OUTPUT_LIMIT, "the old form is cut")
        e = ev.GitEvidence([ev.Repo("big", repo, "main", sha)])
        times = e.blame_times("big", "docs/roadmap.md")
        self.assertEqual(sorted(times), list(range(1, 1201)))
        t1 = int(git(repo, "log", "-1", "--format=%at", "main~1"))
        t2 = int(git(repo, "log", "-1", "--format=%at", "main"))
        self.assertEqual({times[1], times[600]}, {t1})
        self.assertEqual({times[601], times[1200]}, {t2})

    def test_blame_records_cut_short(self):
        """A cut blame read keeps the lines of its whole records only."""
        a, b = "a" * 40, "b" * 40
        out = (
            f"{a} 1 1 2\nauthor x\nauthor-time 100\nfilename docs/roadmap.md\n"
            f"{b} 3 3 1\nauthor-time 200\nfilename docs/roadmap.md\n"
            f"{a} 4 4 1\nfilename docs/roadmap.md\n"
            f"{b} 5 5 2\nfilename docs/road"
        )
        self.assertEqual(ev.blame_record_times(out), {1: 100, 2: 100, 3: 200, 4: 100})
        self.assertEqual(ev.blame_record_times(out[: out.index("filename")]), {})

    def test_citations(self):
        e = self.fx.evidence()
        old = dt.datetime(2020, 1, 1, tzinfo=UTC).timestamp()
        self.assertEqual(e.exists("alpha", "commit", self.fx.frob, old), self.fx.frob[:12])
        self.assertIsNone(e.exists("alpha", "commit", "deadbeef", old))
        self.assertIsNone(e.exists("alpha", "commit", "#5", old))
        self.assertEqual(e.exists("alpha", "file", "frob.txt", old), "frob.txt")
        self.assertIsNone(e.exists("alpha", "file", "work-only.txt", old), "not at the default ref")
        self.assertIsNone(e.exists("alpha", "file", "docs", old), "a directory is not a file")
        self.assertIsNone(e.exists("gamma", "file", "frob.txt", old))
        self.assertIsNone(e.exists("alpha", "pull", "5", old))

    def test_citation_is_evidence_since_the_item(self):
        """Suggestion: a citation shows work done since the item was
        written: a commit id reachable from the default ref and newer than
        the item; a file at the default ref last changed after the item, not
        under the records the loop writes. HEAD, an old commit, an old file
        and a work-plan file do not verify."""
        git(self.fx.alpha, "checkout", "-q", "main")
        write(os.path.join(self.fx.alpha, "new.txt"), "the new work\n")
        plan = os.path.join(".agent", "work-plans", "issue-5", "plan.md")
        write(os.path.join(self.fx.alpha, plan), "plan\n")
        git(self.fx.alpha, "add", "-A")
        env = dict(os.environ)
        env.update(GIT_ENV)
        env["GIT_COMMITTER_DATE"] = "2090-01-01T00:00:00Z"
        subprocess.run(
            ["git", "-C", self.fx.alpha, "commit", "-q", "-m", "new work"], env=env, check=True
        )
        new = git(self.fx.alpha, "rev-parse", "HEAD")
        e = self.fx.evidence()
        since = time.time() + 60  # the item is newer than every fixture commit but `new`
        self.assertEqual(e.exists("alpha", "commit", new, since), new[:12])
        self.assertEqual(e.exists("alpha", "commit", new[:9], since), new[:12])
        for ref in ("HEAD", "main", "main~0", self.fx.frob, self.fx.frob[:10]):
            self.assertIsNone(e.exists("alpha", "commit", ref, since), ref)
        self.assertEqual(e.exists("alpha", "file", "new.txt", since), "new.txt")
        for path in ("README", "frob.txt", plan, "./" + plan):
            self.assertIsNone(e.exists("alpha", "file", path, since), path)
        self.assertIsNone(e.exists("alpha", "commit", new, None), "no item date: no verification")
        self.assertIsNone(e.exists("alpha", "file", "new.txt", None))

    def test_ref_resolved_once_and_reachable_only(self):
        """F2: a ref from the model is resolved once; only the sha is used,
        and it must be reachable from the default ref."""
        e = self.fx.evidence()
        work = git(self.fx.alpha, "rev-parse", "work")
        with self.assertRaises(ev.EvidenceError):
            e.resolve("alpha", "work")
        with self.assertRaises(ev.EvidenceError):
            e.resolve("alpha", work)
        self.assertIn(
            "not on alpha's default branch",
            tl.call(e, "change_text", {"repo": "alpha", "ref": "work"}),
        )
        # A stash (uncommitted work) and a reflog entry of another branch.
        write(os.path.join(self.fx.alpha, "README"), "stashed secret\n")
        git(self.fx.alpha, "stash", "push", "-q", "-m", "s")
        self.assertIn("error:", tl.call(e, "change_text", {"repo": "alpha", "ref": "stash@{0}"}))
        self.assertIn("error:", tl.call(e, "change_text", {"repo": "alpha", "ref": "refs/stash"}))
        self.assertIn("error:", tl.call(e, "change_text", {"repo": "alpha", "ref": "work@{0}"}))
        # The sha resolved is what later calls use, never the model's text.
        rx.STARTED.clear()
        tl.call(e, "change_text", {"repo": "alpha", "ref": "main~2"})
        shows = [a for a in rx.STARTED if a[:2] == ["git", "--no-pager"] and a[4] == "show"]
        self.assertEqual(shows[0][-1], self.fx.frob)
        self.assertNotIn("main~2", " ".join(shows[0]))

    def test_replace_objects_ignored(self):
        """F2: GIT_NO_REPLACE_OBJECTS=1, so refs/replace cannot swap a change."""
        tree = git(self.fx.alpha, "rev-parse", f"{self.fx.frob}^{{tree}}")
        fake = git(self.fx.alpha, "commit-tree", tree, "-m", "REPLACED MESSAGE")
        git(self.fx.alpha, "replace", self.fx.frob, fake)
        e = self.fx.evidence()
        out = e.change_text("alpha", self.fx.frob)
        self.assertIn("Add the frobnicator export", out)
        self.assertNotIn("REPLACED", out)

    def test_symlink_read_from_tree(self):
        """F5: a tree read prints the link's target text, never the file."""
        e = self.fx.evidence()
        out = e.read_file("alpha", "link-out")
        self.assertIn("/etc/hostname", out)
        with open("/etc/hostname", encoding="utf-8") as f:
            host = f.read().strip()
        if host and host != "/etc/hostname":
            self.assertNotIn(f"1: {host}\n", out)

    def test_path_check_is_textual(self):
        """F5: no resolving against the checkout: a file only at the default
        ref reads; `..`, absolute and pathspec-magic paths are refused."""
        self.assertEqual(rx.check_path("./docs//roadmap.md"), "docs/roadmap.md")
        for bad in ("../x", "a/../../x", "/etc/passwd", ":(top)x", ":/x", "-x", "", "a\nb", "a\0b"):
            with self.assertRaises(rx.Refused, msg=bad):
                rx.check_path(bad)
        e = self.fx.evidence()
        self.assertIn("1: on main", e.read_file("alpha", "main-later.txt"))

    def test_literal_pathspecs(self):
        """F3: GIT_LITERAL_PATHSPECS=1: a glob after -- matches nothing."""
        e = self.fx.evidence()
        self.assertIn("no changes", e.change_diff("alpha", self.fx.frob, "*.txt"))
        self.assertIn("frobnicator", e.change_diff("alpha", self.fx.frob, "frob.txt"))

    def test_repo_config_cannot_run_a_command(self):
        """F3: a repo's own config (diff.external, a textconv driver,
        core.fsmonitor, core.pager) runs nothing."""
        marker = os.path.join(self.fx.base, "ran")
        cmd = f"touch {marker}"
        for key, value in (
            ("diff.external", cmd),
            ("diff.evil.textconv", cmd),
            ("diff.evil.command", cmd),
            ("core.fsmonitor", cmd),
            ("core.pager", cmd),
            ("pager.log", cmd),
            ("pager.show", cmd),
            ("pager.grep", cmd),
            ("pager.blame", cmd),
            ("blame.ignoreRevsFile", "/nonexistent/revs"),
        ):
            git(self.fx.alpha, "config", key, value)
        write(os.path.join(self.fx.alpha, ".git", "info", "attributes"), "* diff=evil\n")
        e = self.fx.evidence()
        e.change_diff("alpha", self.fx.frob)
        e.change_text("alpha", self.fx.frob)
        e.read_file("alpha", "frob.txt")
        e.search_files("frobnicator")
        e.search_changes("frob", None)
        self.assertTrue(e.blame_times("alpha", "docs/roadmap.md"), "blame.ignoreRevsFile not read")
        self.assertFalse(os.path.exists(marker))
        environment = rx.env()
        n = int(environment["GIT_CONFIG_COUNT"])
        pairs = {
            environment[f"GIT_CONFIG_KEY_{i}"]: environment[f"GIT_CONFIG_VALUE_{i}"]
            for i in range(n)
        }
        self.assertEqual(
            pairs,
            {
                "core.fsmonitor": "false",
                "diff.external": "",
                "core.pager": "cat",
                "log.showSignature": "false",
                "diff.submodule": "short",
                "submodule.recurse": "false",
                "protocol.allow": "never",
                "core.quotePath": "false",
            },
        )
        for name in (
            "GIT_LITERAL_PATHSPECS",
            "GIT_NO_REPLACE_OBJECTS",
            "GIT_CONFIG_NOSYSTEM",
            "GIT_NO_LAZY_FETCH",
        ):
            self.assertEqual(environment[name], "1")
        self.assertEqual(environment["GIT_CONFIG_GLOBAL"], "/dev/null")
        self.assertNotIn("HOME", environment)
        self.assertNotIn("GIT_DIR", environment)

    def test_signature_check_runs_nothing(self):
        """Must-fix 1: a repo's log.showSignature would make log and show run
        gpg.program on a signed commit; --no-show-signature and the forced
        log.showSignature=false keep it from running."""
        marker = os.path.join(self.fx.base, "gpg-ran")
        fake = os.path.join(self.fx.base, "fakegpg")
        write(fake, f"#!/bin/sh\necho \"$@\" >> '{marker}'\nexit 1\n")
        os.chmod(fake, 0o755)
        signed = sign_commit_on_main(self.fx.alpha, "a signed change frobnicator")
        git(self.fx.alpha, "config", "gpg.program", fake)
        git(self.fx.alpha, "config", "log.showSignature", "true")
        # The fixture works: plain git with this repo config runs the program.
        git(self.fx.alpha, "show", "--stat", signed)
        self.assertTrue(os.path.exists(marker), "the fixture's signed commit is verified by git")
        os.remove(marker)
        e = self.fx.evidence()
        e.search_changes("signed", None)
        e.change_text("alpha", signed)
        e.change_diff("alpha", signed)
        e.newest_time("alpha")
        e.recent_changes("alpha", OLD)
        e.exists("alpha", "commit", signed, 0)
        e.exists("alpha", "file", "frob.txt", 0)
        self.assertFalse(os.path.exists(marker), "no signature program ran")

    def partial_clone(self):
        """A blobless clone of alpha (file://, no network), searched at
        origin/main in place of alpha."""
        git(self.fx.alpha, "config", "uploadpack.allowFilter", "true")
        part = os.path.join(self.fx.base, "part")
        git(
            self.fx.base,
            "clone",
            "-q",
            "--filter=blob:none",
            "--no-checkout",
            "file://" + self.fx.alpha,
            part,
        )
        self.fx.write_work(
            "repos.tsv", f"alpha\t{part}\torigin/main\tsynth/alpha\nbeta\t{self.fx.beta}\tmain\t\n"
        )
        return part

    def packs(self, repo):
        return sorted(os.listdir(os.path.join(repo, ".git", "objects", "pack")))

    def test_partial_clone_never_fetches(self):
        """Must-fix 2: in a partial clone a read of a missing blob would
        fetch it from the promisor remote (a pack written; an ext:: remote
        runs a command). Nothing is fetched and nothing runs."""
        part = self.partial_clone()
        before = self.packs(part)
        url = git(part, "config", "remote.origin.url")
        marker = os.path.join(self.fx.base, "ext-ran")
        script = os.path.join(self.fx.base, "ext-remote")
        write(script, f"#!/bin/sh\ntouch '{marker}'\nexit 1\n")
        os.chmod(script, 0o755)
        git(part, "config", "remote.origin.url", "ext::" + script)
        git(part, "config", "protocol.ext.allow", "always")
        e = self.fx.evidence()
        tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"})
        tl.call(e, "change_text", {"repo": "alpha", "ref": self.fx.frob})
        self.assertFalse(os.path.exists(marker), "the ext:: remote's command never ran")
        git(part, "config", "remote.origin.url", url)
        tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"})
        e.search_files("frobnicator")
        tl.call(e, "change_diff", {"repo": "alpha", "ref": self.fx.frob})
        self.assertEqual(self.packs(part), before, "no pack fetched")

    def test_partial_clone_answers_say_short(self):
        """Must-fix 2: a search that could not read every file says so, and
        the repo is marked a partial clone in the run's counts and prompt."""
        self.partial_clone()
        e = self.fx.evidence()
        self.assertTrue(e.repos["alpha"].partial)
        self.assertFalse(e.repos["beta"].partial)
        out = e.search_files("frobnicator")
        self.assertIn("alpha: some files could not be read", out)
        self.assertNotIn("no line matches", out)
        self.assertIn(
            "partial clone", tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"})
        )
        self.assertIn(
            "partial clone", tl.call(e, "change_diff", {"repo": "alpha", "ref": self.fx.frob})
        )
        self.assertGreaterEqual(e.short_answers, 1)
        chat = FakeChat(oracle=oracle_for({}))
        _, _, counts, _ = self.run_check(ListReader([issue(1, "x")]), chat)
        self.assertEqual(counts["partial_repos"], 1)
        self.assertIn("alpha: 4 changes (a partial clone", chat.calls[0]["messages"][0]["content"])

    def search_with(self, partial, rc, out, err, probe_rc=None):
        """One repo's search answered by an invented git result (#691): the
        decision may hang on the exit code, the partial-clone fact and
        whether stderr is empty, never on git's wording. probe_rc set: a
        file search, whose pattern probe (a git log) exits with it."""
        e = self.fx.evidence()
        r = e.repos["alpha"]
        r.partial = partial
        lines = []
        real = rx.run

        def fake(argv, timeout=None):  # pylint: disable=unused-argument
            if argv[3] == "log":
                return rx.Result(probe_rc, "", "" if probe_rc == 0 else "blah: nope\n")
            return rx.Result(rc, out, err)

        rx.run = fake
        probe = None
        if probe_rc is not None:
            probe = rx.argv_log(r.path, r.sha, 0, pattern="x")
        try:
            res = e._search(  # pylint: disable=protected-access
                r, ["git", "-C", r.path, "grep"], lines, 1, probe=probe
            )
        finally:
            rx.run = real
        return e, res, lines

    def test_search_decides_without_git_wording(self):
        """#691: git 2.56 words the partial-clone case differently from
        2.53, and the old "unable to read" match broke. Invented messages
        that share no words with git's give the same decisions."""
        warn = "zork: blorp quux\nsecond line\n"
        hit = f"{'0' * 40}:frob.txt\x001\x00frob\n"
        # A file search in a partial clone, git exited 0 but wrote on
        # stderr: may be short.
        e, res, lines = self.search_with(True, 0, hit, warn, probe_rc=0)
        self.assertIsNotNone(res)
        self.assertEqual(len(lines), 1)
        self.assertIn("alpha: some files could not be read (a partial clone", lines[0])
        self.assertIn("zork: blorp quux", lines[0])
        self.assertEqual(e.short_answers, 1)
        # A file search in a partial clone, git failed, the pattern is
        # fine: may be short, not "the search failed".
        e, res, lines = self.search_with(True, 128, "", "fizzle: wobble\n", probe_rc=0)
        self.assertIn("alpha: some files could not be read (a partial clone", lines[0])
        self.assertNotIn("the search failed", lines[0])
        self.assertEqual(e.short_answers, 1)
        # Review suggestion: the same, but git refuses the pattern itself
        # (the probe, which reads no file, fails too): the search failed.
        e, res, lines = self.search_with(True, 128, "", "fizzle: wobble\n", probe_rc=128)
        self.assertIsNone(res)
        self.assertEqual(lines, ["[alpha: the search failed: fizzle: wobble]"])
        self.assertEqual(e.short_answers, 0)
        # A search that reads no file (git log --grep, no probe) in a
        # partial clone: a failure is the search failing, never "a partial
        # clone".
        e, res, lines = self.search_with(True, 128, "", "fizzle: wobble\n")
        self.assertIsNone(res)
        self.assertEqual(lines, ["[alpha: the search failed: fizzle: wobble]"])
        self.assertEqual(e.short_answers, 0)
        # Not a partial clone, git failed: the search failed.
        e, res, lines = self.search_with(False, 128, "", "fizzle: wobble\n", probe_rc=0)
        self.assertIsNone(res)
        self.assertEqual(lines, ["[alpha: the search failed: fizzle: wobble]"])
        self.assertEqual(e.short_answers, 0)
        # Not a partial clone, git exited 0 but warned: may be short.
        e, res, lines = self.search_with(False, 0, hit, warn, probe_rc=0)
        self.assertIsNotNone(res)
        self.assertEqual(
            lines, ["[alpha: git warned (zork: blorp quux), so this search may be short]"]
        )
        self.assertEqual(e.short_answers, 0)
        # No match (rc 1) and nothing on stderr: no note, partial or not.
        for partial in (True, False):
            e, res, lines = self.search_with(partial, 1, "", "", probe_rc=0)
            self.assertIsNotNone(res)
            self.assertEqual(lines, [])
            self.assertEqual(e.short_answers, 0)

    def test_bad_pattern_in_a_partial_clone_is_a_failed_search(self):
        """Review suggestion (#691): a pattern git cannot compile makes git
        grep fail in a partial clone too; that is the search failing, not
        a short answer. Real git, a real blobless clone."""
        self.partial_clone()
        e = self.fx.evidence()
        self.assertTrue(e.repos["alpha"].partial)
        out = e.search_files("frob(", repo="alpha")
        self.assertIn("[alpha: the search failed:", out)
        self.assertNotIn("partial clone", out)
        self.assertEqual(e.short_answers, 0)
        out = e.search_changes("frob(", None, repo="alpha")
        self.assertIn("[alpha: the search failed:", out)
        self.assertEqual(e.short_answers, 0)

    def test_output_cut_is_a_partial_answer(self):
        """Must-fix 4: output cut at OUTPUT_LIMIT is a partial answer that
        says so: never "the search failed", never empty text with a wrong
        line count."""
        lines = "".join(f"widget line {n:06d} of the big file\n" for n in range(1, 12001))
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "big.txt"), lines)
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "a big widget file")
        big = git(self.fx.beta, "rev-parse", "HEAD")
        e = self.fx.evidence()
        out = tl.call(e, "search_files", {"pattern": "widget", "repo": "beta"})
        self.assertFalse(out.startswith("error:"), out[:200])
        self.assertIn("beta:big.txt:1:widget line 000001", out)
        self.assertIn("[beta: the output was cut at 200 KB", out)
        out = tl.call(e, "read_file", {"repo": "beta", "path": "big.txt"})
        self.assertIn("1: widget line 000001", out)
        self.assertIn("the file is larger than 200 KB", out)
        self.assertNotIn("lines in the file]", out)
        out = tl.call(e, "read_file", {"repo": "beta", "path": "big.txt", "start": 11000})
        self.assertIn("line 11000 is past the part that could be read", out)
        self.assertNotIn("lines in the file]", out)
        out = tl.call(e, "change_diff", {"repo": "beta", "ref": big})
        self.assertIn("+widget line 000001", out)
        self.assertIn("[the diff was cut at 200 KB", out)

    def test_read_with_no_line_shows_no_file(self):
        """Suggestion (PR review at 6564950): a read marks its file as shown
        only when it returned at least one whole line: never for a start
        past the end, nor for a read cut before its first line ended."""
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "one.txt"), "w" * (rx.OUTPUT_LIMIT + 1024) + "\n")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "one long line")
        e = self.fx.evidence()

        def files():
            return [(r, v) for r, k, v, _ in e.shown if k == "file"]

        out = tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt", "start": 50})
        self.assertNotIn("1: ", out)
        self.assertEqual(files(), [], "past the end")
        out = tl.call(e, "read_file", {"repo": "beta", "path": "one.txt"})
        self.assertIn("past the part that could be read", out)
        self.assertEqual(files(), [], "cut before its first line ended")
        tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"})
        self.assertEqual(files(), [("alpha", "frob.txt")], "a line was returned")

    def test_message_line_is_no_stat_line(self):
        """Suggestion (round 15): change_text took any line holding ` | `
        as a --stat line, so a message line `x | 1 +` marked file x as
        shown. The message is indented four spaces, a stat line one."""
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "real.txt"), "real\n")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "subject\n\nfake.txt | 1 +\n fake2.txt | 3 ++-")
        e = self.fx.evidence()
        out = tl.call(
            e, "change_text", {"repo": "beta", "ref": git(self.fx.beta, "rev-parse", "main")}
        )
        self.assertIn("    fake.txt | 1 +", out, "the message is shown, indented")
        files = [v for r, k, v, _ in e.shown if k == "file"]
        self.assertEqual(files, ["real.txt"])

    def test_git_lines_end_at_newline_only(self):
        """Must-fix (round 16): git's output was split with str.splitlines,
        which also breaks at \\x0c, \\x85, U+2028 and \\r, so a message
        `body<FF> fake.txt | 2 +` gave a one-space line and fake.txt counted
        as shown. Lines end at "\\n" only: in a change's text, a diff and a
        file read."""
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "real.txt"), "real\n")
        write(os.path.join(self.fx.beta, "ff.txt"), "one\x0c two\u2028three\n+++ b/x\nlast\n")
        git(self.fx.beta, "add", "-A")
        message = os.path.join(self.fx.base, "message")
        with open(message, "w", encoding="utf-8", newline="") as f:
            f.write(
                "subject\n\nbody\x0c fakeff.txt | 2 +\nbody\u2028 fakels.txt | 2 +\n"
                "body\x85 fakenel.txt | 2 +\nbody\r fakecr.txt | 2 +\n"
            )
        git(self.fx.beta, "commit", "-q", "-F", message)
        head = git(self.fx.beta, "rev-parse", "main")
        e = self.fx.evidence()
        tl.call(e, "change_text", {"repo": "beta", "ref": head})
        self.assertEqual(sorted(v for r, k, v, _ in e.shown if k == "file"), ["ff.txt", "real.txt"])
        out = e.read_file("beta", "ff.txt")
        self.assertIn("[3 lines in the file]", out)
        self.assertIn("3: last", out)
        diff = "diff --git a/f b/f\n--- a/f\n+++ b/f\n@@ -0,0 +1 @@\n+x\x0cdiff --git a/g b/g\n"
        diff += "+y\x0c--- a/g\n+++ b/forged\n"
        self.assertEqual([p for p, _ in ev.diff_new_paths(diff)], ["f"])

    def test_result_cut_before_its_first_line_shows_nothing(self):
        """Suggestion (round 16): read_file (and change_diff) named what
        they showed with the "" marker, which every result holds, so a
        result cut by the item's character budget to one character still
        counted the file or commit as shown. The marker is the first whole
        line."""
        e = self.fx.evidence()
        for name, args, want in (
            ("read_file", {"repo": "alpha", "path": "frob.txt"}, ("alpha", "file", "frob.txt")),
            ("change_diff", {"repo": "alpha", "ref": self.fx.frob}, ("alpha", "commit")),
        ):
            out = tl.call(e, name, args)
            first = out.index("\n")
            cut, whole = set(), set()
            jd._note_shown(e, jd._cut(out, first), cut)  # pylint: disable=protected-access
            jd._note_shown(e, out[: first + 1], whole)  # pylint: disable=protected-access
            self.assertEqual({x[:2] for x in cut if x[:2] == want[:2]}, set(), name)
            self.assertTrue([x for x in whole if x[: len(want)] == want], (name, whole))

    def test_diff_with_no_line_shows_no_commit(self):
        """Suggestion (round 14): change_diff marked its commit as shown
        before looking at the output, so a path-limited diff with no change
        still counted it. It is shown only when a whole line of diff came."""
        e = self.fx.evidence()

        def commits():
            return [v for r, k, v, _ in e.shown if k == "commit"]

        out = tl.call(e, "change_diff", {"repo": "alpha", "ref": self.fx.frob, "path": "README"})
        self.assertIn("no changes to README", out)
        self.assertEqual(commits(), [], "an empty diff shows nothing")
        tl.call(e, "change_diff", {"repo": "alpha", "ref": self.fx.frob, "path": "frob.txt"})
        self.assertEqual(commits(), [self.fx.frob], "a diff line was returned")

    def test_ignored_work_plans(self):
        write(
            os.path.join(self.fx.beta, ".agent", "work-plans", "issue-1", "plan.md"),
            "widget plan\n",
        )
        git(self.fx.beta, "checkout", "-q", "main")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "a plan")
        e = self.fx.evidence()
        self.assertNotIn("work-plans", e.search_files("widget"))

    def test_repo_color_config_puts_no_escape_codes(self):
        """Suggestion (round 2): a repo's color.ui=always or color.grep=always
        would put ANSI codes in results, defeating the `<sha>:` strip and the
        .agent/work-plans/ filter on search output; --no-color keeps them out."""
        git(self.fx.beta, "checkout", "-q", "main")
        write(
            os.path.join(self.fx.beta, ".agent", "work-plans", "issue-1", "plan.md"),
            "widget plan\n",
        )
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "a widget plan")
        plan = git(self.fx.beta, "rev-parse", "HEAD")
        for key in ("color.ui", "color.grep", "color.diff", "color.decorate", "color.blame"):
            git(self.fx.beta, "config", key, "always")
        e = self.fx.evidence()
        outs = [
            e.search_files("widget", "beta"),
            e.search_changes("widget", None, "beta"),
            e.change_text("beta", plan),
            e.change_diff("beta", plan),
            e.read_file("beta", "beta.txt"),
        ]
        for out in outs:
            self.assertNotIn("\x1b", out)
        self.assertIn("beta:beta.txt:1:widget cache", outs[0])
        self.assertNotIn("work-plans", outs[0])
        self.assertNotIn(self.fx.sha["beta"], outs[0])

    def test_unusual_paths_filtered_and_literal(self):
        """Suggestion (round 2): git quotes a path holding a non-ASCII byte,
        a quote or a control character ("\\303\\251"), so such a path under
        .agent/work-plans/ passed the filter. The search reads git's -z
        output, so every path is literal; a control character in one is
        shown as `?`."""
        git(self.fx.beta, "checkout", "-q", "main")
        plans = os.path.join(self.fx.beta, ".agent", "work-plans")
        for name in ("été.md", 'q"uote.md', "new\nline.md"):
            write(os.path.join(plans, name), "widget plan\n")
        write(os.path.join(self.fx.beta, "café.txt"), "widget here\n")
        write(os.path.join(self.fx.beta, "two\nlines.txt"), "widget there\n")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "plans with unusual names")
        e = self.fx.evidence()
        out = e.search_files("widget", "beta")
        self.assertNotIn("work-plans", out)
        self.assertNotIn("plan", out)
        self.assertIn("beta:café.txt:1:widget here", out)
        self.assertIn("beta:two?lines.txt:1:widget there", out)
        self.assertIn("beta:beta.txt:1:widget cache", out)
        self.assertNotIn("\\303", out)
        self.assertEqual(e.read_file("beta", "café.txt").splitlines()[0], "1: widget here")
        text = e.change_text("beta", git(self.fx.beta, "rev-parse", "HEAD"))
        self.assertIn("café.txt", text, "core.quotePath=false: the stat names it literally")

    def test_one_repo_failing_keeps_the_others_matches(self):
        """Suggestion (round 2): a search that fails in one repo still
        returns what the other repos matched, with the failure beside it; a
        file git could not read (not only in a partial clone) says the
        search may be short."""

        def remove_object(repo, name):
            sha = git(repo, "rev-parse", name)
            os.remove(os.path.join(repo, ".git", "objects", sha[:2], sha[2:]))

        remove_object(self.fx.beta, "main:beta.txt")
        e = self.fx.evidence()
        out = tl.call(e, "search_files", {"pattern": "widget|frobnicator"})
        self.assertIn("alpha:frob.txt:1:frobnicator export", out)
        # git exits 0 here and warns (#691: decided from the warning being
        # there, not from its words).
        self.assertIn("[beta: git warned (", out)
        self.assertIn("so this search may be short]", out)
        remove_object(self.fx.beta, "main^{tree}")
        for pattern, seen in (
            ("widget|frobnicator", "alpha:frob.txt:1:frobnicator export"),
            ("widget", "alpha:docs/roadmap.md:16:- **Widget cache**"),
        ):
            out = tl.call(e, "search_files", {"pattern": pattern})
            self.assertIn(seen, out)
            self.assertIn("[beta: the search failed:", out)
            self.assertFalse(out.startswith("error:"), out)
        out = tl.call(e, "search_files", {"pattern": "widget", "repo": "beta"})
        self.assertIn("[beta: the search failed:", out)
        self.assertNotIn("no line matches", out)

    def read_roadmap(self, repo, ref, path, environ=None):
        """The shim's roadmap read: readonly_exec.py read-file, as the shim
        runs it."""
        return subprocess.run(
            ["python3", "-I", "-B", os.path.join(LIB, "readonly_exec.py"), "read-file", repo, ref,
             path],
            capture_output=True, text=True, env=environ, check=False,
        )  # fmt: skip

    def test_roadmap_repo_read_at_the_shims_sha(self):
        """Suggestion (PR review at 6564950): the shim read the roadmap at a
        symbolic ref and the library resolved that ref again for blame and
        evidence, so a ref that moved between them gave text and evidence
        from different commits. The shim resolves it once (readonly_exec
        resolve) and passes the sha in roadmap_repo.tsv; the library reads
        that repo at it and never resolves its ref."""
        res = subprocess.run(
            ["python3", "-I", "-B", os.path.join(LIB, "readonly_exec.py"), "resolve",
             self.fx.alpha, "main"],
            capture_output=True, text=True, check=False,
        )  # fmt: skip
        self.assertEqual((res.returncode, res.stdout.strip()), (0, self.fx.sha["alpha"]))
        res = subprocess.run(
            ["python3", "-I", "-B", os.path.join(LIB, "readonly_exec.py"), "resolve",
             self.fx.alpha, "--all"],
            capture_output=True, text=True, check=False,
        )  # fmt: skip
        self.assertEqual(res.returncode, 1)
        # The ref has moved on since the shim's read: the library keeps the
        # shim's sha, and starts no rev-parse of alpha's ref.
        self.fx.write_work(
            "roadmap_repo.tsv", f"alpha\tdocs/roadmap.md\t{self.fx.frob}\t{self.fx.alpha}\n"
        )
        rx.STARTED.clear()
        repos = {r.name: r for r in mn.load_repos(self.fx.work)}
        self.assertEqual(repos["alpha"].sha, self.fx.frob)
        self.assertEqual(repos["beta"].sha, self.fx.sha["beta"])
        self.assertFalse(
            [a for a in rx.STARTED if self.fx.alpha in a and "main^{commit}" in a], rx.STARTED
        )
        # A sha that is no commit of the repo drops it, with the reason.
        self.fx.write_work(
            "roadmap_repo.tsv", f"alpha\tdocs/roadmap.md\t{'0' * 40}\t{self.fx.alpha}\n"
        )
        dropped = []
        self.assertEqual([r.name for r in mn.load_repos(self.fx.work, dropped)], ["beta"])
        self.assertIn("alpha: ", dropped[0])

    def test_roadmap_sha_pinned_by_path(self):
        """Suggestion (round 14) and must-fix (round 15): the roadmap's sha
        was pinned by repo name, so a second repos.tsv entry of the same
        name was resolved at it too; then both entries were kept, though the
        evidence keys repos by name. A name is searched once: the entry the
        roadmap was read from wins it, wherever it stands, else the first;
        any other is dropped, saying so."""
        other = make_repo(self.fx.base, "alpha2", [("x", {"x.txt": "x\n"})], branch_work=False)
        self.fx.write_work(
            "roadmap_repo.tsv", f"alpha\tdocs/roadmap.md\t{self.fx.frob}\t{self.fx.alpha}\n"
        )
        for repos_tsv in (
            f"alpha\t{self.fx.alpha}\tmain\t\nalpha\t{other}\tmain\t\n",
            f"alpha\t{other}\tmain\t\nalpha\t{self.fx.alpha}\tmain\t\n",
        ):
            self.fx.write_work("repos.tsv", repos_tsv)
            dropped = []
            repos = mn.load_repos(self.fx.work, dropped)
            self.assertEqual([(r.name, r.path, r.sha) for r in repos],
                             [("alpha", self.fx.alpha, self.fx.frob)])  # fmt: skip
            self.assertEqual(len(dropped), 1, dropped)
            self.assertIn("names must be unique", dropped[0])
        # No roadmap pinned: the first entry of a name is searched.
        self.fx.write_work("roadmap_repo.tsv", "")
        repos = mn.load_repos(self.fx.work, [])
        self.assertEqual([r.path for r in repos], [other])
        # The pinned entry does not resolve (round 16): the other entry of
        # its name is searched, and no reason says a repo "is searched"
        # that is not.
        self.fx.write_work(
            "roadmap_repo.tsv", f"alpha\tdocs/roadmap.md\t{'0' * 40}\t{self.fx.alpha}\n"
        )
        for repos_tsv in (
            f"alpha\t{self.fx.alpha}\tmain\t\nalpha\t{other}\tmain\t\n",
            f"alpha\t{other}\tmain\t\nalpha\t{self.fx.alpha}\tmain\t\n",
        ):
            self.fx.write_work("repos.tsv", repos_tsv)
            dropped = []
            repos = mn.load_repos(self.fx.work, dropped)
            self.assertEqual([r.path for r in repos], [other])
            self.assertEqual(len(dropped), 1, dropped)
            self.assertIn("does not resolve", dropped[0])

    def test_shim_roadmap_read_never_fetches(self):
        """Suggestion (round 2): the shim read the roadmap with plain git
        (ls-tree, cat-file) outside the wrapper's environment, so in a
        partial clone it could lazy-fetch. It reads through readonly_exec
        (read-file): a regular file reads; a symlink or a missing path does
        not; a partial clone's missing blob fetches nothing and runs no
        ext:: command, even on a git with no GIT_NO_LAZY_FETCH."""
        res = self.read_roadmap(self.fx.alpha, "main", "docs/roadmap.md")
        self.assertEqual((res.returncode, res.stdout), (0, ROADMAP))
        self.assertEqual(self.read_roadmap(self.fx.alpha, "main", "link-out").returncode, 1)
        self.assertEqual(self.read_roadmap(self.fx.alpha, "main", "nope.md").returncode, 1)
        self.assertEqual(self.read_roadmap(self.fx.alpha, "--all", "README").returncode, 1)
        part = self.partial_clone()
        before = self.packs(part)
        marker = os.path.join(self.fx.base, "ext-ran")
        script = os.path.join(self.fx.base, "ext-remote")
        write(script, f"#!/bin/sh\ntouch '{marker}'\nexit 1\n")
        os.chmod(script, 0o755)
        git(part, "config", "remote.origin.url", "ext::" + script)
        git(part, "config", "protocol.ext.allow", "always")
        res = self.read_roadmap(part, "origin/main", "docs/roadmap.md")
        self.assertEqual(res.returncode, 1)
        self.assertFalse(os.path.exists(marker), "the ext:: remote's command never ran")
        # The second layer alone: GIT_NO_LAZY_FETCH taken out, as on git 2.43.
        real_env = rx.env

        def without_no_lazy_fetch():
            e = real_env()
            del e["GIT_NO_LAZY_FETCH"]
            return e

        rx.env = without_no_lazy_fetch
        self.addCleanup(setattr, rx, "env", real_env)
        self.assertIsNone(rx.read_fixed_file(part, "origin/main", "docs/roadmap.md"))
        self.assertFalse(os.path.exists(marker), "the ext:: remote's command never ran")
        self.assertEqual(self.packs(part), before, "no pack fetched")
        # The fixture works: the shim's former plain read runs the command.
        git(part, "cat-file", "blob", "origin/main:docs/roadmap.md", check=False)
        self.assertTrue(os.path.exists(marker), "plain git cat-file lazy-fetches through ext::")
        shim = os.path.join(ROOT, ".agent", "background_checks", "done_not_closed")
        with open(shim, encoding="utf-8") as f:
            text = f.read()
        self.assertIn('readonly_exec.py" read-file', text)
        self.assertNotIn("ls-tree", text.split("python_lib()")[1])
        self.assertNotIn("cat-file", text.split("python_lib()")[1])

    def merge_on_main(self):
        """A pull request's merge commit on alpha's main (a --no-ff merge of
        a branch adding merged.txt, main having moved meanwhile)."""
        a = self.fx.alpha
        git(a, "checkout", "-q", "-b", "feat", "main")
        write(os.path.join(a, "merged.txt"), "merged feature text\n")
        git(a, "add", "-A")
        git(a, "commit", "-q", "-m", "the feature")
        git(a, "checkout", "-q", "main")
        write(os.path.join(a, "beside.txt"), "main moved\n")
        git(a, "add", "-A")
        git(a, "commit", "-q", "-m", "main moved")
        git(a, "merge", "-q", "--no-ff", "feat", "-m", "Merge pull request #9 from feat")
        return git(a, "rev-parse", "HEAD")

    def test_merge_commit_diff_is_its_first_parent_diff(self):
        """Must-fix (round 2): a merge commit's diff is the change it brought
        to the default ref (against its first parent), not git show's
        combined diff, which is empty for a clean merge."""
        merge = self.merge_on_main()
        e = self.fx.evidence()
        out = tl.call(e, "change_diff", {"repo": "alpha", "ref": merge})
        self.assertIn("+merged feature text", out)
        self.assertNotIn("no changes", out)
        out = tl.call(e, "change_diff", {"repo": "alpha", "ref": merge, "path": "merged.txt"})
        self.assertIn("+merged feature text", out)
        out = tl.call(e, "change_text", {"repo": "alpha", "ref": merge})
        self.assertIn("Merge pull request #9", out)
        self.assertIn("merged.txt", out, "the merge's files, against its first parent")
        self.assertNotIn("beside.txt", out)

    def test_no_protocol_even_without_no_lazy_fetch(self):
        """Must-fix (round 2): git before 2.44 has no GIT_NO_LAZY_FETCH, and
        a repo's protocol.<name>.allow=always overrides the forced
        protocol.allow=never. GIT_ALLOW_PROTOCOL (no protocol allowed) holds
        alone: with GIT_NO_LAZY_FETCH taken out of the environment, a lazy
        fetch through an ext:: promisor remote runs nothing, and local
        object reads still work."""
        part = self.partial_clone()
        before = self.packs(part)
        marker = os.path.join(self.fx.base, "ext-ran")
        script = os.path.join(self.fx.base, "ext-remote")
        write(script, f"#!/bin/sh\ntouch '{marker}'\nexit 1\n")
        os.chmod(script, 0o755)
        git(part, "config", "remote.origin.url", "ext::" + script)
        git(part, "config", "protocol.ext.allow", "always")
        git(part, "config", "protocol.file.allow", "always")
        real_env = rx.env

        def without_no_lazy_fetch():
            e = real_env()
            del e["GIT_NO_LAZY_FETCH"]
            return e

        rx.env = without_no_lazy_fetch
        self.addCleanup(setattr, rx, "env", real_env)
        e = self.fx.evidence()
        missing = "a" * 40
        tl.call(e, "change_text", {"repo": "alpha", "ref": missing})
        tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"})
        tl.call(e, "change_diff", {"repo": "alpha", "ref": self.fx.frob})
        tl.call(e, "search_files", {"pattern": "frobnicator"})
        e.exists("alpha", "commit", missing, 0)
        self.assertFalse(os.path.exists(marker), "the ext:: remote's command never ran")
        self.assertEqual(self.packs(part), before, "no pack fetched")
        # Local reads still work: the commits and trees are on this machine
        # (a blobless clone has no file content, so no stat or diff).
        self.assertEqual(e.resolve("alpha", self.fx.frob[:10]), self.fx.frob)
        self.assertIn(self.fx.frob[:12], e.search_changes("frob", None))


# ---- the wrapper ----


class WrapperTest(Base):
    def assert_refused(self, argv):
        before = list(rx.STARTED)
        status = git(self.fx.alpha, "status", "--porcelain")
        with self.assertRaises(rx.Refused, msg=argv):
            rx.run(argv)
        self.assertEqual(rx.STARTED, before, f"no process started for {argv}")
        self.assertEqual(git(self.fx.alpha, "status", "--porcelain"), status)

    def test_refusals(self):
        self.fx.evidence()
        a = self.fx.alpha
        for argv in (
            ["git", "-C", a, "push"],
            ["git", "-C", a, "commit", "-m", "x"],
            ["git", "-C", a, "checkout", "main"],
            ["git", "-C", a, "fetch"],
            ["git", "-C", a, "-c", "core.pager=touch x", "log"],
            ["git", "-C", a, "log", "-c"],
            ["git", "-C", a, "log", "--output=x"],
            ["git", "-C", a, "diff", "--no-index", "/etc/passwd", "x"],
            ["git", "-C", a, "blame", "--contents", "/etc/passwd", "x"],
            ["git", "-C", a, "grep", "-Otouch x", "-e", "a"],
            ["git", "-C", a, "grep", "--open-files-in-pager=touch x", "-e", "a"],
            ["git", "-C", a, "log", "--ext-diff"],
            ["git", "-C", a, "log", "--textconv"],
            ["git", "-C", a, "log", "--exec-path=/tmp"],
            ["git", "-C", a, "log", "--git-dir=/tmp"],
            ["git", "-C", a, "log", "--work-tree=/tmp"],
            ["git", "-C", a, "grep", "-e", "-Otouch"],
            ["git", "-C", a, "log", "--end-of-options", "--output=x"],
            ["git", "-C", a, "log", "--grep=-x"],
            # git expands an unambiguous abbreviation of a long option.
            ["git", "-C", a, "grep", "--open-files=touch x", "-e", "a"],
            ["git", "-C", a, "grep", "--open=touch x", "-e", "a"],
            ["git", "-C", a, "log", "--outp=x"],
            ["git", "-C", a, "log", "--ext-d"],
            ["git", "-C", a, "log", "--textc"],
            ["git", "-C", a, "log", "--exec-p=/tmp"],
            ["git", "-C", a, "log", "--git-d=/tmp"],
            ["git", "-C", a, "log", "--work-t=/tmp"],
            ["git", "-C", a, "log", "--config-e=x=y"],
            ["git", "-C", a, "grep", "--no-ind", "-e", "a"],
            ["git", "-C", a, "blame", "--cont", "/etc/passwd", "x"],
            # A bundle of short options holding -O.
            ["git", "-C", a, "grep", "-nOtouch x", "-e", "a"],
            ["git", "-C", a, "grep", "-iO", "-e", "a"],
            # Subcommands no builder uses.
            ["git", "-C", a, "diff", "HEAD"],
            ["git", "-C", a, "ls-tree", "HEAD"],
            ["git", "-C", a, "for-each-ref"],
            ["git", "-C", "/", "log"],
            ["git", "-C", os.path.dirname(a), "log"],
            ["gh", "issue", "list"],
            ["gh", "pr", "view", "1"],
            ["sh", "-c", "touch x"],
            ["git", "log"],
        ):
            self.assert_refused(argv)
        self.assertFalse(os.path.exists(os.path.join(self.fx.alpha, "x")))

    def test_model_values_refused_through_tools(self):
        e = self.fx.evidence()
        marker = os.path.join(self.fx.base, "pwned")
        before = len(rx.STARTED)
        for name, args in (
            ("search_files", {"pattern": f"-Otouch {marker}"}),
            ("search_files", {"pattern": f"--open-files-in-pager=touch {marker}"}),
            ("search_changes", {"pattern": f"--output={marker}"}),
            ("change_text", {"repo": "alpha", "ref": f"--output={marker}"}),
            ("change_text", {"repo": "alpha", "ref": "-Otouch"}),
            ("change_diff", {"repo": "alpha", "ref": "--no-index"}),
            ("change_diff", {"repo": "alpha", "ref": self.fx.frob, "path": "--contents"}),
            ("read_file", {"repo": "alpha", "path": "../beta/beta.txt"}),
            ("read_file", {"repo": "alpha", "path": "/etc/passwd"}),
            ("read_file", {"repo": "alpha", "path": "-x"}),
            ("read_file", {"repo": "nowhere", "path": "README"}),
        ):
            out = tl.call(e, name, args)
            self.assertTrue(out.startswith("error:"), (name, args, out))
        self.assertEqual(len(rx.STARTED), before, "nothing started for a refused value")
        self.assertIn("error:", tl.call(e, "change_text", {"repo": "alpha", "ref": "nosuchref"}))
        self.assertFalse(os.path.exists(marker))

    def test_tool_table_has_no_write(self):
        self.assertEqual(
            tl.NAMES, {"search_changes", "change_text", "change_diff", "search_files", "read_file"}
        )
        self.assertNotIn("gh", {a[0] for a in rx.STARTED})

    def test_argv_forms(self):
        """F4: how each git command is built."""
        a, s = self.fx.alpha, self.fx.sha["alpha"]
        self.assertEqual(
            rx.argv_show_blob(a, s, "docs/roadmap.md"),
            ["git", "-C", a, "show", "--no-show-signature", "--no-color", "--no-ext-diff",
             "--no-textconv", "--end-of-options", s + ":docs/roadmap.md"],
        )  # fmt: skip
        g = rx.argv_grep(a, s, "frob")
        self.assertEqual(g[g.index("-e") + 1], "frob")
        # git 2.43's grep refuses --end-of-options after -e (issue 731):
        # the resolved sha comes bare, then -- with no pathspec after it.
        self.assertNotIn("--end-of-options", g)
        self.assertEqual(g[-2:], [s, "--"])
        self.assertTrue(all(x.startswith("-") for x in g[4 : g.index("-e")]), "options first")
        log = rx.argv_log(a, s, 40, since="2020-01-01T00:00:00Z", pattern="frob")
        self.assertIn("--grep=frob", log)
        self.assertNotIn("-e", log)
        self.assertEqual(log[-2:], ["--end-of-options", s])
        self.assertTrue(all(x.startswith("-") for x in log[4:-2]), "options before the ref")
        self.assertIn("--no-ext-diff", log)
        d = rx.argv_show_diff(a, s, "frob.txt")
        self.assertEqual(d[-4:], ["--end-of-options", s, "--", "frob.txt"])
        self.assertIn("--no-textconv", d)
        r = rx.argv_resolve_commit(a, "main~1")
        self.assertEqual(r[-2:], ["--end-of-options", "main~1^{commit}"])
        self.assertEqual(rx.argv_is_reachable(a, s, s)[-3:], ["--end-of-options", s, "^" + s])
        self.assertEqual(rx.argv_object_type(a, s, "x")[-2:], ["--end-of-options", s + ":x"])
        b = rx.argv_blame(a, s, "docs/roadmap.md")
        self.assertEqual(b[-3:], [s, "--", "docs/roadmap.md"])
        with self.assertRaises(rx.Refused):
            rx.argv_show_blob(a, "main", "x")
        with self.assertRaises(rx.Refused):
            rx.argv_log(a, s, 1, since="--all")
        # Each form runs against the fixture.
        self.fx.evidence()
        for argv in (
            rx.argv_show_blob(a, s, "frob.txt"),
            g,
            rx.argv_log(a, s, 40, pattern="frob"),
            rx.argv_show_diff(a, self.fx.frob, "frob.txt"),
            r,
            b,
            rx.argv_count_since(a, s, "2020-01-01T00:00:00Z"),
            rx.argv_show_commit(a, s),
            rx.argv_newest_time(a, s),
        ):
            res = rx.run(argv)
            self.assertEqual(res.rc, 0, (argv, res.err))
            self.assertTrue(res.out.strip(), argv)

    def test_timeout_and_output_cut(self):
        stub = os.path.join(self.fx.base, "slowbin")
        write(os.path.join(stub, "git"), "#!/bin/sh\nyes frobnicator\n")
        os.chmod(os.path.join(stub, "git"), 0o755)
        self.fx.evidence()
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        try:
            res = rx.run(["git", "-C", self.fx.alpha, "log"], timeout=5)
            self.assertTrue(res.cut)
            self.assertEqual(len(res.out), rx.OUTPUT_LIMIT)
            write(os.path.join(stub, "git"), "#!/bin/sh\nsleep 30\n")
            t0 = time.monotonic()
            res = rx.run(["git", "-C", self.fx.alpha, "log"], timeout=1)
            self.assertTrue(res.timed_out)
            self.assertLess(time.monotonic() - t0, 5)
            with self.assertRaises(rx.TimeUp):
                rx.run(["git", "-C", self.fx.alpha, "log"], timeout=0)
        finally:
            os.environ["PATH"] = old

    def test_stopped_check_leaves_no_call_running(self):
        """The runner stops a check by its process group (TERM or INT), but
        each git or gh call runs in a session of its own, and the shim's
        `timeout` in a group of its own: the check kills them before it
        exits, with the signal's status, from each entry point (main.py run,
        the shim's readonly_exec.py read, and the shim's gh calls under
        `timeout` in its prepare)."""
        pidfile = os.path.join(self.fx.base, "call.pid")
        stub_text = (
            f"#!/bin/sh\necho $$ > '{pidfile}.tmp'\nmv '{pidfile}.tmp' '{pidfile}'\n"
            "exec sleep 60\n"
        )
        stubs = {}
        for tool in ("git", "gh"):
            stubs[tool] = os.path.join(self.fx.base, "stop-" + tool)
            write(os.path.join(stubs[tool], tool), stub_text)
            os.chmod(os.path.join(stubs[tool], tool), 0o755)
        write(os.path.join(self.fx.work, "repos.tsv"), f"alpha\t{self.fx.alpha}\tmain\n")
        git(self.fx.alpha, "remote", "add", "origin", "https://github.com/synth/alpha.git")
        write(os.path.join(self.fx.base, "repos"), f"alpha:{self.fx.alpha}\n")
        environ = dict(
            os.environ,
            BG_OUT=self.fx.out,
            BG_STATE=self.fx.state,
            BG_MODEL="m1",
            BG_MODEL_URL="http://127.0.0.1:9",
            BG_ROOT_NAME="alpha",
            BG_ROOT_PATH=self.fx.alpha,
            BG_REPOS=os.path.join(self.fx.base, "repos"),
            BG_WORKSPACE=ROOT,
        )
        entries = {
            "main.py run": (["python3", "-I", "-B", os.path.join(LIB, "main.py"), "run"], "git"),
            "readonly_exec.py resolve": (
                [
                    "python3",
                    "-I",
                    "-B",
                    os.path.join(LIB, "readonly_exec.py"),
                    "resolve",
                    self.fx.alpha,
                    "main",
                ],
                "git",
            ),
            "shim prepare": (
                [os.path.join(ROOT, ".agent", "background_checks", "done_not_closed"), "run"],
                "gh",
            ),
        }

        def gone(pid):
            try:
                with open(f"/proc/{pid}/stat", encoding="utf-8") as f:
                    return f.read().rsplit(")", 1)[1].split()[0] == "Z"
            except OSError:
                return True

        for name, (argv, tool) in entries.items():
            environ["PATH"] = stubs[tool] + os.pathsep + os.environ["PATH"]
            for sig in (signal.SIGTERM, signal.SIGINT):
                with self.subTest(entry=name, signal=int(sig)):
                    if os.path.exists(pidfile):
                        os.unlink(pidfile)
                    proc = subprocess.Popen(  # pylint: disable=consider-using-with
                        argv,
                        env=environ,
                        stdin=subprocess.DEVNULL,
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        start_new_session=True,
                    )
                    pid = None
                    try:
                        end = time.monotonic() + 20
                        while not os.path.exists(pidfile) and time.monotonic() < end:
                            time.sleep(0.05)
                        with open(pidfile, encoding="utf-8") as f:
                            pid = int(f.read())
                        os.killpg(proc.pid, sig)
                        rc = proc.wait(timeout=20)
                        end = time.monotonic() + 5
                        while not gone(pid) and time.monotonic() < end:
                            time.sleep(0.05)
                        self.assertTrue(gone(pid), f"{tool} call {pid} left running")
                        self.assertEqual(rc, -sig)
                    finally:
                        for group in (proc.pid, pid):
                            try:
                                if group:
                                    os.killpg(group, signal.SIGKILL)
                            except OSError:
                                pass
                        proc.wait()


# ---- the loop ----


class LoopTest(Base):
    def judge(self, chat, **kw):
        j = jd.Judge("http://x", "m1", self.fx.evidence(), chat=chat, **kw)
        return j

    def item(self, text="Add the frobnicator export", since=OLD):
        return it.issue_item("synth/alpha", issue(5, "Frob", text, created=since))

    def test_tool_round_then_verdict_over_http(self):
        cite = [{"repo": "alpha", "kind": "commit", "ref": self.fx.frob[:9], "note": "adds it"}]
        srv = FakeChatServer(
            [
                tool_call("search_changes", {"pattern": "frobnicator"}),
                say("enough"),
                verdict("done", "it is there", cite),
            ]
        ).start()
        self.addCleanup(srv.stop)
        j = jd.Judge(srv.url, "m1", self.fx.evidence())
        out = j.judge(self.item(), "prompt")
        self.assertEqual(out["verdict"], "done")
        self.assertEqual(
            out["cited"], [{"repo": "alpha", "ref": self.fx.frob[:12], "note": "adds it"}]
        )
        self.assertEqual(len(srv.requests), 3)
        self.assertIn("tools", srv.requests[0])
        tool_msg = srv.requests[1]["messages"][-1]
        self.assertEqual(tool_msg["role"], "tool")
        self.assertIn(self.fx.frob[:12], tool_msg["content"])
        self.assertNotIn("tools", srv.requests[2])
        self.assertEqual(srv.requests[2]["format"], jd.VERDICT_SCHEMA)
        self.assertEqual(srv.requests[0]["options"]["num_ctx"], 32768)
        self.assertEqual(srv.requests[0]["model"], "m1")

    def test_round_bound(self):
        def always_a_tool(messages, schema):
            if schema is None:
                return tool_call("search_files", {"pattern": "x"})
            return verdict("not done")

        chat = FakeChat(oracle=always_a_tool)
        out = self.judge(chat).judge(self.item(), "p")
        self.assertEqual(out["rounds"], jd.MAX_ROUNDS)
        self.assertEqual(out["verdict"], "not done")
        self.assertEqual(len(chat.calls), jd.MAX_ROUNDS + 1)
        self.assertIsNone(chat.calls[-1]["tools"], "tools withheld for the verdict")

    def test_call_bound_and_string_arguments(self):
        many = {
            "message": {
                "role": "assistant",
                "tool_calls": [
                    {"function": {"name": "search_files", "arguments": '{"pattern": "frob"}'}}
                ]
                * 35,
            },
            "prompt_eval_count": 5,
        }
        chat = FakeChat([many, verdict("not done")])
        out = self.judge(chat).judge(self.item(), "p")
        self.assertEqual(out["calls"], jd.MAX_CALLS)
        msgs = chat.calls[-1]["messages"]
        tool_msgs = [m for m in msgs if m["role"] == "tool"]
        self.assertEqual(len(tool_msgs), 35)
        self.assertIn("alpha:frob.txt", tool_msgs[0]["content"], "a string argument is parsed")
        self.assertIn("limit is reached", tool_msgs[-1]["content"])

    def test_size_and_total_bounds(self):
        big = "x" * 9000

        class Big(ev.GitEvidence):
            def search_files(self, pattern, repo=None):
                return big

        e = Big(mn.load_repos(self.fx.work))
        chat = FakeChat(
            [tool_call("search_files", {"pattern": "a"})] * 9 + [say("ok"), verdict("not done")]
        )
        out = jd.Judge("u", "m1", e, chat=chat).judge(self.item(), "p")
        sizes = [len(m["content"]) for m in chat.calls[-1]["messages"] if m["role"] == "tool"]
        self.assertTrue(all(s <= jd.RESULT_CHARS for s in sizes))
        self.assertLessEqual(sum(sizes), jd.TOTAL_CHARS)
        two = tool_call("search_files", {"pattern": "a"})
        two["message"]["tool_calls"] *= 2
        chat = FakeChat([two] * 10 + [verdict("not done")])
        out = jd.Judge("u", "m1", e, chat=chat).judge(self.item(), "p")
        self.assertTrue(out["budget_spent"])
        self.assertEqual(out["rounds"], jd.TOTAL_CHARS // (2 * jd.RESULT_CHARS))

    def test_time_bound(self):
        now = [0.0]
        chat = FakeChat(
            [
                lambda m: (
                    now.__setitem__(0, now[0] + 100),
                    tool_call("search_files", {"pattern": "a"}),
                )[1]
            ]
            * 5
            + [verdict("not done")]
        )
        out = self.judge(chat, clock=lambda: now[0]).judge(self.item(), "p")
        self.assertEqual(out["rounds"], 2, "the wall bound is tested before each request")
        tool_msgs = [m for m in chat.calls[-1]["messages"] if m["role"] == "tool"]
        self.assertIn("limit is reached", tool_msgs[-1]["content"], "and before each tool call")

    def test_context_full_is_unjudged(self):
        full = say("x")
        full["prompt_eval_count"] = md.NUM_CTX
        out = self.judge(FakeChat([full])).judge(self.item(), "p")
        self.assertEqual(out["status"], "context_full")

    def test_prompt_size_bounded_before_sending(self):
        """Suggestion: the server's prompt count can miss an overflow (it
        drops old messages and counts only uncached tokens), so a prompt
        larger than the client-side bound is context_full unsent."""
        chat = FakeChat([say("never")])
        out = self.judge(chat).judge(self.item(), "x" * (jd.PROMPT_CHARS + 1))
        self.assertEqual(out["status"], "context_full")
        self.assertEqual(chat.calls, [], "nothing sent")
        self.assertLess(
            jd.PROMPT_CHARS, md.NUM_CTX * 4, "the bound sits below what num_ctx can hold"
        )
        # The largest prompt the loop builds fits: instructions, a whole
        # item, every tool result the budget allows.
        item = self.item(text="y" * it.TEXT_CHARS)
        prompt = jd.build_prompt(item, ["- alpha: 4 changes"], "h" * 500)
        msgs = [{"role": "user", "content": prompt}]
        msgs += [{"role": "tool", "tool_name": "read_file", "content": "z" * jd.TOTAL_CHARS}]
        self.assertLessEqual(jd.prompt_size(msgs, tl.SPECS, jd.VERDICT_SCHEMA), jd.PROMPT_CHARS)

    def test_bad_url_is_a_transport_error(self):
        """Suggestion: a bad port (or no host) in BG_MODEL_URL is a transport
        error with a clear reason, never a traceback."""
        msgs = [{"role": "user", "content": "x"}]
        for url in ("http://127.0.0.1:99999", "http://127.0.0.1:port", "http://:80", "ftp://x"):
            with self.assertRaises(md.TransportError, msg=url) as ctx:
                md.chat(url, "m1", msgs, timeout=1)
            self.assertIn(url, str(ctx.exception))
        out = jd.Judge("http://127.0.0.1:port", "m1", self.fx.evidence()).judge(self.item(), "p")
        self.assertEqual(out["status"], "transport")

    def test_request_that_hangs_is_cut(self):
        srv = FakeChatServer(
            [{"sleep": 5, "message": {"role": "assistant", "content": "late"}}]
        ).start()
        self.addCleanup(srv.stop)
        t0 = time.monotonic()
        with self.assertRaises(md.TransportError):
            md.chat(srv.url, "m1", [{"role": "user", "content": "x"}], timeout=1)
        self.assertLess(time.monotonic() - t0, 3)
        j = jd.Judge(srv.url, "m1", self.fx.evidence())
        j.request_timeout = 1
        srv.script = [{"sleep": 3, "message": {"role": "assistant", "content": "late"}}]
        self.assertEqual(j.judge(self.item(), "p")["status"], "transport")

    def test_unknown_tool_and_bad_arguments(self):
        chat = FakeChat(
            [
                tool_call("delete_everything", {}),
                tool_call("read_file", "not json"),
                tool_call("read_file", ["a"]),
                tool_call("read_file", {"repo": "alpha"}),
                say("done"),
                verdict("not done"),
            ]
        )
        out = self.judge(chat).judge(self.item(), "p")
        self.assertEqual(out["status"], "judged")
        tool_msgs = [m["content"] for m in chat.calls[-1]["messages"] if m["role"] == "tool"]
        self.assertIn("no such tool", tool_msgs[0])
        self.assertIn("not JSON", tool_msgs[1])
        self.assertIn("must be an object", tool_msgs[2])
        self.assertIn("missing argument", tool_msgs[3])

    def test_odd_shapes_never_raise(self):
        """Must-fix 3: shapes the model or server may send are handled where
        they arrive: a tool name that is not a string, a start of Infinity, a
        verdict content that is neither text nor an object, a prompt count
        that is not a number."""
        e = self.fx.evidence()
        for name in (["search_files"], {"a": 1}, 7, None):
            self.assertIn("no such tool", tl.call(e, name, {"pattern": "x"}))
        for start in (float("inf"), float("-inf"), float("nan"), 1e300, "1e999", [1], 10**30):
            out = tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt", "start": start})
            self.assertIsInstance(out, str, start)
            self.assertNotIn("Traceback", out)
        self.assertIn("1: frob", tl.call(e, "read_file", {"repo": "alpha", "path": "frob.txt"}))
        for content in ([1, 2], 5, True, None):
            with self.assertRaises(jd.Malformed, msg=repr(content)):
                jd.parse_verdict(content)
        odd = say("enough")
        odd["prompt_eval_count"] = "lots"
        out = self.judge(FakeChat([odd, verdict("not done")])).judge(self.item(), "p")
        self.assertEqual(out["status"], "judged")
        odd = tool_call(["search_files"], {"pattern": "x"})
        out = self.judge(FakeChat([odd, say("ok"), verdict("not done")])).judge(self.item(), "p")
        self.assertEqual(out["status"], "judged")

    def test_malformed_then_good_and_twice(self):
        chat = FakeChat([say("ok"), say("not json"), verdict("not done")])
        out = self.judge(chat).judge(self.item(), "p")
        self.assertEqual(out["verdict"], "not done")
        self.assertIn("not usable (not JSON", chat.calls[-1]["messages"][-1]["content"])
        chat = FakeChat(
            [say("ok"), say('{"verdict": "maybe", "evidence": "", "cited": []}'), say("{}")]
        )
        out = self.judge(chat).judge(self.item(), "p")
        self.assertEqual(out["status"], "malformed")

    def test_citations_dropped_and_uncited(self):
        cited = [
            {"repo": "alpha", "kind": "commit", "ref": "1234567", "note": "made up pull request"},
            {"repo": "alpha", "kind": "pull_request", "ref": "#5", "note": "bad kind"},
            "not an object",
            {"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "the file"},
        ]
        out = self.judge(
            FakeChat([look_at(cited[3:]), say("ok"), verdict("done", "x", cited)])
        ).judge(self.item(), "p")
        self.assertEqual(out["verdict"], "done")
        self.assertEqual(out["cited"], [{"repo": "alpha", "ref": "frob.txt", "note": "the file"}])
        out = self.judge(FakeChat([say("ok"), verdict("partly done", "x", cited[:2])])).judge(
            self.item(), "p"
        )
        self.assertEqual(out["verdict"], "uncited")
        self.assertEqual(out["model_verdict"], "partly done")

    def test_citation_counts_only_when_shown_to_this_item(self):
        """Suggestion (round 2): a citation counts only when this item's own
        tool results showed it (and it is a change since the item). A newer
        commit or file the model never saw is dropped; one only in the cut
        part of a result was not shown; an earlier item's results do not
        count for the next."""
        git(self.fx.alpha, "checkout", "-q", "main")
        write(os.path.join(self.fx.alpha, "other.txt"), "other work\n")
        git(self.fx.alpha, "add", "-A")
        git(self.fx.alpha, "commit", "-q", "-m", "other work")
        other = git(self.fx.alpha, "rev-parse", "HEAD")
        cited = [
            {"repo": "alpha", "kind": "commit", "ref": self.fx.frob[:12], "note": "seen"},
            {"repo": "alpha", "kind": "commit", "ref": other[:12], "note": "never seen"},
            {"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "seen"},
            {"repo": "alpha", "kind": "file", "ref": "other.txt", "note": "never seen"},
        ]
        j = self.judge(
            FakeChat(
                [
                    tool_call("search_changes", {"pattern": "frobnicator"}),
                    tool_call("search_files", {"pattern": "frobnicator export"}),
                    say("ok"),
                    verdict("done", "x", cited),
                ]
            )
        )
        out = j.judge(self.item(), "p")
        self.assertEqual(
            [c["ref"] for c in out["cited"]], [self.fx.frob[:12], "frob.txt"], out["cited"]
        )
        # The next item cites the same, having looked at nothing.
        j.chat = FakeChat([say("ok"), verdict("done", "x", cited)])
        out = j.judge(self.item(), "p")
        self.assertEqual(out["verdict"], "uncited")
        # A result cut before the line naming the commit did not show it.
        seen = set()
        e = j.evidence
        e.shown = [("alpha", "commit", other, f"alpha {other[:12]}")]
        jd._note_shown(e, "alpha 0000 other\n" + jd.CUT_MARK, seen)  # pylint: disable=W0212
        self.assertEqual(seen, set())
        jd._note_shown(e, f"alpha {other[:12]} 2026 other", seen)  # pylint: disable=W0212
        self.assertEqual(seen, {("alpha", "commit", other[:12])})

    def test_files_cited_from_a_diff_with_spaced_and_quoted_names(self):
        """Suggestion (pre-push review at b37065b): git writes a path with a
        space in a diff header as `+++ b/a b.txt<TAB>`, and a path with a
        `"` or `\\` quoted, as `+++ "b/q\\"u.txt"`. Each is recorded as the
        path itself, so a file seen only through change_diff can be cited."""
        a = self.fx.alpha
        git(a, "checkout", "-q", "main")
        write(os.path.join(a, "a b.txt"), "spaced\n")
        write(os.path.join(a, 'q"u.txt'), "quoted\n")
        write(os.path.join(a, "b\\s.txt"), "backslash\n")
        # Quoted and holding a space: git ends the header `"<TAB>`.
        write(os.path.join(a, 'sp "q.txt'), "both\n")
        git(a, "add", "-A")
        git(a, "commit", "-q", "-m", "spaced and quoted names")
        sha = git(a, "rev-parse", "HEAD")
        cited = [
            {"repo": "alpha", "kind": "file", "ref": n, "note": "seen in the diff"}
            for n in ("a b.txt", 'q"u.txt', "b\\s.txt", 'sp "q.txt')
        ]
        j = self.judge(
            FakeChat(
                [
                    tool_call("change_diff", {"repo": "alpha", "ref": sha}),
                    say("ok"),
                    verdict("done", "x", cited),
                ]
            )
        )
        out = j.judge(self.item(), "p")
        self.assertEqual(
            sorted(c["ref"] for c in out["cited"]),
            ["a b.txt", "b\\s.txt", 'q"u.txt', 'sp "q.txt'],
            out,
        )

    def test_diff_header_paths(self):
        """The `+++` side of a diff header, plain, tab-ended or quoted; the
        `---` side and /dev/null name no file at the default ref."""
        p = ev._diff_new_path  # pylint: disable=protected-access
        self.assertEqual(p("+++ b/x.txt"), "x.txt")
        self.assertEqual(p("+++ b/a b.txt\t"), "a b.txt")
        self.assertEqual(p('+++ "b/q\\"u.txt"'), 'q"u.txt')
        self.assertEqual(p('+++ "b/b\\\\s.txt"'), "b\\s.txt")
        self.assertEqual(p('+++ "b/t\\tb.txt"'), "t\tb.txt")
        self.assertEqual(p('+++ "b/\\303\\251.txt"'), "é.txt")
        # Quoted and holding a space (real git output): `"<TAB>` at the end.
        self.assertEqual(p('+++ "b/sp \\"q.txt"\t'), 'sp "q.txt')
        self.assertIsNone(p("+++ /dev/null"))
        self.assertIsNone(p("--- a/x.txt"))
        self.assertIsNone(p('+++ "b/unterminated'))

    def test_added_line_like_a_header_names_no_file(self):
        """Suggestion (PR review at 6564950): an added content line `++ b/X`
        prints as `+++ b/X`; a `+++` line counts only right after the `---`
        line of a `diff --git` header, so it names no file."""
        a = self.fx.alpha
        git(a, "checkout", "-q", "main")
        write(os.path.join(a, "m.txt"), "m\n")
        git(a, "add", "-A")
        git(a, "commit", "-q", "-m", "m")
        write(os.path.join(a, "n.txt"), '++ b/m.txt\n++ "b/m.txt"\n')
        git(a, "add", "-A")
        git(a, "commit", "-q", "-m", "n")
        sha = git(a, "rev-parse", "HEAD")
        cited = [{"repo": "alpha", "kind": "file", "ref": "m.txt", "note": "a content line"}]
        j = self.judge(
            FakeChat(
                [
                    tool_call("change_diff", {"repo": "alpha", "ref": sha}),
                    say("ok"),
                    verdict("done", "x", cited),
                ]
            )
        )
        self.assertEqual(j.judge(self.item(), "p")["verdict"], "uncited")
        text = "\n".join(
            [
                "diff --git a/n.txt b/n.txt",
                "new file mode 100644",
                "--- /dev/null",
                "+++ b/n.txt",
                "@@ -0,0 +1,2 @@",
                "++ b/m.txt",
                '++ "b/m.txt"',
                "diff --git a/o.txt b/o.txt",
                "index 1..2 100644",
                "--- a/o.txt",
                "+++ b/o.txt",
                "@@ -1 +1 @@",
                "--- a/p.txt",
                "++ b/p.txt",
            ]
        )
        self.assertEqual(
            [n for n, _ in ev.diff_new_paths(text)], ["n.txt", "o.txt"], "only header lines"
        )

    def test_at_most_max_cites_checked(self):
        cited = [
            {"repo": "alpha", "kind": "file", "ref": f"nope{n}", "note": "n"} for n in range(20)
        ]
        cited.append({"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "late"})
        j = self.judge(FakeChat([say("ok"), verdict("done", "x", cited)]))
        rx.STARTED.clear()
        out = j.judge(self.item(), "p")
        self.assertEqual(out["verdict"], "uncited", "the 21st citation is never checked")
        self.assertLessEqual(len(rx.STARTED), jd.MAX_CITES)

    def test_slow_tool_ends_in_time(self):
        """F1: a slow git call is capped at the item's remaining time; the
        item ends in time and the run exits 0 with its findings."""
        stub = os.path.join(self.fx.base, "slowgit")
        real = shutil.which("git")
        write(
            os.path.join(stub, "git"),
            f'#!/bin/sh\nif [ "$4" = grep ]; then sleep 60; fi\nexec {real} "$@"\n',
        )
        os.chmod(os.path.join(stub, "git"), 0o755)
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        self.addCleanup(os.environ.__setitem__, "PATH", old)
        cite = [{"repo": "alpha", "kind": "commit", "ref": self.fx.frob, "note": "adds it"}]
        slow_first = [tool_call("search_files", {"pattern": "(a*)*b"})]

        def answer(messages, schema):
            if schema is None:
                if "SLOW" in messages[0]["content"] or looked(messages):
                    return say("enough")
                return look_at(cite)
            if "SLOW" in messages[0]["content"]:
                return verdict("not done")
            return verdict("done", "the frobnicator export is there", cite)

        chat = FakeChat(slow_first, oracle=answer)
        reader = ListReader([issue(1, "SLOW item", "SLOW"), issue(2, "Frob", "frobnicator export")])
        t0 = time.monotonic()
        rc, findings, counts, _ = self.run_check(reader, chat, wall=2)
        took = time.monotonic() - t0
        self.assertEqual(rc, 0)
        self.assertLess(took, 15, f"the slow tool was cut at the item's wall (took {took:.1f}s)")
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#2"])
        self.assertEqual(counts["judged"], 2)
        slow_msgs = [m["content"] for m in chat.calls[1]["messages"] if m["role"] == "tool"]
        self.assertTrue(
            any(
                "ran out of time" in c or "no time left" in c or "limit is reached" in c
                for c in slow_msgs
            ),
            slow_msgs,
        )

    def test_worst_case_numbers(self):
        self.assertEqual(jd.ITEM_WORST, 20 + 180 + 120 + 2 * 120 + 30)
        self.assertEqual(jd.MARGIN, jd.ITEM_WORST + 30)
        self.assertEqual(mn.MARGIN, jd.MARGIN)


# ---- runs, state and mark-wrong ----


class RunTest(Base):
    def reader(self, issues=None, fail=False, limit=1000):
        return ListReader(issues, fail, limit)

    def test_skip_reasons(self):
        rc, *_ = self.run_check(self.reader(), FakeChat(), model="")
        self.assertEqual((rc, self.reason()), (75, "no model set"))
        self.fx.write_work("repos.tsv", "")
        rc, *_ = self.run_check(self.reader(), FakeChat())
        self.assertEqual((rc, self.reason()), (75, "no repo list"))
        self.fx.write_repos()
        rc, *_ = self.run_check(self.reader(), FakeChat())
        self.assertEqual((rc, self.reason()), (75, "no items"))
        self.fx.write_work("slugs.tsv", "")
        rc, *_ = self.run_check(self.reader([issue(1, "x")]), FakeChat())
        self.assertEqual((rc, self.reason()), (75, "no issue list"))

    def test_repo_owned_by_another_user(self):
        """Suggestion: with no global config, git's safe.directory entries
        are not read, so git refuses a repo another user owns; the result
        says so, naming the repo, and the config isolation stays. A stub
        git stands in for the ownership check (no second user needed)."""
        stub = os.path.join(self.fx.base, "dubious")
        real = shutil.which("git")
        write(
            os.path.join(stub, "git"),
            f'#!/bin/sh\nif [ "$3" = "{self.fx.beta}" ]; then\n'
            f"  echo \"fatal: detected dubious ownership in repository at '$3'\" >&2\n"
            f'  exit 128\nfi\nexec {real} "$@"\n',
        )
        os.chmod(os.path.join(stub, "git"), 0o755)
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        self.addCleanup(os.environ.__setitem__, "PATH", old)
        rc, _, counts, _ = self.run_check(
            self.reader([issue(1, "x")]), FakeChat(oracle=oracle_for({}))
        )
        self.assertEqual(rc, 0)
        self.assertEqual(counts["repos_not_searched"], 1)
        self.fx.write_work("repos.tsv", f"beta\t{self.fx.beta}\tmain\tsynth/beta\n")
        rc, *_ = self.run_check(self.reader([issue(1, "x")]), FakeChat(oracle=oracle_for({})))
        self.assertEqual(rc, 75)
        reason = self.reason()
        self.assertIn("no repo searchable", reason)
        self.assertIn("beta", reason)
        self.assertIn("owned by another user", reason)
        self.assertIn("safe.directory", reason)
        self.assertEqual(rx.env()["GIT_CONFIG_GLOBAL"], "/dev/null", "isolation unchanged")

    def test_duplicate_repo_name_keeps_the_roadmap(self):
        """Must-fix (round 15): with a second repos.tsv entry of the
        roadmap repo's name listed after it, the evidence kept the second
        (keyed by name) and read_items dropped every roadmap item with no
        line and no count. The second entry is dropped and counted; the
        roadmap items are all read."""
        self.with_roadmap()
        self.fx.write_work(
            "roadmap_repo.tsv",
            f"alpha\tdocs/roadmap.md\t{self.fx.sha['alpha']}\t{self.fx.alpha}\n",
        )
        _, _, counts, _ = self.run_check(ListReader([]), FakeChat(oracle=oracle_for({})))
        before = counts["items_read"]
        self.assertGreaterEqual(before, 6, counts)
        other = make_repo(self.fx.base, "alpha2", [("x", {"x.txt": "x\n"})], branch_work=False)
        self.fx.write_repos(f"alpha\t{other}\tmain\t\n")
        _, _, counts, _ = self.run_check(ListReader([]), FakeChat(oracle=oracle_for({})))
        self.assertEqual(counts["items_read"], before, "every roadmap item is still read")
        self.assertEqual(counts["repos_not_searched"], 1)

    def test_listing_bounded_by_the_deadline(self):
        """Suggestion: the issue lists, the roadmap's blame and the newest
        change lookups run before any item and are bounded by BG_DEADLINE
        (less the time to write the files), not only by their own caps."""
        stub = os.path.join(self.fx.base, "slowlist")
        real = shutil.which("git")
        write(
            os.path.join(stub, "git"),
            '#!/bin/sh\ncase "$4 $*" in\n  blame*|*%ct*) sleep 60 ;;\nesac\n' f'exec {real} "$@"\n',
        )
        os.chmod(os.path.join(stub, "git"), 0o755)
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        self.addCleanup(os.environ.__setitem__, "PATH", old)
        # The issue list's own limit is cut to the time left.
        reader = ListReader([issue(1, "x")])
        self.run_check(reader, FakeChat(), deadline=time.time() + jd.WRITE_SLACK + 3)
        self.assertEqual(len(reader.timeouts), 1)
        self.assertTrue(0 < reader.timeouts[0] <= 3, reader.timeouts)
        # A slow blame and slow newest-change lookups end by the deadline.
        self.with_roadmap()
        t0 = time.monotonic()
        rc, _, counts, _ = self.run_check(
            ListReader([issue(1, "x")]), FakeChat(), deadline=time.time() + jd.WRITE_SLACK + 3
        )
        took = time.monotonic() - t0
        self.assertEqual(rc, 0)
        self.assertLess(took, 12, f"the slow listing was cut at the deadline (took {took:.1f}s)")
        self.assertEqual(counts["not_judged_time"], counts["items_read"], counts)
        # With less than the write slack left, no list is started.
        reader = ListReader([issue(1, "x")])
        self.run_check(reader, FakeChat(), deadline=time.time() + jd.WRITE_SLACK - 5)
        self.assertEqual(reader.asked, [])

    def test_repo_loading_bounded_by_the_deadline(self):
        """Suggestion (round 14): load_repos' ref resolutions and
        partial-clone checks ran with the 60 s per-call cap, not
        BG_DEADLINE. Each is capped at the time left (less the time to
        write the files); with none left the repos are dropped, saying so."""
        stub = os.path.join(self.fx.base, "slowrev")
        real = shutil.which("git")
        write(
            os.path.join(stub, "git"),
            '#!/bin/sh\ncase "$*" in\n  *rev-parse*) sleep 60 ;;\nesac\n' f'exec {real} "$@"\n',
        )
        os.chmod(os.path.join(stub, "git"), 0o755)
        old = os.environ["PATH"]
        os.environ["PATH"] = stub + os.pathsep + old
        self.addCleanup(os.environ.__setitem__, "PATH", old)
        t0 = time.monotonic()
        rc, *_ = self.run_check(
            ListReader([issue(1, "x")]), FakeChat(), deadline=time.time() + jd.WRITE_SLACK + 3
        )
        took = time.monotonic() - t0
        self.assertEqual(rc, 75)
        self.assertLess(took, 12, f"the slow resolutions were cut at the deadline ({took:.1f}s)")
        self.assertIn("no repo searchable", self.reason())
        # A resolution cut by the time cap says the time ran out, not that
        # the ref does not resolve (round 15).
        self.assertIn("ran out of time resolving default ref main", self.reason())
        self.assertNotIn("does not resolve", self.reason())

    def test_every_list_failed_fails(self):
        rc, findings, *_ = self.run_check(self.reader(fail=True), FakeChat())
        self.assertEqual(rc, 1)
        self.assertIsNone(findings)
        self.with_roadmap()
        rc, *_ = self.run_check(self.reader(fail=True), FakeChat(oracle=oracle_for({})))
        self.assertEqual(rc, 0, "roadmap items carry the run when every list failed")

    def test_bad_ref_dropped_and_state_unreadable(self):
        self.fx.write_repos(f"gamma\t{self.fx.beta}\tnosuchbranch\t\n")
        rc, _, counts, _ = self.run_check(
            self.reader([issue(1, "x")]), FakeChat(oracle=oracle_for({}))
        )
        self.assertEqual(rc, 0)
        self.assertEqual(counts["judged"], 1)
        write(os.path.join(self.fx.state, "items.json"), "{not json")
        rc, *_ = self.run_check(self.reader([issue(1, "x")]), FakeChat(oracle=oracle_for({})))
        self.assertEqual(rc, 1, "a state that does not parse fails the run, never empties it")
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            self.assertEqual(f.read(), "{not json")

    def test_slug_filter(self):
        reader = self.reader([issue(1, "x")])
        self.fx.write_work(
            "slugs.tsv", "synth/alpha\tok\nsynth/beta\tunchecked\nsynth/gamma\tdenied\n"
        )
        _, _, counts, _ = self.run_check(reader, FakeChat(oracle=oracle_for({})))
        self.assertEqual(reader.asked, ["synth/alpha"], "only repos the account can push to")
        self.assertEqual(counts["slug_unchecked"], 1)
        # A lookup the shim skipped for lack of time: left out, and counted.
        self.fx.write_work("slugs.tsv", "synth/alpha\tok\nsynth/beta\tno_time\n")
        reader = self.reader([issue(1, "x")])
        _, _, counts, _ = self.run_check(reader, FakeChat(oracle=oracle_for({})))
        self.assertEqual(reader.asked, ["synth/alpha"])
        self.assertEqual((counts["slug_no_time"], counts["slug_unchecked"]), (1, 0))

    def test_part_merged_hint_and_carried_counts(self):
        self.fx.write_work(
            "carried.txt",
            "carried=incomplete (x)\nstale_row=3\tx\tplanned\t#1 t\t2026-01-01\tCOMPLETED\n"
            "part_merged_issue=#7 Seven\t#5\tThe export stays open.\n",
        )
        chat = FakeChat(oracle=oracle_for({}))
        _, _, counts, _ = self.run_check(self.reader([issue(7, "Seven"), issue(8, "Eight")]), chat)
        first = [c["messages"][0]["content"] for c in chat.calls if c["schema"] is None]
        seven = [p for p in first if "Issue #7" in p][0]
        self.assertIn("The export stays open.", seven)
        self.assertNotIn("stays open", [p for p in first if "Issue #8" in p][0])
        self.assertEqual(counts["carried_incomplete"], 1)
        self.assertEqual(counts["settled_by_script"], 1)
        self.fx.write_work("carried.txt", "carried=unknown (gh failed)\n")
        _, _, counts, _ = self.run_check(self.reader([issue(7, "Seven")]), chat)
        self.assertEqual(counts["carried_unknown"], 1)
        self.assertEqual(counts["carried_no_time"], 0)
        # Skipped or cut by the shim for lack of time: unknown, and counted.
        self.fx.write_work("carried.txt", "carried=no_time (no time left before the deadline)\n")
        _, _, counts, _ = self.run_check(self.reader([issue(7, "Seven")]), chat)
        self.assertEqual((counts["carried_unknown"], counts["carried_no_time"]), (1, 1))

    def test_no_change_since(self):
        chat = FakeChat()
        _, findings, counts, _ = self.run_check(
            self.reader([issue(1, "Future", created=FUTURE)]), chat
        )
        self.assertEqual(counts["no_change_since"], 1)
        self.assertEqual(chat.calls, [])
        self.assertEqual(findings, [])

    def test_three_transport_errors_stop(self):
        chat = FakeChat([md.TransportError("refused")] * 3)
        reader = self.reader([issue(n, f"i{n}") for n in range(1, 6)])
        rc, findings, counts, _ = self.run_check(reader, chat)
        self.assertEqual(rc, 1)
        self.assertEqual(counts["item_errors"], 3)
        self.assertEqual(findings, [])
        self.assertTrue(os.path.exists(os.path.join(self.fx.state, "items.json")))

    def test_item_error_recorded_and_run_goes_on(self):
        """Must-fix 3: an item whose judging raises is an item error with a
        reason; the run goes on to the next item and writes its files, and
        the item is not first the next night. An interrupt is not caught."""
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        good = oracle_for({"FROB": ("done", cite)})

        def answer(messages, schema):
            if "BOOM" in messages[0]["content"]:
                raise RuntimeError("an odd shape")
            return good(messages, schema)

        reader = self.reader([issue(1, "BOOM one"), issue(2, "FROB two"), issue(3, "three")])
        rc, findings, counts, _ = self.run_check(reader, FakeChat(oracle=answer))
        self.assertEqual(rc, 0)
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#2"])
        self.assertEqual(counts["item_errors"], 1)
        self.assertEqual(counts["judged"], 2)
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            rec = json.load(f)["items"]["synth/alpha#1"]
        self.assertIn("RuntimeError: an odd shape", rec["error"])
        self.assertTrue(rec["tried"])
        # The next night #1 is due again, but #4 (never tried) goes first.
        reader.issues = reader.issues + [issue(4, "four")]
        chat = FakeChat(oracle=answer)
        self.run_check(reader, chat, max_items=1)
        self.assertIn("Issue #4", chat.calls[0]["messages"][0]["content"])

        def interrupt(messages, schema):
            raise KeyboardInterrupt

        reader.issues = [issue(5, "five")]
        with self.assertRaises(KeyboardInterrupt):
            self.run_check(reader, FakeChat(oracle=interrupt))

    def test_deadline_near_keeps_findings(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB a"), issue(2, "b"), issue(3, "c")])
        rc, findings, *_ = self.run_check(reader, chat)
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#1"])
        # Edit 1 and add 4: two items due; the deadline is near.
        reader.issues = [
            issue(1, "FROB a", "edited"),
            issue(2, "b"),
            issue(3, "c"),
            issue(4, "FROB d"),
        ]
        n_calls = len(chat.calls)
        rc, findings, counts, _ = self.run_check(reader, chat, deadline=time.time() + mn.MARGIN - 5)
        self.assertEqual(rc, 0)
        self.assertEqual(len(chat.calls), n_calls, "no item starts")
        self.assertEqual(counts["not_judged_time"], 2)
        self.assertEqual(findings, [], "an edited item shows only once judged on its new text")
        self.assertTrue(os.path.exists(os.path.join(self.fx.out, "measure.json")))
        rc, findings, counts, _ = self.run_check(reader, chat, max_items=1)
        self.assertEqual(counts["not_judged_cap"], 1)
        self.assertEqual(counts["judged"], 1)
        judged_first = [c for c in chat.calls[n_calls:] if c["schema"] is None][0]
        self.assertIn("Issue #4", judged_first["messages"][0]["content"], "never tried goes first")

    def test_every_verdict_judged_again_when_a_repo_moves(self):
        """Suggestions (rounds 14 and 15): a standing partly done or done
        was not judged again when a repo moved, so a partly done stayed
        after the rest shipped and a reverted done stayed shown. Every
        verdict is judged again; a re-judgment keeps first_seen and a
        mark wrong on the same text."""
        state = st.State(self.fx.state)
        moved = {"alpha": "b" * 40}
        for n, answer in enumerate(("partly done", "done", "not done", "uncited")):
            item = it.issue_item("synth/alpha", issue(n + 1, answer))
            state.items[item.id] = {
                "fingerprint": item.fingerprint,
                "check_version": jd.CHECK_VERSION,
                "verdict": answer,
                "judged_at": {"alpha": "a" * 40},
            }
            self.assertFalse(state.needs_judging(item, {"alpha": "a" * 40}, jd.CHECK_VERSION))
            self.assertTrue(state.needs_judging(item, moved, jd.CHECK_VERSION), answer)
        item = it.issue_item("synth/alpha", issue(2, "done"))
        rec = state.items[item.id]
        rec.update(shown_first="2026-01-02", wrong_fingerprint=item.fingerprint)
        state.record(item, {"status": "judged", "verdict": "done"}, moved, jd.CHECK_VERSION)
        self.assertEqual(rec["shown_first"], "2026-01-02")
        self.assertTrue(state.is_hidden(rec), "the mark wrong still holds")
        self.assertFalse(state.needs_judging(item, moved, jd.CHECK_VERSION))
        # Marked wrong on its current text: a move does not judge it again
        # (round 16); an edit, which clears the mark's hold, does.
        self.assertFalse(state.needs_judging(item, {"alpha": "c" * 40}, jd.CHECK_VERSION))
        edited = it.issue_item("synth/alpha", issue(2, "done", "edited"))
        self.assertTrue(state.needs_judging(edited, {"alpha": "c" * 40}, jd.CHECK_VERSION))

    def test_standing_verdict_held_while_a_repo_is_missing(self):
        """Suggestion (round 16): with every verdict judged again on a
        move, a repo missing tonight was ignored, so a move elsewhere
        re-judged a shown done without the repo holding its work. A done or
        partly done is held while a repo of its judged_at is dropped
        tonight (listed, not read); a not done is judged again; a changed
        text is judged whatever is dropped."""
        state = st.State(self.fx.state)
        tonight = {"beta": "c" * 40}
        for n, answer in enumerate(("done", "partly done", "not done")):
            item = it.issue_item("synth/alpha", issue(n + 1, answer))
            state.items[item.id] = {
                "fingerprint": item.fingerprint,
                "check_version": jd.CHECK_VERSION,
                "verdict": answer,
                "judged_at": {"alpha": "a" * 40, "beta": "b" * 40},
            }
            self.assertEqual(
                state.needs_judging(item, tonight, jd.CHECK_VERSION, {"alpha"}),
                answer == "not done",
                answer,
            )
            # Must-fix (round 17): a repo no longer listed (removed or
            # renamed) holds nothing; the move of beta judges it again.
            self.assertTrue(state.needs_judging(item, tonight, jd.CHECK_VERSION), answer)
        edited = it.issue_item("synth/alpha", issue(1, "done", "edited"))
        self.assertTrue(state.needs_judging(edited, tonight, jd.CHECK_VERSION, {"alpha"}))

    def test_removed_repo_holds_no_verdict(self):
        """Must-fix (round 17): the hold froze a done for good once a repo
        of its judged_at left the list. A run with the repo removed and
        another repo moved judges the done item again; a run where the
        repo is listed but cannot be read holds it."""
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB")])
        self.run_check(reader, chat)
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "new.txt"), "new\n")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "beta moves")
        # alpha listed but unreadable: held.
        self.fx.write_work(
            "repos.tsv",
            f"alpha\t{self.fx.base}/nowhere\tmain\tsynth/alpha\n"
            f"beta\t{self.fx.beta}\tmain\tsynth/beta\n",
        )
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual((counts["judged"], counts["repos_not_searched"]), (0, 1), counts)
        # alpha no longer listed: judged again.
        self.fx.write_work("repos.tsv", f"beta\t{self.fx.beta}\tmain\tsynth/beta\n")
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual(counts["judged"], 1, counts)

    def test_state_table(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB"), issue(2, "other")])
        _, findings, counts, _ = self.run_check(reader, chat)
        self.assertEqual((counts["judged"], counts["reused"]), (2, 0))
        n = len(chat.calls)
        _, findings, counts, _ = self.run_check(reader, chat)
        self.assertEqual(len(chat.calls), n, "unchanged: no request")
        self.assertEqual((counts["judged"], counts["reused"]), (0, 2))
        self.assertEqual(len(findings), 1)
        reader.issues = [
            issue(1, "FROB", comments=[{"body": "a bot"}]),
            issue(2, "other", comments=[{"body": "x"}]),
        ]
        self.run_check(reader, chat)
        self.assertEqual(len(chat.calls), n, "a new comment changes nothing")
        reader.issues = [issue(1, "FROB"), issue(2, "other", "edited body")]
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual(counts["judged"], 1, "a fingerprint change is judged again")
        # A repo moves: both items are judged again, the done one too (a
        # change may have been reverted); the done one stays shown.
        git(self.fx.beta, "checkout", "-q", "main")
        write(os.path.join(self.fx.beta, "new.txt"), "new\n")
        git(self.fx.beta, "add", "-A")
        git(self.fx.beta, "commit", "-q", "-m", "beta moves")
        n = len(chat.calls)
        _, findings, counts, _ = self.run_check(reader, chat)
        prompts = {c["messages"][0]["content"] for c in chat.calls[n:] if c["schema"] is None}
        self.assertEqual(counts["judged"], 2)
        self.assertTrue(any("Issue #1" in p for p in prompts), "the done item is judged again")
        self.assertTrue(any("Issue #2" in p for p in prompts))
        self.assertEqual(len(findings), 1)
        # A repo added counts as moved once.
        extra = make_repo(self.fx.base, "gamma", [("g", {"g.txt": "g\n"})], branch_work=False)
        self.fx.write_repos(f"gamma\t{extra}\tmain\t\n")
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual(counts["judged"], 2)
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual(counts["judged"], 0)
        # A check version change judges everything again.
        old = jd.CHECK_VERSION
        jd.CHECK_VERSION = old + 1
        self.addCleanup(setattr, jd, "CHECK_VERSION", old)
        _, _, counts, _ = self.run_check(reader, chat)
        self.assertEqual(counts["judged"], 2)

    def mark(self, item_id):
        return mn.mark_wrong({"BG_STATE": self.fx.state, "BG_RESULTS": self.fx.results}, item_id)

    def test_mark_wrong(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB"), issue(2, "other")])
        self.run_check(reader, chat)
        self.assertEqual(self.mark("synth/alpha#2"), 1, "not a shown finding")
        self.assertEqual(self.mark("synth/alpha#99"), 1, "unknown")
        self.assertEqual(self.mark("synth/alpha#1"), 0)
        self.assertEqual(self.mark("synth/alpha#1"), 1, "already marked")
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(findings, [], "hidden while unchanged")
        self.assertEqual(measure["marked_wrong"], 1)
        reader.issues = [issue(1, "FROB", comments=[{"body": "review loop"}]), issue(2, "other")]
        _, findings, _, _ = self.run_check(reader, chat)
        self.assertEqual(findings, [], "still hidden after a new comment")
        reader.issues = [issue(1, "FROB", "edited"), issue(2, "other")]
        _, findings, _, _ = self.run_check(reader, chat)
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#1"], "back after an edit")
        self.assertEqual(self.mark("synth/alpha#1"), 0)
        reader.issues = [issue(2, "other")]
        self.run_check(reader, chat)
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            rec = json.load(f)["items"]["synth/alpha#1"]
        self.assertTrue(rec.get("gone"))
        self.assertNotIn("wrong_fingerprint", rec, "closing clears the mark")

    def test_mark_wrong_with_the_fingerprint_read(self):
        """Suggestion (round 16): mark-wrong took the newest published
        finding's fingerprint, so a run publishing edited text between the
        owner's reading and his mark made it hide a verdict he never saw.
        Given the fingerprint he read, a mark is refused when the finding
        was published again on other text; it holds when it matches."""
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB")])
        _, findings, _, _ = self.run_check(reader, chat)
        read = findings[0]["fingerprint"]
        reader.issues = [issue(1, "FROB", "edited")]
        _, findings, _, _ = self.run_check(reader, chat)
        self.assertNotEqual(findings[0]["fingerprint"], read)
        env = {"BG_STATE": self.fx.state, "BG_RESULTS": self.fx.results}
        self.assertEqual(mn.mark_wrong(env, "synth/alpha#1", read), 1, "published again since")
        self.assertFalse(os.path.exists(os.path.join(self.fx.state, st.LOG)), "nothing marked")
        self.assertEqual(mn.mark_wrong(env, "synth/alpha#1", findings[0]["fingerprint"]), 0)
        self.assertEqual(mn.main(["main.py", "mark-wrong", "a", "b", "c"]), 64)

    def test_mark_during_run_not_lost(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        reader = self.reader([issue(1, "FROB"), issue(2, "other")])
        self.run_check(reader, FakeChat(oracle=oracle_for({"FROB": ("done", cite)})))
        reader.issues = [issue(1, "FROB"), issue(2, "other", "edited")]

        def mark_then_answer(messages):
            # The owner marks #1 while the night's run is judging #2.
            self.assertEqual(self.mark("synth/alpha#1"), 0)
            return say("ok")

        chat = FakeChat([mark_then_answer, verdict("not done")])
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(findings, [])
        self.assertEqual(measure["marked_wrong"], 1)
        with open(os.path.join(self.fx.state, "marked_wrong.log"), "rb") as f:
            size = len(f.read())
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            self.assertEqual(json.load(f)["log_offset"], size)

    def test_mark_applies_to_the_text_it_was_made_on(self):
        """Suggestion (round 2): a mark made while the run re-judges the
        edited item was applied to the new text's verdict, which the owner
        never saw. The mark carries the fingerprint it was made on: it
        counts in the measure but hides only that text's finding."""
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        reader = self.reader([issue(1, "FROB"), issue(2, "other")])
        self.run_check(reader, FakeChat(oracle=oracle_for({"FROB": ("done", cite)})))
        reader.issues = [issue(1, "FROB", "edited"), issue(2, "other")]

        def mark_then_look(messages):
            # The owner marks #1 (its old text's finding) while the run
            # judges #1's new text.
            self.assertIn("edited", messages[0]["content"])
            self.assertEqual(self.mark("synth/alpha#1"), 0)
            return look_at(cite)

        chat = FakeChat(
            [mark_then_look, say("ok"), verdict("done", "x", cite)], oracle=oracle_for({})
        )
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#1"], "the new verdict shows")
        self.assertEqual(measure["marked_wrong"], 1)
        with open(os.path.join(self.fx.state, "marked_wrong.log"), encoding="utf-8") as f:
            line = f.read().split()
        self.assertEqual(len(line), 3, "epoch, fingerprint, id")
        self.assertEqual(line[1], it.fingerprint("FROB", ""))
        # A mark on the current text still hides it.
        self.assertEqual(self.mark("synth/alpha#1"), 0)
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(findings, [])
        self.assertEqual(measure["marked_wrong"], 2)

    def test_mark_takes_the_published_text(self):
        """Must-fix (PR review at 6564950): the run saves the state after
        every judgment, so a mark made after the run re-judged the edited
        item took the new text's fingerprint and hid a verdict the owner
        never saw. The mark takes the fingerprint of the finding in the
        published result file, the one the owner is marking."""
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        reader = self.reader([issue(1, "FROB"), issue(2, "other")])
        self.run_check(reader, FakeChat(oracle=oracle_for({"FROB": ("done", cite)})))
        reader.issues = [issue(1, "FROB", "edited"), issue(2, "other", "edited")]

        def mark_then_answer(messages):
            # #1's new text is judged and saved; the result file still
            # shows the old text's finding, which the owner marks.
            self.assertIn("Issue #2", messages[0]["content"])
            with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
                rec = json.load(f)["items"]["synth/alpha#1"]
            self.assertEqual(rec["fingerprint"], it.fingerprint("FROB", "edited"))
            self.assertEqual(self.mark("synth/alpha#1"), 0)
            return say("ok")

        chat = FakeChat(
            [
                look_at(cite),
                say("ok"),
                verdict("done", "x", cite),
                mark_then_answer,
                verdict("not done"),
            ]
        )
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual([f["id"] for f in findings], ["synth/alpha#1"], "the new verdict shows")
        self.assertEqual(measure["marked_wrong"], 1)
        with open(os.path.join(self.fx.state, "marked_wrong.log"), encoding="utf-8") as f:
            self.assertEqual(f.read().split()[1], it.fingerprint("FROB", ""))
        # Not in the result file, or published with no fingerprint: refused.
        self.publish([])
        self.assertEqual(self.mark("synth/alpha#1"), 1)
        self.publish([dict(findings[0], fingerprint=None)])
        self.assertEqual(self.mark("synth/alpha#1"), 1)
        os.remove(self.fx.results)
        self.assertEqual(self.mark("synth/alpha#1"), 1, "no result file")
        self.assertEqual(mn.mark_wrong({"BG_STATE": self.fx.state}, "synth/alpha#1"), 1)

    def test_mark_log_truncated_or_replaced(self):
        """Suggestion: a saved offset that no longer fits marked_wrong.log
        (truncated, or replaced by other text) makes the run read the log
        from the start: new marks apply, old ones are not applied or
        counted twice."""

        def fresh():
            s = st.State(self.fx.state)
            s.items = {
                f"synth/alpha#{n}": {"fingerprint": f"fp{n}", "verdict": "done"} for n in (1, 2, 3)
            }
            return s

        log = os.path.join(self.fx.state, "marked_wrong.log")
        s = fresh()
        st.append_mark(self.fx.state, "synth/alpha#1", now=1000)
        st.append_mark(self.fx.state, "synth/alpha#2", now=1001)
        s.apply_marks()
        s.save()
        self.assertEqual(s.marked_wrong_total, 2)
        # #2's text changes: its mark no longer holds.
        s.items["synth/alpha#2"]["fingerprint"] = "fp2-edited"
        s.save()
        # Truncated, then one new mark: shorter than the saved offset.
        with open(log, "w", encoding="utf-8"):
            pass
        st.append_mark(self.fx.state, "synth/alpha#3", now=1002)
        s = st.State(self.fx.state).load()
        self.assertEqual(s.items["synth/alpha#3"].get("wrong_fingerprint"), "fp3")
        self.assertEqual(s.marked_wrong_total, 3)
        s.save()
        # Replaced by other text at least as long as the offset: the old
        # lines (older than the last mark applied) are not applied again.
        with open(log, "w", encoding="utf-8") as f:
            f.write("1000 synth/alpha#1\n1001 synth/alpha#2\n1002 synth/alpha#3\n")
        st.append_mark(self.fx.state, "synth/alpha#1", now=1003)
        s = st.State(self.fx.state).load()
        self.assertNotEqual(
            s.items["synth/alpha#2"].get("wrong_fingerprint"), "fp2-edited", "an old mark replayed"
        )
        self.assertEqual(s.marked_wrong_total, 3, "a mark already applied is not counted again")
        # A saved offset that is not a number is read from the start too.
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            data = json.load(f)
        data["log_offset"] = -5
        write(os.path.join(self.fx.state, "items.json"), json.dumps(data))
        s = st.State(self.fx.state).load()
        self.assertEqual(s.marked_wrong_total, 3)

    def test_measure_three_nights(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite), "HALF": ("partly done", cite)}))
        reader = self.reader([issue(1, "FROB one"), issue(2, "HALF two"), issue(3, "three")])
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(len(findings), 2)
        self.assertEqual(measure, {"shown": 2, "marked_wrong": 0, "closed_after": 0})
        self.assertEqual(findings[0]["first_seen"], dt.date.today().isoformat())
        self.assertEqual(findings[1]["verdict"], "partly done")
        self.mark("synth/alpha#2")
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(measure, {"shown": 2, "marked_wrong": 1, "closed_after": 0})
        reader.issues = [issue(2, "HALF two"), issue(3, "three")]
        _, findings, _, measure = self.run_check(reader, chat)
        self.assertEqual(measure, {"shown": 2, "marked_wrong": 1, "closed_after": 1})
        self.assertEqual(findings, [])

    def test_incomplete_list_keeps_items(self):
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": "here"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        reader = self.reader([issue(1, "FROB"), issue(2, "x")], limit=1000)
        self.run_check(reader, chat)
        reader.issues = [issue(2, "x")]
        reader.limit = 1
        self.run_check(reader, chat)
        with open(os.path.join(self.fx.state, "items.json"), encoding="utf-8") as f:
            self.assertNotIn("gone", json.load(f)["items"]["synth/alpha#1"])

    def test_control_characters_stripped(self):
        """Suggestion: the model's summary and notes (and the item's title)
        reach findings.jsonl with no control character or line break."""
        nasty = "one\ntwo\r\x1b[31mred\x00\x7f\x85  \tend"
        cite = [{"repo": "alpha", "kind": "file", "ref": "frob.txt", "note": nasty}]

        def answer(messages, schema):
            if schema is None:
                return say("enough") if looked(messages) else look_at(cite)
            return verdict("done", nasty, cite)

        _, findings, _, _ = self.run_check(
            self.reader([issue(1, "FROB\x1b]8;;x\x07 title")]), FakeChat(oracle=answer)
        )
        f = findings[0]
        for text in (f["summary"], f["evidence"][0]["note"], f["title"]):
            self.assertFalse(
                any(ord(c) < 32 or 127 <= ord(c) < 160 or c in "  " for c in text),
                repr(text),
            )
        self.assertEqual(f["summary"], "one two  [31mred      end")

    def test_finding_shape(self):
        cite = [{"repo": "alpha", "kind": "commit", "ref": self.fx.frob, "note": "adds it"}]
        chat = FakeChat(oracle=oracle_for({"FROB": ("done", cite)}))
        self.with_roadmap()
        _, findings, counts, _ = self.run_check(self.reader([issue(1, "FROB " + "y" * 900)]), chat)
        f = findings[0]
        self.assertEqual(
            sorted(f),
            ["evidence", "fingerprint", "first_seen", "id", "summary", "title", "url", "verdict"],
        )
        self.assertEqual(f["fingerprint"], it.fingerprint("FROB " + "y" * 900, ""))
        self.assertEqual(
            f["evidence"], [{"repo": "alpha", "ref": self.fx.frob[:12], "note": "adds it"}]
        )
        self.assertLessEqual(len(f["summary"]), 600)
        self.assertEqual(counts["items_read"], 7, "one issue and six roadmap items")
        roadmap_prompt = [
            c["messages"][0]["content"]
            for c in chat.calls
            if "Roadmap row: Dash row" in c["messages"][0]["content"]
        ]
        self.assertTrue(roadmap_prompt)


class SecondReaderTest(RunTest):
    """The same run, state and output tests over FileItemsReader."""

    def reader(self, issues=None, fail=False, limit=1000):
        if fail or limit != 1000:
            return ListReader(issues, fail, limit)
        r = FileItemsReader(
            os.path.join(self.fx.base, f"items-{len(os.listdir(self.fx.base))}.json")
        )
        r.issues = issues or []
        r.asked = []
        return r

    def test_slug_filter(self):
        """FileItemsReader reads no slug list; the filter is GitHub's."""

    def test_incomplete_list_keeps_items(self):
        """A local file is always read whole."""


if __name__ == "__main__":
    unittest.main()
