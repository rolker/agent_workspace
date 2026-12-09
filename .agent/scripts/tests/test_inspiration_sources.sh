#!/usr/bin/env bash
# .agent/scripts/tests/test_inspiration_sources.sh
# Tests for .agent/scripts/inspiration_sources.sh (issue 730): an account's
# new repositories against the digest's known list (glob, forks and
# archived left out by default, baseline on the first check), the known
# list recorded idempotently, a website's last visit and the refusals of
# record-visit, suggestions that touch only a Pending Review section and
# never a registry or a private list, host-keyed clone paths, and the
# registry append that needs --confirmed.
#
# Hermetic: every file under one mktemp -d, no network, neutral names. It
# also reads the skill's step 7a, which must pass web text to `suggest` in
# files, never inside quotes on a command line.
# covers: .claude/skills/inspiration-tracker/SKILL.md
# covers: .agent/knowledge/private_research.md docs/design.md
#
# Run: bash .agent/scripts/tests/test_inspiration_sources.sh

set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
S="$SCRIPT_DIR/../inspiration_sources.sh"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <0 pass> [detail]
    if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1${3:+ ($3)}"; fi
}
run() {  # <args...>: sets OUT (stdout), ERR (stderr), RC
    RC=0
    OUT="$(bash "$S" "$@" 2>"$T/err")" || RC=$?
    ERR="$(cat "$T/err")"
}

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

digest() {  # <file>: an account digest with no Known Repositories yet
    printf '%s\n' '# Inspiration Digest: acct' '' 'Kind: account' 'Last checked: 2026-12-01' '' \
        '## Pending Review' '' '- `item` -- a finding (2026-12-01)' '' '## Roadmapped' '' \
        '## Skipped' '' '## Deferred' > "$1"
}
section() {  # <file> <heading>: the lines of one section, heading excluded
    awk -v h="$2" '/^## / { s = ($0 == h); next } s' "$1"
}
outside() {  # <file> <heading>: every line outside one section
    awk -v h="$2" '/^## / { s = ($0 == h) } !s' "$1"
}

echo "TEST: new-repos and record-known"
D="$T/inspiration_acct_digest.md"; digest "$D"
L="$T/listing.tsv"
printf 'acct/alpha\tfalse\tfalse\nacct/beta-tool\tfalse\tfalse\nacct/forked\ttrue\tfalse\nacct/old\tfalse\ttrue\n' > "$L"
run new-repos --digest "$T/inspiration_none_digest.md" --listing "$L"
check "first check (no digest yet): exit 10, nothing printed" "$([[ $RC -eq 10 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run new-repos --digest "$D" --listing "$L"
check "first check (no Known section): exit 10, nothing printed" "$([[ $RC -eq 10 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
run record-known --digest "$D" --listing "$L" --date 2026-12-01
check "record-known: exit 0" "$RC" "$ERR"
check "record-known records forks and archived too" \
    "$([[ "$(section "$D" '## Known Repositories' | grep -c '^- ')" -eq 4 ]]; echo $?)" "$(cat "$D")"
check "record-known: line form" "$(grep -qxF -- '- acct/forked (first seen 2026-12-01)' "$D"; echo $?)"
check "the section sits before Pending Review" \
    "$([[ "$(grep -n '^## ' "$D" | head -2 | cut -d: -f2-)" == "## Known Repositories"$'\n'"## Pending Review" ]]; echo $?)"
cp "$D" "$T/before"
run record-known --digest "$D" --listing "$L" --date 2026-12-05
check "record-known is idempotent" "$(cmp -s "$D" "$T/before"; echo $?)"
run new-repos --digest "$D" --listing "$L"
check "known repositories are not reported" "$([[ $RC -eq 0 && -z "$OUT" ]]; echo $?)" "rc=$RC out=$OUT"
printf 'acct/gamma\tfalse\tfalse\nacct/beta-two\tfalse\tfalse\nacct/fork2\ttrue\tfalse\nacct/arch2\tfalse\ttrue\n' >> "$L"
run new-repos --digest "$D" --listing "$L"
check "a new repository is reported, a new fork and archived one are not" \
    "$([[ "$OUT" == "acct/gamma"$'\n'"acct/beta-two" ]]; echo $?)" "$OUT"
run new-repos --digest "$D" --listing "$L" --filter 'beta-*'
check "the glob matches the name after the owner" "$([[ "$OUT" == "acct/beta-two" ]]; echo $?)" "$OUT"
mkdir -p "$T/cwd"; : > "$T/cwd/beta-file"; : > "$T/cwd/zzz"
RC=0; OUT="$(cd "$T/cwd" && bash "$S" new-repos --digest "$D" --listing "$L" --filter 'beta-*' 2>"$T/err")" || RC=$?
check "a glob is not expanded against the files of the cwd" "$([[ $RC -eq 0 && "$OUT" == "acct/beta-two" ]]; echo $?)" "rc=$RC out=$OUT"
RC=0; OUT="$(cd "$T/cwd" && bash "$S" new-repos --digest "$D" --listing "$L" --filter '*' 2>"$T/err")" || RC=$?
check "'*' in a folder holding files still matches every name" \
    "$([[ $RC -eq 0 && "$OUT" == "acct/gamma"$'\n'"acct/beta-two" ]]; echo $?)" "rc=$RC out=$OUT"
run new-repos --digest "$D" --listing "$L" --filter 'include-forks'
check "include-forks reports the fork (not the archived one)" \
    "$([[ "$OUT" == *acct/fork2* && "$OUT" != *acct/arch2* ]]; echo $?)" "$OUT"
run new-repos --digest "$D" --listing "$L" --filter 'include-archived'
check "include-archived reports the archived one (not the fork)" \
    "$([[ "$OUT" == *acct/arch2* && "$OUT" != *acct/fork2* ]]; echo $?)" "$OUT"
run new-repos --digest "$D" --listing "$L" --filter 'include-everything'
check "an unknown filter word is refused" "$([[ $RC -eq 2 ]]; echo $?)"
printf 'acct/x false false\n' > "$T/bad.tsv"
cp "$D" "$T/before"
run record-known --digest "$D" --listing "$T/bad.tsv" --date 2026-12-05
check "a malformed listing is refused and records nothing" \
    "$([[ $RC -eq 2 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC"
run record-known --digest "$D" --listing "$L" --date 2026-12-09
check "a later record-known adds only the new ones, with their date" \
    "$(grep -qxF -- '- acct/gamma (first seen 2026-12-09)' "$D" && [[ "$(grep -c 'acct/alpha' "$D")" -eq 1 ]]; echo $?)"
check "record-known leaves the rest of the digest as it was" \
    "$(diff <(outside "$D" '## Known Repositories') <(outside "$T/before" '## Known Repositories') >/dev/null; echo $?)"
printf 'acct/twice\tfalse\tfalse\nacct/twice\tfalse\tfalse\n' > "$T/twice.tsv"
run new-repos --digest "$D" --listing "$T/twice.tsv"
check "a repository listed twice (overlapping pages) is printed once" "$([[ $RC -eq 0 && "$OUT" == acct/twice ]]; echo $?)" "rc=$RC out=$OUT"
printf 'group/sub/tool\tfalse\tfalse\n' > "$T/gl.tsv"
run new-repos --digest "$D" --listing "$T/gl.tsv" --filter 'tool'
check "a nested group path (path_with_namespace) is read and globbed by its last part" \
    "$([[ "$OUT" == "group/sub/tool" ]]; echo $?)" "rc=$RC out=$OUT err=$ERR"

echo "TEST: a failing producer leaves the file as it was"
# A shim on PATH that, for a call whose arguments hold $SHIM_MATCH, prints
# the first line of the real tool's output and fails: partial output. With
# SHIM_MODE=slow it waits 2 seconds, then runs the real tool.
mkdir -p "$T/bin"
for tool in awk sed; do
    real="$(command -v "$tool")"
    printf '%s\n' '#!/usr/bin/env bash' \
        "case \" \$* \" in *\"\$SHIM_MATCH\"*)" \
        "    if [[ \"\${SHIM_MODE:-}\" == slow ]]; then sleep 2; exec \"$real\" \"\$@\"; fi" \
        "    \"$real\" \"\$@\" | head -n 1; exit 1 ;; esac" \
        "exec \"$real\" \"\$@\"" > "$T/bin/$tool"
    chmod +x "$T/bin/$tool"
