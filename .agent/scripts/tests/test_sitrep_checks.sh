#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_checks.sh
# Tests for .agent/scripts/sitrep_checks.sh (issue #386): the read-only
# check runner behind the sit-rep skill.
#
# The skill's steps run from inside the root they report on (issue #418:
# the sit-rep is the session root's), so section 13 runs them from the
# sandbox workspace, and section 14 from a sandbox project root registered
# in it.
#
# Hermetic: a sandbox roadmap root (git repo with a synthetic GitHub remote),
# a sandbox runner checkout whose .agent/scripts holds stub scripts that
# record each call in a marker file, and a stub `gh` first on PATH, all under
# one `mktemp -d` sandbox (honours TMPDIR). No real gh call, no network, no
# real hosted project, no ~/.claude.
#
# Run: bash .agent/scripts/tests/test_sitrep_checks.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SITREP="$SCRIPT_DIR/../sitrep_checks.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SB="$(mktemp -d)"
trap 'chmod -R u+rw "$SB" 2>/dev/null; rm -rf "$SB"' EXIT
GIT_CEILING_DIRECTORIES="$(dirname "$SB")"
export GIT_CEILING_DIRECTORIES

[[ -f "$SITREP" ]] || fail "script under test missing: sitrep_checks.sh"

MARK="$SB/markers"; RCD="$SB/rc"
mkdir -p "$MARK" "$RCD" "$SB/bin" "$SB/root/docs" "$SB/root/.agent/scripts" \
    "$SB/runner/.agent/scripts" "$SB/elsewhere" "$SB/noremote/docs"

# --- stub gh: records its argv, prints $SB/gh_state, exits $SB/rc/gh ---------
cat > "$SB/bin/gh" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$MARK/gh"
[ -e "$SB/gh_eat" ] && cat > /dev/null
rc=\$(cat "$RCD/gh" 2>/dev/null || echo 0)
[ "\$rc" -eq 0 ] && cat "$SB/gh_state"
exit "\$rc"
EOF
chmod +x "$SB/bin/gh"
echo "CLOSED" > "$SB/gh_state"
export PATH="$SB/bin:$PATH"

# --- stub runner scripts: record "<cwd> <args>", exit $SB/rc/<name> ----------
RUNNER="$SB/runner"
for name in adapter user_tier_install.sh check_design_anchors.sh; do
    cat > "$RUNNER/.agent/scripts/$name" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "\$PWD" "\$*" >> "$MARK/$name"
exit "\$(cat "$RCD/$name" 2>/dev/null || echo 0)"
EOF
    chmod +x "$RUNNER/.agent/scripts/$name"
