#!/usr/bin/env bash
# .agent/scripts/sitrep_carried.sh
# Summary: Print carried work gone stale for the sit-rep: roadmap rows whose issues are all closed, and part-merged issues
#
# Carried work gone stale, for the sit-rep's Problems step (issue #632).
# Read-only. Two findings, from GitHub and the root's roadmap:
#   - stale rows: a roadmap status-table row that is not finished whose
#     issues are all closed (the roadmap was not updated when they closed:
#     closed before update_roadmap.sh existed, closed as not planned, or a
#     table it could not read);
#   - part merged: an open issue that merged pull requests call "Part of
#     #N", with what the latest of them says is left.
#
#   sitrep_carried.sh --repo <owner/repo|none> [--roadmap <path|none>
#                     [--root <dir> --ref <ref>]]
#       --repo: the repository the caller decided (the sit-rep passes
#         sitrep_root.sh's pr_source). `none` is skipped; an empty value is
#         `unknown`, never skipped: the caller lost the name.
#       --roadmap: the roadmap to check for stale rows; `none` or left out
#         checks only part merged. With --root and --ref, the file is read
#         as committed on <ref> in <root> (the blob of its `git ls-tree`
#         entry, a file only, never a directory or a symlink; the path is
#         absolute under <root>, or relative to it, also when <root> is a
#         subdirectory of its repository; a `..` component is refused as
#         unknown), so a worktree's own edits are
#         not what is reported; without them, the file itself.
#
# Prints, first, `carried=<state>`:
#   carried=ok                    both GitHub lists were read whole
#   carried=incomplete (<why>)    a list came back as long as its limit
#                                 (2000): there may be more; the findings
#                                 below are from what was read, and an
#                                 issue missing from a list is not told,
#                                 never taken as closed or open
#   carried=unknown (<why>)       gh missing, failing or timing out, an
#                                 answer that does not parse, a roadmap
#                                 that cannot be read: no findings follow
#                                 and no count is printed
#   carried=skipped (<why>)       no GitHub repository for this root
# then, unless unknown or skipped:
#   roadmap_rows=<n>              (only when a roadmap was given) the
#                                 status-table rows read; 0 is no table
#                                 with an Issue and a Status column, so
#                                 stale_rows=0 then checked nothing
#   stale_rows=<n>                (only when a roadmap was given)
#   stale_row=<line>\t<item>\t<status>\t#<N> <title>[; #<M> <title>...]\t<closed date>\t<reason>
#   part_merged=<n>
#   part_merged_issue=#<N> <title>\t#<pr> #<pr>...\t<what is left, or empty>
#
# Stale rows: the rows come from roadmap_issue_rows (_roadmap_issue_rows.sh):
# tables whose header has an Issue and a Status column, wherever they
# stand; only a bare #N in the Issue cell is this repository's issue
# (owner/repo#N is another's, and a row with only those is not checked). A
# row is stale when its status is not finished and every one of its issues
# is CLOSED in the issue list; finished is a status starting with `done`,
# `declined` or `subsumed` (a word, any case, after any leading markup or
# symbols, and with markup after it: `**done**`, `_done_` and `✅ Done` are
# finished, `doneness` is not). A reopened issue is OPEN, so
# its row is not stale. <closed date> is the latest close among the row's
# issues, a local date; <reason> is GitHub's stateReason (COMPLETED,
# NOT_PLANNED; `unstated` when GitHub gives none), the distinct ones joined
# by commas, so a row closed as not planned is not read as done. Rows are
# printed in file order; <status> is the row's Status cell as written. Only the given roadmap is read; parts'
# sub-roadmaps are not followed (ADR-0022: a part owns its inside).
#
# Part merged: over each merged pull request's title and, apart from it,
# its body (the AI signature block cut off), every "part of #N", "part <word> of #N",
# "part <word> of <n> of #N", or any of these with "for" in place of the
# last "of" (any case; "issue #N" too, and each of a list "#N, #M and #K",
# "#N, #M, and #K" or with "&") names those issues (a #N run into a letter,
# digit, `_` or another `#` names none), unless "not" or "n't" (either
# apostrophe, ' or ’) stands right before it, emphasis markup allowed
# between ("not part of #N", "isn't part of #N", "Not **part of #N**"),
# and except
# an issue the same pull request closes
# (closingIssuesReferences in this repository). Issues OPEN in the list are
# printed by number, with their pull requests oldest merge first. <what is
# left> follows the owner's strict rule (2026-12-01): the first sentence of
# the latest of them that names the issue itself, as #N, "issue N" or
# "issue #N", or says "this issue" or "the issue stays open" (remains open,
# is not closed), and says something remains, stays (stay, stayed) open,
# is still open, is not closed, still waits, is still to come, does not
# close, is left, left for, left to, carried to, not built or not yet.
# "The issue's" or "this issue's" (either apostrophe), the word issue in a
# heading such as `Issue Review`, another issue's number, and part, rest
# or later alone
# are not enough. A left-over word with nothing, none or no up to three
# words before it ("nothing remains", "none of it remains", "no remaining
# work") does not count, though another left-over word in the same
# sentence does. Empty otherwise: the common case, never a guess. The title
# is a sentence of its own. In the body, a line break inside a paragraph is
# a soft wrap, read as a space; a sentence ends at a blank line, before a
# list item, heading, table row, quote or code fence and after a heading,
# table row or fence, or at `.`, `!` or `?` followed by a space (also after
# closing markup such as `.**` or `.)`), so a file name such as
# `dispatch_phase.sh` does not cut one. A sentence over 300 characters is
# cut at the last space before 300 and ends with "…". "Part of #N" in an
# issue's own body is not read.
#
# Two gh calls, both on github.com (`-R github.com/<repo>`):
#   gh issue list --state all --limit 2000 --json number,title,state,stateReason,closedAt,url
#   gh pr list --state merged --limit 2000 --json number,title,body,closingIssuesReferences,mergedAt,url
# Each is bounded at 30 seconds (SITREP_CARRIED_GH_TIMEOUT overrides) and the
# whole check at 60 (SITREP_CARRIED_DEADLINE overrides), whole seconds above
# 0; the 60 run from the script's start, so the roadmap read counts too. Every value from GitHub is printed with newlines and other control
# characters replaced by a space, so it cannot split a line or add a record.
#
# Exit: 0 whenever a carried= line is printed; 2 on usage.
#
# user-tier: inert -- read-only: prints on stdout and writes nothing, no
# temporary file either; its gh calls only list issues and pull requests.