done
shim_run() {  # <match> <args...>
    local m="$1"; shift
    RC=0
    OUT="$(PATH="$T/bin:$PATH" SHIM_MATCH="$m" bash "$S" "$@" 2>"$T/err")" || RC=$?
    ERR="$(cat "$T/err")"
}
cp "$D" "$T/before"
printf 'acct/delta\tfalse\tfalse\n' > "$T/l2.tsv"
shim_run textfile= record-known --digest "$D" --listing "$T/l2.tsv" --date 2026-12-10
check "record-known: a failed producer exits non-zero and leaves the digest byte-identical" \
    "$([[ $RC -ne 0 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC $(head -3 "$D")"
shim_run textfile= suggest --file "$D" --url https://example.com/p --reason r
check "suggest: a failed producer leaves the digest byte-identical" \
    "$([[ $RC -ne 0 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC"
mkdir -p "$T/reg"
printf '%s\n' 'projects:' '  one:' '    type: inspiration' '    repo: a/one' '    description: One' > "$T/reg/inspiration_registry.yml"
printf '%s\n' 'kind: website' 'url: https://example.org/' 'description: A site' > "$T/reg/e.yml"
cp "$T/reg/inspiration_registry.yml" "$T/before"
shim_run 'mode=emit' register --registry "$T/reg/inspiration_registry.yml" --name two --entry-file "$T/reg/e.yml" --confirmed two
check "register: a failed producer leaves the registry byte-identical" \
    "$([[ $RC -ne 0 ]] && cmp -s "$T/reg/inspiration_registry.yml" "$T/before"; echo $?)" "rc=$RC"
mkdir -p "$T/reg/new"
shim_run 'mode=emit' register --registry "$T/reg/new/inspiration_registry.yml" --name two --entry-file "$T/reg/e.yml" --confirmed two
check "register: a failed producer creates no registry" \
    "$([[ $RC -ne 0 && ! -e "$T/reg/new/inspiration_registry.yml" ]]; echo $?)" "rc=$RC"
check "no temporary file is left beside the targets" \
    "$([[ -z "$(find "$T" -name '.inspiration_sources.*')" ]]; echo $?)"
# The replaced file keeps its mode without GNU `chmod --reference`: here
# every chmod fails, as that option does on macOS.
mkdir -p "$T/mode" "$T/nochmod"
printf '%s\n' '#!/usr/bin/env bash' 'exit 1' > "$T/nochmod/chmod"; chmod +x "$T/nochmod/chmod"
digest "$T/mode/inspiration_m_digest.md"; chmod 644 "$T/mode/inspiration_m_digest.md"
RC=0; PATH="$T/nochmod:$PATH" bash "$S" record-known --digest "$T/mode/inspiration_m_digest.md" --listing "$T/l2.tsv" --date 2026-12-10 2>"$T/err" || RC=$?
check "a replaced file keeps its mode with no chmod to call" \
    "$([[ $RC -eq 0 && "$(stat -c %a "$T/mode/inspiration_m_digest.md")" == 644 ]] && grep -qF 'acct/delta' "$T/mode/inspiration_m_digest.md"; echo $?)" \
    "rc=$RC mode=$(stat -c %a "$T/mode/inspiration_m_digest.md") $(cat "$T/err")"
# Interrupted while the producer runs: the temporary file is removed and
# the digest is left as it was.
mkdir -p "$T/intr"
digest "$T/intr/inspiration_i_digest.md"; cp "$T/intr/inspiration_i_digest.md" "$T/before"
(PATH="$T/bin:$PATH" SHIM_MATCH='textfile=' SHIM_MODE=slow \
    exec bash "$S" record-known --digest "$T/intr/inspiration_i_digest.md" --listing "$T/l2.tsv" --date 2026-12-10 2>/dev/null) &
intr_pid=$!
sleep 1
kill -TERM "$intr_pid" 2>/dev/null
wait "$intr_pid"; intr_rc=$?
sleep 2   # the producer, left running, finishes
check "a run stopped by TERM leaves no temporary file and the digest as it was" \
    "$([[ $intr_rc -ne 0 && -z "$(find "$T/intr" -name '.inspiration_sources.*')" ]] && cmp -s "$T/intr/inspiration_i_digest.md" "$T/before"; echo $?)" \
    "rc=$intr_rc $(ls -A "$T/intr")"

echo "TEST: last-visit and record-visit"
W="$T/inspiration_site_digest.md"
printf '%s\n' '# Inspiration Digest: site' '' 'Kind: website' 'URL: https://example.org/notes' \
    '' '## Pending Review' '' '## Roadmapped' '' '## Skipped' '' '## Deferred' > "$W"
run last-visit --digest "$W"
check "no visit yet: exit 1" "$([[ $RC -eq 1 && -z "$OUT" ]]; echo $?)" "rc=$RC"
run last-visit --digest "$T/inspiration_nosuch_digest.md"
check "no digest yet (step 6a runs before the first is written): exit 1, as a first visit" \
    "$([[ $RC -eq 1 && -z "$OUT" && ! -e "$T/inspiration_nosuch_digest.md" ]]; echo $?)" "rc=$RC $ERR"
CR="$T/inspiration_crlf_digest.md"
printf '# Inspiration Digest: crlf\r\n\r\n## Visits\r\n\r\n### 2026-11-01\r\n\r\nOld page.\r\n\r\n## Pending Review\r\n' > "$CR"
run last-visit --digest "$CR"
check "a CRLF digest's visit is read with no CR" \
    "$([[ $RC -eq 0 && "$OUT" == "### 2026-11-01"$'\n'"Old page." ]]; echo $?)" "rc=$RC $(printf '%q' "$OUT")"
printf 'Again.\n' > "$T/s0"
cp "$CR" "$T/before"
run record-visit --digest "$CR" --date 2026-11-01 --summary-file "$T/s0"
check "a CRLF digest's visit date is compared with no CR: the same date is refused" \
    "$([[ $RC -eq 2 ]] && cmp -s "$CR" "$T/before"; echo $?)" "rc=$RC"
printf 'The page lists two new posts on review loops.\n' > "$T/s1"
run record-visit --digest "$W" --date 2026-11-01 --summary-file "$T/s1"
check "record-visit: exit 0" "$RC" "$ERR"
printf 'A release note page was added.\nIt describes a plugin model.\n' > "$T/s2"
run record-visit --digest "$W" --date 2026-12-01 --summary-file "$T/s2"
run last-visit --digest "$W"
check "last-visit gives the newest of several" \
    "$([[ "$OUT" == "### 2026-12-01"$'\n'"A release note page was added."$'\n'"It describes a plugin model." ]]; echo $?)" "$OUT"
check "visits are newest last, a blank line between them" \
    "$([[ "$(section "$W" '## Visits')" == $'\n### 2026-11-01\n\nThe page lists two new posts on review loops.\n\n### 2026-12-01\n\nA release note page was added.\nIt describes a plugin model.' ]]; echo $?)" "$(cat "$W")"
cp "$W" "$T/before"
run record-visit --digest "$W" --date 2026-12-01 --summary-file "$T/s1"
check "a second visit on the same date is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)"
run record-visit --digest "$W" --date 2026-11-15 --summary-file "$T/s1"
check "a visit older than the newest is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)"
printf 'It says:\n> quoted page text\n' > "$T/q"
run record-visit --digest "$W" --date 2026-12-09 --summary-file "$T/q"
check "a quoted line is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)" "$ERR"
printf 'Code:\n```\nraw\n```\n' > "$T/f"
run record-visit --digest "$W" --date 2026-12-09 --summary-file "$T/f"
check "a code fence is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)" "$ERR"
for cc in $'a line\r## Skipped' $'a\tb' $'crlf\r'; do
    printf '%s\n' "$cc" > "$T/cc"
    run record-visit --digest "$W" --date 2026-12-09 --summary-file "$T/cc"
    check "a summary with a control character $(printf '%q' "$cc") is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)" "rc=$RC"