done
# The stub adapter keeps the real one's user-tier guard: exit 1 unless the
# cwd is inside the runner checkout.
cat > "$RUNNER/.agent/scripts/adapter" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "\$PWD" "\$*" >> "$MARK/adapter"
case "\$PWD" in "$RUNNER"|"$RUNNER"/*) ;; *) exit 1 ;; esac
exit "\$(cat "$RCD/adapter" 2>/dev/null || echo 0)"
EOF
chmod +x "$RUNNER/.agent/scripts/adapter"
mkdir -p "$RUNNER/.agent/project_types/single_project" "$SB/demo"
printf 'demo  single_project  %s\n' "$SB/demo" > "$RUNNER/.agent/projects.local"
export SITREP_SCRIPTS_DIR="$RUNNER/.agent/scripts"

# A project-root adapter that must never run.
cat > "$SB/root/.agent/scripts/adapter" <<EOF
#!/usr/bin/env bash
touch "$MARK/project-adapter"
EOF
chmod +x "$SB/root/.agent/scripts/adapter"

git init -q "$SB/root"
git -C "$SB/root" remote add origin https://github.com/acme/widgets.git
git init -q "$SB/elsewhere"
git -C "$SB/elsewhere" remote add origin https://github.com/acme/other.git
printf 'hello a*b world\n' > "$SB/root/docs/notes.md"

# run_rm <roadmap body> [extra args]: writes the roadmap, runs from
# $SB/elsewhere (cwd override: CWD=...); sets RC, OUT.
run_rm() {
    local body="$1"; shift
    printf '%s' "$body" > "$SB/root/docs/roadmap.md"
    RC=0
    OUT="$(cd "${CWD:-$SB/elsewhere}" && bash "$SITREP" --root "$SB/root" "$@" 2>"$SB/err")" || RC=$?
}
# res <item>: result column of the row whose item is <item>
res() { awk -F'\t' -v i="$1" '$2 == i { print $3; exit }' <<< "$OUT"; }
row() { awk -F'\t' -v i="$1" '$2 == i { print; exit }' <<< "$OUT"; }
# direction <rows...>: a roadmap whose Direction section has a Line/Check table
direction() {
    printf '# Roadmap\n\n## Direction\n\n| Line | Check |\n|------|-------|\n'
    printf '%s\n' "$@"
    printf '\n## Next section\n\nText.\n'
}
reset_marks() { rm -f "$MARK"/*; rm -f "$RCD"/*; echo "CLOSED" > "$SB/gh_state"; }

# --- 1. basic results ------------------------------------------------------------
echo "TEST: no check, file checks, field shape"
reset_marks
# Run from the roadmap root itself, so an unwanted glob of docs/* would
# match real files.
CWD="$SB/root" run_rm "$(direction \
    '| Nothing to check |  |' \
    '| Notes exist | file-exists docs/notes.md |' \
    '| Ghost exists | `file-exists docs/ghost.md` |' \
    '| Absolute | file-exists /etc/passwd |' \
    '| Dotdot | file-exists docs/../docs/notes.md |' \
    '| Has hello | file-contains docs/notes.md hello |' \
    '| Has star literal | file-contains docs/notes.md a*b world |' \
    '| Has nope | file-contains docs/notes.md nope nope |' \
    '| Glob | file-exists docs/* |' \
    '| Bare ref | #379 |' \
    '| Unknown kind | frobnicate x |')"
[[ $RC -eq 0 ]] && pass "(basic) exit 0" || fail "(basic) rc=$RC err=$(cat "$SB/err")"
[[ "$(res 'Nothing to check')" == unchecked ]] && pass "(basic) no check is unchecked" || fail "(basic) no check: $(row 'Nothing to check')"
[[ "$(row 'Nothing to check' | cut -f4)" == none ]] && pass "(basic) missing check printed as none" || fail "(basic) check field: $(row 'Nothing to check')"
[[ "$(res 'Notes exist')" == true ]] && pass "(basic) file-exists true" || fail "(basic) $(row 'Notes exist')"
[[ "$(res 'Ghost exists')" == false ]] && pass "(basic) file-exists false (backticks allowed)" || fail "(basic) $(row 'Ghost exists')"
[[ "$(res 'Absolute')" == unchecked && "$(res 'Dotdot')" == unchecked ]] && pass "(basic) absolute and .. paths unchecked" || fail "(basic) abs=$(res Absolute) dotdot=$(res Dotdot)"
[[ "$(res 'Has hello')" == true && "$(res 'Has nope')" == false ]] && pass "(basic) file-contains true/false" || fail "(basic) hello=$(res 'Has hello') nope=$(res 'Has nope')"
[[ "$(res 'Has star literal')" == true ]] && pass "(basic) file-contains takes the rest of the cell as a fixed string" || fail "(basic) star=$(res 'Has star literal')"
[[ "$(res 'Glob')" == false ]] && pass "(basic) a * in a cell is not globbed" || fail "(basic) glob=$(res Glob)"
[[ "$(res 'Bare ref')" == unchecked && "$(res 'Unknown kind')" == unchecked ]] && pass "(basic) bare #N and unknown kind unchecked" || fail "(basic) bare=$(res 'Bare ref') unknown=$(res 'Unknown kind')"
bad_rows="$(awk -F'\t' 'NF != 5 || $4 == "" || $1 == "" || $5 !~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/' <<< "$OUT")"
[[ -z "$bad_rows" ]] && pass "(basic) every row has five fields, a check and a date" || fail "(basic) malformed rows: $bad_rows"
[[ "$(awk -F'\t' '{print $1}' <<< "$OUT" | sort -u)" == line ]] && pass "(basic) rows print kind line" || fail "(basic) kinds: $(cut -f1 <<< "$OUT" | sort -u | tr '\n' ' ')"

echo "TEST: unreadable file for file-contains is unknown"
if [[ "$(id -u)" -eq 0 ]]; then
    pass "(unreadable) skipped: running as root"
else
    printf 'x\n' > "$SB/root/docs/locked.md"; chmod 000 "$SB/root/docs/locked.md"
    run_rm "$(direction '| Locked | file-contains docs/locked.md x |')"
    [[ "$(res Locked)" == unknown ]] && pass "(unreadable) unknown, not false" || fail "(unreadable) $(row Locked)"
    chmod 644 "$SB/root/docs/locked.md"
fi

echo "TEST: a path under a directory that cannot be entered is unknown, a missing parent false"
if [[ "$(id -u)" -eq 0 ]]; then
    pass "(no-enter) skipped: running as root"
else
    mkdir -p "$SB/root/docs/shut/inner"
    printf 'x\n' > "$SB/root/docs/shut/inner/f.md"
    chmod 000 "$SB/root/docs/shut"
    run_rm "$(direction \
        '| Shut contains | file-contains docs/shut/inner/f.md x |' \
        '| Shut exists | file-exists docs/shut/inner/f.md |' \
        '| Shut direct | file-exists docs/shut/f.md |' \
        '| Shut adr | adr-status docs/shut/inner/f.md accepted |' \
        '| No parent | file-exists docs/nodir/deeper/f.md |' \
        '| File as parent | file-exists docs/notes.md/f.md |')"
    chmod 755 "$SB/root/docs/shut"
    ok=true
    for i in 'Shut contains' 'Shut exists' 'Shut direct' 'Shut adr'; do [[ "$(res "$i")" == unknown ]] || ok=false; done
    [[ $ok == true ]] && pass "(no-enter) every check under it is unknown, not false" \
        || fail "(no-enter) contains=$(res 'Shut contains') exists=$(res 'Shut exists') direct=$(res 'Shut direct') adr=$(res 'Shut adr')"
    [[ "$(res 'No parent')" == false && "$(res 'File as parent')" == false ]] \
        && pass "(no-enter) a missing parent or a file as parent is still false" || fail "(no-enter) noparent=$(res 'No parent') fileparent=$(res 'File as parent')"
    rm -rf "$SB/root/docs/shut"
fi

echo "TEST: a roadmap that cannot be read is not read as one without the section"
if [[ "$(id -u)" -eq 0 ]]; then
    pass "(roadmap unreadable) skipped: running as root"
else
    printf '%s' "$(direction '| L | file-exists docs/notes.md |')" > "$SB/root/docs/locked-roadmap.md"
    chmod 000 "$SB/root/docs/locked-roadmap.md"
    RC=0; OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --roadmap "$SB/root/docs/locked-roadmap.md" 2>/dev/null)" || RC=$?
    chmod 644 "$SB/root/docs/locked-roadmap.md"
    [[ $RC -eq 0 && "$(wc -l <<< "$OUT" | tr -d ' ')" -eq 1 \
        && "$(cut -f1-3 <<< "$OUT")" == $'section\t(roadmap not readable: '"$SB/root/docs/locked-roadmap.md"$')\tunknown' ]] \
        && pass "(roadmap unreadable) no read permission: one unknown section row" || fail "(roadmap unreadable) rc=$RC '$OUT'"
    mkdir -p "$SB/hidden/sub"
    printf '%s' "$(direction '| L | file-exists docs/notes.md |')" > "$SB/hidden/sub/roadmap.md"
    chmod 000 "$SB/hidden"
    OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --roadmap "$SB/hidden/sub/roadmap.md" 2>/dev/null)"
    chmod 755 "$SB/hidden"
    [[ "$(cut -f2-3 <<< "$OUT")" == "(roadmap not readable: $SB/hidden/sub/roadmap.md)"$'\tunknown' ]] \
        && pass "(roadmap unreadable) under a directory that cannot be entered: not readable, not missing" || fail "(roadmap unreadable) hidden '$OUT'"
    rm -rf "$SB/hidden" "$SB/root/docs/locked-roadmap.md"
fi
mkdir -p "$SB/root/docs/dir-roadmap.md"
OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --roadmap "$SB/root/docs/dir-roadmap.md" 2>/dev/null)"
[[ "$(cut -f2-3 <<< "$OUT")" == "(roadmap not readable: $SB/root/docs/dir-roadmap.md)"$'\tunknown' ]] \
    && pass "(roadmap unreadable) a directory in its place: not readable" || fail "(roadmap unreadable) dir '$OUT'"
rmdir "$SB/root/docs/dir-roadmap.md"

# --- 2. gh-issue ---------------------------------------------------------------------
echo "TEST: gh-issue"
reset_marks
run_rm "$(direction '| Closed | gh-issue 5 closed |')"
[[ "$(res Closed)" == true ]] && pass "(gh) CLOSED matches closed" || fail "(gh) $(row Closed) err=$(cat "$SB/err")"
args="$(cat "$MARK/gh" 2>/dev/null)"
[[ "$args" == *"-R acme/widgets"* && "$args" != *"acme/other"* && "$args" == *"issue view 5"* ]] \
    && pass "(gh) -R from the roadmap root's remote, not the cwd's" || fail "(gh) args='$args'"
echo "OPEN" > "$SB/gh_state"
run_rm "$(direction '| Closed | gh-issue 5 closed |' '| Open upper | gh-issue 5 OPEN |')"
[[ "$(res Closed)" == false && "$(res 'Open upper')" == true ]] && pass "(gh) state compare, case-insensitive" || fail "(gh) closed=$(res Closed) open=$(res 'Open upper')"
reset_marks
run_rm "$(direction '| Explicit | gh-issue someone/thing#9 closed |')"
[[ "$(res Explicit)" == true && "$(cat "$MARK/gh" 2>/dev/null)" == *"-R someone/thing"*"issue view 9"* ]] \
    && pass "(gh) owner/repo#N names the repo" || fail "(gh) explicit $(row Explicit) args=$(cat "$MARK/gh" 2>/dev/null)"
reset_marks
run_rm "$(direction '| Bad n | gh-issue five closed |' '| Bad state | gh-issue 5 merged |' \
    '| Bad slug | gh-issue bad#5 closed |' '| Extra | gh-issue 5 closed now |' '| Missing | gh-issue 5 |')"
ok=true
for i in 'Bad n' 'Bad state' 'Bad slug' 'Extra' 'Missing'; do [[ "$(res "$i")" == unchecked ]] || ok=false; done
[[ $ok == true && ! -e "$MARK/gh" ]] && pass "(gh) malformed arguments unchecked, gh never called" || fail "(gh) malformed: $OUT"
echo 1 > "$RCD/gh"
run_rm "$(direction '| Fails | gh-issue 5 closed |')"
[[ "$(res Fails)" == unknown ]] && pass "(gh) failing gh is unknown" || fail "(gh) $(row Fails)"
reset_marks
printf '## Direction\n\n| Line | Check |\n|---|---|\n| No remote | gh-issue 5 closed |\n' > "$SB/noremote/docs/roadmap.md"
OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/noremote" 2>/dev/null)"
[[ "$(res 'No remote')" == unknown && ! -e "$MARK/gh" ]] && pass "(gh) root without a GitHub remote is unknown" || fail "(gh) noremote $(row 'No remote')"
# An scp-form origin on another host (issue 428): before, it gave a garbage
# slug that reached the stub gh, which answers for any slug.
reset_marks
mkdir -p "$SB/elsehost/docs"; git init -q "$SB/elsehost"
git -C "$SB/elsehost" remote add origin git@gitlab.com:acme/w.git
printf '## Direction\n\n| Line | Check |\n|---|---|\n| Elsewhere | gh-issue 5 closed |\n' > "$SB/elsehost/docs/roadmap.md"
OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/elsehost" 2>/dev/null)"
[[ "$(res 'Elsewhere')" == unknown && ! -e "$MARK/gh" ]] && pass "(gh) root whose scp-form origin is on another host is unknown, gh never called" || fail "(gh) elsehost $(row 'Elsewhere') gh=$(cat "$MARK/gh" 2>/dev/null)"

# --- 3. script checks ----------------------------------------------------------------
echo "TEST: script forms that must never run"
reset_marks
run_rm "$(direction \
    '| Install | script user_tier_install.sh |' \
    '| Uninstall | script user_tier_install.sh --uninstall |' \
    '| Check extra | script user_tier_install.sh --check --require now |' \
    '| Anchors arg | script check_design_anchors.sh /elsewhere |' \
    '| Build | script adapter --project demo build |' \
    '| Test | script adapter --project demo test |' \
    '| Sync | script adapter --project demo sync |' \
    '| Inst | script adapter --project demo install |' \
    '| Setup | script adapter --project demo setup |' \
    '| Validate extra | script adapter --project demo validate --force |' \
    '| Bad name | script adapter --project ../x validate |' \
    '| Path | script ../root/.agent/scripts/adapter --project demo validate |' \
    '| Star | script * |')"
ok=true
for i in Install Uninstall 'Check extra' 'Anchors arg' Build Test Sync Inst Setup 'Validate extra' 'Bad name' Path Star; do
    [[ "$(res "$i")" == unchecked ]] || { ok=false; echo "    $i -> $(res "$i")"; }
done
[[ $ok == true ]] && pass "(never-run) all unchecked" || fail "(never-run) some not unchecked"
[[ -z "$(ls -A "$MARK")" ]] && pass "(never-run) no stub ran, project-root adapter untouched" || fail "(never-run) markers: $(ls "$MARK")"

echo "TEST: allowed script forms run from the runner's checkout and map exit codes"
for code in 0 1 2; do
    reset_marks
    for n in adapter user_tier_install.sh check_design_anchors.sh; do echo "$code" > "$RCD/$n"; done
    run_rm "$(direction \
        '| Validates | script adapter --project demo validate |' \
        '| Tier | script user_tier_install.sh --check |' \
        '| Tier req | `script user_tier_install.sh --check --require` |' \
        '| Anchors | script check_design_anchors.sh |')"
    want=$([[ $code -eq 0 ]] && echo true || { [[ $code -eq 1 ]] && echo false || echo unknown; })
    ok=true
    for i in Validates Tier 'Tier req' Anchors; do [[ "$(res "$i")" == "$want" ]] || ok=false; done
    [[ $ok == true ]] && pass "(allowed) exit $code gives $want" || fail "(allowed) exit $code: $OUT"
    [[ -s "$MARK/adapter" && -s "$MARK/user_tier_install.sh" && -s "$MARK/check_design_anchors.sh" ]] \
        && pass "(allowed) exit $code: stubs ran" || fail "(allowed) exit $code: markers $(ls "$MARK")"
done
reset_marks
CWD=/ run_rm "$(direction '| Validates | script adapter --project demo validate |')"
cwd_seen="$(cut -d' ' -f1 "$MARK/adapter" 2>/dev/null)"
[[ "$(res Validates)" == true && "$cwd_seen" == "$RUNNER" ]] \
    && pass "(allowed) run from / outside the sandbox: cwd is the runner checkout, result true" \
    || fail "(allowed) from /: $(row Validates) cwd_seen='$cwd_seen'"
[[ ! -e "$MARK/project-adapter" ]] && pass "(allowed) project-root adapter never ran" || fail "(allowed) project-root adapter ran"

echo "TEST: adapter name checked against the runner's registry first"
reset_marks
run_rm "$(direction '| Unregistered | script adapter --project nosuch validate |')"
[[ "$(res Unregistered)" == unknown && ! -e "$MARK/adapter" ]] && pass "(registry) unregistered name unknown, adapter not run" || fail "(registry) $(row Unregistered)"
cp "$RUNNER/.agent/projects.local" "$SB/projects.good"
printf 'bad line with too many words here and=there\n' >> "$RUNNER/.agent/projects.local"
run_rm "$(direction '| Malformed | script adapter --project demo validate |')"
[[ "$(res Malformed)" == unknown && ! -e "$MARK/adapter" ]] && pass "(registry) malformed registry unknown" || fail "(registry) $(row Malformed)"
cp "$SB/projects.good" "$RUNNER/.agent/projects.local"
mv "$RUNNER/.agent/scripts/check_design_anchors.sh" "$SB/cda.bak"
run_rm "$(direction '| Missing script | script check_design_anchors.sh |')"
[[ "$(res 'Missing script')" == unknown ]] && pass "(missing) missing script unknown" || fail "(missing) $(row 'Missing script')"
mv "$SB/cda.bak" "$RUNNER/.agent/scripts/check_design_anchors.sh"

# --- 4. combination rule ----------------------------------------------------------------
echo "TEST: combination of several checks in one cell"
reset_marks
echo 1 > "$RCD/gh"   # gh-issue -> unknown
T='file-exists docs/notes.md'; F='file-exists docs/ghost.md'; U='gh-issue 5 closed'; C='frobnicate'
run_rm "$(direction \
    "| TU | $T ; $U |" "| FU | $F ; $U |" "| TC | $T ; $C |" "| FC | $F ; $C |" \
    "| TF | $T ; $F |" "| TT | $T ; $T |" "| FF | $F ; $F |" "| CC | $C ; $C |")"
for pair in TU:unknown FU:unknown TC:partial FC:partial TF:partial TT:true FF:false CC:unchecked; do
    i="${pair%%:*}"; want="${pair#*:}"
    [[ "$(res "$i")" == "$want" ]] && pass "(combine) $i gives $want" || fail "(combine) $i: $(row "$i")"
done

echo "TEST: a whole cell in backticks with ; inside is split after the backticks go"
run_rm "$(direction "| Wrapped pair | \`$T ; $T\` |" "| Wrapped mixed | \`$T ; $F\` |")"
[[ "$(res 'Wrapped pair')" == true && "$(res 'Wrapped mixed')" == partial ]] \
    && pass "(combine) wrapped cell reads as its checks" || fail "(combine) wrapped pair=$(res 'Wrapped pair') mixed=$(res 'Wrapped mixed')"

# --- 5. section and table shape ---------------------------------------------------------
echo "TEST: tables picked by header, deferrals, checklist items, section bounds"
reset_marks
body='# Roadmap

## Direction

Intro text.

| Line | Check |
|------|-------|
| L true | file-exists docs/notes.md |
| L false | file-exists docs/ghost.md |
| L none | |

```
| Line | Check |
|------|-------|
| Fenced | file-exists docs/notes.md |
```

| Item | Notes |
|------|-------|
| Other table | file-exists docs/notes.md |

| Deferral | Revisit check |
|----------|---------------|
| Paused thing (#12) | file-exists docs/notes.md |
| Waiting thing | |

- [ ] A checklist deferral (#12)

## Later

| Line | Check |
|------|-------|
| After section | file-exists docs/notes.md |
'
body_shape="$body"
run_rm "$body"
[[ -z "$(row 'Other table')"&& -z "$(row 'Fenced')" && -z "$(row 'After section')" ]] \
    && pass "(shape) other table, fenced example and later sections not read" || fail "(shape) $OUT"
[[ "$(row 'Paused thing (#12)' | cut -f1,3)" == $'deferral\ttrue' ]] && pass "(shape) deferral row kind and result" || fail "(shape) $(row 'Paused thing (#12)')"
[[ "$(res 'Waiting thing')" == unchecked ]] && pass "(shape) deferral without a check is unchecked" || fail "(shape) $(row 'Waiting thing')"
fmt="$(awk -F'\t' '$1 == "format"' <<< "$OUT")"
[[ "$fmt" == *"A checklist deferral (#12)"* && "$(cut -f3 <<< "$fmt")" == unchecked ]] \
    && pass "(shape) checklist item prints a format row" || fail "(shape) format row: '$fmt'"
run_rm "$body" --summary
[[ "$OUT" == "lines 1/3 deferrals 1/2" ]] && pass "(summary) counts match the rows" || fail "(summary) '$OUT'"

echo "TEST: no Direction section"
run_rm $'# Roadmap\n\n## Other\n\n| Line | Check |\n|---|---|\n| X | file-exists docs/notes.md |\n'
[[ $RC -eq 0 && "$(wc -l <<< "$OUT" | tr -d ' ')" -eq 1 && "$(cut -f1-4 <<< "$OUT")" == $'section\t(no Direction section)\tunchecked\tnone' ]] \
    && pass "(section) one section row" || fail "(section) rc=$RC '$OUT'"
run_rm $'# Roadmap\n' --summary
[[ "$OUT" == "lines 0/0 deferrals 0/0" ]] && pass "(section) summary of an absent section" || fail "(section) summary '$OUT'"

echo "TEST: a section with no recognised table, an empty section, a missing roadmap"
run_rm $'## Direction\n\nOnly prose here.\n\n| Item | Notes |\n|---|---|\n| x | y |\n\n## Next\n'
[[ "$(cut -f1-3 <<< "$OUT")" == $'section\t(no Line or Deferral table)\tunchecked' ]] \
    && pass "(section) prose-only section prints its own row" || fail "(section) no table: '$OUT'"
run_rm $'## Direction\n\n## Next\n'
[[ "$(cut -f1-3 <<< "$OUT")" == $'section\t(no Line or Deferral table)\tunchecked' ]] \
    && pass "(section) empty section prints the same row" || fail "(section) empty: '$OUT'"
OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --roadmap "$SB/root/docs/nosuch.md" 2>/dev/null)"
[[ "$(cut -f1 <<< "$OUT")" == section && "$(cut -f2 <<< "$OUT")" == "(roadmap not found: $SB/root/docs/nosuch.md)" ]] \
    && pass "(section) a missing roadmap file is named, not read as no section" || fail "(section) missing roadmap: '$OUT'"

echo "TEST: a Line or Deferral table with a header and no rows prints a section row"
run_rm $'## Direction\n\n| Line | Check |\n|---|---|\n\n| Deferral | Revisit check |\n|---|---|\n\n## Next\n'
[[ $RC -eq 0 && "$OUT" == $'section\t(no rows in the Line or Deferral tables)\tunchecked\tnone\t'* \
    && "$(wc -l <<< "$OUT" | tr -d ' ')" -eq 1 ]] \
    && pass "(section) header-only tables give one section row, no blank line" || fail "(section) header only: '$OUT'"

# --- 6. fences, headings, line endings ------------------------------------------------------
echo "TEST: a fenced ## Direction before the real section is skipped"
for fence in '```' '~~~'; do
    body="# Roadmap

${fence}markdown
## Direction

| Line | Check |
|------|-------|
| Example only | file-exists docs/ghost.md |
${fence}

## Direction

| Line | Check |
|------|-------|
| Real line | file-exists docs/notes.md |

## Next
"
    run_rm "$body"
    [[ -z "$(row 'Example only')" && "$(res 'Real line')" == true ]] \
        && pass "(fence $fence) example skipped, real section read" || fail "(fence $fence) '$OUT'"
done
body='## Direction

~~~
```
| Line | Check |
|------|-------|
| Inner | file-exists docs/notes.md |
~~~

````
```
still fenced
````

| Line | Check |
|------|-------|
| After fences | file-exists docs/notes.md |
'
run_rm "$body"
[[ -z "$(row Inner)" && "$(res 'After fences')" == true ]] \
    && pass "(fence) a backtick fence inside ~~~ does not close it; a longer fence needs a long close" || fail "(fence nested) '$OUT'"

echo "TEST: a backtick line with a backtick after it is not a fence"
body='## Direction

```x``` is inline code, not a fence

| Line | Check |
|------|-------|
| After inline | file-exists docs/notes.md |

~~~ info with `backticks`
| Line | Check |
|------|-------|
| Tilde fenced | file-exists docs/notes.md |
~~~
'
run_rm "$body"
[[ "$(res 'After inline')" == true && -z "$(row 'Tilde fenced')" ]] \
    && pass "(fence) backtick opener needs an info string without backticks; a tilde opener does not" || fail "(fence info) '$OUT'"

echo "TEST: ### subheadings stay in the section; CRLF roadmap"
run_rm $'## Direction\n\n### Lines\n\n| Line | Check |\n|---|---|\n| Under sub | file-exists docs/notes.md |\n\n## Next\n'
[[ "$(res 'Under sub')" == true ]] && pass "(heading) ### does not end the section" || fail "(heading) '$OUT'"
run_rm $'## Direction\r\n\r\n| Line | Check |\r\n|---|---|\r\n| Crlf | file-contains docs/notes.md hello |\r\n\r\n## Next\r\n'
[[ "$(res Crlf)" == true ]] && pass "(crlf) CRLF roadmap read" || fail "(crlf) '$OUT'"

echo "TEST: indented ATX and setext headings end the section; a thematic break does not"
for heading in '  ## Later' '   # Later' '##' $'Later\n=====' $'Later\n-----' $'Later\n  ---'; do
    body="## Direction

| Line | Check |
|---|---|
| Inside | file-exists docs/notes.md |

${heading}

| Line | Check |
|---|---|
| Outside | file-exists docs/notes.md |
"
    run_rm "$body"
    [[ "$(res Inside)" == true && -z "$(row Outside)" ]] \
        && pass "(heading) '${heading//$'\n'/\\n}' ends the section" || fail "(heading) '${heading//$'\n'/\\n}': '$OUT'"
done
for brk in '---' '***' '- - -' '    ## indented code'; do
    body="## Direction

| Line | Check |
|---|---|
| Inside | file-exists docs/notes.md |

${brk}

| Line | Check |
|---|---|
| Still inside | file-exists docs/notes.md |
"
    run_rm "$body"
    [[ "$(res Inside)" == true && "$(res 'Still inside')" == true ]] \
        && pass "(heading) '$brk' after a blank line does not end the section" || fail "(heading) '$brk': '$OUT'"
done
body="## Direction

| Line | Check |
|---|---|
| Inside | file-exists docs/notes.md |
---
| Line | Check |
|---|---|
| After rule | file-exists docs/notes.md |
"
run_rm "$body"
[[ "$(res 'After rule')" == true ]] && pass "(heading) --- right under a table row is not a setext underline" || fail "(heading) table rule: '$OUT'"
run_rm $'  ## Direction ##\n\n| Line | Check |\n|---|---|\n| Indented start | file-exists docs/notes.md |\n'
[[ "$(res 'Indented start')" == true ]] && pass "(heading) an indented ## Direction with closing #s starts the section" || fail "(heading) start: '$OUT'"

# --- 7. cells: escaped pipes, extra cells --------------------------------------------------
echo "TEST: GFM escaped pipes and rows with extra cells"
printf 'a|b here\nx\\ only\n' > "$SB/root/docs/pipes.md"
run_rm "$(direction \
    '| Escaped true | file-contains docs/pipes.md a\|b |' \
    '| Escaped false | file-contains docs/pipes.md a\|c |' \
    '| Prefix only | file-contains docs/pipes.md x\|y |' \
    '| Extra | file-exists docs/notes.md | stray |')"
[[ "$(res 'Escaped true')" == true && "$(res 'Escaped false')" == false && "$(res 'Prefix only')" == false ]] \
    && pass "(pipes) \\| is a literal pipe inside the check" \
    || fail "(pipes) true=$(res 'Escaped true') false=$(res 'Escaped false') prefix=$(res 'Prefix only')"
[[ "$(row 'Escaped true' | cut -f4)" == 'file-contains docs/pipes.md a|b' ]] \
    && pass "(pipes) check column shows the unescaped text" || fail "(pipes) check col '$(row 'Escaped true' | cut -f4)'"
[[ "$(res Extra)" == unchecked && "$(row Extra | cut -f4)" == *stray* ]] \
    && pass "(pipes) a row with extra cells is unchecked and shows them" || fail "(pipes) extra '$(row Extra)'"

echo "TEST: a data row with only empty cells or dashes prints a format row"
body='## Direction

| Line | Check |
|:-----|------:|
| Real | file-exists docs/notes.md |
|  |  |
| - | |
|---|---|

| Deferral | Revisit check |
|---|---|
| | - |
'
run_rm "$body"
fmt="$(awk -F'\t' '$1 == "format" { print $2 "=" $3 }' <<< "$OUT")"
[[ "$(res Real)" == true && "$(grep -c . <<< "$fmt")" -eq 4 \
    && "$fmt" == *"(empty row in the Line table: |  |  |)=unchecked"* \
    && "$fmt" == *"(empty row in the Line table: | - | |)=unchecked"* \
    && "$fmt" == *"(empty row in the Line table: |---|---|)=unchecked"* \
    && "$fmt" == *"(empty row in the Deferral table: | | - |)=unchecked"* ]] \
    && pass "(empty row) each one shown as a format row; the delimiter rows are not" || fail "(empty row) '$OUT'"
run_rm "$body" --summary
[[ "$OUT" == "lines 1/1 deferrals 0/0" ]] && pass "(empty row) format rows are not counted as lines" || fail "(empty row) summary '$OUT'"

# --- 8. path containment ---------------------------------------------------------------------
echo "TEST: symlinks that leave the root are refused"
printf 's3cret\n' > "$SB/secret.txt"
ln -s "$SB/secret.txt" "$SB/root/docs/esc"
ln -s "$SB" "$SB/root/linkdir"
ln -s notes.md "$SB/root/docs/alias"
run_rm "$(direction \
    '| Esc exists | file-exists docs/esc |' \
    '| Esc contains | file-contains docs/esc s3cret |' \
    '| Dir escape | file-exists linkdir/secret.txt |' \
    '| Dir escape missing | file-exists linkdir/nosuch.txt |' \
    '| In-root link | file-contains docs/alias hello |')"
[[ "$(res 'Esc exists')" == unchecked && "$(res 'Esc contains')" == unchecked \
    && "$(res 'Dir escape')" == unchecked && "$(res 'Dir escape missing')" == unchecked ]] \
    && pass "(contain) links out of the root are unchecked" \
    || fail "(contain) esc=$(res 'Esc exists') escc=$(res 'Esc contains') dir=$(res 'Dir escape') dirmiss=$(res 'Dir escape missing')"
[[ "$(res 'In-root link')" == true ]] && pass "(contain) a link inside the root is followed" || fail "(contain) in-root $(row 'In-root link')"
rm -f "$SB/root/docs/esc" "$SB/root/linkdir" "$SB/root/docs/alias"

echo "TEST: a trailing slash is tested as written"
mkdir -p "$SB/root/docs/decisions"
printf '# ADR\n\n## Status\n\nAccepted.\n' > "$SB/root/docs/decisions/slash.md"
ln -s notes.md "$SB/root/docs/alias"
run_rm "$(direction \
    '| File slash | file-exists docs/notes.md/ |' \
    '| File slash contains | file-contains docs/notes.md/ hello |' \
    '| ADR slash | adr-status docs/decisions/slash.md/ accepted |' \
    '| Link to file slash | file-exists docs/alias/ |' \
    '| Dir slash | file-exists docs/ |' \
    '| Dir no slash | file-exists docs |' \
    '| File no slash | file-exists docs/notes.md |')"
ok=true
for i in 'File slash' 'File slash contains' 'ADR slash' 'Link to file slash'; do [[ "$(res "$i")" == false ]] || ok=false; done
[[ $ok == true ]] && pass "(slash) a regular file named with a trailing / is false" \
    || fail "(slash) file=$(res 'File slash') contains=$(res 'File slash contains') adr=$(res 'ADR slash') link=$(res 'Link to file slash')"
[[ "$(res 'Dir slash')" == true && "$(res 'Dir no slash')" == true && "$(res 'File no slash')" == true ]] \
    && pass "(slash) a directory with or without /, a file without /, still true" || fail "(slash) dir=$(res 'Dir slash') dirno=$(res 'Dir no slash') file=$(res 'File no slash')"
rm -f "$SB/root/docs/alias" "$SB/root/docs/decisions/slash.md"

# --- 9. ADR status --------------------------------------------------------------------------
echo "TEST: adr-status reads the status line of that file only"
mkdir -p "$SB/root/docs/decisions"
printf '# ADR\n\n## Status\n\n**Provisional.** Promote when **Accepted.** is earned.\n\n## Context\n' > "$SB/root/docs/decisions/a.md"
printf '# ADR\n\n## Status\n\nAccepted. Plain form.\n' > "$SB/root/docs/decisions/b.md"
printf '# ADR\n\n## Status\n\n**Accepted.** Bold form.\n' > "$SB/root/docs/decisions/c.md"
printf '# ADR\n\nNo status heading. Accepted.\n' > "$SB/root/docs/decisions/d.md"
run_rm "$(direction \
    '| Prov | adr-status docs/decisions/a.md accepted |' \
    '| Prov is prov | adr-status docs/decisions/a.md Provisional |' \
    '| Plain | adr-status docs/decisions/b.md accepted |' \
    '| Bold | `adr-status docs/decisions/c.md Accepted` |' \
    '| No heading | adr-status docs/decisions/d.md accepted |' \
    '| Missing file | adr-status docs/decisions/zz.md accepted |' \
    '| Bad word | adr-status docs/decisions/b.md acc.pted |' \
    '| Escape | adr-status ../x.md accepted |')"
[[ "$(res Prov)" == false && "$(res 'Prov is prov')" == true ]] && pass "(adr) bold Accepted in the body is not the status" || fail "(adr) prov=$(res Prov) provprov=$(res 'Prov is prov')"
[[ "$(res Plain)" == true && "$(res Bold)" == true ]] && pass "(adr) plain and bold status lines" || fail "(adr) plain=$(res Plain) bold=$(res Bold)"
[[ "$(res 'No heading')" == unknown && "$(res 'Missing file')" == false ]] && pass "(adr) no Status heading unknown, missing file false" || fail "(adr) nohead=$(res 'No heading') missing=$(res 'Missing file')"
[[ "$(res 'Bad word')" == unchecked && "$(res Escape)" == unchecked ]] && pass "(adr) malformed arguments unchecked" || fail "(adr) bad=$(res 'Bad word') esc=$(res Escape)"

echo "TEST: adr-status reads CRLF files and skips fenced examples"
printf '# ADR\r\n\r\n## Status\r\n\r\nAccepted.\r\n' > "$SB/root/docs/decisions/e.md"
printf '# ADR\n\n```markdown\n## Status\n\nAccepted.\n```\n\n## Status\n\nProposed.\n' > "$SB/root/docs/decisions/f.md"
printf '# ADR\n\n~~~\n## Status\n```\nAccepted.\n~~~\n\n```x``` inline\n\n## Status\n\nProposed.\n' > "$SB/root/docs/decisions/g.md"
run_rm "$(direction \
    '| Crlf adr | adr-status docs/decisions/e.md accepted |' \
    '| Fenced accepted | adr-status docs/decisions/f.md accepted |' \
    '| Real proposed | adr-status docs/decisions/f.md proposed |' \
    '| Nested fence | adr-status docs/decisions/g.md proposed |')"
[[ "$(res 'Crlf adr')" == true ]] && pass "(adr) CRLF status read" || fail "(adr) crlf=$(res 'Crlf adr')"
[[ "$(res 'Fenced accepted')" == false && "$(res 'Real proposed')" == true ]] \
    && pass "(adr) a fenced Status example is skipped" || fail "(adr) fenced=$(res 'Fenced accepted') real=$(res 'Real proposed')"
[[ "$(res 'Nested fence')" == true ]] && pass "(adr) fence closes only on its own character; inline backticks are not a fence" || fail "(adr) nested=$(res 'Nested fence')"

# --- 10. external calls ----------------------------------------------------------------------
echo "TEST: gh cannot read the roadmap's remaining rows"
reset_marks
touch "$SB/gh_eat"
run_rm "$(direction '| First gh | gh-issue 5 closed |' '| After gh | file-exists docs/notes.md |')"
rm -f "$SB/gh_eat"
[[ "$(res 'First gh')" == true && "$(res 'After gh')" == true ]] \
    && pass "(stdin) rows after a gh check are still read" || fail "(stdin) '$OUT'"

echo "TEST: gh-issue slug must not start with -"
reset_marks
run_rm "$(direction '| Dash | gh-issue -x/y#5 closed |' '| Dot repo | gh-issue acme/.github#3 closed |')"
[[ "$(res Dash)" == unchecked && "$(res 'Dot repo')" == true ]] \
    && pass "(slug) -x/y unchecked, owner/.github accepted" || fail "(slug) dash=$(res Dash) dot=$(res 'Dot repo')"
[[ "$(grep -c -- '-R -x' "$MARK/gh" 2>/dev/null || true)" == 0 || ! -e "$MARK/gh" ]] \
    && pass "(slug) gh never got -R -x" || fail "(slug) gh args: $(cat "$MARK/gh")"

echo "TEST: a check that ignores TERM is killed after the grace period"
reset_marks
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
trap '' TERM
sleep 30
EOF
start=$SECONDS
OUT="$(cd "$SB/elsewhere" && printf '%s' "$(direction '| Slow | script check_design_anchors.sh |')" > "$SB/root/docs/roadmap.md" \
    && SITREP_TIMEOUT=1 SITREP_KILL_AFTER=1 bash "$SITREP" --root "$SB/root" 2>/dev/null)"
took=$((SECONDS - start))
[[ "$(res Slow)" == unknown && $took -lt 8 ]] && pass "(timeout) unknown after ${took}s" || fail "(timeout) took ${took}s: '$OUT'"
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "\$PWD" "\$*" >> "$MARK/check_design_anchors.sh"
exit "\$(cat "$RCD/check_design_anchors.sh" 2>/dev/null || echo 0)"
EOF

# --- 11. one run, summary from saved rows --------------------------------------------------
echo "TEST: --summary-from counts saved rows and runs no check"
reset_marks
run_rm "$body_shape"
printf '%s\n' "$OUT" > "$SB/rows.tsv"
reset_marks
OUT2="$(bash "$SITREP" --summary-from "$SB/rows.tsv" 2>/dev/null)"
run_rm "$body_shape" --summary
[[ -n "$OUT2" && "$OUT2" == "$OUT" ]] && pass "(summary-from) matches --summary on the same roadmap" || fail "(summary-from) '$OUT2' vs '$OUT'"
printf 'line\tA\ttrue\tgh-issue 5 closed\t2026-01-01\nline\tB\tfalse\tx\t2026-01-01\ndeferral\tC\ttrue\ty\t2026-01-01\n' > "$SB/rows2.tsv"
reset_marks
OUT2="$(bash "$SITREP" --summary-from "$SB/rows2.tsv" 2>/dev/null)"
[[ "$OUT2" == "lines 1/2 deferrals 1/1" && ! -e "$MARK/gh" ]] && pass "(summary-from) hand-written rows, gh not called" || fail "(summary-from) '$OUT2'"
RC=0; bash "$SITREP" --summary-from "$SB/nosuch.tsv" >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(summary-from) unreadable file exits 2" || fail "(summary-from) rc=$RC"

echo "TEST: --summary-from refuses an empty argument, an empty file and rows it cannot read"
reset_marks
RC=0; OUT2="$(bash "$SITREP" --summary-from "" 2>"$SB/err")" || RC=$?
[[ $RC -ne 0 && -z "$OUT2" && -s "$SB/err" ]] && pass "(summary-from) empty argument refused, nothing run" || fail "(summary-from) '' rc=$RC out='$OUT2'"
: > "$SB/empty.tsv"
printf 'hello world\n' > "$SB/garbage.tsv"
printf 'line\tA\ttrue\tx\t2026-01-01\nline\tB\ttr' > "$SB/cut.tsv"
printf 'line\tA\tmaybe\tx\t2026-01-01\n' > "$SB/badword.tsv"
for f in empty garbage cut badword; do
    RC=0; OUT2="$(bash "$SITREP" --summary-from "$SB/$f.tsv" 2>"$SB/err")" || RC=$?
    [[ $RC -ne 0 && -z "$OUT2" && -s "$SB/err" ]] && pass "(summary-from) $f rows file refused with a message" || fail "(summary-from) $f rc=$RC out='$OUT2'"
done
printf 'section\t(no Direction section)\tunchecked\tnone\t2026-01-01\n' > "$SB/section.tsv"
OUT2="$(bash "$SITREP" --summary-from "$SB/section.tsv" 2>/dev/null)"
[[ "$OUT2" == "lines 0/0 deferrals 0/0" ]] && pass "(summary-from) a section row alone is a real run" || fail "(summary-from) section '$OUT2'"

echo "TEST: a run that did not read the roadmap has no summary to record"
printf 'section\t(roadmap not found: /x/roadmap.md)\tunchecked\tnone\t2026-01-01\n' > "$SB/notfound.tsv"
printf 'section\t(roadmap not readable: /x/roadmap.md)\tunknown\tnone\t2026-01-01\n' > "$SB/notreadable.tsv"
for f in notfound notreadable; do
    RC=0; OUT2="$(bash "$SITREP" --summary-from "$SB/$f.tsv" 2>"$SB/err")" || RC=$?
    [[ $RC -eq 3 && -z "$OUT2" && "$(cat "$SB/err")" == *"roadmap was not read"*"/x/roadmap.md"* ]] \
        && pass "(not read) --summary-from refuses $f rows: exit 3, no summary" || fail "(not read) $f rc=$RC out='$OUT2' err=$(cat "$SB/err")"
done
RC=0; OUT2="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --roadmap "$SB/root/docs/nosuch.md" --summary 2>"$SB/err")" || RC=$?
[[ $RC -eq 3 && -z "$OUT2" && "$(cat "$SB/err")" == *"roadmap not found: $SB/root/docs/nosuch.md"* ]] \
    && pass "(not read) --summary on a missing roadmap: exit 3, no 0/0" || fail "(not read) --summary rc=$RC out='$OUT2' err=$(cat "$SB/err")"

echo "TEST: an interrupted run exits non-zero and prints no rows"
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
sleep 1
EOF
printf '%s' "$(direction '| Before | file-exists docs/notes.md |' '| Slow | script check_design_anchors.sh |')" > "$SB/root/docs/roadmap.md"
# Job control gives the background run its own process group, so SIGINT
# is not ignored in it, as it is for a plain `&` job. A run started with
# SIGINT already ignored cannot see one at all; the probe skips that case.
for sig in INT TERM; do
    RC=0
    ( set -m
      bash -c 'kill -'"$sig"' $$; exit 0' & wait $! && exit 99
      bash "$SITREP" --root "$SB/root" > "$SB/int.out" 2>/dev/null &
      pid=$!
      sleep 0.3
      kill -"$sig" "$pid"
      wait "$pid" ) 2>/dev/null || RC=$?
    if [[ $RC -eq 99 ]]; then
        pass "(interrupt $sig) skipped: $sig is ignored in this environment"
    else
        [[ $RC -ne 0 && ! -s "$SB/int.out" ]] && pass "(interrupt $sig) exit $RC, no rows" || fail "(interrupt $sig) rc=$RC out='$(cat "$SB/int.out")'"
    fi
done
# running <pid>: the process exists and is not a zombie (a killed check
# re-parented to a slow reaper still answers kill -0).
running() {
    [[ -n "$1" ]] && kill -0 "$1" 2>/dev/null || return 1
    [[ "$(ps -o stat= -p "$1" 2>/dev/null)" != Z* ]]
}
# gone_within_5s <pid>: true once <pid> is no longer running, polled for
# up to 5 seconds. A killed check can take more than a moment to go when
# the machine is busy (seen once in a parallel run of the suites, issue
# #444); a bounded poll costs nothing when it goes at once.
gone_within_5s() {
    local _
    for _ in $(seq 50); do
        running "$1" || return 0
        sleep 0.1
    done
    ! running "$1"
}
echo "TEST: an interrupted run kills the running check at once"
# The check records its pid and sleeps far past the test's patience; a
# signal must end the run and the check within a few seconds, not when the
# sleep or the timeout ends.
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
echo \$\$ > "$SB/slow.pid"
exec sleep 30
EOF
printf '%s' "$(direction '| Slow | script check_design_anchors.sh |' '| After | file-exists docs/notes.md |')" > "$SB/root/docs/roadmap.md"
for how in "TERM pid" "INT pid" "INT group"; do
    sig="${how% *}"; to="${how#* }"
    rm -f "$SB/slow.pid"
    RC=0
    start=$SECONDS
    ( set -m
      bash -c 'kill -'"$sig"' $$; exit 0' & wait $! && exit 99
      SITREP_TIMEOUT=60 bash "$SITREP" --root "$SB/root" > "$SB/int.out" 2>/dev/null &
      pid=$!
      for _ in $(seq 50); do [ -s "$SB/slow.pid" ] && break; sleep 0.1; done
      if [ "$to" = group ]; then kill -"$sig" -- "-$pid"; else kill -"$sig" "$pid"; fi
      wait "$pid" ) 2>/dev/null || RC=$?
    took=$((SECONDS - start))
    slow="$(cat "$SB/slow.pid" 2>/dev/null)"
    alive=no
    gone_within_5s "$slow" || alive=yes
    if [[ $RC -eq 99 ]]; then
        pass "(interrupt now) $how skipped: $sig is ignored in this environment"
    else
        [[ $RC -ne 0 && $RC -ne 99 && ! -s "$SB/int.out" && -n "$slow" && $alive == no && $took -lt 8 ]] \
            && pass "(interrupt now) $how: exit $RC in ${took}s, no rows, the check is gone" \
            || fail "(interrupt now) $how: rc=$RC took=${took}s pid=${slow:-none} alive=$alive out='$(cat "$SB/int.out")'"
    fi
    [[ -n "$slow" ]] && kill -KILL "$slow" 2>/dev/null
done
rm -f "$SB/slow.pid"
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "\$PWD" "\$*" >> "$MARK/check_design_anchors.sh"
exit "\$(cat "$RCD/check_design_anchors.sh" 2>/dev/null || echo 0)"
EOF

# --- 12. run through the scripts/ symlink ----------------------------------------------------
echo "TEST: run through a scripts/ symlink, the default root is the checkout"
WS="$SB/ws"
mkdir -p "$WS/.agent/scripts" "$WS/docs"
for f in sitrep_checks.sh _issue_helpers.sh _project_registry.sh; do cp "$SCRIPT_DIR/../$f" "$WS/.agent/scripts/"; done
ln -s .agent/scripts "$WS/scripts"
printf '## Direction\n\n| Line | Check |\n|---|---|\n| Self | file-exists docs/roadmap.md |\n' > "$WS/docs/roadmap.md"
OUT="$(cd "$SB/elsewhere" && bash "$WS/scripts/sitrep_checks.sh" --summary 2>/dev/null)"
[[ "$OUT" == "lines 1/1 deferrals 0/0" ]] && pass "(symlink) default root read through scripts/" || fail "(symlink) '$OUT'"

# --- 13. the sit-rep skill's own commands -----------------------------------------------------
# The skill's steps are shell blocks the session runs as written; these run
# them (a ```bash block under "### <n>.", the first unless named) against
# a sandbox workspace.
SKILL="$SCRIPT_DIR/../../../.claude/skills/sitrep/SKILL.md"
skill_step() {  # <n> [k]: the k-th (default first) bash block of step n
    awk -v n="$1" -v k="${2:-1}" '
        $0 ~ "^### " n "\\. " { s = 1; next }
        s && /^### / { exit }
        s && !b && /^```bash/ { if (++c == k) b = 1; next }
        b && /^```/ { exit }
        b { print }' "$SKILL"
}
HOMESB="$SB/home"
mkdir -p "$HOMESB/.claude" "$SB/notes"
printf '%s' "$WS" > "$HOMESB/.claude/agent-workspace-root"
cp "$SCRIPT_DIR/../_settings.sh" "$WS/.agent/scripts/"
# The root helper and what it needs, in every sandbox workspace (issue #418).
ROOT_HELPERS="sitrep_root.sh session_root.sh _project_registry.sh _worktree_helpers.sh _issue_helpers.sh sitrep_ci_main.sh sitrep_carried.sh _roadmap_issue_rows.sh"
add_helpers() { local f; for f in $ROOT_HELPERS; do cp "$SCRIPT_DIR/../$f" "$1/.agent/scripts/"; done; }
add_helpers "$WS"
cp -r "$SCRIPT_DIR/../../project_types" "$WS/.agent/project_types"
# here: where a step runs, the root it reports on: the sandbox workspace
# that agent-workspace-root names (or $AT, a project root, when set).
here() { local w; w="$(cat "$HOMESB/.claude/agent-workspace-root" 2>/dev/null)"; echo "${AT:-${w:-$WS}}"; }
printf 'inbox=%s\nrun_record=%s\n' "$SB/notes/inbox.txt" "$SB/notes/runs.txt" > "$WS/.agent/settings.local"
printf '## Direction\n\n**Path 1, One.** First.\n\n**Path 2, Two.** Second.\n\n| Line | Check |\n|---|---|\n| Issue | gh-issue acme/widgets#5 closed |\n| Self | file-exists docs/roadmap.md |\n\n| Deferral | Revisit check |\n|---|---|\n| Later | file-exists docs/ghost.md |\n' > "$WS/docs/roadmap.md"
# run_step <n> [sed expr]: runs step n's block with the sandbox HOME; sets OUT, RC
run_step() {
    local blk; blk="$(skill_step "$1")"
    [ -n "${2:-}" ] && blk="$(sed "$2" <<< "$blk")"
    RC=0
    OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
}

echo "TEST: sit-rep step 1 runs the checks once and shows rows and summary"
reset_marks
run_step 1
rows_file="$(sed -n 's/^rows_file=//p' <<< "$OUT")"
n_gh="$(grep -c . "$MARK/gh" 2>/dev/null || true)"
[[ "$n_gh" == 1 ]] && pass "(skill 1) gh called once for one gh row" || fail "(skill 1) gh called ${n_gh:-0} times: $OUT"
[[ "$OUT" == *"lines 2/2 deferrals 0/1"* && -n "$rows_file" && -f "$rows_file" ]] \
    && pass "(skill 1) summary shown, rows saved" || fail "(skill 1) '$OUT'"
# The Line table sits under Path 2's paragraph (the nearest one above it),
# so Path 1 has no lines (issue #563).
[[ "$OUT" == *$'--- next steps\nPath 1, One\tno lines (no design yet)\nPath 2, Two\tnone open\nrows_file='* ]] \
    && pass "(skill 1) next steps per path from the saved rows, before rows_file" || fail "(skill 1) next steps '$OUT'"

echo "TEST: sit-rep step 1 with a failed run keeps no rows file and says so"
mv "$WS/.agent/scripts/sitrep_checks.sh" "$SB/sitrep_checks.real"
printf '#!/usr/bin/env bash\nprintf "line\\tA\\ttrue\\tx\\t2026-01-01\\n"\nexit 130\n' > "$WS/.agent/scripts/sitrep_checks.sh"
chmod +x "$WS/.agent/scripts/sitrep_checks.sh"
mkdir -p "$SB/t1"
TMPDIR="$SB/t1" run_step 1
[[ "$OUT" != *rows_file=* && "$OUT" == *"exit 130"* && -z "$(ls -A "$SB/t1")" ]] \
    && pass "(skill 1) failed run: no rows_file, file removed, exit named" || fail "(skill 1) failed run: '$OUT' left: $(ls -A "$SB/t1")"
mv "$SB/sitrep_checks.real" "$WS/.agent/scripts/sitrep_checks.sh"

echo "TEST: sit-rep step 1 killed while the checks run stops them and removes the rows file"
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
echo \$\$ > "$SB/slow.pid"
exec sleep 30
EOF
cp "$WS/docs/roadmap.md" "$SB/roadmap.saved"
printf '## Direction\n\n| Line | Check |\n|---|---|\n| Slow | script check_design_anchors.sh |\n' > "$WS/docs/roadmap.md"
mkdir -p "$SB/t1c"
rm -f "$SB/slow.pid"
blk="$(skill_step 1)"
start=$SECONDS
RC=0
( cd "$(here)" || exit 98
  HOME="$HOMESB" TMPDIR="$SB/t1c" bash -c "$blk" > "$SB/step1.out" 2>&1 &
  bpid=$!
  for _ in $(seq 50); do [ -s "$SB/slow.pid" ] && break; sleep 0.1; done
  kill -TERM "$bpid"
  wait "$bpid" ) || RC=$?
took=$((SECONDS - start))
slow="$(cat "$SB/slow.pid" 2>/dev/null)"
alive=no; gone_within_5s "$slow" || alive=yes
[[ $RC -eq 143 && -n "$slow" && $alive == no && $took -lt 8 && -z "$(ls -A "$SB/t1c")" \
    && "$(cat "$SB/step1.out")" != *rows_file=* ]] \
    && pass "(skill 1) TERM: exit 143 in ${took}s, check gone, rows file removed" \
    || fail "(skill 1) TERM: rc=$RC took=${took}s alive=$alive left: $(ls -A "$SB/t1c") out='$(cat "$SB/step1.out")'"
[[ -n "$slow" ]] && kill -KILL "$slow" 2>/dev/null
rm -f "$SB/slow.pid"
mv "$SB/roadmap.saved" "$WS/docs/roadmap.md"
cat > "$RUNNER/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "\$PWD" "\$*" >> "$MARK/check_design_anchors.sh"
exit "\$(cat "$RCD/check_design_anchors.sh" 2>/dev/null || echo 0)"
EOF

echo "TEST: sit-rep step 1 with no roadmap shows why and keeps nothing to record"
mv "$WS/docs/roadmap.md" "$SB/roadmap.saved"
mkdir -p "$SB/t1b"
TMPDIR="$SB/t1b" run_step 1
mv "$SB/roadmap.saved" "$WS/docs/roadmap.md"
[[ "$OUT" == *"(roadmap not found: "* && "$OUT" == *"no summary"* && "$OUT" != *rows_file=* \
    && "$OUT" != *"lines 0/0"* && -z "$(ls -A "$SB/t1b")" ]] \
    && pass "(skill 1) roadmap not found: row shown, no rows_file, file removed" || fail "(skill 1) no roadmap: '$OUT' left: $(ls -A "$SB/t1b")"

echo "TEST: sit-rep step 4 records the summary of the same rows and the inbox count"
printf '2026-10-12 10:00 -0400\tworkspace\t-\ta\n2026-10-12 10:00 -0400\tworkspace\t-\tb\n2026-10-12 10:00 -0400\tworkspace\t-\tc\n' > "$SB/notes/inbox.txt"
reset_marks
echo OPEN > "$SB/gh_state"   # a re-run would now give lines 1/2
# Step 2 counted 2 lines; a capture made since must not be in the record.
run_step 4 "s|<rows_file printed in step 1>|$rows_file|; s|<inbox_lines printed in step 2>|2|"
last="$(tail -n1 "$SB/notes/runs.txt" 2>/dev/null)"
[[ "$(cut -f2-4 <<< "$last")" == $'workspace\tlines 2/2 deferrals 0/1 paths P1 none P2 2/2\tinbox 2' && ! -e "$MARK/gh" ]] \
    && pass "(skill 4) record from the saved rows and step 2's count, nothing re-run" || fail "(skill 4) last='$last' out='$OUT'"
[[ -n "$rows_file" && ! -e "$rows_file" ]] && pass "(skill 4) rows file removed" || fail "(skill 4) rows file left: $rows_file"
[[ "$(cut -f5- <<< "$last")" == $'2026-10-12 10:00 -0400\tworkspace\t-\tb' ]] \
    && pass "(skill 4) the record keeps the last inbox line step 2 counted" || fail "(skill 4) seen line: '$(cut -f5- <<< "$last")'"
printf 'inbox=%s\nrun_record=%s\n' "$SB/notes/inbox.txt" "$SB/nodir/runs.txt" > "$WS/.agent/settings.local"
printf 'line\tA\ttrue\tx\t2026-01-01\n' > "$SB/rows3.tsv"
run_step 4 "s|<rows_file printed in step 1>|$SB/rows3.tsv|; s|<inbox_lines printed in step 2>|3|"
[[ $RC -eq 0 && ! -e "$SB/nodir" && "$OUT" == *"not written"* ]] \
    && pass "(skill 4) missing record directory: not written, said so" || fail "(skill 4) nodir rc=$RC '$OUT'"
printf 'inbox=%s\nrun_record=%s\n' "$SB/notes/inbox.txt" "$SB/notes/runs.txt" > "$WS/.agent/settings.local"
before="$(wc -l < "$SB/notes/runs.txt")"
for case in "no rows file:" "empty rows file:$SB/empty.tsv" "roadmap not read:$SB/notfound.tsv"; do
    label="${case%%:*}"; f="${case#*:}"
    run_step 4 "s|<rows_file printed in step 1>|$f|; s|<inbox_lines printed in step 2>|3|"
    [[ $RC -eq 0 && "$(wc -l < "$SB/notes/runs.txt")" -eq $before && "$OUT" == *"not written"* ]] \
        && pass "(skill 4) $label: not written, said so" || fail "(skill 4) $label: rc=$RC '$OUT'"
done
printf 'line\tA\ttrue\tx\t2026-01-01\n' > "$SB/rows3.tsv"
run_step 4 "s|<rows_file printed in step 1>|$SB/rows3.tsv|"
[[ $RC -eq 0 && "$(wc -l < "$SB/notes/runs.txt")" -eq $before && "$OUT" == *"not written"* ]] \
    && pass "(skill 4) inbox count left as the placeholder: not written" || fail "(skill 4) placeholder: rc=$RC '$OUT'"

echo "TEST: sit-rep step 4 keeps a record without a final newline apart, and says when it cannot append"
printf '2026-10-12 09:00 -0400\tworkspace\tlines 0/2 deferrals 0/1\tinbox 1' > "$SB/notes/runs.txt"
printf 'line\tA\ttrue\tx\t2026-01-01\n' > "$SB/rows4.tsv"
run_step 4 "s|<rows_file printed in step 1>|$SB/rows4.tsv|; s|<inbox_lines printed in step 2>|2|"
[[ "$(wc -l < "$SB/notes/runs.txt" | tr -d ' ')" -eq 2 \
    && "$(sed -n 1p "$SB/notes/runs.txt")" == *$'\tinbox 1' \
    && "$(sed -n 2p "$SB/notes/runs.txt" | cut -f2-4)" == $'workspace\tlines 1/1 deferrals 0/0\tinbox 2' \
    && "$OUT" == *"written to"* ]] \
    && pass "(skill 4) a glued last line gets its newline first" || fail "(skill 4) glued: '$(cat -A "$SB/notes/runs.txt")' out='$OUT'"
if [[ "$(id -u)" -eq 0 ]]; then
    pass "(skill 4) read-only record skipped: running as root"
else
    cp "$SB/notes/runs.txt" "$SB/runs.before"
    chmod 444 "$SB/notes/runs.txt"
    printf 'line\tA\ttrue\tx\t2026-01-01\n' > "$SB/rows4.tsv"
    run_step 4 "s|<rows_file printed in step 1>|$SB/rows4.tsv|; s|<inbox_lines printed in step 2>|2|"
    chmod 644 "$SB/notes/runs.txt"
    [[ "$OUT" == *"not written (could not append to $SB/notes/runs.txt)"* && "$OUT" != *"written to"* ]] \
        && cmp -s "$SB/runs.before" "$SB/notes/runs.txt" \
        && pass "(skill 4) an append that fails says not written" || fail "(skill 4) read-only: '$OUT'"
    rm -f "$SB/runs.before"
fi

echo "TEST: sit-rep step 2 counts the inbox lines after the last one the previous run saw"
printf '2026-10-12 10:00 -0400\tworkspace\t-\ta\n2026-10-12 10:00 -0400\tworkspace\t-\tb\n2026-10-12 10:00 -0400\tworkspace\t-\tc\n' > "$SB/notes/inbox.txt"
rec() {  # <count> [<seen inbox line>]: one workspace record line
    printf '2026-10-12 10:00 -0400\tworkspace\tlines 1/2 deferrals 0/1\tinbox %s\t%s\n' "$1" "${2:-}" > "$SB/notes/runs.txt"
}
ib() { printf '2026-10-12 10:00 -0400\tworkspace\t-\t%s' "$1"; }
rec 2 "$(ib b)"
run_step 2
[[ "$OUT" == *"inbox_lines=3"* && "$OUT" == *"inbox_new=1"* ]] \
    && pass "(skill 2) same-minute capture counted new" || fail "(skill 2) '$OUT'"
rec 0
run_step 2
[[ "$OUT" == *"inbox_new=3"* ]] && pass "(skill 2) a run that saw an empty inbox: every line is new" || fail "(skill 2) from zero '$OUT'"
# Six lines seen; three removed from the top, five captured: 5 new, not 8 - 6 = 2.
: > "$SB/notes/inbox.txt"
for t in d e f g h i; do ib "$t" >> "$SB/notes/inbox.txt"; echo >> "$SB/notes/inbox.txt"; done
rec 6 "$(ib i)"
sed -i '1,3d' "$SB/notes/inbox.txt"
for t in n1 n2 n3 n4 n5; do ib "$t" >> "$SB/notes/inbox.txt"; echo >> "$SB/notes/inbox.txt"; done
run_step 2
[[ "$OUT" == *"inbox_lines=8"* && "$OUT" == *"inbox_new=5"* ]] \
    && pass "(skill 2) lines removed above the last one seen: new lines still counted right" || fail "(skill 2) removed+added '$OUT'"
rec 6 "$(ib gone)"
run_step 2
[[ "$OUT" == *"inbox_new=unknown (the line the last run saw last is gone)"* ]] \
    && pass "(skill 2) the last line seen was removed: unknown, with the reason" || fail "(skill 2) gone '$OUT'"
ib n2 >> "$SB/notes/inbox.txt"; echo >> "$SB/notes/inbox.txt"
rec 3 "$(ib n2)"
run_step 2
[[ "$OUT" == *"inbox_new=unknown (the line the last run saw last appears more than once)"* ]] \
    && pass "(skill 2) the last line seen now appears twice, not at its place: unknown" || fail "(skill 2) twice '$OUT'"
rec 5 "$(ib n2)"
run_step 2
[[ "$OUT" == *"inbox_new=4"* ]] && pass "(skill 2) a duplicate is fine when the line is still at its place" || fail "(skill 2) twice at place '$OUT'"
printf '2026-10-12 10:00 -0400\tworkspace\tlines 1/2 deferrals 0/1\n' > "$SB/notes/runs.txt"
run_step 2
[[ "$OUT" == *"inbox_new=unknown (the last record has no inbox count)"* ]] && pass "(skill 2) no count in the record: unknown" || fail "(skill 2) no count '$OUT'"

echo "TEST: sit-rep step 2 skips blank lines in the count, the oldest and the list"
printf '\n  \n%s\n\n%s\n \n' "$(ib x)" "$(ib y)" > "$SB/notes/inbox.txt"
sed -i '1s/^/\r/' "$SB/notes/inbox.txt"
rec 1 "$(ib x)"
run_step 2
listed="$(sed -n '/^---$/,$p' <<< "$OUT" | sed 1d)"
[[ "$OUT" == *"inbox_lines=2"* && "$OUT" == *"inbox_oldest=2026-10-12 10:00 -0400"* && "$OUT" == *"inbox_new=1"* \
    && "$(grep -c . <<< "$listed")" -eq 2 && "$(grep -c '^[[:space:]]*$' <<< "$listed")" -eq 0 ]] \
    && pass "(skill 2) blank lines skipped everywhere" || fail "(skill 2) blanks '$OUT'"

echo "TEST: sit-rep step 4 then step 2: the record's last line anchors the next count"
printf '%s\n%s\n' "$(ib p)" "$(ib q)" > "$SB/notes/inbox.txt"
: > "$SB/notes/runs.txt"
printf 'line\tA\ttrue\tx\t2026-01-01\n' > "$SB/rows5.tsv"
run_step 4 "s|<rows_file printed in step 1>|$SB/rows5.tsv|; s|<inbox_lines printed in step 2>|2|"
sed -i '1d' "$SB/notes/inbox.txt"
printf '%s\n%s\n' "$(ib r)" "$(ib s)" >> "$SB/notes/inbox.txt"
run_step 2
[[ "$OUT" == *"inbox_lines=3"* && "$OUT" == *"inbox_new=2"* ]] \
    && pass "(skill 4+2) one removed, two captured: two new" || fail "(skill 4+2) '$OUT' record='$(cat "$SB/notes/runs.txt")'"
printf '%s\n%s\n%s\n' "$(ib a)" "$(ib b)" "$(ib c)" > "$SB/notes/inbox.txt"

echo "TEST: sit-rep steps with an empty agent-workspace-root file fall back to the cwd"
: > "$HOMESB/.claude/agent-workspace-root"
blk="$(skill_step 2)"
RC=0; OUT="$(cd "$WS" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ "$OUT" == *"inbox_lines=3"* ]] && pass "(skill root) empty root file: WS_ROOT is the cwd" || fail "(skill root) '$OUT'"
printf '%s' "$WS" > "$HOMESB/.claude/agent-workspace-root"

echo "TEST: sit-rep step 3 with no GitHub remote does not call gh"
printf '#!/usr/bin/env bash\necho "[]"\n' > "$WS/.agent/scripts/worktree_list.sh"; chmod +x "$WS/.agent/scripts/worktree_list.sh"
reset_marks
run_step 3
[[ ! -e "$MARK/gh" && "$OUT" == *"no pull-request source for this root ("*")"* && "$OUT" != *"reason not given"* ]] && pass "(skill 3) no pull-request source: gh not called, said so with the reason" || fail "(skill 3) '$OUT' gh=$(cat "$MARK/gh" 2>/dev/null)"

echo "TEST: sit-rep step 3 gives each worktree with an issue its title and latest timeline entry"
# The step names each timeline through the records lookup (records_file.sh).
for f in progress_read.py records_file.sh _resolve_work_plans_dir.sh _worktree_helpers.sh _real_case_path.sh; do cp "$SCRIPT_DIR/../$f" "$WS/.agent/scripts/"; done
mkdir -p "$SB/wt7/.agent/work-plans/issue-7" "$SB/wt8"
# A worktree is a git checkout: the records lookup (records_file.sh) the
# step reads the timeline through answers only inside one.
as_repo() { local d; for d in "$@"; do git init -q -b "feature/issue-${d##*[!0-9]}" "$d" 2>/dev/null || git init -q "$d"; done; }
as_repo "$SB/wt7" "$SB/wt8"
printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n## Issue Review\n**Status**: complete\n**When**: 2026-10-01 10:00 -04:00\n**By**: t\n\n**Issue**: #7\n\n## Implementation\n**Status**: partial\n**When**: 2026-10-02 10:00 -04:00\n**By**: t\n\n**Issue**: #7\n' \
    > "$SB/wt7/.agent/work-plans/issue-7/progress.md"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"main","issue":null,"branch":"main","path":"$WS"},{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"$SB/wt7","repo":"workspace"},{"type":"workspace","issue":null,"skill":"research","branch":"skill/research-1","path":"$SB/wts"},{"type":"workspace","issue":8,"branch":"feature/issue-8","path":"$SB/wt8","repo":"workspace"}]}'
EOF
reset_marks
blk="$(skill_step 3 2)"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'workspace\tworkspace\tfeature/issue-7\tissue 7\tunknown (no GitHub remote)\timplementation partial\tpath unknown (steps not checked)\nworkspace\tworkspace\tfeature/issue-8\tissue 8\tunknown (no GitHub remote)\tno progress record yet\tpath unknown (steps not checked)' && ! -e "$MARK/gh" ]] \
    && pass "(skill 3) latest entry in state words; no row for main or a skill worktree; no remote, no gh" || fail "(skill 3) flight rc=$RC '$OUT'"

echo "TEST: sit-rep step 3 reads each worktree field by name: an empty branch or repo shifts nothing"
# Tab is IFS whitespace, so `read` with IFS=TAB folds empty fields: the
# issue number became the path. Detached (branch null), no repo, and an
# empty-string branch, each beside a worktree whose fields are all there.
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"workspace","issue":7,"branch":null,"path":"$SB/wt7"},{"type":"workspace","issue":8,"branch":"","path":"$SB/wt8","repo":""},{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"$SB/wt7","repo":"workspace"}]}'
EOF
reset_marks
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'workspace\tworkspace\t(no branch)\tissue 7\tunknown (no GitHub remote)\timplementation partial\tpath unknown (steps not checked)\nworkspace\tworkspace\t(no branch)\tissue 8\tunknown (no GitHub remote)\tno progress record yet\tpath unknown (steps not checked)\nworkspace\tworkspace\tfeature/issue-7\tissue 7\tunknown (no GitHub remote)\timplementation partial\tpath unknown (steps not checked)' ]] \
    && pass "(skill 3) no branch or no repo: the issue and path stay in place, read as (no branch)" || fail "(skill 3) empty fields rc=$RC '$OUT'"

echo "TEST: sit-rep step 3 reads a package worktree's repository and timeline through its manifest"
# Two ADR-0012 package worktrees: aggregate directories (not checkouts)
# holding two checkouts of different repositories each.
for p in pkg pkg2; do
    for r in a b; do
        git init -q "$SB/$p/src/pkg_$r"
        git -C "$SB/$p/src/pkg_$r" remote add origin "https://github.com/acme/pkg_$r.git"
    done
done
printf '# project=p issue=acme/pkg_b#12 layer=l1\n/o/a\tsrc/pkg_a\tfeature/pkg_b-issue-12\n/o/b\tsrc/pkg_b\tfeature/issue-12\n' > "$SB/pkg/.worktree-repos"
printf '# project=p issue=13 layer=l1\n/o/a\tsrc/pkg_a\tfeature/issue-13\n/o/b\tsrc/pkg_b\tfeature/issue-13\n' > "$SB/pkg2/.worktree-repos"
mkdir -p "$SB/pkg/src/pkg_b/.agent/work-plans/issue-12"
as_repo "$SB/pkg/src/pkg_b"
cp "$SB/wt7/.agent/work-plans/issue-7/progress.md" "$SB/pkg/src/pkg_b/.agent/work-plans/issue-12/progress.md"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"project","issue":12,"branch":"feature/issue-12,feature/issue-12","path":"$SB/pkg","repo":"p"},{"type":"project","issue":13,"branch":"feature/issue-13,feature/issue-13","path":"$SB/pkg2","repo":"p"}]}'
EOF
reset_marks
echo "Package title" > "$SB/gh_state"
# A Direction line names project p, so the workspace's report lists its
# worktrees (issue #418: project work no Direction line names drops out).
printf 'path\tPath 1, One\ttrue\tlines\t2026-10-15\nline\tP validates\tfalse\tscript adapter --project p validate\t2026-10-15\n' > "$SB/rows-p"
# p is registered: an unregistered name resolves to nothing (issue #265
# part 4), so a Direction line naming one keeps no worktree.
mkdir -p "$SB/p"
printf 'p  ros2_colcon  %s\n' "$SB/p" > "$WS/.agent/projects.local"
blkpp="${blk//<rows_file printed in step 1>/$SB/rows-p}"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkpp" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(sed -n 1p <<< "$OUT")" == $'project\tp\tfeature/issue-12,feature/issue-12\tissue 12\tPackage title\timplementation partial\tPath 1, One' ]] \
    && pass "(skill 3) package worktree: title from the header's repository, timeline found in a listed checkout" || fail "(skill 3) package rc=$RC '$OUT'"
[[ "$(cat "$MARK/gh" 2>/dev/null)" == "issue view 12 -R acme/pkg_b --json title --jq .title" ]] \
    && pass "(skill 3) package worktree: gh asked the header's repository only" || fail "(skill 3) package gh: $(cat "$MARK/gh" 2>/dev/null)"
[[ "$(sed -n 2p <<< "$OUT")" == $'project\tp\tfeature/issue-13,feature/issue-13\tissue 13\tunknown (its checkouts are not all in one GitHub repository)\tunknown (no repository to read it from)\tPath 1, One' ]] \
    && pass "(skill 3) package worktree with a bare issue number and two repositories: no guess" || fail "(skill 3) package bare '$OUT'"
printf 'part\tdocs/part/roadmap.md\ttrue\tread\t2026-11-18\nsubline\tdocs/part/roadmap.md: P validates\tfalse\tscript adapter --project p validate\t2026-11-18\n' > "$SB/rows-part"
blkpart="${blk//<rows_file printed in step 1>/$SB/rows-part}"
reset_marks
echo "Package title" > "$SB/gh_state"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkpart" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(sed -n 1p <<< "$OUT" | cut -f7)" == docs/part/roadmap.md ]] \
    && pass "(skill 3) work only a sub-roadmap's line names is marked with the sub-roadmap's path (issue #488)" || fail "(skill 3) part '$OUT'"

echo "TEST: sit-rep step 3 reads a package worktree's title and timeline from the issue's repository only"
# pkg4: issue 14 of acme/pkg_b; acme/pkg_a, listed first, has its own
# issue 14 timeline. pkg5: issue 15 of acme/pkg_b; only acme/pkg_a has a
# timeline 15. pkg6: bare issue=16, the first checkout has no remote and
# the second is acme/pkg_b. pkg7: bare issue=17, both checkouts acme/pkg_b.
for p in pkg4 pkg5 pkg6 pkg7; do
    for r in a b; do git init -q "$SB/$p/src/pkg_$r"; done
done
for p in pkg4 pkg5; do
    git -C "$SB/$p/src/pkg_a" remote add origin "https://github.com/acme/pkg_a.git"
    git -C "$SB/$p/src/pkg_b" remote add origin "https://github.com/acme/pkg_b.git"
done
git -C "$SB/pkg6/src/pkg_b" remote add origin "https://github.com/acme/pkg_b.git"
git -C "$SB/pkg7/src/pkg_a" remote add origin "git@github.com:acme/pkg_b.git"
git -C "$SB/pkg7/src/pkg_b" remote add origin "https://github.com/acme/pkg_b.git"
printf '# project=p issue=acme/pkg_b#14 layer=l1\n/o/a\tsrc/pkg_a\tfeature/pkg_b-issue-14\n/o/b\tsrc/pkg_b\tfeature/issue-14\n' > "$SB/pkg4/.worktree-repos"
printf '# project=p issue=acme/pkg_b#15 layer=l1\n/o/a\tsrc/pkg_a\tfeature/pkg_b-issue-15\n/o/b\tsrc/pkg_b\tfeature/issue-15\n' > "$SB/pkg5/.worktree-repos"
printf '# project=p issue=16 layer=l1\n/o/a\tsrc/pkg_a\tfeature/issue-16\n/o/b\tsrc/pkg_b\tfeature/issue-16\n' > "$SB/pkg6/.worktree-repos"
printf '# project=p issue=17 layer=l1\n/o/a\tsrc/pkg_a\tfeature/issue-17\n/o/b\tsrc/pkg_b\tfeature/issue-17\n' > "$SB/pkg7/.worktree-repos"
reviewed_only=$'---\nissue: 14\n---\n\n# Issue #14\n\n## Issue Review\n**Status**: complete\n**When**: 2026-10-01 10:00 -04:00\n**By**: t\n\n**Issue**: #14\n'
mkdir -p "$SB/pkg4/src/pkg_a/.agent/work-plans/issue-14" "$SB/pkg4/src/pkg_b/.agent/work-plans/issue-14" "$SB/pkg5/src/pkg_a/.agent/work-plans/issue-15"
as_repo "$SB/pkg4/src/pkg_a" "$SB/pkg4/src/pkg_b" "$SB/pkg5/src/pkg_a"
printf '%s' "$reviewed_only" > "$SB/pkg4/src/pkg_a/.agent/work-plans/issue-14/progress.md"
cp "$SB/wt7/.agent/work-plans/issue-7/progress.md" "$SB/pkg4/src/pkg_b/.agent/work-plans/issue-14/progress.md"
cp "$SB/wt7/.agent/work-plans/issue-7/progress.md" "$SB/pkg5/src/pkg_a/.agent/work-plans/issue-15/progress.md"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"project","issue":14,"branch":"b14","path":"$SB/pkg4","repo":"p"},{"type":"project","issue":15,"branch":"b15","path":"$SB/pkg5","repo":"p"},{"type":"project","issue":16,"branch":"b16","path":"$SB/pkg6","repo":"p"},{"type":"project","issue":17,"branch":"b17","path":"$SB/pkg7","repo":"p"}]}'
EOF
reset_marks
echo "Package title" > "$SB/gh_state"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkpp" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(sed -n 1p <<< "$OUT" | cut -f4,6)" == $'issue 14\timplementation partial' ]] \
    && pass "(skill 3) package worktree: the issue's repository's timeline, not another repository's issue of the same number" || fail "(skill 3) pkg4 '$OUT'"
[[ "$(sed -n 2p <<< "$OUT" | cut -f4,6)" == $'issue 15\tno progress record yet' ]] \
    && pass "(skill 3) package worktree: a timeline only in another repository's checkout is not read" || fail "(skill 3) pkg5 '$OUT'"
[[ "$(sed -n 3p <<< "$OUT" | cut -f4-6)" == $'issue 16\tunknown (its checkouts are not all in one GitHub repository)\tunknown (no repository to read it from)' ]] \
    && pass "(skill 3) package worktree, bare issue number: a checkout with no remote disagrees" || fail "(skill 3) pkg6 '$OUT'"
[[ "$(sed -n 4p <<< "$OUT" | cut -f4-5)" == $'issue 17\tPackage title' ]] \
    && pass "(skill 3) package worktree, bare issue number, one repository: its title" || fail "(skill 3) pkg7 '$OUT'"
[[ "$(cat "$MARK/gh" 2>/dev/null)" == $'issue view 14 -R acme/pkg_b --json title --jq .title\nissue view 15 -R acme/pkg_b --json title --jq .title\nissue view 17 -R acme/pkg_b --json title --jq .title' ]] \
    && pass "(skill 3) package worktrees: gh asked the issue's repository only, never for 16" || fail "(skill 3) pkg gh: $(cat "$MARK/gh" 2>/dev/null)"

echo "TEST: sit-rep step 3 names the latest timeline entry in state words"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"$SB/wt7","repo":"workspace"}]}'
EOF
state_of() {  # <entry heading> <status> [extra field lines]: step 3's state for a one-entry timeline
    printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n## %s\n**Status**: %s\n**When**: 2026-10-01 10:00 -04:00\n**By**: t\n\n**Branch**: feature/issue-7 at `abc1234`\n%b\n' \
        "$1" "$2" "${3:-}" > "$SB/wt7/.agent/work-plans/issue-7/progress.md"
    (cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1) | cut -f6
}
st_ok=true
while IFS='|' read -r heading status extra want; do
    got="$(state_of "$heading" "$status" "$extra")"
    [[ "$got" == "$want" ]] || { st_ok=false; echo "    $heading/$status/$extra: got '$got', want '$want'"; }
done <<'CASES'
Issue Review|complete||issue reviewed, not yet planned
Plan Authored|complete||plan written, not yet reviewed
Plan Review|complete||plan reviewed, not yet implemented
Checkpoint|complete|**After**: plan\n**Decision**: proceed|plan approved, implementing
Checkpoint|complete|**After**: plan\n**Decision**: revise|plan being revised
Checkpoint|complete|**After**: findings\n**Decision**: address|review findings being addressed
Checkpoint|complete|**After**: merge\n**Decision**: merge|approved to merge
Checkpoint|complete|**After**: phase-failed\n**Decision**: retry\n**Phase**: implement|a step failed; retrying it
Checkpoint|complete|**After**: phase-failed\n**Decision**: takeover\n**Phase**: implement|a step failed; the session is doing it by hand
Checkpoint|complete|**After**: merge-refused\n**Decision**: retriage|merge refused; reviews being triaged again
Checkpoint|complete|**After**: unexpected\n**Decision**: odd|checkpoint after unexpected: odd
Checkpoint|complete|**After**: rounds\n**Decision**: restart|goal restated by the owner; issue review starts again
Checkpoint|complete|**After**: unexpected\n**Decision**: restart|goal restated by the owner; issue review starts again
Implementation|complete||implemented
Implementation|failed||implementation failed
Local Review (Pre-Push)|complete|\n### Findings\n- [ ] (must-fix) a\n- [x] (must-fix) b\n- [ ] (suggestion) c|code reviewed, 2 findings to address
Local Review (Pre-Push)|complete|\n### Findings\n- [x] (must-fix) a\n- [x] (suggestion) b — x (deferred: y)|code reviewed, nothing open
Local Review|complete||code reviewed, nothing open
Local Review (Pre-Push)|complete|**Verdict**: approved\n\n### Findings\n- [ ] No issues found. LGTM.|code reviewed, nothing open
Local Review|complete|\n### Findings\n- [ ] (must-fix) a|code reviewed, 1 finding to address
Integrated Review|complete|\n### Fix plan\n- [x] a\n- [x] b\n\n### False positives\n- c|reviews triaged, nothing open
Integrated Review|complete|\n### Fix plan\n- [ ] a\n- [x] b|reviews triaged, 1 finding to address
External Review (round 2)|complete|\n### Findings\n- [ ] a\n- [ ] b|reviews triaged, 2 findings to address
External Review (Round 5-6)|partial||review triage partial
Merge (report-only)|complete||merged although the merge check found problems
Merge (unreviewed)|complete||merged without review
CASES
$st_ok && pass "(skill 3) every timeline state reads as the mapping table says" || fail "(skill 3) state words (cases above)"

echo "TEST: sit-rep step 3 marks each piece of work with the path whose line names it"
# A Direction line names the issue in its own cells, or a check names the
# worktree's project: the mark is that line's path, as step 1's rows group
# it (issue #563); a line above the first path is "no path (a line names
# it)". Work no line names is "no path line (...)", with what its issue
# review says it serves. A deferral naming an issue names no path. Project worktrees
# no Direction line of the workspace names (q, r) are not in its report
# (issue #418); the project-session tests below cover a project's own
# goal and a bare number of another repository.
mkdir -p "$SB/wt9/.agent/work-plans/issue-9" "$SB/wt8/.agent/work-plans/issue-8" "$SB/pq" "$SB/pr/.agent/work-plans/issue-4"
as_repo "$SB/wt9" "$SB/wt8" "$SB/pq" "$SB/pr"
served=$'---\nissue: 8\n---\n\n# Issue #8\n\n## Issue Review\n**Status**: complete\n**When**: 2026-10-01 10:00 -04:00\n**By**: t\n\n**Issue**: #8\n\n### Scope Assessment\n\n**Serves**: Easy to use\n'
printf '%s' "$served" > "$SB/wt8/.agent/work-plans/issue-8/progress.md"
printf '%s' "${served//\*\*Serves\*\*: Easy to use/**Serves**: none}" > "$SB/wt9/.agent/work-plans/issue-9/progress.md"
printf '%s' "${served//issue: 8/issue: 4}" > "$SB/pr/.agent/work-plans/issue-4/progress.md"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"$SB/wt7","repo":"workspace"},{"type":"workspace","issue":8,"branch":"feature/issue-8","path":"$SB/wt8","repo":"workspace"},{"type":"workspace","issue":9,"branch":"feature/issue-9","path":"$SB/wt9","repo":"workspace"},{"type":"project","issue":3,"branch":"feature/issue-3","path":"$SB/pq","repo":"p"},{"type":"project","issue":7,"branch":"feature/issue-7","path":"$SB/pq","repo":"q"},{"type":"project","issue":4,"branch":"feature/issue-4","path":"$SB/pr","repo":"r"}]}'
EOF
printf 'path\tno path\ttrue\tlines\t2026-10-15\nline\tA line (#5, #7)\tfalse\tnone\t2026-10-15\npath\tPath 1, One\ttrue\tlines\t2026-10-15\nline\tThe project validates\ttrue\tscript adapter --project p validate\t2026-10-15\ndeferral\tLater (#9)\ttrue\tgh-issue 9 closed\t2026-10-15\n' > "$SB/rows3"
blk="$(skill_step 3 2)"
blkp="${blk//<rows_file printed in step 1>/$SB/rows3}"
reset_marks
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f1,2,4,7 <<< "$OUT")" == $'workspace\tworkspace\tissue 7\tno path (a line names it)\nworkspace\tworkspace\tissue 8\tno path line (serves a goal)\nworkspace\tworkspace\tissue 9\tno path line (serves no goal)\nproject\tp\tissue 3\tPath 1, One' ]] \
    && pass "(skill 3) path: a line's issue (second in a list too) or project gives that line's path by name, or no path (a line names it) above the first path; no line: what the Serves line says; deferrals do not count; project worktrees no Direction line names are not listed" \
    || fail "(skill 3) path rc=$RC '$OUT'"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f7 <<< "$OUT" | sort -u)" == "path unknown (steps not checked)" ]] \
    && pass "(skill 3) path: with no rows from step 1 the path is unknown, never guessed" || fail "(skill 3) path no rows '$OUT'"
# A checker that cannot list the paths is not "no paths": the work is
# still path unknown, and the block says why (issue #563).
cp "$WS/.agent/scripts/sitrep_checks.sh" "$SB/checks.saved"
printf '#!/usr/bin/env bash\necho "checker broke" >&2\nexit 2\n' > "$WS/.agent/scripts/sitrep_checks.sh"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(grep -v '^paths: \|^checker broke' <<< "$OUT" | cut -f7 | sort -u)" == "path unknown (steps not checked)" \
    && "$OUT" == *"paths: could not be listed (reason above)"* ]] \
    && pass "(skill 3) path: a failed --list-paths with no rows gives path unknown, never no path word" || fail "(skill 3) path list-paths failed '$OUT'"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == *"paths=unknown (the checker could not list them; reason above)" ]] \
    && pass "(skill 3) paths: a failed --list-paths is paths=unknown, not paths=none" || fail "(skill 3) paths unknown '$OUT'"
mv "$SB/checks.saved" "$WS/.agent/scripts/sitrep_checks.sh"

echo "TEST: sit-rep step 3 reads what work no line names serves from the newest complete Issue Review's Serves line only"
# A Serves line of "none" (review-issue's word for no goal) is no path; a
# newer Issue Review's Serves outranks an older one either way; a Serves
# line outside an Issue Review, or inside a fence, does not count. With
# no Serves line in the newest complete Issue Review, or no complete
# Issue Review at all (none, only partial, no timeline), nothing was said,
# and the mark says which.
ir() {  # <when> <serves line or empty> [status, default complete]
    printf '## Issue Review\n**Status**: %s\n**When**: %s\n**By**: t\n\n**Issue**: #1\n\n### Scope Assessment\n\n%s\n\n' "${3:-complete}" "$1" "$2"
}
hdr=$'---\nissue: 1\n---\n\n# Issue\n\n'
for n in 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35; do mkdir -p "$SB/wt$n/.agent/work-plans/issue-$n"; as_repo "$SB/wt$n"; done
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: none'; } > "$SB/wt21/.agent/work-plans/issue-21/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: Easy to use'; ir '2026-10-02 10:00 -04:00' '**Serves**: "none" — nothing in the README'; } > "$SB/wt22/.agent/work-plans/issue-22/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: none'; ir '2026-10-02 10:00 -04:00' '**Serves**: Easy to use'; } > "$SB/wt23/.agent/work-plans/issue-23/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' ''; printf '## Plan Authored\n**Status**: complete\n\n**Serves**: Easy to use\n\n'; } > "$SB/wt24/.agent/work-plans/issue-24/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' $'```\n## Issue Review\n**Serves**: Easy to use\n```'; } > "$SB/wt25/.agent/work-plans/issue-25/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: Nonetheless a goal'; } > "$SB/wt26/.agent/work-plans/issue-26/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: Easy to use'; ir '2026-10-02 10:00 -04:00' '' partial; ir '2026-10-03 10:00 -04:00' '' failed; } > "$SB/wt27/.agent/work-plans/issue-27/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: none'; ir '2026-10-02 10:00 -04:00' '**Serves**: Easy to use' partial; } > "$SB/wt28/.agent/work-plans/issue-28/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' $'### Notes\n\n**Status**: partial\n\n**Serves**: Easy to use'; } > "$SB/wt29/.agent/work-plans/issue-29/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: Easy to use' partial; } > "$SB/wt30/.agent/work-plans/issue-30/progress.md"
# The README line's opening words, "A safeguard has to earn its cost", are
# a goal like any other (32, 33); a Direction line naming the issue gives
# its path (34); a Serves line of none that goes on to quote the phrase
# still serves no goal (35).
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: Quality of the work, "A Safeguard has to earn its cost"'; } > "$SB/wt32/.agent/work-plans/issue-32/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: A safeguard has to earn its cost'; ir '2026-10-02 10:00 -04:00' '**Serves**: Easy to use'; } > "$SB/wt33/.agent/work-plans/issue-33/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: A safeguard has to earn its cost'; } > "$SB/wt34/.agent/work-plans/issue-34/progress.md"
{ printf '%s' "$hdr"; ir '2026-10-01 10:00 -04:00' '**Serves**: none, not "A safeguard has to earn its cost"'; } > "$SB/wt35/.agent/work-plans/issue-35/progress.md"
{ printf '{"worktrees":['
  for n in 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35; do
      [ "$n" = 21 ] || printf ','
      printf '{"type":"workspace","issue":%s,"branch":"feature/issue-%s","path":"%s","repo":"workspace"}' "$n" "$n" "$SB/wt$n"
  done
  printf ']}\n'; } > "$SB/wl-serves.json"
printf '#!/usr/bin/env bash\ncat %q\n' "$SB/wl-serves.json" > "$WS/.agent/scripts/worktree_list.sh"
{ cat "$SB/rows3"; printf 'line\tA named safeguard (#34)\tfalse\tnone\t2026-10-15\n'; } > "$SB/rows-serves"
blks="${blk//<rows_file printed in step 1>/$SB/rows-serves}"
reset_marks
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blks" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f4,7 <<< "$OUT")" == $'issue 21\tno path line (serves no goal)\nissue 22\tno path line (serves no goal)\nissue 23\tno path line (serves a goal)\nissue 24\tno path line (its issue review has no Serves line)\nissue 25\tno path line (its issue review has no Serves line)\nissue 26\tno path line (serves a goal)\nissue 27\tno path line (serves a goal)\nissue 28\tno path line (serves no goal)\nissue 29\tno path line (serves a goal)\nissue 30\tno path line (no complete issue review)\nissue 31\tno path line (no complete issue review)\nissue 32\tno path line (serves a goal)\nissue 33\tno path line (serves a goal)\nissue 34\tPath 1, One\nissue 35\tno path line (serves no goal)' ]] \
    && pass "(skill 3) path: only the newest complete Issue Review's Serves counts (a partial or failed one, with or without Serves, changes nothing); \"none\" serves no goal; Serves elsewhere or fenced does not count; no Serves line or no complete review is said; the safeguard phrase is a goal; a line naming the issue gives its path" \
    || fail "(skill 3) path from Serves rc=$RC '$OUT'"
rm -f "$SB/wl-serves.json" "$SB/rows-serves"

echo "TEST: sit-rep step 3 reads the roadmap's Paths paragraphs, as written"
cp "$WS/docs/roadmap.md" "$SB/roadmap3.saved"
printf '%s\n' '# R' '' '**Path 9, Not this.** Outside the section.' '' '## Direction' '' 'Intro.' '' \
    '**Path 1, Alpha one.** First sentence, with `code`. Second' 'sentence.' '' \
    '**Path 2, Beta.** Only one sentence' '' \
    '**Path 3, Gamma.** In his words: "Quoted one." and "quoted' 'two." Then more.' '' '## Next' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'path\tPath 1, Alpha one\tFirst sentence, with `code`.\npath\tPath 2, Beta\tOnly one sentence\npath\tPath 3, Gamma\tIn his words: "Quoted one."' ]] \
    && pass "(skill 3) paths: the checker's name and the first sentence of each Path paragraph in the Direction section only; a sentence may end in a closing quotation mark" || fail "(skill 3) paths rc=$RC '$OUT'"
printf '## Direction\n\nNo paths.\n' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == "paths=none"* ]] && pass "(skill 3) paths: none in the roadmap is said, not guessed" || fail "(skill 3) no paths '$OUT'"
printf '%s\n' '## Direction' '' '**Path 1, Alpha.** One.' '' '**Across the paths.** Shared work. More.' '' '## Next' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'path\tPath 1, Alpha\tOne.\nacross\tAcross the paths\tShared work.' ]] \
    && pass "(skill 3) paths: the Across paragraph's first sentence after the paths (issue #563)" || fail "(skill 3) across rc=$RC '$OUT'"
printf '%s\n' '## Direction' '' '**Across the paths.** Alone.' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == "paths=none"* ]] && pass "(skill 3) paths: an Across paragraph with no path is no path" || fail "(skill 3) across alone '$OUT'"
# With no rows the checker names the paths (--list-paths), so the question
# offers what the report shows: a fenced or continuation **Path is not one,
# a wrapped bold name is joined, a trailing comma is dropped (issue #563).
printf '%s\n' '## Direction' '' '**Path 1, Alpha,** First. More.' '' '```md' '**Path 6, Fenced.** in a fence' '```' '' \
    'Text that wraps and' '**Path 3, Continued.** is not a path.' '' \
    '**Path 2, Wrapped' 'over two.** Second one. More.' '' '**Acceptance case.** The test.' '' \
    '**Across the paths.** Shared.' '' '## Next' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'path\tPath 1, Alpha\tFirst.\npath\tPath 2, Wrapped over two\tSecond one.\nacross\tAcross the paths\tShared.\nacceptance_path=Path 2, Wrapped over two' ]] \
    && pass "(skill 3) paths with no rows: the checker's paths only (fenced and continuation ones are not), wrapped name joined, trailing comma dropped; the acceptance case's path" \
    || fail "(skill 3) paths by the checker rc=$RC '$OUT'"
# What the checker decides is what the block shows: a thematic break or a
# fence right above a path paragraph, a `## Directions` heading, the
# acceptance case under the Across paragraph (issue #563).
printf '%s\n' '## Directions' '' '**Path 9, Not this.** No.' '' '## Direction' '' '**Path 1, One.** First.' '' \
    '***' '**Path 2, Two.** Second.' '' '```' '**Path 6, Fenced.** No.' '```' '**Path 3, Three.** Third.' '' \
    '___' '**Across the paths.** Shared.' '' '**Acceptance case.** The test.' '' '## Next' > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'path\tPath 1, One\tFirst.\npath\tPath 2, Two\tSecond.\npath\tPath 3, Three\tThird.\nacross\tAcross the paths\tShared.\nacceptance_path=Across the paths' ]] \
    && pass "(skill 3) paths: after a thematic break or a fence each path keeps its sentence; Directions is not the section; the acceptance case under Across" \
    || fail "(skill 3) paths as the checker reads them rc=$RC '$OUT'"
mv "$SB/roadmap3.saved" "$WS/docs/roadmap.md"

echo "TEST: sit-rep step 8 template: lead words, one item per line, blank lines between sections"
tpl="$(awk '/^### 8\. / { s = 1; next } s && /^### / { exit }
    s && !b && /^```markdown/ { b = 1; next } b && /^```/ { exit } b { print }' "$SKILL")"
if [[ -z "$tpl" ]]; then
    fail "(skill 8) no markdown template found in step 8"
else
    lead_ok=true
    for w in "Done: " "Not yet: " "Next: " "Running: "; do
        grep -q "^\(- \)\?$w" <<< "$tpl" || { lead_ok=false; echo "    no line led by '$w'"; }
    done
    $lead_ok && pass "(skill 8) lines lead with Done:, Not yet:, Next: and Running:" || fail "(skill 8) lead words"
    joined="$(awk '/^ *- / { item = 1 } /^[[:space:]]*$/ || /^\*\*/ { item = 0 } item' <<< "$tpl" | grep -F '; ' || true)"
    [[ -z "$joined" ]] && pass "(skill 8) no list item joins items with '; '" || fail "(skill 8) joined list items: $joined"
    # A heading's paragraph may wrap; a bullet before the next blank line
    # means the heading and its list are not set apart.
    spacing="$(awk '/^\*\*[A-Z][A-Za-z ]*\*\*:/ { if (prev !~ /^[[:space:]]*$/) print "no blank line before: " $0; inhdr = 1; hdr = $0; prev = $0; next }
        /^[[:space:]]*$/ { inhdr = 0 }
        inhdr && /^- / { print "no blank line after: " hdr; inhdr = 0 }
        { prev = $0 }' <<< "$tpl")"
    [[ -z "$spacing" ]] && pass "(skill 8) a blank line before every section heading and after it" || fail "(skill 8) spacing: $spacing"
