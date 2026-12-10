#!/usr/bin/env bash
# .agent/scripts/tests/test_address_findings.sh
# Tests for the address-findings mechanics (issue #269 PR D):
#   review_progress.sh findings — selects the single latest Integrated Review
#     / Local Review (Pre-Push) / post-publish Local Review entry (never a
#     legacy External Review; issue 459 added the Local Review) and lists its
#     open findings with indexes, never an approved review's LGTM placeholder
#     nor a clean Integrated Review's (issue 362)
#   review_progress.sh check — flips exactly one box, optionally with a
#     (deferred: reason) annotation; refuses re-checks and bad indexes
#   the closing ## Implementation entry, written through persist, carries
#     **Addressed** pointing at the source entry and parses with a
#     branch correlation
# Hermetic: mktemp -d sandboxes only.
# Run: bash .agent/scripts/tests/test_address_findings.sh

set -u
unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Issue 393: the records scripts run from a sandbox workspace's copy, never
# in place, so they read the sandbox's registry (see _records_sandbox.sh).
source "$SCRIPT_DIR/_records_sandbox.sh"
RS_WS="$(rs_make)" || exit 1
RP="$RS_WS/.agent/scripts/review_progress.sh"
PR="$RS_WS/.agent/scripts/progress_read.py"
PASS=0
FAIL=0
pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }
TMPD="$(mktemp -d -p "$RS_ROOT")"
export AGENT_NAME="Test Agent"
export AGENT_EMAIL="test+agent@example.com"

# Fixture (plan: 2 unchecked findings, 1 must-fix + 1 suggestion) preceded by
# entries that must NOT be selected: a legacy External Review with open
# boxes, a post-PR Local Review, and an older Pre-Push review with an open box.
REPO="$TMPD/issue-workspace-7"; mkdir -p "$REPO"; git -C "$REPO" init -q -b feature/issue-7
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
PROG="$REPO/.agent/work-plans/issue-7/progress.md"; mkdir -p "$(dirname "$PROG")"
cat > "$PROG" <<'EOF'
---
issue: 7
---

# Issue #7 — Fixture

## External Review
**Status**: complete
**When**: 2026-09-10 09:00 -04:00
**By**: t (m)

**PR**: #70 at `0000001`

### Actions
- [ ] legacy open action that must never be selected

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-09-16 09:00 -04:00
**By**: t (m)
**Verdict**: changes-requested

**Branch**: feature/issue-7 at `1111111`
**Base**: main

### Findings
- [ ] (must-fix) older round, superseded — `a.sh:1`

## Local Review
**Status**: complete
**When**: 2026-09-16 10:00 -04:00
**By**: t (m)
**Verdict**: changes-requested

**PR**: #70 at `2222222`

### Findings
- [ ] (must-fix) post-PR local review, not a source for address-findings — `b.sh:1`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-09-17 10:00 -04:00
**By**: t (m)
**Verdict**: changes-requested

**Branch**: feature/issue-7 at `abc1234`
**Base**: main
**Must-fix**: 1 | **Suggestions**: 1

### Findings
- [x] (must-fix) already handled last round — `z.sh:9`
- [ ] (must-fix) unchecked append redirect exits 0 on failure — `.agent/scripts/progress_append.sh:142`
- [ ] (suggestion) usage text mentions a removed flag — `.agent/scripts/review_progress.sh:59`

### False positives
- (Copilot) jq missing — bootstrap installs jq
EOF
git -C "$REPO" add -A && git -C "$REPO" -c user.name=t -c user.email=t@t commit -q -m fixture

# ---- findings ----
out=$("$RP" findings --progress "$PROG"); rc=$?
stype=$(printf '%s' "$out" | jq -r '.source.type'); ssha=$(printf '%s' "$out" | jq -r '.source.correlation.sha')
n_open=$(printf '%s' "$out" | jq '.open | length'); idx=$(printf '%s' "$out" | jq -c '[.open[].index]')
if [[ "$rc" -eq 0 && "$stype" == "Local Review (Pre-Push)" && "$ssha" == "abc1234" && "$n_open" -eq 2 && "$idx" == "[1,2]" ]]; then
    pass "findings: selects the latest Pre-Push entry (sha abc1234), 2 open of 3, indexes skip the checked one"