done
head -c 1201 /dev/zero | tr '\0' 'a' > "$T/long"
run record-visit --digest "$W" --date 2026-12-09 --summary-file "$T/long"
check "a summary over 1200 characters is refused" "$([[ $RC -eq 2 ]] && cmp -s "$W" "$T/before"; echo $?)" "$ERR"
head -c 1200 /dev/zero | tr '\0' 'a' > "$T/edge"
cp "$W" "$T/w2"
run record-visit --digest "$T/w2" --date 2026-12-09 --summary-file "$T/edge"
check "a summary of exactly 1200 characters is taken" "$RC" "$ERR"

echo "TEST: suggest"
R="$T/inspiration_registry.yml"
printf '%s\n' 'projects:' '  tracked:' '    type: inspiration' '    repo: someone/tracked-repo' \
    '    description: A tracked repository' '  notes:' '    kind: website' '    url: https://example.net/notes/' \
    '    description: A tracked site' > "$R"
mkdir -p "$T/private"
P="$T/private/private_list"
printf 'source quietname\n' > "$P"
sum_lists() { cksum "$R" "$P"; }
lists_before="$(sum_lists)"
cp "$D" "$T/before"
run suggest --file "$D" --url https://example.com/agents --reason "writes about review loops" --date 2026-12-09 --known "$R"
check "suggest to a digest: exit 0" "$RC" "$ERR"
check "suggest writes the marked line form" \
    "$(section "$D" '## Pending Review' | grep -qxF -- '- [suggested source] https://example.com/agents -- writes about review loops (suggested 2026-12-09)'; echo $?)" "$(cat "$D")"
check "suggest changes only the Pending Review section" \
    "$(diff <(outside "$D" '## Pending Review') <(outside "$T/before" '## Pending Review') >/dev/null; echo $?)"
check "the earlier Pending Review item stays" "$(section "$D" '## Pending Review' | grep -qF '`item`'; echo $?)"
cp "$D" "$T/before"
run suggest --file "$D" --url https://example.com/agents/ --reason again --known "$R"
check "a URL the digest already has: exit 4, nothing written" "$([[ $RC -eq 4 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$D" --url https://github.com/someone/tracked-repo --reason dup --known "$R"
check "a repository a registry tracks: exit 4" "$([[ $RC -eq 4 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$D" --url https://www.example.net/notes --reason dup --known "$R"
check "a website a registry tracks: exit 4" "$([[ $RC -eq 4 ]] && cmp -s "$D" "$T/before"; echo $?)" "rc=$RC"
# A match early in a long list: an early-exit `grep -q` at the end of a
# pipe under pipefail would read the producer's SIGPIPE as "not found".
BIG="$T/inspiration_big_digest.md"
{ printf '%s\n' '# Inspiration Digest: big' '' '## Pending Review' '' \
    '- [suggested source] https://example.com/early -- first (suggested 2026-12-01)'
  for i in $(seq 1 20000); do printf -- '- [suggested source] https://example.com/n%s -- r (suggested 2026-12-01)\n' "$i"; done
} > "$BIG"
cp "$BIG" "$T/before"
run suggest --file "$BIG" --url https://example.com/early --reason again
check "a URL early in a long digest: exit 4, nothing written" "$([[ $RC -eq 4 ]] && cmp -s "$BIG" "$T/before"; echo $?)" "rc=$RC"
BR="$T/big/inspiration_registry.yml"; mkdir -p "$T/big"
{ printf '%s\n' 'projects:' '  first:' '    kind: website' '    url: https://example.com/tracked-early' '    description: d'
  for i in $(seq 1 20000); do printf '  s%s:\n    kind: website\n    url: https://example.com/s%s\n    description: d\n' "$i" "$i"; done
} > "$BR"
run suggest --file "$BIG" --url https://example.com/tracked-early --reason dup --known "$BR"
check "a source early in a long registry: exit 4, nothing written" "$([[ $RC -eq 4 ]] && cmp -s "$BIG" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$R" --url https://example.com/x --reason r
check "a registry as target is refused" "$([[ $RC -eq 2 ]]; echo $?)"
run suggest --file "$P" --url https://example.com/x --reason r
check "a private list as target is refused" "$([[ $RC -eq 2 ]]; echo $?)"
ln -s "$R" "$T/inspiration_link_digest.md"
run suggest --file "$T/inspiration_link_digest.md" --url https://example.com/x --reason r
check "a link that leads to a registry is refused" "$([[ $RC -eq 2 ]]; echo $?)"
ln -s "$P" "$T/private/suggestions.md"
run suggest --file "$T/private/suggestions.md" --url https://example.com/x --reason r
check "a suggestions.md that leads to a private list is refused" "$([[ $RC -eq 2 ]]; echo $?)"
rm -f "$T/private/suggestions.md"
check "the registry and the private list are byte-identical" "$([[ "$(sum_lists)" == "$lists_before" ]]; echo $?)"
printf '# Inspiration Digest: bare\n\n## Skipped\n' > "$T/inspiration_bare_digest.md"
run suggest --file "$T/inspiration_bare_digest.md" --url https://example.com/x --reason r
check "a digest with no Pending Review is refused" "$([[ $RC -eq 2 ]]; echo $?)"
run suggest --file "$T/notes.md" --url https://example.com/x --reason r
check "any other file is refused" "$([[ $RC -eq 2 && ! -e "$T/notes.md" ]]; echo $?)"
# A private suggestions.md: a sandbox workspace (a git repository with the
# scripts private_folder.sh needs) and a HOME of its own, so the root's
# private folder is the default one under that HOME.
WS="$T/ws"
mkdir -p "$WS/.agent/scripts" "$WS/.agent/project_types" "$T/home"
for f in private_folder.sh session_root.sh _project_registry.sh _settings.sh inspiration_sources.sh; do
    cp "$SCRIPT_DIR/../$f" "$WS/.agent/scripts/"
done
cp -r "$SCRIPT_DIR/../../project_types/single_project" "$WS/.agent/project_types/"
printf '.agent/projects.local\n.agent/projects.d/\n.agent/settings.local\n.agent/scratchpad/\nworktrees/\n' > "$WS/.gitignore"
gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }
gitq -C "$WS" init --quiet && gitq -C "$WS" add -A && gitq -C "$WS" commit --quiet -m sandbox
runp() {  # <dir> <args...>: run the sandbox's script from <dir>
    local d="$1"; shift
    RC=0
    OUT="$(cd "$d" && HOME="$T/home" bash "$WS/.agent/scripts/inspiration_sources.sh" "$@" 2>"$T/err")" || RC=$?
    ERR="$(cat "$T/err")"
}
PF="$(cd "$WS" && HOME="$T/home" bash "$WS/.agent/scripts/private_folder.sh" path)"
SG="$PF/suggestions.md"
runp "$WS" suggest --file "$SG" --url https://github.com/someone/tracked-repo --reason dup --known "$R"
check "a duplicate leaves no new suggestions.md behind" "$([[ $RC -eq 4 && ! -e "$SG" ]]; echo $?)" "rc=$RC"
runp "$WS" suggest --file "$SG" --url https://example.com/quiet --reason "a related forum" --date 2026-12-09
check "suggest creates a private suggestions.md with Pending Review and Skipped" \
    "$([[ $RC -eq 0 ]] && grep -qx '## Skipped' "$SG" && section "$SG" '## Pending Review' | grep -qF '[suggested source] https://example.com/quiet'; echo $?)" "$ERR $(cat "$SG" 2>/dev/null)"
check "the new suggestions.md is not readable by others" "$([[ "$(stat -c %a "$SG")" == 600 ]]; echo $?)"
mkdir -p "$T/elsewhere"
runp "$WS" suggest --file "$T/elsewhere/suggestions.md" --url https://example.com/x --reason r
check "a suggestions.md outside the private folder is refused, not created" \
    "$([[ $RC -eq 2 && ! -e "$T/elsewhere/suggestions.md" ]]; echo $?)" "rc=$RC $ERR"
runp "$WS" suggest --file "$WS/suggestions.md" --url https://example.com/x --reason r
check "a suggestions.md in the work tree is refused, not created" \
    "$([[ $RC -eq 2 && ! -e "$WS/suggestions.md" ]]; echo $?)" "rc=$RC"