fi
grep -qF 'By default it is the focus: one of the' "$SKILL" && grep -qF '`no path`' "$SKILL" \
    && pass "(skill 8) the report marks each item's path and asks for the focus" || fail "(skill 8) path words or focus question missing"
# A pull request with no worktree has no timeline read, so it never gets
# a `no path line (...)` label: the path whose line names its issue, read
# from the rows step 1 printed (the rows file is gone after step 4), else
# path unknown.
sk_flat="$(tr '\n' ' ' < "$SKILL" | tr -s ' ')"
grep -qF 'otherwise the mark of the group whose line names its issue, read from the rows step 1 printed' <<< "$sk_flat" \
    && grep -qF 'any number of a list such as `(#208, #209)`' <<< "$sk_flat" \
    && grep -qF '`no path (a line names it)` for the `no path` group' <<< "$sk_flat" \
    && grep -qF 'else "path unknown (no worktree, timeline not read)". Its issue is the `<N>` of a `feature/issue-<N>` head branch, or an issue in step 3'"'"'s `closingIssuesReferences` whose repository is this one' <<< "$sk_flat" \
    && grep -qF 'Never a `no path line (...)` label, which needs the timeline that was not read.' <<< "$sk_flat" \
    && grep -qF 'isDraft,reviewDecision,updatedAt,closingIssuesReferences' "$SKILL" \
    && pass "(skill 8) a pull request with no worktree takes the path whose line names its issue, else path unknown, never a no-path-line label" \
    || fail "(skill 8) a pull request with no worktree: path words missing or it is still labelled no path"