set -uo pipefail

# The check's deadline counts from here (EPOCHREALTIME is bash 5's; an
# older bash gives whole seconds).
STARTED="${EPOCHREALTIME:-$(date +%s)}"
STARTED="${STARTED/,/.}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    echo "usage: sitrep_carried.sh --repo <owner/repo|none> [--roadmap <path|none> [--root <dir> --ref <ref>]]" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 2
}

REPO="" REPO_SET=0 ROADMAP="" ROOT="" REF=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) [[ $# -ge 2 ]] || usage "--repo needs a value"; REPO="$2"; REPO_SET=1; shift 2 ;;
        --roadmap) [[ $# -ge 2 ]] || usage "--roadmap needs a value"; ROADMAP="$2"; shift 2 ;;
        --root) [[ $# -ge 2 ]] || usage "--root needs a value"; ROOT="$2"; shift 2 ;;
        --ref) [[ $# -ge 2 ]] || usage "--ref needs a value"; REF="$2"; shift 2 ;;
        -h|--help) usage ;;
        *) usage "unknown argument: $1" ;;
    esac
done
[[ "$REPO_SET" -eq 1 ]] || usage "--repo is required"
[[ -z "$ROOT" && -z "$REF" ]] || [[ -n "$ROOT" && -n "$REF" ]] || usage "--root and --ref go together"
[[ -z "$REF" || ( -n "$ROADMAP" && "$ROADMAP" != none ) ]] || usage "--root and --ref need a --roadmap"
[[ "$ROADMAP" == none ]] && ROADMAP=""

SLUG_RE='^[A-Za-z0-9][A-Za-z0-9_-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*$'
if [[ "$REPO" == none ]]; then
    echo "carried=skipped (no GitHub repository for this root)"; exit 0
fi
if [[ -z "$REPO" ]]; then
    echo "carried=unknown (no repository was named)"; exit 0
fi
[[ "$REPO" =~ $SLUG_RE && "${REPO#*/}" != . && "${REPO#*/}" != .. ]] \
    || usage "--repo takes owner/repo or none (got '$REPO')"

for knob in SITREP_CARRIED_GH_TIMEOUT SITREP_CARRIED_DEADLINE; do
    [[ -z "${!knob:-}" || "${!knob}" =~ ^[1-9][0-9]{0,3}$ ]] \
        || usage "$knob takes a whole number of seconds above 0 (got '${!knob}')"
done

# The roadmap's rows, read before any GitHub call: a roadmap that cannot be
# read gives unknown, not a count of 0.
ROWS=""
if [[ -n "$ROADMAP" ]]; then
    # shellcheck source=_roadmap_issue_rows.sh
    if ! source "$SCRIPT_DIR/_roadmap_issue_rows.sh" 2>/dev/null || ! declare -F roadmap_issue_rows >/dev/null; then
        echo "carried=unknown (_roadmap_issue_rows.sh could not be loaded)"; exit 0
    fi
    if [[ -n "$REF" ]]; then
        root_abs="$(cd "$ROOT" 2>/dev/null && pwd -P)" || { echo "carried=unknown (the root $ROOT cannot be read)"; exit 0; }
        rel="$ROADMAP"
        case "$rel" in
            "$ROOT"/*) rel="${rel#"$ROOT"/}" ;;
            "$root_abs"/*) rel="${rel#"$root_abs"/}" ;;
            /*) echo "carried=unknown (the roadmap $ROADMAP is not under $ROOT)"; exit 0 ;;
        esac
        # A `..` component could lead out of <root>: the path must stay
        # under it, so it is refused, not resolved.
        case "/$rel/" in
            */../*) echo "carried=unknown (the roadmap $ROADMAP has a .. component; it must be under $ROOT)"; exit 0 ;;
        esac
        # The ref is resolved to a commit first, so a value starting with
        # `-` is never read by git as an option.
        commit="$(git -C "$root_abs" rev-parse --verify --quiet --end-of-options "$REF^{commit}" 2>/dev/null)" \
            || { echo "carried=unknown (the roadmap $rel cannot be read on $REF)"; exit 0; }
        # One tree entry decides both whether the path is a file and what
        # is read: ls-tree (without --full-tree) takes the path relative to
        # <root>, also when <root> is a subdirectory of its repository, and
        # prints it relative to <root> too, so the entry must name the path
        # itself (not a child of `docs/`); its mode must be 100644 or
        # 100755, so a directory is not a roadmap, nor is a committed
        # symlink (a blob too, holding its target's path); and the blob read
        # is that entry's object.
        while [[ "$rel" == ./* ]]; do rel="${rel#./}"; done
        entry=""
        IFS= read -r -d '' entry < <(GIT_LITERAL_PATHSPECS=1 git -C "$root_abs" ls-tree -z "$commit" -- "$rel" 2>/dev/null)
        meta="${entry%%$'\t'*}"
        [[ "$entry" == *$'\t'* && "${entry#*$'\t'}" == "$rel" \
            && ( "$meta" == 100644\ blob\ * || "$meta" == 100755\ blob\ * ) ]] \
            || { echo "carried=unknown (the roadmap $rel cannot be read on $REF)"; exit 0; }
        text="$(git -C "$root_abs" cat-file blob "${meta##* }" 2>/dev/null)" \
            || { echo "carried=unknown (the roadmap $rel cannot be read on $REF)"; exit 0; }
    else
        [[ -f "$ROADMAP" && -r "$ROADMAP" ]] || { echo "carried=unknown (the roadmap $ROADMAP cannot be read)"; exit 0; }
        text="$(cat -- "$ROADMAP")"
    fi
    ROWS="$(printf '%s\n' "$text" | roadmap_issue_rows -)" \
        || { echo "carried=unknown (the roadmap's tables could not be read)"; exit 0; }
fi

command -v gh >/dev/null 2>&1 || { echo "carried=unknown (gh is not installed)"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "carried=unknown (python3 is not installed)"; exit 0; }

read -r -d '' CARRIED_PY <<'PY'
import datetime, json, os, re, subprocess, sys, time

REPO = os.environ["CARRIED_REPO"]
FULL = "github.com/" + REPO
TIMEOUT = int(os.environ["CARRIED_TIMEOUT"])
LIMIT = int(os.environ["CARRIED_DEADLINE"])
try:
    SPENT = max(0.0, time.time() - float(os.environ.get("CARRIED_STARTED", "")))
except ValueError:
    SPENT = 0.0
DEADLINE = time.monotonic() + LIMIT - SPENT
WITH_ROADMAP = os.environ["CARRIED_ROADMAP"] == "1"
LIST_LIMIT = 2000
# A #N run into a letter, digit, _ or another # (#15abc, #14#15) is not one.
PART = re.compile(r"(?i)\bpart(?:\s+[\w.-]+(?:\s+of\s+\d+)?)?\s+(?:of|for)\s+(?:issues?\s+)?"
                  r"(#\d+(?![\w#])(?:\s*(?:,\s*(?:and\b|&)?|and\b|&)\s*#\d+(?![\w#]))*)")
# "not part of", "isn't part of", "not yet part of": a negated mention names
# nothing, also with emphasis markup between ("Not **part of #20**",
# "_not_ part of #20").
NEGATED = re.compile(r"(?i)(?:(?<![^\W_])not|n['\u2019]t)[\s*_~]+(?:(?:yet|a)[\s*_~]+)?$")
LEFT = re.compile(r"(?i)\b(remain\w*|stay(?:s|ed)? open|still open|is not closed|still waits?|still to come|"
                  r"does not close|is left|left (?:for|to)|carried to|not built|not yet)\b")
# "Nothing remains", "none of it remains", "no remaining work", "no work is
# left": a left-over word with nothing, none or no up to three words before
# it (no comma or and/but/or between) says nothing is left. Only that word
# is passed over; another left-over word in the sentence still counts.
NEGATES = re.compile(r"(?i)\b(?:nothing|none|no)\b(?:\s+(?!(?:and|but|or|so|while|yet|until)\b)#?[\w'’-]+){0,3}\s+$")
# A sentence ends at a line end or at . ! ? followed by space, also after
# closing markup (`.**`, `.)`, `."`), never at a dot inside a word.
SENTENCE_END = re.compile(r"(?<=[.!?])\s+|(?<=[.!?][*_)\]\"'`])\s+|(?<=[.!?][*_)\]\"'`]{2})\s+|\n+")
# The issues a sentence names: a bare #M, or "issue M" / "issue #M".
NAMED = re.compile(r"(?i)(?<![\w/.-])#(\d+)|\bissue\s+#?(\d+)\b")
# The owner's rule (2026-12-01): only these say the sentence is about the
# issue itself; "the issue's", a heading such as `Issue Review`, and the
# bare words part, rest, later, remain or left are not enough.
THIS_ISSUE = re.compile(r"(?i)\bthis issue\b(?!['\u2019]s)|\bthe issue (?:stays|remains) open\b|\bthe issue is not closed\b")
CUT = 300
# A line that starts a block of its own (a list item, a heading, a table
# row, a quote, a code fence), and the line after a heading, table row or
# fence, are not joined to the line before; any other line break inside a
# paragraph is a soft wrap, read as a space.
BLOCK = re.compile(r"^\s*(?:[-*+]\s|\d+[.)]\s|#{1,6}(?:\s|$)|\||>|```|~~~)")
ALONE = re.compile(r"^\s*(?:#{1,6}(?:\s|$)|\||```|~~~)")


def unwrap(text):
    out, prev = [], ""
    for line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        if out and line.strip() and prev.strip() and not BLOCK.match(line) and not ALONE.match(prev):
            out[-1] += " " + line
        else:
            out.append(line)
        prev = line
    return "\n".join(out)


def what_is_left(title, body, n):
    """The sentence of the title or body that says what is left of issue n, or ''."""
    for t in (" ".join(x.split()) for x in SENTENCE_END.split(title + "\n" + unwrap(body))):
        if not any(not NEGATES.search(t[:m.start()]) for m in LEFT.finditer(t)):
            continue
        named = {int(a or b) for a, b in NAMED.findall(t)}
        if n in named or THIS_ISSUE.search(t):
            if len(t) > CUT:
                t = t[:CUT].rsplit(" ", 1)[0] + "\u2026"
            return t
    return ""
SIGNATURE = re.compile(r"\n---\s*\n\*\*Authored-By\*\*")
# Markup and symbols around it (`**done**`, `_done_`, `✅ Done`, `~~x~~`) are
# not the word; a letter or digit right after it makes another word
# (`doneness`).
# update_roadmap.sh reads finished the same way, and leaves such a row alone.
FINISHED = re.compile(r"(?i)^[\W_]*(done|declined|subsumed)(?![^\W_])")
# Control characters, and the line and paragraph separators U+2028/U+2029.
UNSAFE = re.compile(r"[\x00-\x1f\x7f-\x9f\u2028\u2029]+")


class GhError(Exception):
    pass


def safe(v):
    return UNSAFE.sub(" ", str(v)).strip()


def finish(first, rest=()):
    print(safe(first))
    for line in rest:
        # Fields are joined by TAB after each is made safe.
        print(line)
    sys.exit(0)


def gh(*args):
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


def day(v):
    t = datetime.datetime.fromisoformat(str(v).replace("Z", "+00:00"))
    if t.tzinfo is None:
        raise ValueError("closedAt")
    return t.astimezone().date().isoformat()


def stamp(v):
    t = datetime.datetime.fromisoformat(str(v).replace("Z", "+00:00"))
    if t.tzinfo is None:
        raise ValueError("mergedAt")
    return t


def read_list(what, args):
    try:
        got = json.loads(gh(*args))
    except GhError as e:
        finish("carried=unknown (gh could not list %s's %s: %s)" % (REPO, what, e))
    except ValueError:
        finish("carried=unknown (GitHub's answer for %s's %s did not parse)" % (REPO, what))
    if not isinstance(got, list):
        finish("carried=unknown (GitHub's answer for %s's %s did not parse)" % (REPO, what))
    return got


def main():
    issues_raw = read_list("issues", ["issue", "list", "-R", FULL, "--state", "all",
                                      "--limit", str(LIST_LIMIT), "--json",
                                      "number,title,state,stateReason,closedAt,url"])
    prs_raw = read_list("merged pull requests", ["pr", "list", "-R", FULL, "--state", "merged",
                                                 "--limit", str(LIST_LIMIT), "--json",
                                                 "number,title,body,closingIssuesReferences,mergedAt,url"])
    issues = {}
    try:
        for i in issues_raw:
            n = i["number"]
            if isinstance(n, bool) or not isinstance(n, int) or not isinstance(i["state"], str) \
                    or not isinstance(i["title"], str):
                raise ValueError("issue")
            closed = day(i["closedAt"]) if i["state"] == "CLOSED" else ""
            reason = i.get("stateReason") or ""
            if not isinstance(reason, str):
                raise ValueError("stateReason")
            issues[n] = {"title": i["title"], "state": i["state"], "closed": closed, "reason": reason}
        prs = []
        for p in prs_raw:
            n = p["number"]
            if isinstance(n, bool) or not isinstance(n, int) or not isinstance(p["title"], str):
                raise ValueError("pr")
            body = p.get("body") or ""
            if not isinstance(body, str):
                raise ValueError("body")
            closes = set()
            for r in p.get("closingIssuesReferences") or []:
                # A null or malformed entry (not a dict, or no whole number:
                # missing, null, a bool, a string) names no issue; it does
                # not void the read.
                if not isinstance(r, dict):
                    continue
                rn = r.get("number")
                if isinstance(rn, bool) or not isinstance(rn, int):
                    continue
                url = r.get("url") or ""
                # A url that is not a string is malformed too: no issue named.
                if not isinstance(url, str):
                    continue
                # Another repository's issue with the same number is not this one.
                if url and ("github.com/%s/issues/" % REPO).lower() not in url.lower():
                    continue
                closes.add(rn)
            body = SIGNATURE.split(body)[0]
            prs.append({"number": n, "title": p["title"], "body": body,
                        "closes": closes, "merged": stamp(p["mergedAt"])})
    except (KeyError, TypeError, ValueError, AttributeError):
        finish("carried=unknown (GitHub's answer for %s did not parse)" % REPO)

    full = []
    if len(issues_raw) >= LIST_LIMIT:
        full.append("read %d issues, there may be more" % len(issues_raw))
    if len(prs_raw) >= LIST_LIMIT:
        full.append("read %d merged pull requests, there may be more" % len(prs_raw))
    state = "carried=incomplete (%s)" % "; ".join(full) if full else "carried=ok"

    lines = []
    if WITH_ROADMAP:
        stale = []
        read = 0
        # split("\n"), not splitlines(): a cell may hold U+2028, \x0c or
        # another character splitlines() would also break the row at.
        for raw in sys.stdin.read().split("\n"):
            f = raw.split("\t")
            if len(f) != 7:
                continue
            read += 1
            line, _, _, item, _, status, nums = f
            if FINISHED.match(status.strip()):
                continue
            own = [int(n) for n in nums.split()]
            if not own or any(issues.get(n, {}).get("state") != "CLOSED" for n in own):
                continue
            named = "; ".join("#%d %s" % (n, safe(issues[n]["title"])) for n in own)
            closed = max(issues[n]["closed"] for n in own)
            reasons = []
            for n in own:
                r = issues[n]["reason"] or "unstated"
                if r not in reasons:
                    reasons.append(r)
            stale.append("stale_row=" + "\t".join(safe(x) for x in (line, item, status)) + "\t" + named
                         + "\t" + closed + "\t" + safe(",".join(reasons)))
        lines.append("roadmap_rows=%d" % read)
        lines.append("stale_rows=%d" % len(stale))
        lines += stale

    part_of = {}
    for p in prs:
        # The title and the body apart: a title ending "Part of" and a body
        # starting "#20" name nothing.
        named = {int(x) for text in (p["title"], p["body"]) for m in PART.finditer(text)
                 if not NEGATED.search(text[max(0, m.start() - 16):m.start()])
                 for x in re.findall(r"#(\d+)", m.group(1))}
        for n in named - p["closes"]:
            part_of.setdefault(n, []).append(p)
    found = []
    for n in sorted(part_of):
        if issues.get(n, {}).get("state") != "OPEN":
            continue
        ps = sorted(part_of[n], key=lambda p: (p["merged"], p["number"]))
        left = what_is_left(ps[-1]["title"], ps[-1]["body"], n)
        found.append("part_merged_issue=#%d %s\t%s\t%s" % (
            n, safe(issues[n]["title"]), " ".join("#%d" % p["number"] for p in ps), safe(left)))
    lines.append("part_merged=%d" % len(found))
    lines += found
    finish(state, lines)


try:
    main()
except SystemExit:
    raise
except Exception as e:
    print("carried=unknown (the findings could not be computed: %s)" % type(e).__name__)
PY

# Python's status alone decides: when it finishes early (gh failed) without
# reading a large roadmap's rows, the writer's broken pipe is not a failure.
if out="$(printf '%s\n' "$ROWS" 2>/dev/null | CARRIED_REPO="$REPO" CARRIED_ROADMAP="$([[ -n "$ROADMAP" ]] && echo 1 || echo 0)" \
    CARRIED_TIMEOUT="${SITREP_CARRIED_GH_TIMEOUT:-30}" CARRIED_DEADLINE="${SITREP_CARRIED_DEADLINE:-60}" CARRIED_STARTED="$STARTED" \
    python3 -I -c "$CARRIED_PY"; exit "${PIPESTATUS[1]}")" && [[ "$out" == carried=* ]]; then
    printf '%s\n' "$out"
else
    echo "carried=unknown (the findings could not be computed)"
fi