runp "$T" suggest --file "$SG" --url https://example.com/x --reason r --root "$WS"
check "--root names the root whose private folder is checked" "$RC" "$ERR"
mkdir -p "$PF/sub"
runp "$WS" suggest --file "$PF/sub/suggestions.md" --url https://example.com/x2 --reason r
check "a suggestions.md in a folder below the private folder is refused" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC"
: > "$T/elsewhere/suggestions.md"; cp "$SG" "$T/sg.keep"; rm -f "$SG"; ln -s "$T/elsewhere/suggestions.md" "$SG"
runp "$WS" suggest --file "$SG" --url https://example.com/x3 --reason r
check "a suggestions.md link that leads out of the private folder is refused" \
    "$([[ $RC -eq 2 && ! -s "$T/elsewhere/suggestions.md" ]]; echo $?)" "rc=$RC"
rm -f "$SG"; mv "$T/sg.keep" "$SG"
printf '%s\n' 'https://example.com/web' > "$T/url.txt"
printf '%s\n' 'a forum $(touch '"$T"'/pwned) and `touch '"$T"'/pwned2`' > "$T/reason.txt"
runp "$WS" suggest --file "$SG" --url-file "$T/url.txt" --reason-file "$T/reason.txt"
check "--url-file and --reason-file: the text is written as it is, nothing in it runs" \
    "$([[ $RC -eq 0 && ! -e "$T/pwned" && ! -e "$T/pwned2" ]] && grep -qF -- "https://example.com/web -- a forum \$(touch $T/pwned) and \`touch $T/pwned2\`" "$SG"; echo $?)" "rc=$RC $ERR"
runp "$WS" suggest --file "$SG" --url-file "$T/url.txt" --url https://example.com/z --reason r
check "--url and --url-file together are refused" "$([[ $RC -eq 2 ]]; echo $?)"
printf 'a\nb\n' > "$T/reason2.txt"
runp "$WS" suggest --file "$SG" --url https://example.com/z --reason-file "$T/reason2.txt"
check "a reason file of two lines is refused" "$([[ $RC -eq 2 ]]; echo $?)"
printf '%s\n' '# Suggested sources' '' '## Pending Review' '' '## Skipped' '' \
    '- [suggested source] https://example.com/declined -- no thanks (suggested 2026-11-01) -- no (2026-11-02)' > "$SG"
cp "$SG" "$T/before"
runp "$WS" suggest --file "$SG" --url https://example.com/declined --reason again
check "a source declined before (in Skipped) is not suggested again" "$([[ $RC -eq 4 ]] && cmp -s "$SG" "$T/before"; echo $?)"
runp "$WS" suggest --file "$SG" --url 'https://example.com/a b' --reason r
check "a URL with a blank is refused" "$([[ $RC -eq 2 ]]; echo $?)"
runp "$WS" suggest --file "$SG" --url https://example.com/y --reason $'two\nlines'
check "a reason of two lines is refused" "$([[ $RC -eq 2 ]] && cmp -s "$SG" "$T/before"; echo $?)"
for rs in $'a lone CR\r## Skipped' $'a\ttab' '   '; do
    runp "$WS" suggest --file "$SG" --url https://example.com/y --reason "$rs"
    check "a reason $(printf '%q' "$rs") is refused" "$([[ $RC -eq 2 ]] && cmp -s "$SG" "$T/before"; echo $?)" "rc=$RC"
done
printf 'a reason\r\n' > "$T/reason_crlf"
runp "$WS" suggest --file "$SG" --url https://example.com/y --reason-file "$T/reason_crlf"
check "a CRLF reason file is refused (its CR would stay)" "$([[ $RC -eq 2 ]] && cmp -s "$SG" "$T/before"; echo $?)" "rc=$RC"

echo "TEST: searchable (what counts as private for a web search)"
# The rule of .agent/knowledge/private_research.md, Searching: is-private 0
# private, 3 public, 1 public only with a public registry entry, 2 stop;
# search terms are checked against the private topics and sources.
SR="$T/sr/inspiration_registry.yml"; mkdir -p "$T/sr"
printf '%s\n' 'projects:' '  tracked:' "    url: 'https://example.org/t'" '  hush:' "    url: 'https://example.org/h'" > "$SR"
printf '%s\n' 'source hush' 'topic secret plans' 'public openthing' > "$PF/private_list"
for c in 'tracked 0 a public registry entry with no answer on the list' \
         'hush 1 a public registry entry the list holds as private' \
         'stray 1 an entry neither answered public nor in the public registry' \
         'openthing 0 an entry the list answers as public'; do
    read -r n want what <<< "$c"
    runp "$WS" searchable --registry "$SR" --name "$n"
    check "searchable: $what: exit $want" "$([[ $RC -eq $want ]]; echo $?)" "rc=$RC $ERR"