# With paths there is one line per group at the top, no single Next:, and
# In flight names the groups with no work on this machine (issue #563).
grep -qF '<path name>: <t> of <n> done. Not yet: <its first unmet line, as written> — <its result in words>.' "$SKILL" \
    && grep -qF -- '- No branch or pull request for the next step of: ' "$SKILL" \
    && grep -qF -- '- Not looked up for <group>: ' "$SKILL" \
    && grep -qF 'The report never states an absence it did not check' <<< "$sk_flat" \
    && grep -qF 'There is no single `Next:` and `Running:` pair' <<< "$sk_flat" \
    && grep -qF '"Running: nothing on this machine."' <<< "$sk_flat" \
    && ! grep -qF 'nothing advances it."' <<< "$sk_flat" \
    && pass "(skill 8) with paths: one line per group, no single Next:, groups with no work on this machine named; 'nothing on this machine'" \
    || fail "(skill 8) per-path report wording missing"
# Without paths, "nothing on this machine" only when step 5 looked;
# otherwise the Running: line says it was not looked up and why (issue #563).
grep -qF 'Running: not looked up for the next step: <why: its line names no issue of this repository | the branches could not be listed | the pull request list could not be read>.' "$SKILL" \
    && grep -qxF 'Running: nothing on this machine.' "$SKILL" \
    && grep -qF 'When step 5 looked and matched nothing, it reads "Running: nothing on this machine."' <<< "$sk_flat" \
    && grep -qF 'so when step 5 did not look, the line reads "Running: not looked up for the next step: <why>", one per reason' <<< "$sk_flat" \
    && ! grep -qF 'When step 5 matched nothing, it reads' <<< "$sk_flat" \
    && pass "(skill 8) without paths: 'nothing on this machine' only when step 5 looked, else not looked up and why" \
    || fail "(skill 8) no-paths Running: wording missing or still states an unchecked absence"