else
    fail "findings: selection (rc=$rc type=$stype sha=$ssha open=$n_open idx=$idx)"
fi
# an Integrated Review appended later becomes the source instead
cp "$PROG" "$TMPD/with_ir.md"
printf '\n## Integrated Review\n**Status**: complete\n**When**: 2026-09-17 11:00 -04:00\n**By**: t (m)\n\n**PR**: #70 at `abc1234`\n\n### Findings\n- [ ] (cross-confirmed) the redirect — `.agent/scripts/progress_append.sh`\n' >> "$TMPD/with_ir.md"
out=$("$RP" findings --progress "$TMPD/with_ir.md")
[[ "$(printf '%s' "$out" | jq -r '.source.type')" == "Integrated Review" && "$(printf '%s' "$out" | jq '.open|length')" -eq 1 ]] \
    && pass "findings: a later Integrated Review supersedes the Pre-Push entry as the source" || fail "findings: IR supersedes"
# no qualifying entry -> source null, exit 0
printf -- '---\nissue: 8\n---\n\n## External Review\n**PR**: #1 at `x`\n\n### Actions\n- [ ] legacy\n' > "$TMPD/none.md"
out=$("$RP" findings --progress "$TMPD/none.md"); rc=$?
[[ "$rc" -eq 0 && "$(printf '%s' "$out" | jq '.source')" == "null" ]] && pass "findings: only a legacy External Review -> source null (never acted on)" || fail "findings: legacy only (rc=$rc out=$out)"
# malformed file -> loud
printf '## Implementation\n```\nopen\n' > "$TMPD/bad.md"
"$RP" findings --progress "$TMPD/bad.md" >/dev/null 2>&1; rc=$?
[[ "$rc" -ne 0 ]] && pass "findings: malformed progress.md fails loudly" || fail "findings: malformed should fail"

# ---- check ----
line=$("$RP" check --progress "$PROG" --index 1); rc=$?
if [[ "$rc" -eq 0 && "$line" == "- [x] (must-fix) unchecked append redirect exits 0 on failure — \`.agent/scripts/progress_append.sh:142\`" ]] \
    && [[ "$(grep -c '^- \[x\] (must-fix) unchecked append' "$PROG")" -eq 1 ]] \
    && [[ "$(grep -c '^- \[ \] (must-fix) older round' "$PROG")" -eq 1 ]] \
    && [[ "$(grep -c '^- \[ \] (must-fix) post-PR local review' "$PROG")" -eq 1 ]]; then
    pass "check: index 1 flips only that box in the latest source entry; older entries' boxes untouched"
else
    fail "check: fix-and-check (rc=$rc line=$line)"
fi
line=$("$RP" check --progress "$PROG" --index 2 --deferred "flag is still documented on purpose"); rc=$?
[[ "$rc" -eq 0 && "$line" == *"- [x] (suggestion) usage text"*"(deferred: flag is still documented on purpose)" ]] \
    && pass "check: --deferred checks the box and appends the reason" || fail "check: defer (rc=$rc line=$line)"
"$RP" check --progress "$PROG" --index 1 >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && pass "check: re-checking an already checked box is refused (rc 2)" || fail "check: re-check (rc=$rc)"
"$RP" check --progress "$PROG" --index 3 >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && pass "check: out-of-range index is refused (rc 2)" || fail "check: range (rc=$rc)"
out=$("$RP" findings --progress "$PROG")
[[ "$(printf '%s' "$out" | jq '.open|length')" -eq 0 ]] && pass "findings: after both checks the source entry has no open findings (idempotent re-run)" || fail "findings: none open after checks"
# the deferred annotation survives the parser: still a finding, checked
n=$(python3 "$PR" "$PROG" --type "Local Review (Pre-Push)" | jq '[.entries[-1].findings[] | select(.checked)] | length')
[[ "$n" -eq 3 ]] && pass "check: progress_read.py still parses all three boxes as checked findings" || fail "check: parser (n=$n)"

# ---- Implementation entry via persist, Addressed points at the source ----
# ---- divergence traps (round-1 review): a fenced decoy, an indented box, and
#      a header-area box must not shift indexes or be flipped ----
TRAP="$TMPD/trap.md"
cat > "$TRAP" <<'EOF'
## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-09-17 10:00 -04:00
**By**: t (m)
- [ ] header-area box, not a finding

