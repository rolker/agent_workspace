#!/usr/bin/env bash
# .agent/scripts/skill_carve_check.sh
# Summary: Check that a skill carved into SKILL.md and references/ holds every line of its old SKILL.md, with only listed rewrites and additions (issue 258)
#
# Usage:
#   skill_carve_check.sh --old <rev> --skill <name> --rewrites <file>
#                        --additions <file> [-C <repo>]
#
# A carve moves the text of a long .claude/skills/<name>/SKILL.md into a
# short entry file and files in references/ beside it, without changing a
# rule. This script checks the move line by line. It reads the old SKILL.md
# at <rev> (git show) and the new SKILL.md and references/*.md from the
# working tree of <repo> (default: the current directory's repository).
#
# Lines are compared with trailing spaces removed and leading spaces kept,
# so a re-indented or re-wrapped line counts as lost. Blank lines are not
# counted. For each distinct line, its count in the old file, after the
# rewrites are applied, plus its count on the additions list must equal its
# count across the new files. Counts, not presence: a fence line or a
# repeated command may legitimately appear several times.
#
#   --rewrites <file>   one tab-separated pair per row: the old line, a tab,
#                       the new line (a cross-reference re-pointed to the
#                       file its target moved to). Each old line must be in
#                       the old file; every occurrence of it is rewritten.
#                       A row with an empty side is refused: an empty new
#                       side would delete a rule, an empty old side would
#                       rewrite the blank lines.
#   --additions <file>  one row per added line (headings, pointers, an
#                       order-of-work list, a table of contents). A row
#                       `pointer<TAB><line>` marks a pointer, which must name
#                       an existing `references/<file>.md`, contain "it holds",
#                       and after "it holds" hold no backtick, no digit and
#                       none of the whole words stop, never, only, must, ask,
#                       offer, exit, run, pass. A pointer names what the file
#                       holds; a summary of the moved text left in its place
#                       is followed instead of the file. Blank rows are
#                       ignored.
#
# The order of the text is not checked: a line moved to another step passes
# the counts. After the counts, the script prints a map of each new file as
# runs of old line numbers, so a review can see where each block came from.
#
# Exit: 0 every count matches and every pointer passes; 1 a mismatch or a
# pointer failure (each one printed); 2 a usage error or a file that cannot
# be read.
#
# The old file is written to a temporary file (mktemp) and read from there,
# not passed in an environment variable, whose size the kernel caps near
# 128 KiB; the temporary file is removed on exit.

set -uo pipefail

usage() { sed -n '5,7p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

OLD_REV="" SKILL="" REWRITES="" ADDITIONS="" REPO="."
while [[ $# -gt 0 ]]; do
    case "$1" in
        --old) OLD_REV="${2:-}"; shift 2 || usage ;;
        --skill) SKILL="${2:-}"; shift 2 || usage ;;
        --rewrites) REWRITES="${2:-}"; shift 2 || usage ;;
        --additions) ADDITIONS="${2:-}"; shift 2 || usage ;;
        -C) REPO="${2:-}"; shift 2 || usage ;;
        -h|--help) usage ;;
        *) echo "skill_carve_check.sh: unknown argument: $1" >&2; usage ;;
    esac