echo "TEST: sit-rep step 5 takes issue numbers from the line's own cells only, text kept as written"
cat > "$WS/.agent/scripts/worktree_list.sh" <<'EOF'
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"main","issue":null,"branch":"main","path":"/m"},{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"/w7"},{"type":"project","issue":7,"branch":"feature/issue-7","path":"/p7","repo":"p"},{"type":"workspace","issue":8,"branch":"feature/issue-8","path":"/w8"}]}'
EOF
chmod +x "$WS/.agent/scripts/worktree_list.sh"
mkdir -p "$WS/docs/decisions"
printf '# ADR-0042: A synthetic decision\n\nText.\n' > "$WS/docs/decisions/0042-a-synthetic-decision.md"
step5() {  # <item> <check>: step 5's block with both placeholders filled,
    # and the pull request list step 3 printed from $PRS when it is set.
    local blk; blk="$(skill_step 5)"
    blk="$(ITEM="$1" CHECK="$2" PRS="${PRS-}" python3 -c '
import os, sys
b = sys.stdin.read()
b = b.replace("<item of the first line row whose result is not true>", os.environ["ITEM"])
if os.environ["PRS"]:
    b = b.replace("<the pull request list step 3 printed>", os.environ["PRS"])
print(b.replace("<check of that row, or nothing>", os.environ["CHECK"]))' <<< "$blk")"
    RC=0
    OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
}
reset_marks
step5 "It's \$HOME and \`x\` (#7), not #8" '`file-exists a` ; `gh-issue 9 closed`'
[[ $RC -eq 0 && "$OUT" == *"issues_named=7 9"* && "$OUT" != *"issue	8"* ]] \
    && pass "(skill 5) (#N) in the item and gh-issue N in the check; a bare #8 is not taken" || fail "(skill 5) numbers rc=$RC '$OUT'"
[[ "$(grep -c '^branch' <<< "$OUT")" -eq 1 && "$OUT" == *$'branch\tfeature/issue-7\t/w7'* ]] \
    && pass "(skill 5) only the workspace worktree of issue 7 matches" || fail "(skill 5) branches '$OUT'"
[[ ! -e "$MARK/gh" && "$OUT" == *$'issue\t7\tunknown (no repository to read it from)'* ]] \
    && pass "(skill 5) no pull-request source: gh not called, title unknown, said so" || fail "(skill 5) gh=$(cat "$MARK/gh" 2>/dev/null) '$OUT'"
step5 'No number here' '`gh-issue acme/other#5 closed`'
[[ "$OUT" == *"issues_named=none"* && "$OUT" != *branch* ]] \
    && pass "(skill 5) another repository's gh-issue names no issue here" || fail "(skill 5) other repo '$OUT'"
step5 'Two at once (#7, #9), then (#11, see below) and #8' ''
[[ "$OUT" == *"issues_named=7 9 11"* && "$OUT" != *"issue	8"* ]] \
    && pass "(skill 5) every number of a list (#N, #M) is taken, and (#N, text) still is" || fail "(skill 5) list '$OUT'"
step5 'No number here' 'file-contains docs/a.md gh-issue 9 closed ; gh-issue 12 later'
[[ "$OUT" == *"issues_named=none"* ]] \
    && pass "(skill 5) gh-issue inside another check's argument, or with no open/closed state, is not a check: no number" || fail "(skill 5) grammar '$OUT'"
step5 'No number here' '`gh-issue 9 Closed`'
[[ "$OUT" == *"issues_named=9"* ]] \
    && pass "(skill 5) a whole backticked gh-issue check (state in any case) names its number" || fail "(skill 5) whole check '$OUT'"
# A package worktree of the root's own repository: its branch row is its
# pr_branch, not its checkouts' branches joined by commas.
cp "$WS/.agent/scripts/worktree_list.sh" "$SB/wl-s5.saved"
for r in a b; do
    git init -q "$SB/w9pkg/src/$r"
    git -C "$SB/w9pkg/src/$r" remote add origin https://github.com/acme/widgets.git
done
printf '# project=p issue=acme/widgets#9 layer=l1\n/o/a\tsrc/a\tfeature/issue-9\n/o/b\tsrc/b\tfeature/issue-9\n' > "$SB/w9pkg/.worktree-repos"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"workspace","issue":9,"branch":"feature/issue-9,feature/issue-9","path":"$SB/w9pkg"}]}'
EOF
step5 'A package (#9)' ''
[[ "$OUT" == *$'branch\tfeature/issue-9\t'"$SB/w9pkg"* && "$OUT" != *"feature/issue-9,"* ]] \
    && pass "(skill 5) a package worktree's branch row is its pr_branch, not the comma-joined branches" || fail "(skill 5) package branch '$OUT'"
cp "$SB/wl-s5.saved" "$WS/.agent/scripts/worktree_list.sh"
echo "TEST: sit-rep step 5 reads the acceptance case's first sentence, as written, with a simple command"
case5() {  # <roadmap text> [<lines for the TEXT markers>]: step 5's second block against it; sets OUT, RC
    cp "$WS/docs/roadmap.md" "$SB/roadmap.saved"
    printf '%b' "$1" > "$WS/docs/roadmap.md"
    local blk; blk="$(skill_step 5 2)"
    [ -z "${2:-}" ] || blk="$(T="$2" python3 -c '
import os, sys
print(sys.stdin.read().replace("<the Direction lines and deferrals the report prints, one per line>", os.environ["T"]))' <<< "$blk")"
    RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
    mv "$SB/roadmap.saved" "$WS/docs/roadmap.md"
}
case5 '# R\n\n**Acceptance case.** Not this one.\n\n## Direction\n\nIntro.\n\n**Acceptance case.** A synthetic `run` started\nfrom a root (see [x](design.md#a-b)) ends. Its target is\n`demo`.\n\nAfter.\n\n## Next\n'
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=A synthetic `run` started from a root (see x) ends.\nacceptance_rest=Its target is `demo`.' ]] \
    && pass "(skill 5) first sentence of the Direction section's paragraph, joined, not split at a dot inside a link" || fail "(skill 5) case rc=$RC '$OUT'"
case5 '## Direction\n\n**Acceptance case.** One sentence only.\n'
[[ "$OUT" == $'acceptance_first=One sentence only.\nacceptance_rest=' ]] \
    && pass "(skill 5) a one-sentence paragraph has no rest" || fail "(skill 5) one sentence '$OUT'"
case5 '## Direction\n\nNo case here.\n\n## Other\n\n**Acceptance case.** Elsewhere.\n'
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=\nacceptance_rest=' ]] \
    && pass "(skill 5) no paragraph in the Direction section: empty, so the line is left out" || fail "(skill 5) absent rc=$RC '$OUT'"
# The text and the path are one paragraph's, both read by the checker: a
# fenced or continuing **Acceptance case.** line ahead of the real one,
# under another path, is neither (issue #563).
acc_rm='## Direction\n\n**Path 1, One.** First.\n\n```md\n**Acceptance case.** Example only.\n```\n\nText that wraps and\n**Acceptance case.** Continued, not one.\n\n**Path 2, Two.** Second.\n\n**Acceptance case.** The real one. More.\n\n## Next\n'
case5 "$acc_rm"
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=The real one.\nacceptance_rest=More.' ]] \
    && pass "(skill 5) a fenced or continuing Acceptance case line ahead of the real one is not read" || fail "(skill 5) fenced acceptance rc=$RC '$OUT'"
cp "$WS/docs/roadmap.md" "$SB/roadmap.saved"
printf '%b' "$acc_rm" > "$WS/docs/roadmap.md"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
mv "$SB/roadmap.saved" "$WS/docs/roadmap.md"
[[ $RC -eq 0 && "$OUT" == *$'\nacceptance_path=Path 2, Two' ]] \
    && pass "(skill 5) ... and step 3 names the same paragraph's path" || fail "(skill 5) fenced acceptance path rc=$RC '$OUT'"
echo "TEST: sit-rep step 5 prints roadmap text with link text and ADR titles, never raw links or bare numbers"
case5 '## Direction\n\n**Acceptance case.** A project is used ([Roots](design.md#roots)). Until then,\nADR-0042 stays put\n([Sessions and roots](design.md#sessions-and-roots)); ADR-0042 (Its own words) is not doubled.\n' \
    $'ADR-0042 is promoted (#9)\nSee [the guide](docs/guide.md) and ADR-0043\n\nA plain line'
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=A project is used (Roots).\nacceptance_rest=Until then, ADR-0042 (A synthetic decision) stays put (Sessions and roots); ADR-0042 (Its own words) is not doubled.\ntext=ADR-0042 (A synthetic decision) is promoted (#9)\ntext=See the guide and ADR-0043\ntext=A plain line' ]] \
    && pass "(skill 5) links print as their text; an ADR number gets its file's title unless a parenthesis follows (not an issue's); no file, as written" \
    || fail "(skill 5) render rc=$RC '$OUT'"
case5 '## Direction\n\n**Acceptance case.** Short.\n'
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=Short.\nacceptance_rest=' ]] && pass "(skill 5) the TEXT placeholder left in place prints no text lines" || fail "(skill 5) placeholder '$OUT'"

# A workspace with a GitHub remote, for the steps that call gh and git-bug.
W5="$SB/ws5"
mkdir -p "$W5/.agent/scripts" "$W5/docs"
git init -q "$W5"
git -C "$W5" remote add origin https://github.com/acme/widgets.git
add_helpers "$W5"
cp "$WS/.agent/scripts/worktree_list.sh" "$W5/.agent/scripts/"
cp "$SCRIPT_DIR/../sitrep_checks.sh" "$W5/.agent/scripts/"
printf "## Direction\n" > "$W5/docs/roadmap.md"
printf '%s' "$W5" > "$HOMESB/.claude/agent-workspace-root"

echo "TEST: sit-rep step 5 with gh failing reads the git-bug cache only, never pulling"
# git runs `git bug ...` as git-bug from PATH: a stub that records its argv.
cat > "$SB/bin/git-bug" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$MARK/git-bug"
case "\$*" in
    "bug -m github-url=https://github.com/acme/widgets/issues/7 --format json") echo '[{"human_id":"abc1234"}]' ;;
    "bug show abc1234 --format json") echo '{"title":"Cached title","status":"open","comments":[]}' ;;
    "bridge") echo "github" ;;
    *) echo "[]" ;;
esac
EOF
chmod +x "$SB/bin/git-bug"
reset_marks
echo 1 > "$RCD/gh"
step5 'A line (#7) and (#8)' ''
[[ "$OUT" == *$'issue\t7\tCached title (offline: git-bug cache)'* && "$OUT" == *$'issue\t8\tunknown (lookup failed)'* ]] \
    && pass "(skill 5) gh failing: the title comes from the git-bug cache, or is unknown" || fail "(skill 5) cache '$OUT'"
! grep -q "bridge" "$MARK/git-bug" 2>/dev/null && grep -q "^bug -m" "$MARK/git-bug" 2>/dev/null \
    && pass "(skill 5) a cache miss does not pull from GitHub (no git bug bridge call)" || fail "(skill 5) git-bug calls: $(cat "$MARK/git-bug" 2>/dev/null)"

echo "TEST: sit-rep step 3 with gh failing reads the git-bug cache only, never pulling"
for n in 7 8; do
    git init -q "$SB/wt3gb$n"
    git -C "$SB/wt3gb$n" remote add origin https://github.com/acme/widgets.git
done
cp "$W5/.agent/scripts/worktree_list.sh" "$SB/wl5.saved"
cat > "$W5/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"workspace","issue":7,"branch":"feature/issue-7","path":"$SB/wt3gb7","repo":"workspace"},{"type":"workspace","issue":8,"branch":"feature/issue-8","path":"$SB/wt3gb8","repo":"workspace"}]}'
EOF
reset_marks
echo 1 > "$RCD/gh"
blk3="$(skill_step 3 2)"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk3" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f4,5 <<< "$OUT")" == $'issue 7\tCached title (offline: git-bug cache)\nissue 8\tunknown (lookup failed)' ]] \
    && pass "(skill 3) gh failing: the title comes from the git-bug cache, or is unknown" || fail "(skill 3) cache rc=$RC '$OUT'"
! grep -q "bridge" "$MARK/git-bug" 2>/dev/null && grep -q "^bug -m github-url=https://github.com/acme/widgets/issues/8" "$MARK/git-bug" 2>/dev/null \
    && pass "(skill 3) a cache miss does not pull from GitHub (no git bug bridge call)" || fail "(skill 3) git-bug calls: $(cat "$MARK/git-bug" 2>/dev/null)"
mv "$SB/wl5.saved" "$W5/.agent/scripts/worktree_list.sh"
rm -f "$SB/bin/git-bug"