**Branch**: feature/issue-7 at `abc1234`

### Findings
```
- [ ] fenced example, not a finding
```
  - [ ] indented, not a finding
- [ ] (must-fix) real finding A — `a.sh:1`
- [ ] (suggestion) real finding B — `b.sh:2`
EOF
out=$("$RP" findings --progress "$TRAP")
[[ "$(printf '%s' "$out" | jq '.open|length')" -eq 2 && "$(printf '%s' "$out" | jq -r '.open[0].text')" == *"real finding A"* ]] \
    && pass "findings: decoys (header box, fenced box, indented box) are not findings" || fail "findings: decoys (out=$out)"
line=$("$RP" check --progress "$TRAP" --index 0)
if [[ "$line" == *"real finding A"* ]] && grep -q '^- \[x\] (must-fix) real finding A' "$TRAP" \
    && grep -q '^- \[ \] header-area box' "$TRAP" && grep -q '^- \[ \] fenced example' "$TRAP" && grep -q '^  - \[ \] indented' "$TRAP"; then
    pass "check: index 0 flips real finding A, never a decoy line"
else
    fail "check: decoy divergence (line=$line)"
fi
# CRLF file stays CRLF, only the one line changes
CR="$TMPD/crlf.md"
printf '## Local Review (Pre-Push)\r\n**Branch**: feature/issue-7 at `abc1234`\r\n\r\n### Findings\r\n- [ ] one — `x:1`\r\n- [ ] two — `y:2`\r\n' > "$CR"
before=$(md5sum < "$CR")
"$RP" check --progress "$CR" --index 1 --deferred "reason" >/dev/null
crlf=$(grep -c $'\r$' "$CR"); flipped=$(grep -c $'^- \[x\] two — `y:2` (deferred: reason)\r$' "$CR")
[[ "$crlf" -eq 6 && "$flipped" -eq 1 && "$(md5sum < "$CR")" != "$before" ]] \
    && pass "check: a CRLF file keeps CRLF on every line; only the target line changes" || fail "check: CRLF (crlf=$crlf flipped=$flipped)"
# --deferred "" is an error, not a silent plain check
"$RP" check --progress "$TRAP" --index 1 --deferred "" >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && grep -q '^- \[ \] (suggestion) real finding B' "$TRAP" && pass "check: --deferred with an empty reason is refused (rc 2), box untouched" || fail "check: empty deferred (rc=$rc)"

# ---- a post-publish Local Review is the source of the fix pass after it (issue 459) ----
# The PR-mode re-review is written after the Integrated Review; the fix pass
# that follows it must find its boxes and tick them with check, not by hand.
LR="$REPO/.agent/work-plans/issue-7/lr.md"
cp "$TMPD/with_ir.md" "$LR"
printf '\n## Local Review\n**Status**: complete\n**When**: 2026-09-18 09:00 -04:00\n**By**: t (m)\n**Verdict**: changes-requested\n\n**PR**: #70 at `9999999`\n\n### Findings\n- [x] (must-fix) settled already — `c.sh:1`\n- [ ] (must-fix) PR-mode re-review finding — `c.sh:7`\n' >> "$LR"
out=$("$RP" findings --progress "$LR"); rc=$?
[[ "$rc" -eq 0 && "$(printf '%s' "$out" | jq -r '.source.type')" == "Local Review" \
    && "$(printf '%s' "$out" | jq -r '.source.correlation.sha')" == "9999999" \
    && "$(printf '%s' "$out" | jq -c '[.open[].index]')" == "[1]" ]] \
    && pass "findings: a post-publish Local Review newer than the Integrated Review is the source (sha 9999999), open index 1" \
    || fail "findings: post-publish Local Review (rc=$rc out=$out)"
line=$("$RP" check --progress "$LR" --index 1); rc=$?
[[ "$rc" -eq 0 && "$line" == "- [x] (must-fix) PR-mode re-review finding — \`c.sh:7\`" ]] \
    && [[ "$(grep -c '^- \[ \] (cross-confirmed) the redirect' "$LR")" -eq 1 ]] \
    && pass "check: flips the post-publish Local Review's box; the older Integrated Review is untouched" \
    || fail "check: post-publish Local Review (rc=$rc line=$line)"