done
runp "$WS" searchable --registry "$T/sr/none/inspiration_registry.yml" --name tracked
check "searchable: no public registry yet: an unanswered entry counts as private" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
printf '%s\n' 'review loops' 'skills architecture' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: public search terms: exit 0" "$RC" "$ERR"
printf '%s\n' 'review loops' 'Secret Plans' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: a term that is a private topic stops the search (exit 1)" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
printf '%s\n' 'tools like hush for review' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: a term naming a private source stops the search (exit 1)" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
check "searchable: the refusal does not print the private name" "$([[ "$ERR" != *hush* ]]; echo $?)" "$ERR"
printf '%s\n' 'open source tools for our secret plans review' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: a private topic inside a longer term stops the search (exit 1)" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
check "searchable: that refusal does not print the topic" "$([[ "$ERR" != *secret* ]]; echo $?)" "$ERR"
printf '%s\n' 'review loops' 'Tools For SECRET PLANSWORK' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: a private topic in another letter case, inside a word, stops the search" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
printf '%s\n' 'hushpuppy recipes' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: a private source's name inside a longer word stops the search" "$([[ $RC -eq 1 ]]; echo $?)" "rc=$RC $ERR"
# python3 hidden from PATH: the stop names python3, not an unreadable list.
NOPY="$T/nopy-bin"
mkdir -p "$NOPY"
for t in bash git grep sed dirname basename cat tr cut sort mkdir stat readlink realpath head tail wc mktemp env uname id awk date; do
    tp="$(command -v "$t" 2>/dev/null)" && [[ "$tp" == /* ]] && ln -sf "$tp" "$NOPY/$t"
done
printf '%s\n' 'review loops' > "$T/terms"
RC=0
(cd "$WS" && PATH="$NOPY" HOME="$T/home" "$BASH" "$WS/.agent/scripts/inspiration_sources.sh" searchable --terms-file "$T/terms" >"$T/out" 2>"$T/err") || RC=$?
ERR="$(cat "$T/err")"
check "searchable without python3: exit 2 (stop)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC $ERR"
check "searchable without python3: names python3, not an unreadable list" "$([[ "$ERR" == *python3* && "$ERR" != *"cannot be read"* ]]; echo $?)" "$ERR"
check "searchable without python3: no list text printed" "$([[ "$ERR" != *hush* && "$ERR" != *secret* && "$(cat "$T/out")" != *secret* ]]; echo $?)" "$ERR"
printf '%s\n' 'secret sharing schemes' 'plans for review loops' > "$T/terms"
runp "$WS" searchable --terms-file "$T/terms"
check "searchable: terms holding no whole topic or source still pass (exit 0)" "$RC" "$ERR"
chmod 000 "$PF/private_list"
runp "$WS" searchable --registry "$SR" --name tracked
check "searchable: a list that cannot be read stops (exit 2)" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC $ERR"
chmod 600 "$PF/private_list"
rm -f "$PF/private_list"

printf '# Suggested sources\r\n\r\n## Pending Review\r\n\r\n## Skipped\r\n' > "$SG"
runp "$WS" suggest --file "$SG" --url https://example.com/crlf --reason r
check "a CRLF Pending Review heading is found: no second one is written" \
    "$([[ $RC -eq 0 && "$(grep -c '^## Pending Review' "$SG")" -eq 1 ]] && grep -qF 'https://example.com/crlf' "$SG"; echo $?)" "rc=$RC $(cat -A "$SG")"
# A target readlink cannot resolve is refused, never checked by its
# unresolved path: here a dangling suggestions.md link in the private folder
# leads out of it, and readlink fails on it.
mkdir -p "$T/rl" "$T/elsewhere/new"
real_readlink="$(command -v readlink)"
printf '%s\n' '#!/usr/bin/env bash' "case \" \$* \" in *\"\$SHIM_MATCH\"*) exit 1 ;; esac" "exec \"$real_readlink\" \"\$@\"" > "$T/rl/readlink"
chmod +x "$T/rl/readlink"
mv "$SG" "$T/sg.keep"; ln -s "$T/elsewhere/new/suggestions.md" "$SG"
RC=0; (cd "$WS" && HOME="$T/home" PATH="$T/rl:$PATH" SHIM_MATCH="-f -- $SG" \
    bash "$WS/.agent/scripts/inspiration_sources.sh" suggest --file "$SG" --url https://example.com/rl --reason r 2>"$T/err") || RC=$?
check "a target readlink cannot resolve is refused, nothing written through the link" \
    "$([[ $RC -eq 2 && ! -e "$T/elsewhere/new/suggestions.md" ]]; echo $?)" "rc=$RC $(cat "$T/err")"
rm -f "$SG"; mv "$T/sg.keep" "$SG"
CK="$T/inspiration_ck_digest.md"
printf '%s\n' '# Inspiration Digest: ck' '' '## Known Repositories  ' '' '- acct/alpha (first seen 2026-12-01)' '' '## Pending Review' > "$CK"
printf 'acct/alpha\tfalse\tfalse\nacct/new\tfalse\tfalse\n' > "$T/ck.tsv"
run record-known --digest "$CK" --listing "$T/ck.tsv" --date 2026-12-09
check "a Known Repositories heading with trailing blanks is found: no second one is written" \
    "$([[ $RC -eq 0 && "$(grep -c '^## Known Repositories' "$CK")" -eq 1 ]] && grep -qxF -- '- acct/new (first seen 2026-12-09)' "$CK"; echo $?)" "rc=$RC $(cat "$CK")"

PU="$T/inspiration_punct_digest.md"
printf '%s\n' '# Inspiration Digest: punct' '' '## Pending Review' '' '- an item (see https://example.com/paren).' > "$PU"
cp "$PU" "$T/before"
run suggest --file "$PU" --url https://example.com/paren --reason again
check "a URL followed by ')' and '.' in the text is found as already there" "$([[ $RC -eq 4 ]] && cmp -s "$PU" "$T/before"; echo $?)" "rc=$RC"
# Both sides of the compare are read the same way: a suggestion line's URL
# whole, a URL in prose less the punctuation that ends it.
UD="$T/ud"; mkdir -p "$UD"
UG="$UD/inspiration_u_digest.md"
printf '%s\n' '# Inspiration Digest: u' '' '## Pending Review' '' '- see https://example.com/wiki/Baz_(qux).' '' '## Skipped' '' \
    '- [suggested source] https://example.com/topic! -- r (suggested 2026-11-01) -- no (2026-11-02)' > "$UG"
run suggest --file "$UG" --url 'https://example.com/wiki/Foo_(bar)' --reason r --date 2026-12-09
cp "$UG" "$T/before"
run suggest --file "$UG" --url 'https://example.com/wiki/Foo_(bar)' --reason again
check "a URL ending in ')' suggested again: exit 4, not written twice" \
    "$([[ $RC -eq 4 ]] && cmp -s "$UG" "$T/before" && [[ "$(grep -c 'Foo_(bar)' "$UG")" -eq 1 ]]; echo $?)" "rc=$RC"
run suggest --file "$UG" --url 'https://example.com/wiki/Baz_(qux)' --reason again
check "a URL with balanced brackets in prose, then '.', is found" "$([[ $RC -eq 4 ]] && cmp -s "$UG" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$UG" --url 'https://example.com/topic!' --reason again
check "a declined URL ending in '!' is found as declined" "$([[ $RC -eq 4 ]] && cmp -s "$UG" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$UG" --url 'https://example.com/topic' --reason other
check "a different URL that a declined one ends with '!' after is not taken for it" \
    "$([[ $RC -eq 0 ]] && grep -qF -- '- [suggested source] https://example.com/topic -- other' "$UG"; echo $?)" "rc=$RC $ERR"
# A suggestion declined in one digest is not suggested again to another.
UG2="$UD/inspiration_u2_digest.md"
printf '%s\n' '# Inspiration Digest: u2' '' '## Pending Review' '' '## Skipped' > "$UG2"
cp "$UG2" "$T/before"
run suggest --file "$UG2" --url 'https://example.com/topic!' --reason again
check "a URL declined in another digest of the folder: exit 4, nothing written" "$([[ $RC -eq 4 ]] && cmp -s "$UG2" "$T/before"; echo $?)" "rc=$RC"
UK="$T/uk"; mkdir -p "$UK"
printf '%s\n' '# Inspiration Digest: k' '' '## Pending Review' '' '## Skipped' > "$UK/inspiration_k_digest.md"
cp "$UK/inspiration_k_digest.md" "$T/before"
run suggest --file "$UK/inspiration_k_digest.md" --url 'https://example.com/wiki/Foo_(bar)' --reason again --known "$UD/inspiration_registry.yml"
check "a URL pending in a digest beside a --known registry: exit 4" \
    "$([[ $RC -eq 4 ]] && cmp -s "$UK/inspiration_k_digest.md" "$T/before"; echo $?)" "rc=$RC"
run suggest --file "$UK/inspiration_k_digest.md" --url 'https://example.com/wiki/Baz_(qux)' --reason r --known "$UD/inspiration_registry.yml"
check "a URL only in another digest's prose is not taken as suggested" "$RC" "$ERR"
cp "$PU" "$T/before"
QC="$T/qc/inspiration_registry.yml"; mkdir -p "$T/qc"
printf '%s\n' 'projects:' '  qc:' '    kind: website' '    url: "https://example.com/qc" # a note' '    description: d' > "$QC"
run suggest --file "$PU" --url https://example.com/qc --reason dup --known "$QC"
check "a quoted registry url with an inline comment is found as tracked" "$([[ $RC -eq 4 ]] && cmp -s "$PU" "$T/before"; echo $?)" "rc=$RC"

echo "TEST: a settled line of a private add"
SD="$T/settled/inspiration_pub_digest.md"; mkdir -p "$T/settled"
printf '%s\n' '# Inspiration Digest: pub' '' '## Pending Review' '' '## Roadmapped' '' \
    '- [suggested source] settled: added (2026-12-09)' '- [new repository] settled: followed (2026-12-09)' '' '## Skipped' > "$SD"
cp "$SD" "$T/before"
printf '%s\n' 'https://example.org/fresh' > "$T/settled/u"; printf '%s\n' 'a reason' > "$T/settled/r"
run suggest --file "$SD" --url-file "$T/settled/u" --reason-file "$T/settled/r" --date 2026-12-10
check "suggest still adds a new URL beside settled lines" \
    "$([[ $RC -eq 0 ]] && grep -qxF -- '- [suggested source] https://example.org/fresh -- a reason (suggested 2026-12-10)' "$SD"; echo $?)" "rc=$RC $ERR"
check "the settled lines are kept as written, with no URL" \
    "$([[ "$(grep -c 'settled: ' "$SD")" -eq 2 ]] && ! grep 'settled: ' "$SD" | grep -q 'https\?:'; echo $?)"

echo "TEST: the skill passes web text in files"
SKILL="$SCRIPT_DIR/../../../.claude/skills/inspiration-tracker/SKILL.md"
check "SKILL.md never passes --url or --reason on a command line" \
    "$(! grep -nE -- '--(url|reason) ' "$SKILL" >/dev/null; echo $?)" "$(grep -nE -- '--(url|reason) ' "$SKILL")"
check "SKILL.md's suggest calls use --url-file and --reason-file" \
    "$([[ "$(grep -c -- 'suggest --file' "$SKILL")" -ge 2 && "$(grep -c -- '--url-file "<url file>" --reason-file "<reason file>"' "$SKILL")" -eq "$(grep -c -- 'suggest --file' "$SKILL")" ]]; echo $?)"

check "SKILL.md pastes registry fields single-quoted, never bare or double-quoted" \
    "$(! grep -nE -- '-R <repo>|="<(repo|host|account|url)>"|"https://<host>|--(filter|name|confirmed) "<' "$SKILL" >/dev/null; echo $?)" \
    "$(grep -nE -- '-R <repo>|="<(repo|host|account|url)>"|"https://<host>|--(filter|name|confirmed) "<' "$SKILL")"

echo "TEST: the private rules are stated once"
DESIGN="$SCRIPT_DIR/../../../docs/design.md"
PRK="$SCRIPT_DIR/../../knowledge/private_research.md"
check "private_research.md defines what counts as private for a search" \
    "$(grep -qF 'This is the one definition of what counts as private for a search' "$PRK"; echo $?)"
check "SKILL.md step 7a refers to it and runs searchable, with no rule of its own" \
    "$(grep -qF 'defined once, in `private_research.md` (Searching)' "$SKILL" && grep -qF 'inspiration_sources.sh" searchable' "$SKILL" \
        && ! grep -qE 'does not answer as public|counts as private here' "$SKILL"; echo $?)"
check "design.md refers to it" "$(grep -qF '`.agent/knowledge/private_research.md` (Searching)' "$DESIGN"; echo $?)"
check "a private website is fetched only with curl (step 6a and private_research.md)" \
    "$(grep -qF 'a private one only with `curl`' "$SKILL" && grep -qF 'A private website is fetched with `curl`' "$PRK"; echo $?)"

check "a source added as private is settled in a public digest without its name (steps 7 and 9)" \
    "$(grep -qF 'with the date and without the private name, never "added as' "$SKILL" \
        && grep -qF 'for a source added as private, as "added" or "followed" with no' "$SKILL"; echo $?)"

# Every web search goes through searchable: each step that says "search
# the web" names it within the next lines, and the rule covers steps 1 and 11.
UNCHECKED="$(awk '
    { line[NR] = $0 }
    END {
        for (i = 1; i <= NR; i++) if (tolower(line[i]) ~ /search the web/) {
            ok = 0
            for (j = i; j <= i + 4 && j <= NR; j++) if (line[j] ~ /`searchable`|inspiration_sources.sh" searchable/) ok = 1
            if (!ok) print i ": " line[i]
        }
    }' "$SKILL")"
check "every \"search the web\" step in SKILL.md names searchable" "$([[ -z "$UNCHECKED" && "$(grep -ciF 'search the web' "$SKILL")" -ge 2 ]]; echo $?)" "$UNCHECKED"
check "Searching the web covers step 1 and step 11, and asks before searching the owner's own private terms" \
    "$(grep -qF 'in this step, in the empty-registry menu (step 1) and in the add flow' "$SKILL" \
        && grep -qF 'Terms you chose always go through' "$SKILL" \
        && grep -qF 'search only when he says yes to searching them anyway' "$SKILL"; echo $?)"
# A source added as private leaves a settled line with no URL or reason.
SETTLED="$(grep -E '^- \[(suggested source|new repository)\] settled: ' "$SKILL")"
check "the settled lines of a private add carry only the date" \
    "$([[ "$(wc -l <<< "$SETTLED")" -eq 2 ]] && ! grep -qE 'https?:|<name>|<url>| -- ' <<< "$SETTLED" \
        && grep -qxF -- '- [suggested source] settled: added (YYYY-MM-DD)' <<< "$SETTLED" \
        && grep -qxF -- '- [new repository] settled: followed (YYYY-MM-DD)' <<< "$SETTLED"; echo $?)" "$SETTLED"
check "the settled line drops the URL and reason" "$(grep -qF 'Its URL, repository and reason are dropped too' "$SKILL"; echo $?)"
# curl never globs a URL from a registry or the web.
NOGLOB="$(grep -nE '(^|[^-])\bcurl -' "$SKILL" | grep -vE 'curl -g' || true)"
check "every curl the skill runs has -g (--globoff)" "$([[ -z "$NOGLOB" && "$(grep -cE '\bcurl -g' "$SKILL")" -ge 4 ]]; echo $?)" "$NOGLOB"
check "a repository on another host is checked with ls-remote --exit-code" \
    "$(grep -qF "git ls-remote --exit-code 'https://<host>/<path>.git' HEAD" "$SKILL" && ! grep -qE 'git ls-remote [^-]' "$SKILL"; echo $?)"
check "step 6a says what a second visit on the same day does" \
    "$(grep -qF 'A second visit on the same day is' "$SKILL" && grep -qF "the day's first summary stands" "$SKILL"; echo $?)"

check "step 7a: only a run the owner started searches; a dispatched run makes no search" \
    "$(grep -qF 'unattended run makes no search' "$SKILL" && ! grep -qF 'Optional, and only in a run the owner started' "$SKILL"; echo $?)"
check "step 5a says a GitLab fork of a private upstream is listed as an original" \
    "$(grep -qF 'so a fork of a private repository is listed as an original' "$SKILL"; echo $?)"

echo "TEST: --help"
run --help
check "--help prints the whole usage: register's description and the exit codes" \
    "$([[ $RC -eq 2 && "$ERR" == Usage:* && "$ERR" == *"the skill's (step 11)"* && "$ERR" == *"10 baseline (new-repos)"* && "$ERR" != *"Run the tests"* ]]; echo $?)"

echo "TEST: clone-dir"
run clone-dir --host github.com --repo a/b
check "github.com keeps the inspiration/<owner>/<repo> form" "$([[ "$OUT" == inspiration/a/b ]]; echo $?)" "$OUT"
run clone-dir --host GitLab.com --repo a/b
gl="$OUT"
check "another host is filed under its name" "$([[ "$gl" == inspiration/gitlab.com/a/b ]]; echo $?)" "$gl"
check "a GitLab a/b and a GitHub a/b never share a folder" "$([[ "$gl" != inspiration/a/b ]]; echo $?)"
run clone-dir --host git.sr.ht --repo '~someone/tool'
check "a sourcehut ~owner/repo is taken" "$([[ $RC -eq 0 && "$OUT" == 'inspiration/git.sr.ht/~someone/tool' ]]; echo $?)" "rc=$RC $OUT"
run clone-dir --host git.sr.ht --repo 'some~one/tool'
check "a '~' inside the owner is refused" "$([[ $RC -eq 2 ]]; echo $?)"
run clone-dir --host codeberg.org --repo a/../b
check "a '..' segment is refused" "$([[ $RC -eq 2 ]]; echo $?)"
run clone-dir --host 'bad host' --repo a/b
check "a host with a blank is refused" "$([[ $RC -eq 2 ]]; echo $?)"

echo "TEST: register"
E="$T/entry.yml"
printf '%s\n' 'kind: account' 'host: codeberg.org' 'account: someone' 'filter: include-forks' \
    'description: An account' 'interest_areas:' '  - review loops' > "$E"
NR_="$T/new/inspiration_registry.yml"; mkdir -p "$T/new"
run register --registry "$NR_" --name acct --entry-file "$E"
check "no --confirmed: refused, nothing written" "$([[ $RC -eq 2 && ! -e "$NR_" ]]; echo $?)"
run register --registry "$NR_" --name acct --entry-file "$E" --confirmed other
check "a wrong --confirmed: refused, nothing written" "$([[ $RC -eq 2 && ! -e "$NR_" ]]; echo $?)"
run register --registry "$NR_" --name acct --entry-file "$E" --confirmed acct
check "--confirmed equal to --name: appended (registry created)" \
    "$([[ $RC -eq 0 ]] && grep -qx 'projects:' "$NR_" && grep -qx '  acct:' "$NR_" && grep -qxF "      - 'review loops'" "$NR_"; echo $?)" "$ERR"
# While a new registry is being written it does not exist yet: it appears
# whole or not at all, so no reader (and no second step of the same
# write) can find it half made.
mkdir -p "$T/slow"
(PATH="$T/bin:$PATH" SHIM_MATCH='mode=emit' SHIM_MODE=slow \
    bash "$S" register --registry "$T/slow/inspiration_registry.yml" --name acct --entry-file "$E" --confirmed acct 2>/dev/null) &
slow_pid=$!
sleep 1
early=1; [[ -e "$T/slow/inspiration_registry.yml" ]] || early=0
wait "$slow_pid"; slow_rc=$?
check "a new registry does not exist until it is written whole" "$early"
check "the new registry then starts with projects: and holds the entry" \
    "$([[ $slow_rc -eq 0 && "$(head -n 1 "$T/slow/inspiration_registry.yml")" == projects: ]] && grep -qx '  acct:' "$T/slow/inspiration_registry.yml"; echo $?)" "rc=$slow_rc"
cp "$NR_" "$T/before"
run register --registry "$NR_" --name acct --entry-file "$E" --confirmed acct
check "a name the registry has is refused" "$([[ $RC -eq 2 ]] && cmp -s "$NR_" "$T/before"; echo $?)"
printf '%s\n' 'kind: website' 'description: no url' > "$T/bad.yml"
run register --registry "$NR_" --name site --entry-file "$T/bad.yml" --confirmed site
check "a website entry with no url is refused" "$([[ $RC -eq 2 ]] && cmp -s "$NR_" "$T/before"; echo $?)"
printf '%s\n' 'kind: website' 'url: https://example.org/' 'description: A site' > "$T/site.yml"
run register --registry "$NR_" --name site --entry-file "$T/site.yml" --confirmed site
check "a second entry is appended after the first" \
    "$([[ $RC -eq 0 && "$(grep -c '^  [a-z]*:$' "$NR_")" -eq 2 ]] && head -c "$(stat -c %s "$T/before")" "$NR_" | cmp -s - "$T/before"; echo $?)" "$ERR"
QR="$T/quote/inspiration_registry.yml"; mkdir -p "$T/quote"
printf '%s\n' 'kind: website' 'url: https://example.org/q' "description: Review: loops # it's *bold*" \
    'interest_areas:' '  - &anchor item' '  - "already: quoted"' > "$T/q.yml"
run register --registry "$QR" --name q --entry-file "$T/q.yml" --confirmed q
check "values with ': ', ' #', a quote or a leading & are written as single-quoted scalars" \
    "$([[ $RC -eq 0 ]] && grep -qxF "    description: 'Review: loops # it''s *bold*'" "$QR" \
        && grep -qxF "      - '&anchor item'" "$QR" && grep -qxF "      - 'already: quoted'" "$QR" \
        && grep -qxF "    url: 'https://example.org/q'" "$QR"; echo $?)" "$ERR $(cat "$QR" 2>/dev/null)"
check "no value is written double-quoted" "$(! grep -qE ': "|- "' "$QR"; echo $?)" "$(cat "$QR")"
if python3 -c 'import yaml' 2>/dev/null; then
    check "the registry parses back to the strings given" \
        "$(python3 -c 'import sys, yaml
e = yaml.safe_load(open(sys.argv[1]))["projects"]["q"]
sys.exit(0 if e["description"] == "Review: loops # it'"'"'s *bold*" and e["interest_areas"] == ["&anchor item", "already: quoted"] else 1)' "$QR"; echo $?)"
fi
run suggest --file "$T/inspiration_acct_digest.md" --url https://example.org/q --reason dup --known "$QR"
check "a quoted url is still found as tracked" "$([[ $RC -eq 4 ]]; echo $?)" "rc=$RC"
cp "$QR" "$T/before"
for bad in 'interest_areas: [a, b]' 'description: |' 'description: "unbalanced' '  - orphan item' 'Description: capital key'; do
    printf '%s\n' 'kind: website' 'url: https://example.org/b' 'description: d2' > "$T/b.yml"
    [[ "$bad" == description:* ]] && printf '%s\n' 'kind: website' 'url: https://example.org/b' > "$T/b.yml"
    printf '%s\n' "$bad" >> "$T/b.yml"
    run register --registry "$QR" --name b --entry-file "$T/b.yml" --confirmed b
    check "an entry line '$bad' is refused, nothing written" "$([[ $RC -eq 2 ]] && cmp -s "$QR" "$T/before"; echo $?)" "rc=$RC"
done
run register --registry "$T/other.yml" --name site --entry-file "$T/site.yml" --confirmed site
check "a file not named inspiration_registry.yml is refused" "$([[ $RC -eq 2 && ! -e "$T/other.yml" ]]; echo $?)"

mkdir -p "$T/lk"
printf '%s\n' 'projects:' '  one:' "    url: 'https://example.org/one'" > "$T/lk/other.yml"
ln -s other.yml "$T/lk/inspiration_registry.yml"
cp "$T/lk/other.yml" "$T/before"
run register --registry "$T/lk/inspiration_registry.yml" --name site --entry-file "$T/site.yml" --confirmed site
check "a registry name that links to another file is refused, the file unchanged" \
    "$([[ $RC -eq 2 ]] && cmp -s "$T/lk/other.yml" "$T/before"; echo $?)" "rc=$RC"
mkdir -p "$T/noln" "$T/lnfail"
printf '%s\n' '#!/usr/bin/env bash' 'exit 1' > "$T/noln/ln"; chmod +x "$T/noln/ln"
RC=0; PATH="$T/noln:$PATH" bash "$S" register --registry "$T/lnfail/inspiration_registry.yml" --name site \
    --entry-file "$T/site.yml" --confirmed site 2>"$T/err" || RC=$?
check "a hard link that cannot be made is reported as that, not as a registry made meanwhile" \
    "$([[ $RC -eq 2 && ! -e "$T/lnfail/inspiration_registry.yml" ]] && grep -qF 'without hard links' "$T/err" \
        && [[ -z "$(find "$T/lnfail" -name '.inspiration_sources.*')" ]]; echo $?)" "rc=$RC $(cat "$T/err")"
run register --registry "$T/nosuch/inspiration_registry.yml" --name site --entry-file "$T/site.yml" --confirmed site
check "a missing records folder is refused, saying to create it" \
    "$([[ $RC -eq 2 && ! -e "$T/nosuch" && "$ERR" == *"create the records folder first"* ]]; echo $?)" "rc=$RC $ERR"

echo "TEST: register writes YAML with no escapes"
cp "$QR" "$T/before"
# A double-quoted value is YAML with escapes: `\q` is an error and `\x61`
# reads as `a`, while dedupe reads the text as written. Only a
# double-quoted value with no backslash is taken; a control character
# never is.
for bad in 'description: "a \q b"' 'description: "\x61"' $'description: a\tb' $'description: a b\r' $'interest_areas:\n  - a\x01b'; do
    printf '%s\n' 'kind: website' 'url: https://example.org/b' > "$T/b.yml"
    printf '%s\n' "$bad" >> "$T/b.yml"
    [[ "$bad" == interest_areas:* ]] && printf '%s\n' 'description: d' >> "$T/b.yml"
    run register --registry "$QR" --name b --entry-file "$T/b.yml" --confirmed b
    check "an entry line $(printf '%q' "$bad") is refused, nothing written" "$([[ $RC -eq 2 ]] && cmp -s "$QR" "$T/before"; echo $?)" "rc=$RC"
done
RT="$T/rt/inspiration_registry.yml"; mkdir -p "$T/rt"
printf '%s\n' 'kind: website' 'url: https://en.example.org/wiki/Foo_(bar)?a=1&b=2#x' \
    "description: It's a \"test\" with a \\ backslash: # and more" \
    'interest_areas:' '  - "double, no escape"' "  - 'single ''inner'''" '  - plain: colon' > "$T/rt1.yml"
printf '%s\n' 'kind: repository' 'type: inspiration' 'host: codeberg.org' 'repo: ~some.one/tool_x' \
    "description: '\\x61 stays four characters'" > "$T/rt2.yml"
printf '%s\n' 'kind: account' 'host: gitlab.example.org:8443' 'account: some-group' 'filter: agent-* include-forks' \
    'description: "An account"' > "$T/rt3.yml"
rc_all=0
for i in 1 2 3; do
    run register --registry "$RT" --name "rt$i" --entry-file "$T/rt$i.yml" --confirmed "rt$i"
    [[ $RC -eq 0 ]] || { rc_all=1; echo "    rt$i: $ERR"; }
done
check "entries with quotes, backslashes and URL punctuation are taken" "$rc_all"
if python3 -c 'import yaml' 2>/dev/null; then
    check "the written registry round-trips through PyYAML to the strings given" \
        "$(python3 -c 'import sys, yaml
p = yaml.safe_load(open(sys.argv[1]))["projects"]
want = {
    "rt1": {"kind": "website", "url": "https://en.example.org/wiki/Foo_(bar)?a=1&b=2#x",
            "description": "It'"'"'s a \"test\" with a \\ backslash: # and more",
            "interest_areas": ["double, no escape", "single '"'"'inner'"'"'", "plain: colon"]},
    "rt2": {"kind": "repository", "type": "inspiration", "host": "codeberg.org", "repo": "~some.one/tool_x",
            "description": "\\x61 stays four characters"},
    "rt3": {"kind": "account", "host": "gitlab.example.org:8443", "account": "some-group",
            "filter": "agent-* include-forks", "description": "An account"},
}
sys.exit(0 if p == want else print(p) or 1)' "$RT"; echo $?)"
    # What dedupe reads of each identifier is what PyYAML reads: each value
    # PyYAML gives is found as already tracked.
    rc_all=0
    while IFS= read -r u; do
        printf '%s\n' "$u" > "$T/rt_url"
        run suggest --file "$T/inspiration_acct_digest.md" --url-file "$T/rt_url" --reason dup --known "$RT"
        [[ $RC -eq 4 ]] || { rc_all=1; echo "    $u: rc=$RC $ERR"; }
    done < <(python3 -c 'import sys, yaml
p = yaml.safe_load(open(sys.argv[1]))["projects"]
print(p["rt1"]["url"])
print("https://" + p["rt2"]["host"] + "/" + p["rt2"]["repo"])
print("https://" + p["rt3"]["host"] + "/" + p["rt3"]["account"])' "$RT")
    check "dedupe reads each identifier as PyYAML does" "$rc_all"
else
    echo "  SKIP: PyYAML is not installed; the round-trip checks did not run"
fi

echo "TEST: the field allowlists"
# Every field the skill pastes into a command passes an allowlist first.
NV="$T/nv/inspiration_registry.yml"; mkdir -p "$T/nv"
printf '%s\n' 'projects:' '  one:' "    url: 'https://example.org/one'" > "$NV"
cp "$NV" "$T/before"
for bad in 'repo: a/$(touch x)' 'repo: a/`touch x`' 'repo: a/../b' 'repo: justone' 'url: file:///etc/passwd' \
    'url: http://example.org/' 'url: https://example.org/$(id)' "url: 'https://example.org/a''b'" 'url: https://user@example.org/' \
    'host: bad host' 'host: -bad.example' 'account: a/b' 'account: $(id)' 'filter: x; touch y' 'filter: $HOME' \
    'url: https://example.org/a[1-9]'; do
    case "$bad" in
        repo:*) printf '%s\n' 'kind: repository' 'type: inspiration' "$bad" 'description: d' > "$T/v.yml" ;;
        url:*) printf '%s\n' 'kind: website' "$bad" 'description: d' > "$T/v.yml" ;;
        host:*) printf '%s\n' 'kind: account' "$bad" 'account: a' 'description: d' > "$T/v.yml" ;;
        account:*) printf '%s\n' 'kind: account' 'host: example.org' "$bad" 'description: d' > "$T/v.yml" ;;
        filter:*) printf '%s\n' 'kind: account' 'host: example.org' 'account: a' "$bad" 'description: d' > "$T/v.yml" ;;
    esac
    run register --registry "$NV" --name v --entry-file "$T/v.yml" --confirmed v
    check "register refuses '$bad', nothing written" "$([[ $RC -eq 2 ]] && cmp -s "$NV" "$T/before"; echo $?)" "rc=$RC"
done
# A list under a field that holds one value is refused, whatever its items:
# each item would otherwise reach a command unchecked.
for case_ in 'account|filter|- beta;rm' 'account|filter|- a b c' 'website|repo|- a b c' 'website|repo|- beta;rm' \
    'account|host|- bad host' 'account|account|- $(id)' 'website|url|- https://example.org/$(id)'; do
    IFS='|' read -r kind_ field_ item_ <<< "$case_"
    case "$kind_" in
        account) printf '%s\n' 'kind: account' 'host: example.org' 'account: a' > "$T/v.yml" ;;
        website) printf '%s\n' 'kind: website' 'url: https://example.org/v' > "$T/v.yml" ;;
    esac
    # The list's field must not repeat a scalar already written above.
    grep -v "^$field_:" "$T/v.yml" > "$T/v2.yml" || true
    printf '%s\n' "$field_:" "  $item_" 'description: d' >> "$T/v2.yml"
    run register --registry "$NV" --name v --entry-file "$T/v2.yml" --confirmed v
    check "register refuses a $field_ list ($item_), nothing written" \
        "$([[ $RC -eq 2 ]] && cmp -s "$NV" "$T/before"; echo $?)" "rc=$RC $ERR"
done
check "the refusal names the field as one value, not a list" \
    "$(grep -qF 'is one value, not a list' <<< "$ERR"; echo $?)" "$ERR"
# A list under a list field (interest_areas) is still taken.
printf '%s\n' 'kind: website' 'url: https://example.org/ia' 'description: d' 'interest_areas:' '  - a b c' '  - beta;rm' > "$T/ia.yml"
cp "$NV" "$T/nv_keep"
run register --registry "$NV" --name ia --entry-file "$T/ia.yml" --confirmed ia
check "register takes free text under interest_areas" "$([[ $RC -eq 0 ]] && grep -qF "      - 'beta;rm'" "$NV"; echo $?)" "rc=$RC $ERR"
cp "$T/nv_keep" "$NV"
printf '%s\n' 'kind: website' 'url: https://example.org/n' 'description: d' > "$T/n.yml"
for bad in yes Null ON off true 01 9lives .hidden -dash 'a b'; do
    run register --registry "$NV" --name "$bad" --entry-file "$T/n.yml" --confirmed "$bad"
    check "register refuses the name '$bad'" "$([[ $RC -eq 2 ]] && cmp -s "$NV" "$T/before"; echo $?)" "rc=$RC"
done
printf '%s\n' 'projects:' '  dup:  # a note' "    url: 'https://example.org/dup'" "  'quoted':" "    url: 'https://example.org/quoted'" > "$NV"
cp "$NV" "$T/before"
for n in dup quoted; do
    run register --registry "$NV" --name "$n" --entry-file "$T/n.yml" --confirmed "$n"
    check "a key '$n' written with a comment or quotes is found as taken" "$([[ $RC -eq 2 ]] && cmp -s "$NV" "$T/before"; echo $?)" "rc=$RC"
done
run suggest --file "$T/inspiration_acct_digest.md" --url https://example.org/dup --reason r --known "$NV"
check "an entry whose key line has a comment is read by dedupe" "$([[ $RC -eq 4 ]]; echo $?)" "rc=$RC"
cp "$T/inspiration_acct_digest.md" "$T/before"
for bad in 'https://example.com/$(id)' 'https://example.com/`id`' 'https://example.com/a$HOME' 'http://example.com/x' \
    'file:///etc/passwd' "https://example.com/a'b" 'https://example.com/a"b' 'https://example.com/a\b' \
    'https://example.com/a[1-2]' 'https://example.com/?q=[x]' 'https://example.com/{a,b}'; do
    printf '%s\n' "$bad" > "$T/bad_url"
    run suggest --file "$T/inspiration_acct_digest.md" --url-file "$T/bad_url" --reason r
    check "suggest refuses the URL $bad, nothing written" "$([[ $RC -eq 2 ]] && cmp -s "$T/inspiration_acct_digest.md" "$T/before"; echo $?)" "rc=$RC"
    run check-url --url-file "$T/bad_url"
    check "check-url refuses $bad" "$([[ $RC -eq 2 ]]; echo $?)" "rc=$RC"
done
printf '%s\n' 'https://en.example.org/wiki/Foo_(bar)?a=1&b=2#top' > "$T/good_url"
run check-url --url-file "$T/good_url"
check "check-url takes an https URL with parentheses, a query and a fragment" "$RC" "$ERR"

echo ""
echo "test_inspiration_sources: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