echo "TEST: sit-rep step 5 matches open pull requests by branch or closing reference, whatever the references hold"
# A gh that applies its --jq filter with jq, as gh does, to a fixed list.
mv "$SB/bin/gh" "$SB/gh.saved"
cat > "$SB/bin/gh" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$MARK/gh"
case "\$1 \$2" in
    "issue view") echo "Live title" ;;
    "pr list")
        while [ \$# -gt 0 ]; do [ "\$1" = "--jq" ] && { jq -r "\$2" "$SB/prs.json"; exit; }; shift; done
        cat "$SB/prs.json" ;;
esac
EOF
chmod +x "$SB/bin/gh"
cat > "$SB/prs.json" <<'EOF'
[{"number":20,"title":"Null references, other branch","headRefName":"w","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":null},
 {"number":21,"title":"Branch match","headRefName":"feature/issue-7","isCrossRepository":false,"isDraft":true,"closingIssuesReferences":null},
 {"number":22,"title":"Closes it","headRefName":"other","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[{"number":7,"repository":{"owner":{"login":"acme"},"name":"widgets"}}]},
 {"number":23,"title":"Closes another repository's 7","headRefName":"x","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[{"number":7,"repository":{"owner":{"login":"acme"},"name":"other"}}]},
 {"number":27,"title":"Closes it, named in another case","headRefName":"v","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[{"number":7,"repository":{"owner":{"login":"ACME"},"name":"Widgets"}}]},
 {"number":24,"title":"Reference without repository","headRefName":"y","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[{"number":7}]},
 {"number":25,"title":"No references","headRefName":"z","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[]},
 {"number":26,"title":"From a fork","headRefName":"feature/issue-7","isCrossRepository":true,"isDraft":false,"closingIssuesReferences":[]},
 {"number":28,"title":"Backport to ros/jazzy","headRefName":"feature/issue-7-backport-ros/jazzy","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[]},
 {"number":29,"title":"Issue 70's backport","headRefName":"feature/issue-70-backport-jazzy","isCrossRepository":false,"isDraft":false,"closingIssuesReferences":[]}]
EOF
reset_marks
PRS="$(cat "$SB/prs.json")" step5 'A line (#7)' ''
[[ $RC -eq 0 && "$(grep '^pull_request' <<< "$OUT")" == $'pull_request\t21\tBranch match\tdraft\npull_request\t22\tCloses it\tready\npull_request\t27\tCloses it, named in another case\tready\npull_request\t28\tBackport to ros/jazzy\tready\tbackport ros/jazzy' ]] \
    && pass "(skill 5) pull requests: null references do not stop the lookup; branch match, closing reference here (in any case, as GitHub names compare), a backport branch marked with its base (issue 520); not another repository's, a bare reference, a fork, or issue 70's backport" \
    || fail "(skill 5) pull requests rc=$RC '$OUT'"
! grep -q '^pr list' "$MARK/gh" 2>/dev/null \
    && pass "(skill 5) the pull requests come from the list step 3 printed: no gh pr list (issue #563)" || fail "(skill 5) gh pr list called: $(cat "$MARK/gh")"
reset_marks
step5 'A line (#7)' ''
[[ $RC -eq 0 && "$OUT" == *"pull_requests=not looked up (no list from step 3)"* && "$OUT" != *pull_request$'\t'* ]] \
    && pass "(skill 5) no list from step 3: no pull request looked up, and said so" || fail "(skill 5) no list rc=$RC '$OUT'"
[[ "$OUT" == *$'issue\t7\tLive title'* ]] && pass "(skill 5) gh up: the live title" || fail "(skill 5) live title '$OUT'"
mv "$SB/gh.saved" "$SB/bin/gh"
printf '%s' "$WS" > "$HOMESB/.claude/agent-workspace-root"

echo "TEST: sit-rep step 6 reads the problems from main, without merges or work-plan-only commits"
W6="$SB/ws6"
mkdir -p "$W6/.agent/scripts" "$W6/.agent/knowledge" "$W6/docs" "$W6/src" "$W6/.agent/work-plans/issue-1"
cat > "$W6/.agent/scripts/check_design_anchors.sh" <<EOF
#!/usr/bin/env bash
echo "anchor: docs/x.md cites #gone"
exit "\$(cat "$RCD/anchors" 2>/dev/null || echo 0)"
EOF
chmod +x "$W6/.agent/scripts/check_design_anchors.sh"
add_helpers "$W6"
ago() { python3 -c 'import datetime, sys; print(datetime.date.today() - datetime.timedelta(days=int(sys.argv[1])))' "$1"; }
D100="$(ago 100)"; D40="$(ago 40)"; D10="$(ago 10)"
c6() {  # <date> <message>: commit everything staged, dated <date>
    GIT_AUTHOR_DATE="$1 12:00:00" GIT_COMMITTER_DATE="$1 12:00:00" \
        git -C "$W6" -c user.name=t -c user.email=t@t commit -q -m "$2"
}
git init -q -b main "$W6"
# Row 2 has an escaped pipe in a cell (\|), which is not a column break;
# the separator row has spaces and a colon, which a separator may.
printf '## Decision register\n\n| ADR | Decision | Re-examined |\n| --- | :-- | --- |\n| 1 | a | yes %s |\n| 2 | b `x\\|y` | yes %s |\n| 3 | c | not yet |\n\n## Change log\n\n| x | yes 2099-01-01 |\n' "$D100" "$D40" > "$W6/docs/design.md"
printf '<!-- Last full refresh: %s (partial) -->\n\n### A\n**Added**: %s | **Last verified**: %s | **Sources**: x\n\n### B\n**Added**: %s | **Sources**: y\n' "$D100" "$D100" "$D10" "$D100" > "$W6/.agent/knowledge/research_digest.md"
git -C "$W6" add -A && c6 "$D40" "design and digest"
echo plan > "$W6/.agent/work-plans/issue-1/plan.md"; git -C "$W6" add -A && c6 "$D10" "work plan only"
echo doc > "$W6/docs/other.md"; git -C "$W6" add -A && c6 "$D10" "docs change"
git -C "$W6" checkout -q -b side
echo x > "$W6/src/x"; git -C "$W6" add -A && c6 "$D10" "side change"
git -C "$W6" checkout -q main
GIT_AUTHOR_DATE="$D10 13:00:00" GIT_COMMITTER_DATE="$D10 13:00:00" \
    git -C "$W6" -c user.name=t -c user.email=t@t merge -q --no-ff -m "merge side" side
git -C "$W6" checkout -q -b feature   # a worktree session's branch: not read
printf 'not on main\n' > "$W6/docs/design.md"
printf '%s' "$W6" > "$HOMESB/.claude/agent-workspace-root"
reset_marks
run_step 6
[[ $RC -eq 0 && "$OUT" == *"audit_adrs=3 not_yet_reexamined=1"* \
    && "$OUT" == *"newest_adr_reexamination=$D40 days=40 commits_since=2"* ]] \
    && pass "(skill 6) audit: newest Re-examined date on main, commits since without merge or work-plan-only commits" || fail "(skill 6) audit rc=$RC '$OUT'"
[[ "$OUT" == *"last_full_refresh=$D100"* && "$OUT" == *"digest_entries=2 past_30_days=1 past_90_days=1 oldest_days=100 undated=0"* ]] \
    && pass "(skill 6) research: Last verified, else Added, against 30 and 90 days" || fail "(skill 6) research '$OUT'"
[[ "$OUT" == *"ci_main=skipped (no GitHub repository for this root)"* && ! -s "$MARK/gh" \
    && "$OUT" == *"carried=skipped (no GitHub repository for this root: no origin remote)"* ]] \
    && pass "(skill 6) main's CI and carried work: a root with no GitHub repository is skipped, no gh call" || fail "(skill 6) CI '$OUT' gh: $(cat "$MARK/gh" 2>/dev/null)"
mv "$W6/.agent/scripts/sitrep_ci_main.sh" "$SB/ci_main.saved"
run_step 6
[[ $RC -eq 0 && "$OUT" == *"ci_main=unknown (the check did not run)"* && "$OUT" == *"audit_adrs=3"* ]] \
    && pass "(skill 6) main's CI: a missing script is one unknown line, the other facts kept" || fail "(skill 6) CI missing rc=$RC '$OUT'"
mv "$SB/ci_main.saved" "$W6/.agent/scripts/sitrep_ci_main.sh"
[[ "$OUT" == *"design_doc_changed=$D40 days=40 commits_since_touching_agent_claude_docs=1"* ]] \
    && pass "(skill 6) documentation: commits since design.md changed, under .agent/.claude/docs only" || fail "(skill 6) docs '$OUT'"
[[ "$OUT" != *design_anchors* && "$OUT" == *"session_type=workspace"* && "$OUT" == *"default_branch=main"* ]] \
    && pass "(skill 6) a passing anchor check prints nothing; the session root and its default branch are named" || fail "(skill 6) anchors pass '$OUT'"
echo 1 > "$RCD/anchors"
run_step 6
[[ "$OUT" == *$'design_anchors=failed\nanchor: docs/x.md cites #gone'* ]] \
    && pass "(skill 6) a failing anchor check prints with its output" || fail "(skill 6) anchors fail '$OUT'"
[[ "$OUT" == *"main_behind_origin=unknown (no origin/main)"* ]] \
    && pass "(skill 6) no origin/main: how far main lags is unknown" || fail "(skill 6) no origin '$OUT'"
ahead="$(git -C "$W6" -c user.name=t -c user.email=t@t commit-tree 'main^{tree}' -p main -m ahead)"
git -C "$W6" update-ref refs/remotes/origin/main "$ahead"
run_step 6
[[ "$OUT" == *"main_behind_origin=1"* ]] \
    && pass "(skill 6) origin/main one commit ahead: main is 1 behind, nothing fetched" || fail "(skill 6) behind '$OUT'"
tag_commit="$(git -C "$W6" -c user.name=t -c user.email=t@t commit-tree "$(git -C "$W6" mktree </dev/null)" -m tag)"
git -C "$W6" tag main "$tag_commit"
run_step 6
# Match branch facts without comparing ages, which can change at midnight.
[[ $RC -eq 0 && "$OUT" == *$'\ndefault_branch=main\nmain_behind_origin=1\n'* \
    && "$OUT" == *$'\naudit_adrs=3 not_yet_reexamined=1\n'* \
    && "$OUT" == *"newest_adr_reexamination=$D40 days="*" commits_since=2"$'\n'* \
    && "$OUT" == *"last_full_refresh=$D100"$'\n'"digest_entries=2 "* \
    && "$OUT" == *"design_doc_changed=$D40 days="*" commits_since_touching_agent_claude_docs=1"$'\n'* ]] \
    && pass "(skill 6) a tag named main does not change the branch's documents, history or distance from origin" \
    || fail "(skill 6) main tag: '$OUT'"
git -C "$W6" tag -d main >/dev/null
printf '%s' "$WS" > "$HOMESB/.claude/agent-workspace-root"
run_step 6
[[ "$OUT" == *"git_facts=skipped (this root is not a git repository of its own)"* \
    && "$OUT" == *"audit=skipped (docs/design.md not in this root)"* \
    && "$OUT" == *"research=skipped (.agent/knowledge/research_digest.md not in this root)"* \
    && "$OUT" == *"design_doc=skipped (docs/design.md not in this root)"* \
    && "$OUT" != *main_behind_origin* ]] \
    && pass "(skill 6) a root with no repository and no design files: one skip line each, nothing read from elsewhere" || fail "(skill 6) no repo '$OUT'"

# --- 14. the sit-rep in a project session (issue #418) ------------------------------------
# A sandbox project root registered in the sandbox workspace; the steps run
# from it ($AT) and report it, never the workspace.
P="$SB/proj"
gp() { git -C "$P" -c user.name=t -c user.email=t@t "$@"; }
mkdir -p "$P/docs/decisions"
git -c init.defaultBranch=main init -q "$P"
gp remote add origin https://github.com/acme/proj.git
proj_roadmap() {  # [paths]: the project's roadmap, with Paths paragraphs when asked
    { printf '# Roadmap\n\n## Direction\n\n**Acceptance case.** The project ships. Then more.\n\n'
      [ -z "${1:-}" ] || printf '**Path 1, Ship.** Ship it.\n\n'
      printf '| Line | Check |\n|---|---|\n| Fix the parser (#4) | file-exists docs/ghost.md |\n| Workspace helper lands | gh-issue acme/widgets#4 closed |\n'
    } > "$P/docs/roadmap.md"
}
proj_roadmap paths
printf '# ADR-0042: The project'"'"'s own decision\n' > "$P/docs/decisions/0042-own.md"
gp add -A && gp commit -q -m init
for n in 4 6; do gp worktree add -q -b "feature/issue-$n" "$P/worktrees/issue-proj-$n" 2>/dev/null; done
mkdir -p "$P/worktrees/issue-proj-6/.agent/work-plans/issue-6"
printf '%s' "${served//issue: 8/issue: 6}" > "$P/worktrees/issue-proj-6/.agent/work-plans/issue-6/progress.md"
git init -q "$SB/wsw4"; git -C "$SB/wsw4" remote add origin https://github.com/acme/widgets.git
printf 'proj  single_project  %s\n' "$P" > "$WS/.agent/projects.local"
cat > "$WS/.agent/scripts/worktree_list.sh" <<EOF
#!/usr/bin/env bash
echo '{"worktrees":[{"type":"main","issue":null,"branch":"main","path":"$WS"},{"type":"workspace","issue":4,"branch":"feature/issue-4","path":"$SB/wsw4","repo":"workspace"},{"type":"workspace","issue":9,"branch":"feature/issue-9","path":"$SB/wt9","repo":"workspace"},{"type":"project","issue":4,"branch":"feature/issue-4","path":"$P/worktrees/issue-proj-4","repo":"proj"},{"type":"project","issue":6,"branch":"feature/issue-6","path":"$P/worktrees/issue-proj-6","repo":"proj"},{"type":"project","issue":7,"branch":"feature/issue-7","path":"$SB/pq","repo":"other"}]}'
EOF
chmod +x "$WS/.agent/scripts/worktree_list.sh"
printf '%s' "$WS" > "$HOMESB/.claude/agent-workspace-root"
AT="$P"

echo "TEST: sit-rep step 1 in a project session checks the project's own Direction lines"
reset_marks
run_step 1
prows="$(sed -n 's/^rows_file=//p' <<< "$OUT")"
[[ $RC -eq 0 && "$OUT" == *$'\ntype=project\n'* && "$OUT" == *$'\nrecord_name=proj\n'* \
    && "$OUT" == *$'line\tFix the parser (#4)\tfalse'* && "$OUT" == *"lines 1/2 deferrals 0/0"* && -f "$prows" ]] \
    && pass "(project 1) the project's roadmap is checked, its root named" || fail "(project 1) rc=$RC '$OUT'"

echo "TEST: sit-rep step 2 in a project session reads the project's last record and lists its inbox lines first"
printf '%s\n' $'2026-11-01 10:00 -0400\tworkspace\tlines 1/1 deferrals 0/0\tinbox 0\t' \
    $'2026-11-02 10:00 -0400\tproj\tlines 0/2 deferrals 0/0\tinbox 0\t' \
    $'2026-11-03 10:00 -0400\tworkspace\tlines 2/2 deferrals 0/0\tinbox 0\t' > "$SB/notes/runs.txt"
printf '%s\n' $'2026-11-01 10:00 -0400\tworkspace\t-\ta' $'2026-11-01 11:00 -0400\tproj\t-\tb' \
    $'2026-11-01 12:00 -0400\tworkspace\t-\tc' $'2026-11-01 13:00 -0400\tproj\t-\td' > "$SB/notes/inbox.txt"
run_step 2
listed="$(sed -n '/^---$/,$p' <<< "$OUT" | sed 1d | cut -f4)"
[[ "$OUT" == *$'last_record=2026-11-02 10:00 -0400\tproj\t'* ]] \
    && pass "(project 2) the last record is the project's, not a later workspace one" || fail "(project 2) record '$OUT'"
[[ "$listed" == $'b\nd\n--- other lines\na\nc' ]] \
    && pass "(project 2) the project's inbox lines first, then the others, each oldest first" || fail "(project 2) inbox '$listed'"
cp "$SB/notes/inbox.txt" "$SB/inbox4.saved"
{ for i in $(seq 1 19); do printf '2026-11-02 10:00 -0400\tproj\t-\tp%s\n' "$i"; done
  for i in 1 2 3; do printf '2026-11-02 10:00 -0400\tworkspace\t-\tw%s\n' "$i"; done; } > "$SB/notes/inbox.txt"
run_step 2
listed="$(sed -n '/^---$/,$p' <<< "$OUT" | sed 1d | cut -f4)"
[[ "$(grep -vc '^--- other lines$' <<< "$listed")" -eq 20 && "$(tail -n2 <<< "$listed")" == $'--- other lines\nw1' ]] \
    && pass "(project 2) 19 own lines: the marker is not counted, one other line follows it" || fail "(project 2) 19 own: '$listed'"
{ for i in $(seq 1 20); do printf '2026-11-02 10:00 -0400\tproj\t-\tp%s\n' "$i"; done
  printf '2026-11-02 10:00 -0400\tworkspace\t-\tw1\n'; } > "$SB/notes/inbox.txt"
run_step 2
listed="$(sed -n '/^---$/,$p' <<< "$OUT" | sed 1d | cut -f4)"
[[ "$(grep -c . <<< "$listed")" -eq 20 && "$listed" != *"other lines"* ]] \
    && pass "(project 2) 20 own lines: no marker with nothing under it" || fail "(project 2) 20 own: '$listed'"
cp "$SB/inbox4.saved" "$SB/notes/inbox.txt"
AT="" run_step 2
[[ "$(sed -n '/^---$/,$p' <<< "$OUT" | sed 1d | cut -f4)" == $'a\nb\nc\nd' ]] \
    && pass "(workspace 2) a workspace session lists the inbox in file order, as before" || fail "(workspace 2) inbox '$OUT'"

echo "TEST: sit-rep step 4 in a project session records the project's name"
run_step 4 "s|<rows_file printed in step 1>|$prows|; s|<inbox_lines printed in step 2>|4|"
[[ "$(tail -n1 "$SB/notes/runs.txt" | cut -f2-4)" == $'proj\tlines 1/2 deferrals 0/0 paths P1 1/2\tinbox 4' \
    && "$(head -n3 "$SB/notes/runs.txt" | cut -f2 | tr '\n' ' ')" == "workspace proj workspace " ]] \
    && pass "(project 4) the record's second column is the project's name; earlier lines untouched" || fail "(project 4) '$(cat "$SB/notes/runs.txt")' out='$OUT'"

echo "TEST: sit-rep step 3 in a project session lists the project's worktrees and the work its Direction names"
reset_marks
echo "A title" > "$SB/gh_state"
# The rows step 1 prints for the project's roadmap with its Path paragraph
# (rows-proj) and without one (rows-proj0).
printf 'line\tFix the parser (#4)\tfalse\tfile-exists docs/ghost.md\t2026-11-09\nline\tWorkspace helper lands\ttrue\tgh-issue acme/widgets#4 closed\t2026-11-09\n' > "$SB/rows-proj0"
{ printf 'path\tPath 1, Ship\ttrue\tlines\t2026-11-09\n'; cat "$SB/rows-proj0"; } > "$SB/rows-proj"
blk="$(skill_step 3 2)"
blkp="${blk//<rows_file printed in step 1>/$SB/rows-proj}"
blkp0="${blk//<rows_file printed in step 1>/$SB/rows-proj0}"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f1,2,4,7 <<< "$OUT")" == $'workspace\tworkspace\tissue 4\tPath 1, Ship\nproject\tproj\tissue 4\tPath 1, Ship\nproject\tproj\tissue 6\tno path line (serves a goal)' ]] \
    && pass "(project 3) own worktrees reach the project's path by a bare (#N); work no line names serves a goal; named workspace work kept; other roots' worktrees dropped" \
    || fail "(project 3) rc=$RC '$OUT'"
# The safeguard phrase is a goal like any other.
p6="$P/worktrees/issue-proj-6/.agent/work-plans/issue-6/progress.md"
cp "$p6" "$SB/p6.saved"
printf '%s' "${served//\*\*Serves\*\*: Easy to use/**Serves**: A safeguard has to earn its cost}" > "$p6"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(sed -n 3p <<< "$OUT" | cut -f1,2,4,7)" == $'project\tproj\tissue 6\tno path line (serves a goal)' ]] \
    && pass "(project 3) the safeguard phrase in a project worktree's Serves line is a goal like any other" \
    || fail "(project 3) safeguard phrase rc=$RC '$OUT'"
mv "$SB/p6.saved" "$p6"
proj_roadmap
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp0" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f7 <<< "$OUT" | sort -u)" == "" && "$(grep -c . <<< "$OUT")" -eq 3 ]] \
    && pass "(project 3) no Paths paragraph: no path word printed" || fail "(project 3) paths=none rc=$RC '$OUT'"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ "$OUT" == "paths=none"* ]] && pass "(project 3) the paths block reads the project's roadmap" || fail "(project 3) paths '$OUT'"
mv "$P/docs/roadmap.md" "$SB/proj-roadmap.saved"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp0" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f7 <<< "$OUT" | sort -u)" == "" && "$(grep -c . <<< "$OUT")" -eq 3 ]] \
    && pass "(project 3) no roadmap at all: no path word printed" || fail "(project 3) no roadmap rc=$RC '$OUT'"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$(skill_step 3 3)" 2>&1)" || RC=$?
[[ "$OUT" == "paths=none"* ]] && pass "(project 3) no roadmap: paths=none" || fail "(project 3) no roadmap paths '$OUT'"
mv "$SB/proj-roadmap.saved" "$P/docs/roadmap.md"
proj_roadmap paths
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blkp0" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f7 <<< "$OUT" | sort -u)" == "" ]] \
    && pass "(project 3) rows with no path row: no path word, whatever the prose says (the rows decide, issue #563)" || fail "(project 3) rows decide rc=$RC '$OUT'"
reset_marks
run_step 3
[[ "$(cat "$MARK/gh" 2>/dev/null)" == "pr list -R acme/proj "* ]] \
    && pass "(project 3) pull requests are listed from the project's own repository" || fail "(project 3) gh: $(cat "$MARK/gh" 2>/dev/null)"

echo "TEST: sit-rep step 5 in a project session matches the project's own worktree and reads its ADRs"
reset_marks
echo "Parser title" > "$SB/gh_state"
step5 'Fix the parser (#4)' 'file-exists docs/ghost.md'
[[ "$OUT" == *$'issue\t4\tParser title'* && "$(grep '^branch' <<< "$OUT")" == $'branch\tfeature/issue-4\t'"$P/worktrees/issue-proj-4" ]] \
    && pass "(project 5) the issue's title from the project; only its own worktree, not a workspace worktree of the same number" || fail "(project 5) '$OUT'"
[[ "$(head -n1 "$MARK/gh" 2>/dev/null)" == "issue view 4 -R acme/proj --json title --jq .title" ]] \
    && pass "(project 5) gh asked the project's repository" || fail "(project 5) gh: $(cat "$MARK/gh" 2>/dev/null)"
blk="$(skill_step 5 2)"
blk="${blk//<the Direction lines and deferrals the report prints, one per line>/ADR-0042 is kept}"
RC=0; OUT="$(cd "$(here)" && HOME="$HOMESB" bash -c "$blk" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$OUT" == $'acceptance_first=The project ships.\nacceptance_rest=Then more.\ntext=ADR-0042 (The project\'s own decision) is kept' ]] \
    && pass "(project 5) the acceptance case and ADR titles come from the project, not the workspace" || fail "(project 5) render rc=$RC '$OUT'"

echo "TEST: sit-rep step 5 in the workspace does not take a project worktree of the same number"
AT=""
reset_marks
step5 'A line (#4)' ''
[[ "$(grep '^branch' <<< "$OUT")" == $'branch\tfeature/issue-4\t'"$SB/wsw4" ]] \
    && pass "(workspace 5) only the workspace's own worktree of issue 4, not the project's" || fail "(workspace 5) '$OUT'"
AT="$P"

echo "TEST: sit-rep step 6 in a project session: the project's own facts, checks it cannot make skipped"
run_step 6
[[ $RC -eq 0 && "$OUT" == *"session_type=project"* && "$OUT" == *"default_branch=main"* \
    && "$OUT" == *"main_behind_origin=unknown (no origin/main)"* \
    && "$OUT" == *"audit=skipped (docs/design.md not in this root)"* \
    && "$OUT" == *"research=skipped (.agent/knowledge/research_digest.md not in this root)"* \
    && "$OUT" == *"design_doc=skipped (docs/design.md not in this root)"* \
    && "$OUT" == *"design_anchors=skipped (docs/design.md not in this root)"* ]] \
    && pass "(project 6) every workspace-shaped check is skipped, naming the file; nothing read from the workspace" || fail "(project 6) rc=$RC '$OUT'"
# Main's CI for the project's own repository, through a gh stub that
# answers the CI reader's calls: one workflow, its last run failed.
cp "$SB/bin/gh" "$SB/gh.ci.saved"
cat > "$SB/bin/gh" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$MARK/gh"
case "\$1 \$2" in
    "repo view") echo main ;;
    "workflow list") echo '[{"id":1,"name":"Validate","path":".github/workflows/v.yml","state":"active"}]' ;;
    "run list") case "\$*" in  # as gh: GitHub filters by --event
        *"--event push "*) echo '[{"databaseId":7,"attempt":1,"status":"completed","conclusion":"failure","event":"push","headSha":"$(printf 'a%.0s' {1..40})","createdAt":"2026-11-20T12:00:00Z","startedAt":"2026-11-20T12:00:00Z","url":"https://github.com/acme/proj/actions/runs/7"}]' ;;
        *) echo '[]' ;;
    esac ;;
    "api --hostname") printf 'a%.0s' {1..40}; echo ;;
    "issue list") echo '[{"number":4,"title":"Fix the parser","state":"OPEN","stateReason":"","closedAt":null,"url":"u"},{"number":5,"title":"Five","state":"CLOSED","stateReason":"COMPLETED","closedAt":"2026-11-02T12:00:00Z","url":"u"}]' ;;
    "pr list") echo '[{"number":9,"title":"Parser, part 1","body":"Part of #4. The issue stays open for the rest.","closingIssuesReferences":[],"mergedAt":"2026-11-20T12:00:00Z","url":"u"}]' ;;
    *) exit 1 ;;
esac
EOF
# Carried work (issue #632): a status row whose issue is closed, only in
# the working tree; the stale-row check reads main's roadmap, so it is not
# reported. The part-merged issue is.
cp "$P/docs/roadmap.md" "$SB/proj-roadmap.wt"
printf '\n| Item | Issue | Status |\n|---|---|---|\n| Five | #5 | planned |\n' >> "$P/docs/roadmap.md"
reset_marks
run_step 6
carried_facts=$'carried=ok\nroadmap_rows=0\nstale_rows=0\npart_merged=1\npart_merged_issue=#4 Fix the parser\t#9\tThe issue stays open for the rest.'
[[ $RC -eq 0 && "$OUT" == *"$carried_facts"* ]] \
    && pass "(project 6) carried work: read for the project's own repository, the roadmap from main (a working-tree row not reported)" \
    || fail "(project 6) carried rc=$RC '$OUT'"
tag_commit="$(gp commit-tree "$(gp mktree </dev/null)" -m tag)"
gp tag main "$tag_commit"
reset_marks
run_step 6
[[ $RC -eq 0 && "$OUT" == *"$carried_facts"* ]] \
    && pass "(project 6) a tag named main does not change carried-work facts from the branch" \
    || fail "(project 6) carried main tag: '$OUT'"
gp tag -d main >/dev/null
cp "$SB/proj-roadmap.wt" "$P/docs/roadmap.md"; rm -f "$SB/proj-roadmap.wt"
reset_marks
run_step 6
[[ $RC -eq 0 && "$OUT" == *$'ci_main=red (1 of 1 active workflows)\nci_main_branch=main\nci_main_red=Validate: failure;'* \
    && "$(grep -c 'acme/proj' "$MARK/gh")" -eq "$(grep -c . "$MARK/gh")" \
    && "$(head -n1 "$MARK/gh")" == "repo view github.com/acme/proj "* ]] \
    && pass "(project 6) main's CI is read from the project's own repository, a failing workflow its line" \
    || fail "(project 6) CI rc=$RC '$OUT' gh: $(cat "$MARK/gh" 2>/dev/null)"