rm -f "$LR"
# An approved review's "No issues found. LGTM." box is not an open finding,
# for a Local Review and a Local Review (Pre-Push) alike; a changes-requested
# review's box with the same words is (only the approved placeholder is).
for t in "Local Review|**PR**: #70 at \`aaaaaaa\`" "Local Review (Pre-Push)|**Branch**: feature/issue-7 at \`aaaaaaa\`"; do
    ty="${t%%|*}"; corr="${t#*|}"
    cp "$TMPD/with_ir.md" "$TMPD/lgtm.md"
    printf '\n## %s\n**Status**: complete\n**When**: 2026-09-18 10:00 -04:00\n**By**: t (m)\n**Verdict**: approved\n\n%s\n**Must-fix**: 0 | **Suggestions**: 0\n\n### Findings\n- [ ] No issues found. LGTM.\n' "$ty" "$corr" >> "$TMPD/lgtm.md"
    out=$("$RP" findings --progress "$TMPD/lgtm.md")
    [[ "$(printf '%s' "$out" | jq -r '.source.type')" == "$ty" && "$(printf '%s' "$out" | jq '.open|length')" -eq 0 ]] \
        && pass "findings: an approved $ty is the source with no open finding (its LGTM placeholder is not one)" \
        || fail "findings: approved $ty placeholder (out=$out)"
    sed -i 's/^\*\*Verdict\*\*: approved$/**Verdict**: changes-requested/' "$TMPD/lgtm.md"
    out=$("$RP" findings --progress "$TMPD/lgtm.md")
    [[ "$(printf '%s' "$out" | jq '.open|length')" -eq 1 ]] \
        && pass "findings: the same box on a changes-requested $ty stays open (only an approved review's placeholder is filtered)" \
        || fail "findings: changes-requested $ty box (out=$out)"
done
# The placeholder opens with the exact marker, with any annotation after it
# (real approved reviews annotate it); a box that only starts with "No
# issues found" is a finding even on an approved review.
lgtm_review() {  # <summary line or ""> <box>...
    local summary="$1"; shift
    cp "$TMPD/with_ir.md" "$TMPD/lgtm.md"
    printf '\n## Local Review (Pre-Push)\n**Status**: complete\n**When**: 2026-09-18 10:00 -04:00\n**By**: t (m)\n**Verdict**: approved\n\n**Branch**: feature/issue-7 at `aaaaaaa`\n%s\n\n### Findings\n' "$summary" >> "$TMPD/lgtm.md"
    printf -- '- [ ] %s\n' "$@" >> "$TMPD/lgtm.md"
    "$RP" findings --progress "$TMPD/lgtm.md" | jq -c '[.open[].index]'
}
got=$(lgtm_review "**Must-fix**: 0 | **Suggestions**: 0" "No issues found. LGTM. Suite 48/48." "No issues found in x but y breaks — \`y.sh:2\`" "No issues found.LGTM.")
[[ "$got" == "[1,2]" ]] \
    && pass "findings: an annotated placeholder on a zero-count approved review is not open; 'No issues found in x but y breaks' and a misspelt placeholder stay open" \
    || fail "findings: placeholder is the exact marker (got $got)"
# The entry must count no findings: a finding typed after the marker on an
# approved review that counts a suggestion stays open; so does any box
# when the summary line is absent.
got=$(lgtm_review "**Must-fix**: 0 | **Suggestions**: 1" "No issues found. LGTM. except the race in x")
[[ "$got" == "[0]" ]] \
    && pass "findings: 'No issues found. LGTM. except the race in x' on an approved review counting a suggestion stays open" \
    || fail "findings: marker with a non-zero count (got $got)"
got=$(lgtm_review "" "No issues found. LGTM.")
[[ "$got" == "[0]" ]] \
    && pass "findings: with no summary line the placeholder stays listed (no zero count to read)" \
    || fail "findings: marker with no summary line (got $got)"