done
[[ -n "$OLD_REV" && -n "$SKILL" && -n "$REWRITES" && -n "$ADDITIONS" ]] || usage
[[ "$SKILL" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || { echo "skill_carve_check.sh: not a skill name: $SKILL" >&2; exit 2; }
[[ -r "$REWRITES" ]] || { echo "skill_carve_check.sh: cannot read $REWRITES" >&2; exit 2; }
[[ -r "$ADDITIONS" ]] || { echo "skill_carve_check.sh: cannot read $ADDITIONS" >&2; exit 2; }

TOP="$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "skill_carve_check.sh: not a git repository: $REPO" >&2; exit 2; }
DIR="$TOP/.claude/skills/$SKILL"
[[ -f "$DIR/SKILL.md" ]] || { echo "skill_carve_check.sh: no $DIR/SKILL.md" >&2; exit 2; }
OLD_FILE="$(mktemp)" || { echo "skill_carve_check.sh: cannot make a temporary file" >&2; exit 2; }
trap 'rm -f "$OLD_FILE"' EXIT
git -C "$TOP" show "$OLD_REV:.claude/skills/$SKILL/SKILL.md" > "$OLD_FILE" 2>/dev/null \
    || { echo "skill_carve_check.sh: cannot read .claude/skills/$SKILL/SKILL.md at $OLD_REV" >&2; exit 2; }

python3 -I - "$DIR" "$REWRITES" "$ADDITIONS" "$OLD_FILE" <<'PY'
import os, re, sys
from collections import Counter, defaultdict

skill_dir, rewrites_path, additions_path, old_path = sys.argv[1:5]
BANNED = ("stop", "never", "only", "must", "ask", "offer", "exit", "run", "pass")

def norm(line):
    return line.rstrip()

def read_text(path, what):
    # A file that cannot be opened or is not UTF-8 is exit 2, as the header says.
    try:
        with open(path, encoding="utf-8") as fh:
            return fh.read()
    except (OSError, UnicodeDecodeError) as err:
        print(f"skill_carve_check.sh: cannot read {what}: {err}", file=sys.stderr)
        sys.exit(2)

old_text = read_text(old_path, "the old SKILL.md")
if old_text.endswith("\n"):
    old_text = old_text[:-1]
old_lines = [norm(l) for l in old_text.split("\n")]
failures = []

# Rewrites: old line -> new line.
rewrites = {}
for n, row in enumerate(read_text(rewrites_path, rewrites_path).split("\n"), 1):
    if not row.strip():
        continue
    parts = row.split("\t")
    if len(parts) != 2:
        failures.append(f"rewrites row {n}: expected one tab, found {len(parts) - 1}")
        continue
    old, new = norm(parts[0]), norm(parts[1])
    if not old.strip() or not new.strip():
        failures.append(f"rewrites row {n}: a side is empty (a rewrite re-points a line, it never deletes or adds one)")
    elif old == new:
        failures.append(f"rewrites row {n}: the new line is the old line")
    elif old in rewrites:
        failures.append(f"rewrites row {n}: the old line is listed twice")
    elif old not in old_lines:
        failures.append(f"rewrites row {n}: the old line is not in the old file: {old.strip()}")
    else:
        rewrites[old] = new
used = Counter(l for l in old_lines if l in rewrites)
old_after = [rewrites.get(l, l) for l in old_lines]

# Additions, with pointer rows.
additions = Counter()
pointers = []
for row in read_text(additions_path, additions_path).split("\n"):
    if not row.strip():
        continue
    if row.startswith("pointer\t"):
        row = row[len("pointer\t"):]
        pointers.append(norm(row))
    additions[norm(row)] += 1

for p in pointers:
    label = p.strip()[:70]
    names = re.findall(r"`references/([A-Za-z0-9_.-]+\.md)`", p)
    if not names:
        failures.append(f"pointer names no `references/<file>.md`: {label}")
    for name in names:
        if not os.path.isfile(os.path.join(skill_dir, "references", name)):
            failures.append(f"pointer names a missing file references/{name}: {label}")
    if "it holds" not in p:
        failures.append(f"pointer lacks \"it holds\": {label}")
        continue
    tail = p.split("it holds", 1)[1]
    if "`" in tail:
        failures.append(f"pointer holds a backtick span after \"it holds\": {label}")
    if re.search(r"[0-9]", tail):
        failures.append(f"pointer holds a digit after \"it holds\": {label}")
    for w in BANNED:
        if re.search(r"\b" + w + r"\b", tail, re.IGNORECASE):
            failures.append(f"pointer holds the word '{w}' after \"it holds\": {label}")

# The new files: SKILL.md first, then references/*.md in name order.
files = [("SKILL.md", os.path.join(skill_dir, "SKILL.md"))]
ref_dir = os.path.join(skill_dir, "references")
if os.path.isdir(ref_dir):
    for name in sorted(os.listdir(ref_dir)):
        if name.endswith(".md"):
            files.append((f"references/{name}", os.path.join(ref_dir, name)))
new_by_file = {}
for label, path in files:
    new_by_file[label] = [norm(l) for l in read_text(path, label).split("\n")]

expected = Counter(l for l in old_after if l.strip()) + Counter({k: v for k, v in additions.items() if k.strip()})
actual = Counter(l for lines in new_by_file.values() for l in lines if l.strip())
for line in sorted(set(expected) | set(actual)):
    e, a = expected[line], actual[line]
    if e == a:
        continue
    if line not in actual:
        kind = "lost"
    elif expected[line] == 0:
        kind = "not in the old file and not on the additions list"
    else:
        kind = "count differs"
    failures.append(f"{kind} (expected {e}, found {a}): {line.strip()[:100]}")

# The map: each new file as runs of old line numbers.
positions = defaultdict(list)
for i, l in enumerate(old_after, 1):
    if l.strip():
        positions[l].append(i)
nonblank = [i for i, l in enumerate(old_after, 1) if l.strip()]
nxt = {a: b for a, b in zip(nonblank, nonblank[1:])}
print("Map (old line numbers of the text in each new file; + marks added lines):")
for label, lines in new_by_file.items():
    runs, added, last = [], 0, 0
    for l in lines:
        if not l.strip():
            continue
        cands = positions.get(l)
        if not cands:
            added += 1
            continue
        after = [c for c in cands if c > last]
        pick = after[0] if after else cands[0]
        cands.remove(pick)
        if runs and nxt.get(runs[-1][1]) == pick:
            runs[-1][1] = pick
        else:
            runs.append([pick, pick])
        last = pick
    text = ", ".join(f"{a}-{b}" if a != b else f"{a}" for a, b in runs) or "none"
    print(f"  {label}: {text}; +{added}")

print(f"Rewrites: {len(rewrites)} rows, {sum(used.values())} old lines rewritten. "
      f"Additions: {sum(additions.values())} rows, {len(pointers)} pointers.")
if failures:
    for f in failures:
        print(f"FAIL: {f}")
    print(f"skill_carve_check: {len(failures)} problem(s)")
    sys.exit(1)
print("skill_carve_check: every line accounted for")
PY
exit $?