mv "$SB/gh.ci.saved" "$SB/bin/gh"
gp branch -q -m main trunk
gp update-ref refs/remotes/origin/trunk "$(gp commit-tree 'trunk^{tree}' -p trunk -m ahead)"
gp symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk
run_step 6
[[ "$OUT" == *"default_branch=trunk"* && "$OUT" == *"main_behind_origin=1"* ]] \
    && pass "(project 6) origin/HEAD names trunk: its default branch, one behind" || fail "(project 6) trunk '$OUT'"
gp symbolic-ref --delete refs/remotes/origin/HEAD
gp branch -q -m trunk dev
run_step 6
[[ "$OUT" == *"main_behind_origin=cannot tell (no default branch)"* ]] \
    && pass "(project 6) no default branch: cannot tell, never a wrong number" || fail "(project 6) no default '$OUT'"

echo "TEST: the sit-rep outside every root says so and stops"
AT="$SB/elsewhere"
run_step 1
[[ $RC -eq 1 && "$OUT" == *"no sit-rep: no root could be decided for this directory"* && "$OUT" != *rows_file=* ]] \
    && pass "(outside) no sit-rep, no fallback to the workspace" || fail "(outside) rc=$RC '$OUT'"
AT=""
rm -f "$WS/.agent/projects.local"

# --- 15. sub-roadmaps (issue #488) ------------------------------------------------------
echo "TEST: a Sub-roadmap | Root table is followed one level"
reset_marks
# pointers <rows...>: a roadmap with one root line and a pointer table
pointers() {
    printf '# Roadmap\n\n## Direction\n\n| Line | Check |\n|------|-------|\n'
    printf '| Root open | file-exists docs/ghost.md |\n| Root done | file-exists docs/notes.md |\n\n'
    printf '| Sub-roadmap | Root |\n|---|---|\n'
    printf '%s\n' "$@"
    printf '\n## Next section\n'
}
# sub <file> <rows...>: a sub-roadmap with a Line table
sub() {
    local f="$1"; shift
    mkdir -p "$(dirname "$f")"
    { printf '# Part\n\n## Direction\n\n| Line | Check |\n|---|---|\n'; printf '%s\n' "$@"; printf '\n## Other\n'; } > "$f"
}
mkdir -p "$SB/root/tools/tool/docs" "$SB/root/docs/part"
printf 'x\n' > "$SB/root/tools/tool/README.md"
sub "$SB/root/docs/part/roadmap.md" \
    '| Part done | file-exists docs/notes.md |' \
    '| Part open | file-exists docs/part/missing.md |'
sub "$SB/root/tools/tool/docs/roadmap.md" \
    '| Tool readme | file-exists README.md |' \
    '| Tool issue | gh-issue 486 closed |'
run_rm "$(pointers \
    '| `docs/part/roadmap.md` | . |' \
    '| `tools/tool/docs/roadmap.md` | `tools/tool` |')"
[[ $RC -eq 0 ]] && pass "(sub) exit 0" || fail "(sub) rc=$RC err=$(cat "$SB/err")"
[[ "$(row 'docs/part/roadmap.md' | cut -f1,3,4)" == $'part\ttrue\tread' ]] \
    && pass "(sub a) a Root of . is read: part row true" || fail "(sub a) $(row 'docs/part/roadmap.md')"
[[ "$(row 'docs/part/roadmap.md: Part done' | cut -f1,3)" == $'subline\ttrue' \
    && "$(res 'docs/part/roadmap.md: Part open')" == false ]] \
    && pass "(sub a) the part's lines are subline rows prefixed by its path, paths from the root" || fail "(sub a) $OUT"
[[ "$(res 'tools/tool/docs/roadmap.md: Tool readme')" == true ]] \
    && pass "(sub b) a Root of its own directory: a relative file-exists resolves there" || fail "(sub b) $OUT"
[[ "$(res 'tools/tool/docs/roadmap.md: Tool issue')" == true ]] && grep -q 'acme/widgets issue view 486' "$MARK/gh" \
    && pass "(sub k) a bare gh-issue in a sub-roadmap takes the repository of its Root's origin" || fail "(sub k) $(cat "$MARK/gh" 2>/dev/null)"
[[ "$(grep -c $'^line\t' <<< "$OUT")" -eq 2 && "$(grep -c $'^subline\t' <<< "$OUT")" -eq 4 ]] \
    && pass "(sub) the root's two lines and the parts' four, apart" || fail "(sub) counts: $OUT"
printf '%s\n' "$OUT" > "$SB/rows-sub"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-sub" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 1/2 deferrals 0/0" ]] \
    && pass "(sub h, i) --summary-from accepts the new kinds and counts the root's lines only" || fail "(sub h) rc=$RC '$S'"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --summary 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 1/2 deferrals 0/0" ]] \
    && pass "(sub h) --summary gives the same root-only totals" || fail "(sub h) --summary rc=$RC '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-sub" 2>&1)" || RC=$?
want=$'(root)\tRoot open\tfalse\ndocs/part/roadmap.md\tPart open\tfalse\ntools/tool/docs/roadmap.md\tnone open'
[[ $RC -eq 0 && "$S" == "$want" ]] \
    && pass "(sub j) --next-steps-from: the root's next step, then each part's by its path, none open when all are true" || fail "(sub j) rc=$RC '$S'"
reset_marks
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-sub" 2>&1)" || RC=$?
[[ ! -e "$MARK/gh" ]] && pass "(sub j) --next-steps-from runs no check" || fail "(sub j) gh was called"
printf 'line\tA\ttrue\tnone\t2026-11-18\n' > "$SB/rows-done"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-done" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'(root)\tnone open' ]] && pass "(sub j) a root with nothing open says none open" || fail "(sub j) '$S'"
printf 'line\t\tfalse\tnone\t2026-11-18\nline\tLater\tfalse\tnone\t2026-11-18\n' > "$SB/rows-emptyitem"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-emptyitem" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'(root)\t\tfalse' ]] \
    && pass "(sub j) an open line with an empty Line cell is the next step, not overwritten by a later one" || fail "(sub j) empty item: '$S'"
printf 'section\t(roadmap not found: x)\tunchecked\tnone\t2026-11-18\n' > "$SB/rows-nr"
RC=0; bash "$SITREP" --next-steps-from "$SB/rows-nr" >/dev/null 2>&1 || RC=$?
[[ $RC -eq 3 ]] && pass "(sub j) --next-steps-from exits 3 when the roadmap was not read" || fail "(sub j) rc=$RC"
printf 'part\tx\tbogus\tnone\t2026-11-18\n' > "$SB/rows-bad"
RC=0; bash "$SITREP" --next-steps-from "$SB/rows-bad" >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(sub j) --next-steps-from exits 2 on a row it cannot read" || fail "(sub j) bad rc=$RC"
RC=0; bash "$SITREP" --next-steps-from "" >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(sub j) --next-steps-from refuses an empty argument" || fail "(sub j) empty rc=$RC"

echo "TEST: --list-pointers prints the sub-roadmaps that would be followed, and runs no check"
reset_marks
mkdir -p "$SB/root/tools/tool/docs"
run_rm "$(pointers \
    '| `docs/part/roadmap.md` | . |' \
    '| ./docs/part/roadmap.md | . |' \
    '| docs/gone/roadmap.md | . |' \
    '| `tools/tool/docs/roadmap.md` | `tools/tool` |')" --list-pointers
[[ $RC -eq 0 && "$OUT" == $'docs/part/roadmap.md\ntools/tool/docs/roadmap.md' && ! -e "$MARK/gh" ]] \
    && pass "(sub) --list-pointers: valid pointers once each, resolved, in order; no check run" || fail "(sub) list-pointers: rc=$RC '$OUT'"
RC=0; bash "$SITREP" --root "$SB/root" --list-pointers --summary >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(sub) --list-pointers with --summary is a usage error" || fail "(sub) list-pointers --summary rc=$RC"

echo "TEST: --no-follow reads the root only"
run_rm "$(pointers '| `docs/part/roadmap.md` | . |')" --no-follow
[[ $RC -eq 0 && "$OUT" != *part* && "$(grep -c $'^line\t' <<< "$OUT")" -eq 2 ]] \
    && pass "(sub) --no-follow: no part or subline rows, no section row" || fail "(sub) no-follow: $OUT"

echo "TEST: broken pointers are reported, never skipped, never fatal"
ln -s /etc "$SB/root/docs/outlink"
printf 'not a roadmap\n' > "$SB/root/README.md"
mkdir -p "$SB/root/docs/noperm"
sub "$SB/root/docs/noperm/roadmap.md" '| X | none |'
chmod 000 "$SB/root/docs/noperm/roadmap.md"
mkdir -p "$SB/root/docs/empty"
printf '# Nothing\n' > "$SB/root/docs/empty/roadmap.md"
run_rm "$(pointers \
    '| `docs/gone/roadmap.md` | . |' \
    '| docs/noperm/roadmap.md |  |' \
    '| /etc/roadmap.md | . |' \
    '| docs/../docs/part/roadmap.md | . |' \
    '| docs/outlink/passwd | . |' \
    '| docs/part/roadmap.md | tools/tool |' \
    '| docs/part/roadmap.md | nowhere |' \
    '| docs/roadmap.md | . |' \
    '| docs/part/roadmap.md | . |' \
    '| `docs/part/roadmap.md` | docs/part |' \
    '| docs/empty/roadmap.md | . |' \
    '| README.md | . | extra |' \
    '|  | . |')"
[[ $RC -eq 0 && "$(res 'Root done')" == true ]] && pass "(sub) broken pointers leave the root's rows whole" || fail "(sub) rc=$RC $OUT"
pr() { awk -F'\t' -v i="$1" -v n="${2:-1}" '$1 == "part" && $2 == i { if (++k == n) { print $3 "|" $4; exit } }' <<< "$OUT"; }
[[ "$(pr docs/gone/roadmap.md)" == "unchecked|not found" ]] && pass "(sub c) a missing target is unchecked, not found" || fail "(sub c) $(pr docs/gone/roadmap.md)"
if [ -r "$SB/root/docs/noperm/roadmap.md" ]; then
    pass "(sub d) skipped: running as a user who can read a mode-000 file"
else
    [[ "$(pr docs/noperm/roadmap.md)" == "unknown|not readable" ]] && pass "(sub d) an unreadable target is unknown" || fail "(sub d) $(pr docs/noperm/roadmap.md)"
fi
[[ "$(pr /etc/roadmap.md)" == unchecked* && "$(pr docs/../docs/part/roadmap.md)" == unchecked* ]] \
    && pass "(sub e) an absolute or .. path is unchecked" || fail "(sub e) $(pr /etc/roadmap.md) $(pr docs/../docs/part/roadmap.md)"
[[ "$(pr docs/outlink/passwd)" == "unchecked|outside the root (through a link)" ]] \
    && pass "(sub e) a path that leaves the root through a link is unchecked" || fail "(sub e) link: $(pr docs/outlink/passwd)"
[[ "$(pr docs/part/roadmap.md 1)" == "unchecked|the file is outside its Root tools/tool" \
    && "$(pr docs/part/roadmap.md 2)" == "unchecked|Root nowhere not found" ]] \
    && pass "(sub e) a file outside its Root and a missing Root are unchecked" || fail "(sub e) root: $(pr docs/part/roadmap.md 1) / $(pr docs/part/roadmap.md 2)"
[[ "$(pr docs/roadmap.md)" == "unchecked|points at the root's own roadmap" ]] \
    && pass "(sub f) a pointer at the root's own roadmap is unchecked" || fail "(sub f) self: $(pr docs/roadmap.md)"
[[ "$(pr docs/part/roadmap.md 3)" == "true|read" && "$(pr docs/part/roadmap.md 4)" == "unchecked|already followed (a repeated or circular pointer)" ]] \
    && pass "(sub f) the first valid pointer is followed, a repeat (other Root, same file) is not" || fail "(sub f) repeat: $(pr docs/part/roadmap.md 3) / $(pr docs/part/roadmap.md 4)"
[[ "$(grep -c $'^subline\tdocs/part/roadmap.md: Part done\t' <<< "$OUT")" -eq 1 ]] \
    && pass "(sub f) the repeated sub-roadmap's lines are printed once" || fail "(sub f) $OUT"
[[ "$(pr docs/empty/roadmap.md)" == "unchecked|no Direction section" ]] \
    && pass "(sub) a sub-roadmap with no Direction section is unchecked, with the reason" || fail "(sub) empty: $(pr docs/empty/roadmap.md)"
[[ "$(pr README.md)" == unchecked*"(3 cells)"* && "$(pr '(empty Sub-roadmap cell)')" == "unchecked|no sub-roadmap named" ]] \
    && pass "(sub) a row with extra cells and an empty cell are unchecked" || fail "(sub) cells: $(pr README.md) / $(pr '(empty Sub-roadmap cell)')"
chmod 644 "$SB/root/docs/noperm/roadmap.md"
rm -rf "$SB/root/docs/outlink" "$SB/root/docs/noperm" "$SB/root/docs/empty" "$SB/root/README.md"

echo "TEST: a pointer into a nested repository is unchecked (ADR-0022: no pointer into another repository)"
mkdir -p "$SB/root/vendor/lib/docs"
git -C "$SB/root/vendor/lib" init -q
sub "$SB/root/vendor/lib/docs/roadmap.md" '| Lib issue | gh-issue 7 closed |'
mkdir -p "$SB/root/docs/part"
sub "$SB/root/docs/part/roadmap.md" '| Part done | file-exists docs/notes.md |'
reset_marks
run_rm "$(pointers \
    '| vendor/lib/docs/roadmap.md | vendor/lib |' \
    '| docs/part/roadmap.md | . |')"
[[ "$(pr vendor/lib/docs/roadmap.md)" == "unchecked|in another repository (a nested repository or a submodule)" \
    && "$OUT" != *"Lib issue"* && ! -e "$MARK/gh" ]] \
    && pass "(sub e) a target in a nested git repository is unchecked and not read; no gh call" || fail "(sub e) nested repo: $(pr vendor/lib/docs/roadmap.md) $OUT"
[[ "$(pr docs/part/roadmap.md)" == "true|read" ]] \
    && pass "(sub e) a pointer in the root's own repository is still followed" || fail "(sub e) own repo: $(pr docs/part/roadmap.md)"
rm -rf "$SB/root/vendor"

echo "TEST: a pointer inside a sub-roadmap is not followed, and not a problem"
{ printf '# Part\n\n## Direction\n\n| Line | Check |\n|---|---|\n| Nested done | file-exists docs/notes.md |\n\n'
  printf '| Sub-roadmap | Root |\n|---|---|\n| `docs/deeper/roadmap.md` | . |\n'; } > "$SB/root/docs/part/roadmap.md"
sub "$SB/root/docs/deeper/roadmap.md" '| Deep | file-exists docs/notes.md |'
run_rm "$(pointers '| docs/part/roadmap.md | . |')"
[[ "$(row 'docs/part/roadmap.md: docs/deeper/roadmap.md' | cut -f1,3,4)" == $'part\tnot-followed\tnested pointer' ]] \
    && pass "(sub g, l) a nested pointer is a part row, not-followed (not unchecked)" || fail "(sub g) $OUT"
[[ "$OUT" != *"Deep"* ]] && pass "(sub g) the nested sub-roadmap is not read" || fail "(sub g) nested was read: $OUT"
printf '%s\n' "$OUT" > "$SB/rows-sub"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-sub" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == *$'docs/part/roadmap.md\tnone open'* && "$S" != *deeper* ]] \
    && pass "(sub l) the not-followed pointer has no next-step line" || fail "(sub l) '$S'"
echo "TEST: a sub-roadmap whose only table is a nested pointer table is unchecked, not an all-clear"
{ printf '# Part\n\n## Direction\n\n'
  printf '| Sub-roadmap | Root |\n|---|---|\n| `docs/deeper/roadmap.md` | . |\n'; } > "$SB/root/docs/part/roadmap.md"
run_rm "$(pointers '| docs/part/roadmap.md | . |')"
[[ "$(row 'docs/part/roadmap.md' | cut -f1,3,4)" == $'part\tunchecked\tno Line or Deferral table' \
    && "$(row 'docs/part/roadmap.md: docs/deeper/roadmap.md' | cut -f3)" == not-followed ]] \
    && pass "(sub g) a part with only a nested pointer: unchecked (no Line or Deferral table), the pointer still listed" || fail "(sub g) only nested: $OUT"
printf '%s\n' "$OUT" > "$SB/rows-sub"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-sub" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" != *"docs/part/roadmap.md"* ]] \
    && pass "(sub g) it gives no 'none open' next step" || fail "(sub g) next steps: '$S'"
rm -rf "$SB/root/docs/part" "$SB/root/docs/deeper" "$SB/root/tools"

echo "TEST: a section with only a pointer table has no section row"
mkdir -p "$SB/root/docs/part"
sub "$SB/root/docs/part/roadmap.md" '| P | file-exists docs/notes.md |'
run_rm "$(printf '# R\n\n## Direction\n\n| Sub-roadmap | Root |\n|---|---|\n| docs/part/roadmap.md | . |\n')"
[[ "$OUT" != *section* && "$(res 'docs/part/roadmap.md: P')" == true ]] \
    && pass "(sub) a pointer-only section reads the part and prints no section row" || fail "(sub) pointer-only: $OUT"
run_rm "$(printf '# R\n\n## Direction\n\n| Sub-roadmap | Root |\n|---|---|\n| docs/part/roadmap.md | . |\n')" --no-follow
[[ $RC -eq 0 && "$(cut -f1-3 <<< "$OUT")" == $'section\t(no Line or Deferral table)\tunchecked' ]] \
    && pass "(sub) --no-follow on a pointer-only section: one section row, never an empty output" || fail "(sub) no-follow pointer-only: rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-nf"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-nf" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 0/0 deferrals 0/0" ]] \
    && pass "(sub) --summary-from takes those rows (0/0), not 'no rows'" || fail "(sub) no-follow summary: rc=$RC '$S'"
rm -rf "$SB/root/docs/part"

# --- 16. paths (issue #563) ------------------------------------------------------------
# The root's Direction section written as paths: a path row ahead of each
# group's line rows, per-group counts in the summary and per-group next
# steps. A section with no path paragraph reads as before.
T='file-exists docs/notes.md'; F='file-exists docs/ghost.md'
kinds() { cut -f1-4 <<< "$OUT"; }

echo "TEST: two paths, one table each: a path row ahead of each, counted apart"
run_rm "$(printf '%s\n' '# R' '' '## Direction' '' 'Intro.' '' \
    '**Path 1, One.** First path.' '' '| Line | Check |' '|---|---|' "| A1 | $T |" "| A2 | $F |" '' \
    '**Path 2, Two.** Second path.' '' '| Line | Check |' '|---|---|' "| B1 | $T |" '' '## Next')"
want=$'path\tPath 1, One\ttrue\tlines\nline\tA1\ttrue\t'"$T"$'\nline\tA2\tfalse\t'"$F"$'\npath\tPath 2, Two\ttrue\tlines\nline\tB1\ttrue\t'"$T"
[[ $RC -eq 0 && "$(kinds)" == "$want" ]] && pass "(paths) a path row ahead of each path's lines" || fail "(paths) rows rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-paths"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 2/3 deferrals 0/0 paths P1 1/2 P2 1/1" ]] \
    && pass "(paths) summary: the same prefix, then each path's count" || fail "(paths) summary rc=$RC '$S'"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --summary 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 2/3 deferrals 0/0 paths P1 1/2 P2 1/1" ]] \
    && pass "(paths) --summary gives the same line" || fail "(paths) --summary rc=$RC '$S'"
[[ "$S" != *$'\t'* ]] && pass "(paths) the summary holds no TAB (run-record readers cut on TABs)" || fail "(paths) TAB in '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'Path 1, One\tA2\tfalse\nPath 2, Two\tnone open' ]] \
    && pass "(paths) next steps: one line per path by its name, none open when all are true" || fail "(paths) next rc=$RC '$S'"

echo "TEST: lines above the first path, a path with no table, Across, a deferral table between, a table after Format"
run_rm "$(printf '%s\n' '## Direction' '' '| Line | Check |' '|---|---|' "| U1 | $F |" '' \
    '**Paths.** Several paths run.' '' \
    '**Path 1, One.** First.' '' '| Line | Check |' '|---|---|' "| A1 | $T |" '' \
    '| Deferral | Revisit check |' '|---|---|' "| D1 | $T |" '' \
    '| Line | Check |' '|---|---|' "| A2 | $F |" '' \
    '**Path 2, Two.** No design yet.' '' \
    '**Across the paths.** Shared.' '' '| Line | Check |' '|---|---|' "| X1 | $T |" '' \
    '**Format.** Rules.' '' '| Line | Check |' '|---|---|' "| X2 | $F |")"
want="$(printf '%s\n' $'path\tno path\ttrue\tlines' $'line\tU1\tfalse' $'path\tPath 1, One\ttrue\tlines' \
    $'line\tA1\ttrue' $'deferral\tD1\ttrue' $'line\tA2\tfalse' $'path\tPath 2, Two\tunchecked\tno lines (no design yet)' \
    $'path\tAcross the paths\ttrue\tgroup' $'line\tX1\ttrue' $'line\tX2\tfalse')"
got="$(awk -F'\t' '{ print ($1 == "path" ? $1 "\t" $2 "\t" $3 "\t" $4 : $1 "\t" $2 "\t" $3) }' <<< "$OUT")"
[[ $RC -eq 0 && "$got" == "$want" ]] \
    && pass "(paths) ungrouped lines are 'no path'; Paths. opens nothing; two tables under one path; a deferral table keeps its place; no table is no design yet; Across is a group; a table after Format is the group above's" \
    || fail "(paths) groups rc=$RC got '$got'"
printf '%s\n' "$OUT" > "$SB/rows-paths"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 2/5 deferrals 1/1 paths nopath 0/1 P1 1/2 P2 none across 1/2" ]] \
    && pass "(paths) summary: nopath, P<n>, none for no lines, across, in roadmap order; the prefix counts every line" || fail "(paths) summary rc=$RC '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'no path\tU1\tfalse\nPath 1, One\tA2\tfalse\nPath 2, Two\tno lines (no design yet)\nAcross the paths\tX2\tfalse' ]] \
    && pass "(paths) next steps: no path first, a path's first unmet line past a deferral, no design yet, Across" || fail "(paths) next rc=$RC '$S'"

echo "TEST: Across with no lines, and paths whose tables are empty"
run_rm "$(printf '%s\n' '## Direction' '' '**Path 1, One.** First.' '' '| Line | Check |' '|---|---|' '' \
    '**Across the paths.** Nothing yet.' '' '| Deferral | Revisit check |' '|---|---|')"
[[ $RC -eq 0 && "$(kinds)" == $'path\tPath 1, One\tunchecked\tno lines (no design yet)\npath\tAcross the paths\tunchecked\tno lines\nsection\t(no rows in the Line or Deferral tables)\tunchecked\tnone' ]] \
    && pass "(paths) path rows are not table rows: empty tables still give the section row; Across with no lines is unchecked, no lines" \
    || fail "(paths) empty rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-paths"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'Path 1, One\tno lines (no design yet)\nAcross the paths\tno lines' ]] \
    && pass "(paths) next steps of groups with no lines say so" || fail "(paths) empty next rc=$RC '$S'"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 0/0 deferrals 0/0 paths P1 none across none" ]] \
    && pass "(paths) summary of groups with no lines: none" || fail "(paths) empty summary rc=$RC '$S'"

echo "TEST: what opens a path: a bold Path <n> at a paragraph's start, joined when wrapped"
run_rm "$(printf '%s\n' '## Direction' '' '**Paths.** Not a path.' '' \
    'Text that wraps and' '**Path 3, Continued.** is not a path.' '' \
    '- **Path 4, Bullet.** a bullet' '- an item' '**Path 5, Lazy.** a lazy continuation' '' \
    '```md' '**Path 6, Fenced.** in a fence' '```' '' \
    '| **Path 7, Cell.** | x |' '|---|---|' '' \
    '**Path 1, Wrapped' 'over two lines.** Real.' '' '| Line | Check |' '|---|---|' "| W1 | $T |" '' \
    '**Path' '2, Split.** Real too.' '' '## Next')"