# An Integrated Review counts nothing, so its placeholder is filtered only
# when it is exactly the marker and the one open box under ### Findings
# (issue 362): a clean triage that left the box unchecked has no open
# finding; an annotated box, or the marker beside an open finding, stays.
ir_review() {  # <box>...
    cp "$PROG" "$TMPD/lgtm.md"
    printf '\n## Integrated Review\n**Status**: complete\n**When**: 2026-09-18 10:00 -04:00\n**By**: t (m)\n\n**PR**: #70 at `aaaaaaa`\n\n### Findings\n' >> "$TMPD/lgtm.md"
    printf -- '- [ ] %s\n' "$@" >> "$TMPD/lgtm.md"
    "$RP" findings --progress "$TMPD/lgtm.md" | jq -c '[.source.type, [.open[].index]]'
}
got=$(ir_review "No issues found. LGTM.")
[[ "$got" == '["Integrated Review",[]]' ]] \
    && pass "findings: a clean Integrated Review whose only box is the unchecked placeholder has no open finding (issue 362)" \
    || fail "findings: Integrated Review placeholder (got $got)"
got=$(ir_review "No issues found. LGTM. except the race in x")
[[ "$got" == '["Integrated Review",[0]]' ]] \
    && pass "findings: an annotated placeholder in an Integrated Review stays open (it counts nothing to vouch for it)" \
    || fail "findings: annotated Integrated Review placeholder (got $got)"
got=$(ir_review "No issues found. LGTM." "(must-fix, Copilot) the race — \`x.sh:3\`")
[[ "$got" == '["Integrated Review",[0,1]]' ]] \
    && pass "findings: the placeholder beside an open finding in an Integrated Review stays listed with it" \
    || fail "findings: Integrated Review placeholder beside a finding (got $got)"
# A wrapped annotation: progress_read.py keeps a box's first line as its
# text, so the box reads as the bare marker; its "continued" flag keeps it open.
got=$(ir_review "No issues found. LGTM."$'\n'"  except the race in x")
[[ "$got" == '["Integrated Review",[0]]' ]] \
    && pass "findings: an Integrated Review placeholder whose annotation wraps onto the next line stays open" \
    || fail "findings: wrapped Integrated Review placeholder (got $got)"
got=$(ir_review "No issues found. LGTM."$'\n'"### False positives")
[[ "$got" == '["Integrated Review",[]]' ]] \
    && pass "findings: a heading straight after the placeholder does not count as a wrapped annotation" \
    || fail "findings: placeholder followed by a heading (got $got)"
rm -f "$TMPD/lgtm.md"

git -C "$REPO" add -A && git -C "$REPO" -c user.name=t -c user.email=t@t commit -q -m "fix: findings"
ENTRY_FILE="$TMPD/impl_entry.md"
cat > "$ENTRY_FILE" <<'EOF'
## Implementation
**Status**: complete
**When**: 2026-09-17 12:00 -04:00
**By**: Test Agent (m)

**Branch**: feature/issue-7 at `def5678`
**Addressed**: Local Review (Pre-Push) at `abc1234` (2026-09-17 10:00 -04:00)
**Commits**: def5678

### Actions
- [x] unchecked append redirect exits 0 on failure — `.agent/scripts/progress_append.sh:142`
- [x] usage text mentions a removed flag — `.agent/scripts/review_progress.sh:59` (deferred: flag is still documented on purpose)
EOF
out=$(cd "$REPO" && "$RP" persist --issue 7 --branch feature/issue-7 --strict < "$ENTRY_FILE" 2>&1); rc=$?
impl=$(python3 "$PR" "$PROG" --type Implementation | jq -c '.entries[-1] | {kind: .correlation.kind, branch: .correlation.branch, n: (.findings|length), checked: ([.findings[]|select(.checked)]|length)}')
if [[ "$rc" -eq 0 && "$impl" == '{"kind":"branch","branch":"feature/issue-7","n":2,"checked":2}' ]] \
    && grep -q '^\*\*Addressed\*\*: Local Review (Pre-Push) at `abc1234`' "$PROG" \
    && [[ "$(git -C "$REPO" log -1 --format=%s)" == "progress: implementation for #7" ]]; then
    pass "Implementation entry: committed via persist, branch-correlated, Addressed names the source entry and its SHA, both actions checked"
else
    fail "Implementation entry (rc=$rc impl=$impl out=$out)"
fi

echo ""
echo "test_address_findings: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