[[ $RC -eq 0 && "$(kinds)" == $'path\tPath 1, Wrapped over two lines\ttrue\tlines\nline\tW1\ttrue\t'"$T"$'\npath\tPath 2, Split\tunchecked\tno lines (no design yet)' ]] \
    && pass "(paths) Paths., a continuation line, a bullet, a lazy continuation, a fence and a table cell open nothing; a wrapped bold span is joined" \
    || fail "(paths) pattern rc=$RC '$OUT'"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --list-paths 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'group\tPath 1, Wrapped over two lines\tReal.\ngroup\tPath 2, Split\tReal too.' ]] \
    && pass "(paths) --list-paths prints each group's name and first sentence by the same rules, and runs no check" || fail "(paths) list-paths rc=$RC '$S'"
RC=0; bash "$SITREP" --root "$SB/root" --list-paths --summary >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(paths) --list-paths with --summary is a usage error" || fail "(paths) list-paths --summary rc=$RC"

echo "TEST: a thematic break (---, *** or ___) right above a path paragraph lets it open"
for hr in '---' '***' '___'; do
    run_rm "$(printf '%s\n' '## Direction' '' '**Path 1, One.** First.' '' '| Line | Check |' '|---|---|' "| A | $T |" '' \
        "$hr" '**Path 2, Two.** Second. More.' '' '**Acceptance case.** T.' '' '| Line | Check |' '|---|---|' "| B | $F |")" --no-follow
    [[ $RC -eq 0 && "$(cut -f1-3 <<< "$OUT")" == $'path\tPath 1, One\ttrue\nline\tA\ttrue\npath\tPath 2, Two\ttrue\nline\tB\tfalse' ]] \
        && pass "(paths) '$hr' above a path paragraph: the path opens, its lines are its own" || fail "(paths) '$hr' rc=$RC '$OUT'"
    RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --list-paths 2>&1)" || RC=$?
    [[ $RC -eq 0 && "$S" == $'group\tPath 1, One\tFirst.\ngroup\tPath 2, Two\tSecond.\nacceptance\tPath 2, Two\tT.' ]] \
        && pass "(paths) '$hr': --list-paths gives the sentence and the acceptance case's group" || fail "(paths) '$hr' list-paths rc=$RC '$S'"
done

echo "TEST: --list-paths: a paragraph whose text starts on the line after its bold name has no leading space"
run_rm "$(printf '%s\n' '## Direction' '' '**Path 1, One.**' 'First sentence here.' '' '**Acceptance case.**' 'The test.' '' \
    '| Line | Check |' '|---|---|' "| A | $T |")"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --list-paths 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'group\tPath 1, One\tFirst sentence here.\nacceptance\tPath 1, One\tThe test.' ]] \
    && pass "(paths) --list-paths: text on the next line, no leading space" || fail "(paths) next-line text rc=$RC '$S'"

echo "TEST: --list-paths gives the acceptance case with no path paragraph, without a group"
run_rm "$(printf '%s\n' '## Direction' '' '```' '**Acceptance case.** Fenced.' '```' '' '**Acceptance case.** No paths' 'here.' '- a list' '' \
    '| Line | Check |' '|---|---|' "| A | $T |")"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --list-paths 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'acceptance\t\tNo paths here.' ]] \
    && pass "(paths) --list-paths: the first unfenced acceptance paragraph, joined, ending at the list; no group" || fail "(paths) acceptance alone rc=$RC '$S'"

echo "TEST: what cannot be read as a group is a format row, never dropped unseen"
run_rm "$(printf '%s\n' '## Direction' '' '**Path 1, One.** a' '' '| Line | Check |' '|---|---|' "| A | $T |" '' \
    '**Path 1, Again.** b' '' '**Path 3, Never' 'closes here.' '' '| Line | Check |' '|---|---|' "| B | $T |" '' \
    '**Across the paths, shared.** c' '' '| Line | Check |' '|---|---|' "| C | $T |" '' \
    '**Across the paths.** d' '' '| Line | Check |' '|---|---|' "| D | $T |")"
want="$(printf '%s\n' $'path\tPath 1, One\ttrue' $'line\tA\ttrue' $'path\tPath 1, Again\ttrue' \
    $'format\t(path number 1 is used twice: Path 1, Again; the summary\'s P1 counts are not told apart)\tunchecked' \
    $'format\t(a bold **Path 3, Never closes here. at a paragraph\'s start never closes: it opens no group)\tunchecked' \
    $'line\tB\ttrue' $'path\tAcross the paths\ttrue' \
    $'format\t(the Across paragraph\'s bold text is not just "Across the paths": Across the paths, shared)\tunchecked' \
    $'line\tC\ttrue' $'path\tAcross the paths\ttrue' \
    $'format\t(a second Across the paths paragraph; the summary\'s two across counts are not told apart)\tunchecked' \
    $'line\tD\ttrue')"
[[ $RC -eq 0 && "$(cut -f1-3 <<< "$OUT")" == "$want" ]] \
    && pass "(paths) a path number used twice, a bold Path span that never closes, words after Across the paths and a second Across paragraph are format rows; Across keeps its name" \
    || fail "(paths) edges rc=$RC '$OUT'"
run_rm "$(printf '%s\n' '## Direction' '' '**Across the paths, shared.** c' '' '**Across the paths' 'never closes' '' \
    '| Line | Check |' '|---|---|' "| C | $T |")"
[[ $RC -eq 0 && "$(cut -f1-3 <<< "$OUT")" == $'line\tC\ttrue' ]] \
    && pass "(paths) no path paragraph: an odd or unclosed Across paragraph adds no row (rows as before paths were read)" || fail "(paths) across no path rc=$RC '$OUT'"

echo "TEST: no path paragraph: rows, summary and next steps as before paths were read"
run_rm "$(printf '%s\n' '## Direction' '' '**Across the paths.** Alone, it opens nothing.' '' \
    '| Line | Check |' '|---|---|' "| A | $T |" "| B | $F |" '' '**Path:** not a path either.')"
[[ $RC -eq 0 && "$(kinds)" == $'line\tA\ttrue\t'"$T"$'\nline\tB\tfalse\t'"$F" ]] \
    && pass "(paths) no path paragraph: no path row (an Across paragraph alone opens no group)" || fail "(paths) compat rows rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-paths"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 1/2 deferrals 0/0" ]] && pass "(paths) no path paragraph: the summary has no paths part" || fail "(paths) compat summary '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'(root)\tB\tfalse' ]] && pass "(paths) no path paragraph: one (root) next step" || fail "(paths) compat next '$S'"

echo "TEST: a sub-roadmap's own path paragraphs are not read"
mkdir -p "$SB/root/docs/part"
printf '%s\n' '# Part' '' '## Direction' '' '**Path 1, Part path.** Prose here.' '' '| Line | Check |' '|---|---|' "| P1 | $F |" > "$SB/root/docs/part/roadmap.md"
run_rm "$(printf '%s\n' '## Direction' '' '**Path 1, One.** First.' '' '| Line | Check |' '|---|---|' "| A1 | $T |" '' \
    '| Sub-roadmap | Root |' '|---|---|' '| docs/part/roadmap.md | . |')"
[[ $RC -eq 0 && "$(grep -c $'^path\t' <<< "$OUT")" -eq 1 && "$(row 'docs/part/roadmap.md: P1' | cut -f1,3)" == $'subline\tfalse' ]] \
    && pass "(paths) one path row, the root's; the part's lines are subline rows as before" || fail "(paths) sub rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-paths"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-paths" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == $'Path 1, One\tnone open\ndocs/part/roadmap.md\tP1\tfalse' ]] \
    && pass "(paths) next steps: the root's paths, then the part by its path" || fail "(paths) sub next '$S'"
RC=0; S="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --list-pointers 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "docs/part/roadmap.md" ]] && pass "(paths) --list-pointers prints no path row" || fail "(paths) list-pointers '$S'"
rm -rf "$SB/root/docs/part"

echo "TEST: an old rows file with no path row still reads"
printf 'line\tA\ttrue\tnone\t2026-11-01\nline\tB\tunchecked\tnone\t2026-11-01\ndeferral\tD\tfalse\tnone\t2026-11-01\n' > "$SB/rows-old"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-old" 2>&1)" || RC=$?
S2="$(bash "$SITREP" --next-steps-from "$SB/rows-old" 2>&1)"
[[ $RC -eq 0 && "$S" == "lines 1/2 deferrals 0/1" && "$S2" == $'(root)\tB\tunchecked' ]] \
    && pass "(paths) an old rows file: summary and next step as before" || fail "(paths) old rows '$S' '$S2'"

echo "TEST: the Across line's check finds its sentence on one line of the checker's header"
cp "$SITREP" "$SB/root/.agent/scripts/sitrep_checks.sh"
run_rm "$(direction '| Across | file-contains .agent/scripts/sitrep_checks.sh a path row governs the line rows up to the next path row |')"
[[ $RC -eq 0 && "$(res Across)" == true ]] && pass "(paths) the sentence the roadmap's check looks for is on one line" || fail "(paths) header sentence rc=$RC '$OUT'"
rm -f "$SB/root/.agent/scripts/sitrep_checks.sh"

echo "TEST: the five-path Direction text as written (frozen; project names replaced)"
# The Direction section of docs/roadmap.md on feature/issue-560 at commit
# f3fe8604 (issue #560's five paths), project and machine names replaced
# with invented ones. gh-issue checks go to the stub gh (CLOSED).
reset_marks
cat > "$SB/root/docs/roadmap.md" <<'ROADMAP'
## Direction

Where the workspace is going: five paths, each a lasting direction, with the
lines that must be true on each, the check that says whether a line is true
today, and what was set aside on purpose or is kept in view until its issue
closes. The sit-rep (`/sitrep`) reads this section through
`.agent/scripts/sitrep_checks.sh` and runs every check each time; this
section holds no status and no dates, and results stay on the machine that
ran them.

**Paths.** Five paths run in parallel. In the owner's words (2026-11-10):
"We can do stuff in parallel", and (2026-11-23) "having paths move
independently so I can push one more as needed". When he asks for a sit-rep,
he decides which to focus on. The order of work agreed on 2026-11-23: first
finish what the design in [`docs/design.md`](design.md) already decided or
proposed and did not build, which the lines below name; try a lighter level
by hand before building one; and keep the parts that have no design yet as
notes, listed as "Design later" in the deferral table.

**Path 1, ROS 2 projects.** In the owner's words (2026-11-23): "supporting a
ROS2 project like projectx". The path's test is the acceptance case below.
The same test shows whether this workspace can replace the old ROS workspace
(`old_agent_workspace`), and it drives the manifest format; retiring the old
workspace belongs to this path. The manifest tool and the workspace's
manifest support have roadmaps of their own, in the pointer table at the end
of this section.

**Acceptance case.** Projectx is developed on a second machine against
ROS 2 Rolling through this workspace. In the owner's words (2026-11-10):
"I also want to move projectx to this workspace ... test on machineb, the
new desktop machine I have, and set it up to develop projectx against
ROS2 rolling." It is done when the simulator works in Rolling: "a working
simulator in Rolling" (2026-09-21). It is the test of Path 1, not the
direction of the whole workspace.

| Line | Check |
|------|-------|
| `/run-issue` drives an issue in a package repository of a multi-repository project (#429) | `gh-issue 429 closed` |
| The workspace installs on the second machine from a clean clone, user tier included (#430) | `gh-issue 430 closed` |
| The Rolling instance builds on the second machine, and a `/run-issue` run on a projectx package issue, started at the project root there, reaches the merge checkpoint (#433) | `gh-issue 433 closed` |
| The simulator comes up from the Rolling manifest and a basic mission runs (acme/marine#396) | `gh-issue acme/marine#396 closed` |

**Path 2, modular workflows.** In the owner's words (2026-11-23): "making the
workflows modular to support various task types, not just coding issues".
Three things a project or a piece of work can choose: the kind of work, how
much checking it gets, and whether its records need a hosting service's
issues and pull requests (#544). A low-stakes project, in the owner's words
(2026-11-23), "does not need the full scrutiny, but I did feel like it was
lacking the ability to keep all the threads organized. I also missed some of
the structure we have to keep branches organized and flowing back into
main." So a lighter level drops checks and keeps that organisation. The
default stays the full loop: "Limits on what agents do on their own start
strict, and only the user relaxes them" ([`docs/principles.md`](principles.md)).
Field mode working from this workspace is the dated need: spring 2027. Kinds
of work beyond coding issues have no design yet.

| Line | Check |
|------|-------|
| A project chooses where its records live, and a session finds them through one lookup (#393) | `gh-issue 393 closed` |
| The issue loop ignores timeline entries that belong to another kind of work, so two kinds of work can share one issue (#544) | |
| A lighter level is tried by hand on a low-stakes project, and what it must keep is written down | |
| Field mode works from this workspace: work goes in with its review owed, against a remote that is not GitHub (#208, #209) | `gh-issue 208 closed ; gh-issue 209 closed` |

**Path 3, less waiting for the same care.** In the owner's words
(2026-11-13): "We have a lot of safeguards to make sure we don't produce
slop, but I fear we may be over cautious." and "We need to re-think the
workflow to not depend on github and to be efficient with how we run tests
and ci." Path 3 work removes a wait or a review round that does not find
problems, and keeps the steps that do. The wait in view (2026-11-23): "I do
see a lot of merge once CI is green statuses while agents are working".

| Line | Check |
|------|-------|
| A merge does not wait on CI that the change cannot affect (#550) | `gh-issue 550 closed` |
| A review round that raises only suggestions goes to the merge question, not to another round | |
| Defects found after a merge are counted, so it is known what a lighter level or a removed step costs | |

**Path 4, kinds of projects and knowledge.** In the owner's words
(2026-11-23): "supporting various project types that vary in scale and
purposes in a modular fashion". A project type says how a project is
fetched, built and tested. Knowledge is separate: what the work is about,
organised, in his words, "in a way that is context efficient, yet accessible
to project agents when needed", in three tiers: general knowledge for all
agents, deeper topics that some agents get, and a project's own knowledge. A
topic can serve projects of different kinds, so ROS 2 knowledge (#440) is a
topic, not a part of the ROS project type. Knowledge has no design yet; a
topic is built only after a small test with and without it shows it helps.

| Line | Check |
|------|-------|
| A project says where it keeps its goals, design and roadmap (#551) | `gh-issue 551 closed` |
| The design says how one project lives on two machines | |
| The workspace is a registered project of its own (#295) | `gh-issue 295 closed` |

**Path 5, top-level work organisation.** In the owner's words (2026-11-23):
"support ~ as a sort of project representing my top level work
organization". The home level holds work that fits no project and gives "a
glimpse of what other agents are working on to keep a global big picture".
In his words (2026-11-23): "I think read only is fine with occasional asking
at my request", and "I'm not sure I want a layer between what I see and do
now with each project agent." It has no design yet.

**Across the paths.** To be built (#563): the sit-rep reports each path on
its own, with its lines in no fixed order. Today it reads the tables above
as one list, names the first line not yet true as the next step, and marks
work in flight by the three paths of before this section (work any line
names as Path 1).

| Line | Check |
|------|-------|
| The sit-rep reports each path on its own, and its marks for work in flight follow the paths as written here | |

**Format.** `sitrep_checks.sh` has the full grammar in its header.

- Three tables, picked by their header: `| Line | Check |`,
  `| Deferral | Revisit check |` and `| Sub-roadmap | Root |`. Any other
  table here is ignored.
- A `Sub-roadmap | Root` row points at the roadmap of a part with goals,
  design and roadmap of its own (ADR-0022): the sub-roadmap file and the
  directory its checks' paths are relative to, both relative to this
  repository's root (an empty Root is `.`). The sit-rep follows each
  pointer one level, reports each part's next step by the sub-roadmap's
  path, and keeps a part's lines out of this roadmap's counts; a broken
  pointer is reported, and a pointer inside a sub-roadmap is listed as not
  followed. A prose link to a part's roadmap is for the reader; the table
  row is what the sit-rep reads. A part's design is cited by its path,
  `<path>/design.md#<section>`. A Markdown link resolves from the file
  holding it; a citation in backticks or prose resolves from that file's
  directory when the file is there, else from the repository root, so in
  this file `manifest/design.md#<section>` names `docs/manifest/` either
  way and `docs/design.md#<section>` the root's design. From a file whose
  directory has a `docs/design.md` of its own, such as a part's
  `tools/<t>/ROADMAP.md`, `docs/design.md#<section>` names that part's
  design; `/docs/design.md#<section>` names the root's from any file.
- A check starts with its kind: `file-exists <path>`,
  `file-contains <path> <text>`, `adr-status <path> <word>` (the first line
  under the file's `## Status` heading starts with that word),
  `gh-issue <N> <open|closed>` (or
  `gh-issue <owner/repo>#<N> <state>`), or `script` followed by exactly one of
  `adapter --project <name> validate`, `user_tier_install.sh --check`,
  `user_tier_install.sh --check --require`, `check_design_anchors.sh`. Paths
  are relative to the repository root. Several checks in one cell are joined
  with ` ; `. An empty cell is reported as `unchecked`.
- A check cell is never just an issue number, and deferrals are never
  checklist items: `update_roadmap.sh` marks both done when that issue
  merges. Put issue numbers in the prose instead, written `(#N)`.
- A deferral's check says when to look at it again, or, for one kept in
  view, that its issue is still open; while the check is true the sit-rep
  lists the deferral as due.
- A path's lines sit in a `| Line | Check |` table of their own under the
  path's paragraph. A part still to be designed is a deferral row with an
  empty check, so it is listed and never reported as due.

| Deferral | Revisit check |
|----------|---------------|
| Follow-up: small tooling fixes (#323) | `gh-issue 323 open` |
| Follow-up: fixes from the first ViewerY onboarding run (#415) | `gh-issue 415 open` |
| Follow-up: loop defects seen on the ViewerY drives (#428) | `gh-issue 428 open` |
| Follow-up: the orchestrator skill's first updates from the dogfooding log (#431) | `gh-issue 431 open` |
| Instruction-file trim (#338), the backlog sweep | `gh-issue 430 closed` |
| The fork cutover (#260 to #262) | `gh-issue acme/marine#396 closed` |
| Design later: the home level (Path 5) | |
| The orchestrator design session (#398) | `gh-issue acme/marine#396 closed` |
| Design later: kinds of work beyond coding issues (Path 2) | |
| Design later: knowledge as a part of its own, in three tiers (Path 4) | |

The parts with a roadmap of their own (ADR-0022): an example part,
whose checks are relative to its own directory, and the workspace's
manifest support, whose checks are relative to this root. Both belong to
Path 1.

| Sub-roadmap | Root |
|-------------|------|
| `parts/example/docs/roadmap.md` | `parts/example` |
| `docs/manifest/roadmap.md` | . |

Things set aside for good are under [Decided Against](#decided-against).

## Decided Against

Nothing.
ROADMAP
RC=0; OUT="$(cd "$SB/elsewhere" && bash "$SITREP" --root "$SB/root" --no-follow 2>"$SB/err")" || RC=$?
[[ $RC -eq 0 && "$(awk -F'\t' '$1 == "path" { print $2 "\t" $3 "\t" $4 }' <<< "$OUT")" == $'Path 1, ROS 2 projects\ttrue\tlines\nPath 2, modular workflows\ttrue\tlines\nPath 3, less waiting for the same care\ttrue\tlines\nPath 4, kinds of projects and knowledge\ttrue\tlines\nPath 5, top-level work organisation\tunchecked\tno lines (no design yet)\nAcross the paths\ttrue\tgroup' ]] \
    && pass "(paths) five paths and Across, by the names the section writes" || fail "(paths) five rc=$RC '$OUT'"
printf '%s\n' "$OUT" > "$SB/rows-five"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-five" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 9/15 deferrals 3/10 paths P1 4/4 P2 2/4 P3 1/3 P4 2/3 P5 none across 0/1" ]] \
    && pass "(paths) five paths: 4, 4, 3 and 3 lines, Path 5 none, Across 1 (the acceptance case's table is Path 1's)" || fail "(paths) five summary rc=$RC '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-five" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(cut -f1 <<< "$S")" == $'Path 1, ROS 2 projects\nPath 2, modular workflows\nPath 3, less waiting for the same care\nPath 4, kinds of projects and knowledge\nPath 5, top-level work organisation\nAcross the paths' \
    && "$(sed -n 1p <<< "$S")" == $'Path 1, ROS 2 projects\tnone open' && "$(sed -n 5p <<< "$S")" == $'Path 5, top-level work organisation\tno lines (no design yet)' ]] \
    && pass "(paths) five paths: one next step each" || fail "(paths) five next rc=$RC '$S'"

echo "TEST: a sixth path with no checks (#657)"
run_rm "$(printf '%s\n' '# R' '' '## Direction' '' '**Paths.** Six paths run in parallel.' '' \
    '**Path 1, One.** First.' '' '| Line | Check |' '|---|---|' "| A1 | $T |" '' \
    '**Path 2, Two.** Second.' '' '| Line | Check |' '|---|---|' "| B1 | $F |" '' \
    '**Path 3, Three.** Third.' '' '| Line | Check |' '|---|---|' "| C1 | $T |" '| C2 | |' "| C3 | $F |" '| C4 | |' '| C5 | |' '' \
    '**Path 4, Four.** Fourth.' '' '| Line | Check |' '|---|---|' "| D1 | $T |" '' \
    '**Path 5, Five.** No design yet.' '' \
    '**Path 6, the manifest tool.** Sixth.' '' '| Line | Check |' '|---|---|' '| F1 | |' '| F2 | |' '' \
    '**Across the paths.** Shared.' '' '| Line | Check |' '|---|---|' "| X1 | $T |" '' '## Next')"
got="$(awk -F'\t' '$1 == "path" { print $2 "\t" $3 "\t" $4 }' <<< "$OUT")"
[[ $RC -eq 0 && "$got" == $'Path 1, One\ttrue\tlines\nPath 2, Two\ttrue\tlines\nPath 3, Three\ttrue\tlines\nPath 4, Four\ttrue\tlines\nPath 5, Five\tunchecked\tno lines (no design yet)\nPath 6, the manifest tool\ttrue\tlines\nAcross the paths\ttrue\tgroup' ]] \
    && pass "(paths) six paths and Across, in order" || fail "(paths) six rc=$RC got '$got'"
got="$(awk -F'\t' '$1 == "line" && ($2 == "F1" || $2 == "F2") { print $2 "\t" $3 "\t" $4 }' <<< "$OUT")"
[[ "$got" == $'F1\tunchecked\tnone\nF2\tunchecked\tnone' ]] \
    && pass "(paths) Path 6's lines with empty checks are unchecked, none" || fail "(paths) six lines got '$got'"
got="$(awk -F'\t' '$1 == "line" && ($2 == "C2" || $2 == "C4" || $2 == "C5") { print $2 "\t" $3 "\t" $4 }' <<< "$OUT")"
[[ "$got" == $'C2\tunchecked\tnone\nC4\tunchecked\tnone\nC5\tunchecked\tnone' ]] \
    && pass "(paths) Path 3's empty-cell lines C2, C4, C5 are unchecked, none" || fail "(paths) Path 3 empty cells got '$got'"
printf '%s\n' "$OUT" > "$SB/rows-six"
RC=0; S="$(bash "$SITREP" --summary-from "$SB/rows-six" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$S" == "lines 4/11 deferrals 0/0 paths P1 1/1 P2 0/1 P3 1/5 P4 1/1 P5 none P6 0/2 across 1/1" ]] \
    && pass "(paths) six paths: summary ends P5 none P6 0/2 across 1/1" || fail "(paths) six summary rc=$RC '$S'"
RC=0; S="$(bash "$SITREP" --next-steps-from "$SB/rows-six" 2>&1)" || RC=$?
[[ $RC -eq 0 && "$(sed -n 3p <<< "$S")" == $'Path 3, Three\tC2\tunchecked' \
    && "$(sed -n 6p <<< "$S")" == $'Path 6, the manifest tool\tF1\tunchecked' && "$(sed -n 7p <<< "$S")" == $'Across the paths\tnone open' ]] \
    && pass "(paths) six paths: Path 6's next step is its first line, unchecked" || fail "(paths) six next rc=$RC '$S'"

echo "TEST: usage"
RC=0; bash "$SITREP" --bogus >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "(usage) unknown option exits 2" || fail "(usage) rc=$RC"

echo ""
echo "test_sitrep_checks: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
