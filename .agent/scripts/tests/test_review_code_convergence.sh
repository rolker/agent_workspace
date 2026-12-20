#!/usr/bin/env bash
# .agent/scripts/tests/test_review_code_convergence.sh
# Tests for .agent/scripts/review_progress.sh (issue #269 PR B): the
# review-code skill's convergence round-counting, ship verdict, and the
# PROGRESS_PERSISTENCE_STRICT-switched step-8 persistence path; the
# cold-read record run-issue step 9a reads (issue 452); and a text pin on
# review-code's two handoff-word paths (round-3 "no cross-model reviewers",
# the cold read's "cold read, cross-model only") and its verdict rule.
#
# Every case runs in throwaway git repos under mktemp -d — never this repo.
# WORKTREE_ISSUE / WORK_PLANS_DIR_OVERRIDE / PROGRESS_PERSISTENCE_STRICT are
# cleared up front so the host session's worktree state cannot leak in.
#
# Run: bash .agent/scripts/tests/test_review_code_convergence.sh

set -u
unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Issue 393: the records scripts run from a sandbox workspace's copy, never
# in place, so they read the sandbox's registry (see _records_sandbox.sh).
source "$SCRIPT_DIR/_records_sandbox.sh"
RS_WS="$(rs_make)" || exit 1
RP="$RS_WS/.agent/scripts/review_progress.sh"
PASS=0
FAIL=0
pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

TMPD="$(mktemp -d -p "$RS_ROOT")"
export AGENT_NAME="Test Agent"
export AGENT_EMAIL="test+agent@example.com"

prepush_entry() {  # <branch> <must-fix-count>
    local n=$2 i
    printf '## Local Review (Pre-Push)\n**Status**: complete\n**When**: 2026-09-17 10:00 -04:00\n**By**: t (m)\n**Verdict**: changes-requested\n\n**Branch**: %s at `abc1234`\n**Base**: main\n**Must-fix**: %s | **Suggestions**: 0\n\n### Findings\n' "$1" "$n"
    for ((i = 1; i <= n; i++)); do printf -- '- [ ] (must-fix) thing %s — `f:%s`\n' "$i" "$i"; done
    printf -- '- [ ] (suggestion) nit — `f:9`\n'
}

# ============================================================ round =====
FIX="$TMPD/fixtures"; mkdir -p "$FIX"

# 0 prior entries (file absent) -> round 1
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/absent.md")
[[ "$out" == $'round=1\nprev_must_fix=-' ]] && pass "round: no progress file -> round 1, no prev" || fail "round: no progress file (out=$out)"

# 1 prior entry for this branch (3 must-fix) -> round 2, prev 3
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'; prepush_entry feature/issue-7 3; } > "$FIX/one.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/one.md")
[[ "$out" == $'round=2\nprev_must_fix=3' ]] && pass "round: one prior pre-push entry -> round 2, prev must-fix 3" || fail "round: one prior (out=$out)"

# 2 prior entries (3 then 1 must-fix), plus a PR-mode entry and an entry for
# ANOTHER branch, which must not count -> round 3, prev 1 (the newest)
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3; printf '\n'
  printf '## Local Review\n**Status**: complete\n**When**: 2026-09-17 11:00 -04:00\n**By**: t\n**PR**: #70 at `beef`\n\n### Findings\n- [ ] (must-fix) pr-mode — `x:1`\n\n'
  prepush_entry feature/issue-8 5; printf '\n'
  prepush_entry feature/issue-7 1; } > "$FIX/two.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/two.md")
[[ "$out" == $'round=3\nprev_must_fix=1' ]] && pass "round: two prior entries for this branch -> round 3; PR-mode and other-branch entries ignored; prev is the newest" || fail "round: two prior (out=$out)"

# a prior entry writing the branch WITH backticks must count the same as a
# bare one -> round 3, not a silent restart at 1 (issue #307)
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3; printf '\n'
  prepush_entry '`feature/issue-7`' 2; } > "$FIX/ticked.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/ticked.md")
[[ "$out" == $'round=3\nprev_must_fix=2' ]] && pass "round: a backticked **Branch** entry correlates with a bare one -> round 3, no silent restart" || fail "round: backticked branch (out=$out)"

# a failed and a partial entry for this branch are not rounds: only the
# complete one counts -> round 2, and prev is the complete entry's count,
# not the newer partial one's (issue 321)
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3 | sed 's/^\*\*Status\*\*: complete/**Status**: failed/'; printf '\n'
  prepush_entry feature/issue-7 2; printf '\n'
  prepush_entry feature/issue-7 4 | sed 's/^\*\*Status\*\*: complete/**Status**: partial/'; } > "$FIX/notcomplete.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/notcomplete.md")
[[ "$out" == $'round=2\nprev_must_fix=2' ]] && pass "round: a failed and a partial entry are not rounds -> round 2, prev from the complete entry" || fail "round: failed/partial entries (out=$out)"

# a restart checkpoint (the owner restated the goal) starts the rounds
# over: only reviews after the newest one count (issue 321)
restart_checkpoint() {
    printf '## Checkpoint\n**Status**: complete\n**When**: 2026-09-17 12:00 -04:00\n**By**: t (m)\n**Decided-by**: owner\n**After**: rounds\n**Decision**: restart\n'
}
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3; printf '\n'
  prepush_entry feature/issue-7 2; printf '\n'
  restart_checkpoint; } > "$FIX/restart0.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/restart0.md")
[[ "$out" == $'round=1\nprev_must_fix=-' ]] && pass "round: two reviews then a restart -> round 1, no prev (the old work's reviews do not count)" || fail "round: restart, no review after (out=$out)"
{ cat "$FIX/restart0.md"; printf '\n'; prepush_entry feature/issue-7 1; } > "$FIX/restart1.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/restart1.md")
[[ "$out" == $'round=2\nprev_must_fix=1' ]] && pass "round: one review after the restart -> round 2, prev from that review" || fail "round: restart then a review (out=$out)"
{ cat "$FIX/restart1.md"; printf '\n'; restart_checkpoint; printf '\n'; prepush_entry feature/issue-7 4; } > "$FIX/restart2.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/restart2.md")
[[ "$out" == $'round=2\nprev_must_fix=4' ]] && pass "round: two restarts -> only reviews after the newest count" || fail "round: two restarts (out=$out)"

# An issue delivered in several pull requests (issue 459): after a merge
# answer, the next part's first new work (its Plan Authored, or an
# Implementation with no **Addressed** that is not PR-correlated) starts the
# count over; a refused merge does not. Same rule as dispatch_phase.sh next
# (pr_start.py).
merge_checkpoint() {  # <after> <decision>
    printf '## Checkpoint\n**Status**: complete\n**When**: 2026-09-17 12:00 -04:00\n**By**: t (m)\n**Decided-by**: owner\n**After**: %s\n**Decision**: %s\n' "$1" "$2"
}
next_plan() {
    printf '## Plan Authored\n**Status**: complete\n**When**: 2026-09-17 12:10 -04:00\n**By**: t (m)\n**Plan**: `.agent/work-plans/issue-7/plan.md` at `1111111`\n'
}
branch_impl() {  # <branch>
    printf '## Implementation\n**Status**: complete\n**When**: 2026-09-17 12:20 -04:00\n**By**: t (m)\n**Branch**: %s at `2222222`\n' "$1"
}
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3; printf '\n'
  prepush_entry feature/issue-7 2; printf '\n'
  prepush_entry feature/issue-7 1; printf '\n'
  merge_checkpoint merge merge; printf '\n'
  next_plan; printf '\n'
  branch_impl feature/issue-7; } > "$FIX/merged0.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/merged0.md")
[[ "$out" == $'round=1\nprev_must_fix=-' ]] && pass "round: three reviews, a merge answer, the next part's plan and implementation -> round 1 (the merged pull request's reviews do not count; issue 459)" || fail "round: next pull request after a merge (out=$out)"
{ cat "$FIX/merged0.md"; printf '\n'; prepush_entry feature/issue-7 2; } > "$FIX/merged1.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/merged1.md")
[[ "$out" == $'round=2\nprev_must_fix=2' ]] && pass "round: one review of the next pull request -> round 2, prev from it" || fail "round: next pull request, one review (out=$out)"
{ printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'
  prepush_entry feature/issue-7 3; printf '\n'
  prepush_entry feature/issue-7 1; printf '\n'
  merge_checkpoint merge merge; printf '\n'
  merge_checkpoint merge-refused address; printf '\n'
  branch_impl feature/issue-7; } > "$FIX/refused.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/refused.md")
[[ "$out" == $'round=3\nprev_must_fix=1' ]] && pass "round: a merge answer the merge-refused checkpoint then answered address is no boundary -> the fix keeps counting (round 3)" || fail "round: refused merge (out=$out)"

HDR0() { printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'; }
# A review whose verdict and **Must-fix** count disagree is not a round
# (pr_start.py review_disagrees, issue 777): the review that re-runs it has
# the same round number, and prev_must_fix comes from the last entry that
# agrees. prev_must_fix counts "(must-fix)" boxes, so the fixtures carry them.
review_entry() {  # <verdict> <must-fix field value or -> <must-fix boxes>
    local n=$3 i mf=""
    [[ "$2" != "-" ]] && mf="**Must-fix**: $2"$'\n'
    printf '## Local Review (Pre-Push)\n**Status**: complete\n**When**: 2026-09-17 10:00 -04:00\n**By**: t (m)\n**Verdict**: %s\n\n**Branch**: feature/issue-7 at `abc1234`\n**Base**: main\n%s\n### Findings\n' "$1" "$mf"
    for ((i = 1; i <= n; i++)); do printf -- '- [ ] (must-fix) thing %s — `f:%s`\n' "$i" "$i"; done
    printf -- '- [ ] (suggestion) nit — `f:9`\n'
}
{ HDR0; review_entry changes-requested '0 | **Suggestions**: 1' 0; } > "$FIX/dis1.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis1.md")
[[ "$out" == $'round=1\nprev_must_fix=-' ]] && pass "round: a disagreeing round-1 review alone -> its retry is round 1, no prev" || fail "round: disagreeing round 1 (out=$out)"
{ cat "$FIX/dis1.md"; printf '\n'; review_entry approved '0 | **Suggestions**: 1' 0; } > "$FIX/dis1b.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis1b.md")
[[ "$out" == $'round=2\nprev_must_fix=0' ]] && pass "round: a disagreeing round 1, then its agreeing retry -> the next review is round 2" || fail "round: disagreeing then agreeing (out=$out)"
{ HDR0; review_entry changes-requested '1 | **Suggestions**: 1' 1; printf '\n'; review_entry approved '2 | **Suggestions**: 1' 2; } > "$FIX/dis2.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis2.md")
[[ "$out" == $'round=2\nprev_must_fix=1' ]] && pass "round: a disagreeing round 2 after an agreeing round 1 with one must-fix -> round 2, prev 1 (from round 1)" || fail "round: disagreeing round 2 (out=$out)"
{ HDR0; review_entry changes-requested '1' 1; printf '\n'; review_entry changes-requested '0' 0; } > "$FIX/dis-lone.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis-lone.md")
[[ "$out" == $'round=2\nprev_must_fix=1' ]] && pass "round: a lone Must-fix value is read too -- changes-requested at a lone 0 is not a round" || fail "round: lone count (out=$out)"
{ HDR0; review_entry changes-requested - 1; printf '\n'; review_entry approved 'many' 2; } > "$FIX/dis-none.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis-none.md")
[[ "$out" == $'round=3\nprev_must_fix=2' ]] && pass "round: no count, or an unreadable one, counts as today" || fail "round: no count (out=$out)"
{ HDR0; review_entry changes-requested '1 | **Suggestions**: 0' 1; printf '\n'; review_entry changes-requested '1 | **Suggestions**: 0' 1; printf '\n'; review_entry changes-requested '0 | **Suggestions**: 2' 0; } > "$FIX/dis3.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis3.md")
[[ "$out" == $'round=3\nprev_must_fix=1' ]] && pass "round: a disagreeing round 3 -> its retry is round 3 itself" || fail "round: disagreeing round 3 (out=$out)"

{ HDR0; review_entry changes-requested '1 | **Suggestions**: 0' 1; printf '\n'; review_entry approved '1 (mechanical) | **Suggestions**: 0' 1; printf '\n'; review_entry approved '1 | **Suggestions**: unknown' 1; } > "$FIX/dis-lead.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis-lead.md")
[[ "$out" == $'round=2\nprev_must_fix=1' ]] && pass "round: the leading integer of Must-fix is read -- approved at '1 (mechanical) | ...' or '1 | **Suggestions**: unknown' is not a round" || fail "round: leading integer (out=$out)"
{ HDR0; review_entry changes-requested '1 | **Suggestions**: 0' 1; printf '\n'; review_entry approved '0 | **Suggestions**: 1' 1; } > "$FIX/dis-box.md"
out=$("$RP" round --branch feature/issue-7 --progress "$FIX/dis-box.md")
[[ "$out" == $'round=2\nprev_must_fix=1' ]] && pass "round: approved at Must-fix 0 with an open (must-fix) box is not a round" || fail "round: open must-fix box (out=$out)"

# malformed file (unterminated fence) -> non-zero, not a silent round 1
printf '## Implementation\n```\nopen\n' > "$FIX/bad.md"
"$RP" round --branch feature/issue-7 --progress "$FIX/bad.md" >/dev/null 2>&1; rc=$?
[[ "$rc" -ne 0 ]] && pass "round: malformed progress.md fails loudly (rc=$rc), never a silent round 1" || fail "round: malformed progress.md fails (rc=$rc)"

# ========================================================== verdict =====
v() { "$RP" verdict "$@" | sed -n 's/^ship=//p'; }
[[ "$(v --must-fix 0 --round 1)" == recommended ]] && pass "verdict: no must-fix -> recommended" || fail "verdict: no must-fix"
[[ "$(v --must-fix 2 --round 2 --prev-must-fix 3 --mechanical)" == recommended ]] && pass "verdict: round 2, 2 mechanical must-fix, not rising -> recommended" || fail "verdict: round 2 mechanical"
[[ "$(v --must-fix 3 --round 1)" == continue ]] && pass "verdict: round 1, 3 must-fix -> continue" || fail "verdict: round 1 three"
[[ "$(v --must-fix 2 --round 2 --prev-must-fix 3)" == continue ]] && pass "verdict: round 2, 2 must-fix but not mechanical -> continue" || fail "verdict: non-mechanical"
[[ "$(v --must-fix 2 --round 2 --prev-must-fix 1 --mechanical)" == continue ]] && pass "verdict: round 2, must-fix rising (1 -> 2) -> continue" || fail "verdict: rising"
[[ "$(v --must-fix 3 --round 3 --prev-must-fix 3 --mechanical)" == continue ]] && pass "verdict: round 3, 3 must-fix (> 2) -> continue even if mechanical" || fail "verdict: high count"
"$RP" verdict --round 2 >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && pass "verdict: missing --must-fix is a usage error (rc 2)" || fail "verdict: usage error (rc=$rc)"

# ========================================================== persist =====
# A sandbox repo whose worktree basename and branch encode issue 7, so
# resolve_work_plans_dir() rule 2b resolves it without WORKTREE_ISSUE.
mk_repo() {  # <dir> <branch>
    mkdir -p "$1"; git -C "$1" init -q -b "$2"
    git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
}
ENTRY=$'## Local Review (Pre-Push)\n**Status**: complete\n**When**: 2026-09-17 12:00 -04:00\n**By**: t (m)\n**Verdict**: approved\n\n**Branch**: feature/issue-7 at `abc1234`\n**Base**: main\n**Must-fix**: 0 | **Suggestions**: 0\n**Round**: 1 | **Ship**: recommended — clean\n\n### Findings\n- [ ] No issues found. LGTM.'

# --- (1) switch tests: MISMATCHED worktree (WORKTREE_ISSUE set to another issue)
MIS="$TMPD/issue-workspace-99"; mk_repo "$MIS" feature/issue-99
# strict -> abort (exit 4), remediation on stderr, nothing written
out=$(cd "$MIS" && printf '%s\n' "$ENTRY" | WORKTREE_ISSUE=99 "$RP" persist --issue 7 --strict 2>&1); rc=$?
if [[ "$rc" -eq 4 ]] && [[ "$out" == *"worktree_enter.sh"* ]] && [[ ! -e "$MIS/.agent/work-plans/issue-7/progress.md" ]]; then
    pass "persist strict: mismatched worktree aborts (rc 4) with remediation, nothing written"
else
    fail "persist strict: mismatched worktree aborts (rc=$rc out=$out)"
fi
# same via env var instead of the flag
out=$(cd "$MIS" && printf '%s\n' "$ENTRY" | WORKTREE_ISSUE=99 PROGRESS_PERSISTENCE_STRICT=1 "$RP" persist --issue 7 2>&1); rc=$?
[[ "$rc" -eq 4 ]] && pass "persist strict via PROGRESS_PERSISTENCE_STRICT=1: same abort" || fail "persist strict via env (rc=$rc)"
# compatibility (default) -> the same refusal (issue 437): the checkout is
# issue 99's (branch feature/issue-99), so the records gate's --write rule
# refuses before the notice; nothing written, nothing committed
head_before=$(git -C "$MIS" rev-parse HEAD)
out=$(cd "$MIS" && printf '%s\n' "$ENTRY" | WORKTREE_ISSUE=99 "$RP" persist --issue 7 --title "Seven" 2>&1); rc=$?
if [[ "$rc" -eq 4 ]] && [[ "$out" == *"refusing to write issue #7's records"* ]] && [[ "$out" != *"would have aborted"* ]] \
    && [[ ! -e "$MIS/.agent/work-plans/issue-7/progress.md" ]] \
    && [[ "$(git -C "$MIS" rev-parse HEAD)" == "$head_before" ]]; then
    pass "persist compat: mismatched worktree is refused (rc 4) like strict; nothing written or committed"
else
    fail "persist compat: mismatched worktree (rc=$rc out=$out)"
fi

# --- (2) MATCHING worktree under compat: no notice line, and strict works for real
MATCH="$TMPD/issue-workspace-7"; mk_repo "$MATCH" feature/issue-7
out=$(cd "$MATCH" && printf '%s\n' "$ENTRY" | "$RP" persist --issue 7 --title "Seven" 2>&1); rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$out" != *"notice"* ]] && [[ "$out" == *"compatibility mode"* ]] \
    && [[ "$(git -C "$MATCH" log -1 --format=%s)" == "progress: local review (pre-push) for #7" ]]; then
    pass "persist compat: matching worktree produces no notice (no false positive) and commits"
else
    fail "persist compat: matching worktree no-notice (rc=$rc out=$out)"
fi
# A distinct entry (new SHA): progress_append.sh's idempotency guard would
# otherwise correctly treat a byte-identical re-append as an already-written
# no-op.
ENTRY2=${ENTRY//abc1234/def5678}
out=$(cd "$MATCH" && printf '%s\n' "$ENTRY2" | "$RP" persist --issue 7 --strict 2>&1); rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$out" == *"strict: resolve_work_plans_dir + progress_append.sh"* ]] \
    && [[ "$(git -C "$MATCH" log -1 --format='%s|%an')" == "progress: local review (pre-push) for #7|Test Agent" ]] \
    && [[ "$(grep -c '^## Local Review (Pre-Push)$' "$MATCH/.agent/work-plans/issue-7/progress.md")" -eq 2 ]]; then
    pass "persist strict: matching worktree commits through progress_append.sh with the agent identity"
else
    fail "persist strict: matching worktree (rc=$rc out=$out)"
fi
# strict + identity unset -> progress_append.sh's fail-loud abort surfaces as rc 3, nothing committed
head_before=$(git -C "$MATCH" rev-parse HEAD)
out=$(cd "$MATCH" && printf '%s\n' "${ENTRY//abc1234/0badf00}" | env -u AGENT_NAME -u AGENT_EMAIL "$RP" persist --issue 7 --strict 2>&1); rc=$?
[[ "$rc" -eq 3 && "$(git -C "$MATCH" rev-parse HEAD)" == "$head_before" && "$out" == *identity* ]] \
    && pass "persist strict: unset agent identity fails loud (rc 3), no commit" || fail "persist strict: identity unset (rc=$rc out=$out)"

# --- (3) degradation: no issue derivable -> skip, never call the resolver, exit 0
SK="$TMPD/skillwt"; mk_repo "$SK" skill/research-20260917-120000
out=$(cd "$SK" && "$RP" persist --issue "" < /dev/null 2>&1); rc=$?
[[ "$rc" -eq 0 && "$out" == "Progress persistence skipped (no linked issue — skill worktree)" ]] \
    && pass "persist degrade: skill/ branch -> skipped (skill worktree), exit 0" || fail "persist degrade: skill branch (rc=$rc out=$out)"
OB="$TMPD/oneoff"; mk_repo "$OB" hotfix/typo
out=$(cd "$OB" && "$RP" persist --issue "" < /dev/null 2>&1); rc=$?
[[ "$rc" -eq 0 && "$out" == "Progress persistence skipped (no linked issue)" ]] \
    && pass "persist degrade: ordinary branch, no issue -> skipped (no linked issue), exit 0" || fail "persist degrade: ordinary branch (rc=$rc out=$out)"
# --no-progress short-circuits before anything else (even with an issue)
out=$(cd "$MIS" && "$RP" persist --issue 7 --no-progress --strict < /dev/null 2>&1); rc=$?
[[ "$rc" -eq 0 && "$out" == "Progress persistence skipped (--no-progress)" ]] \
    && pass "persist: --no-progress skips even in strict mode with a mismatched worktree" || fail "persist: --no-progress (rc=$rc out=$out)"
# strict-mode degradation is not an abort either: no issue + strict -> skip
out=$(cd "$OB" && "$RP" persist --issue "" --strict < /dev/null 2>&1); rc=$?
[[ "$rc" -eq 0 ]] && pass "persist degrade: no issue under strict still skips (resolver never called)" || fail "persist degrade strict (rc=$rc)"

# --- (4) compat path applies the SAME entry guards as progress_append.sh
#     (round-1 review: it had none). Each case: exit 2, nothing appended,
#     no commit.
CMP="$TMPD/issue-workspace-7-guards"; mk_repo "$CMP" feature/issue-7
guard_case() {  # <label> <title> <entry>
    local before after rc out
    before=$(git -C "$CMP" rev-parse HEAD)
    out=$(cd "$CMP" && printf '%s\n' "$3" | "$RP" persist --issue 7 --title "$2" 2>&1); rc=$?
    after=$(git -C "$CMP" rev-parse HEAD)
    if [[ "$rc" -eq 2 && "$before" == "$after" ]] && ! grep -qs '^## Checkpoint$' "$CMP/.agent/work-plans/issue-7/progress.md"; then
        pass "persist compat guard: $1 rejected (rc 2, no commit)"
    else
        fail "persist compat guard: $1 (rc=$rc out=$out)"
    fi
}
guard_case "newline in --title"        $'Real\n## Checkpoint\n**PR**: forged' "$ENTRY"
guard_case "second top-level heading"  "Seven" $'## Implementation\nbody\n\n## Checkpoint\n**PR**: forged'
guard_case "unterminated code fence"   "Seven" $'## Implementation\n```\nopen'
guard_case "non-writable entry type"   "Seven" $'## External Review\nbody'
guard_case "no heading at all"         "Seven" $'just text'

# --- (5) compat path is idempotent across a failed commit: a rejecting
#     pre-commit hook makes the first run exit 3 (appended + staged); the
#     retry after removing the hook commits ONCE, no duplicate entry.
IDEM="$TMPD/issue-workspace-7-idem"; mk_repo "$IDEM" feature/issue-7
printf '#!/bin/sh\nexit 1\n' > "$IDEM/.git/hooks/pre-commit"; chmod +x "$IDEM/.git/hooks/pre-commit"
out=$(cd "$IDEM" && printf '%s\n' "$ENTRY" | "$RP" persist --issue 7 2>&1); rc1=$?
rm -f "$IDEM/.git/hooks/pre-commit"
out2=$(cd "$IDEM" && printf '%s\n' "$ENTRY" | "$RP" persist --issue 7 2>&1); rc2=$?
n=$(grep -c '^## Local Review (Pre-Push)$' "$IDEM/.agent/work-plans/issue-7/progress.md")
if [[ "$rc1" -eq 3 && "$rc2" -eq 0 && "$n" -eq 1 ]] && [[ "$(git -C "$IDEM" log -1 --format=%s)" == "progress: local review (pre-push) for #7" ]]; then
    pass "persist compat: retry after a failed commit re-attempts the commit without double-appending"
else
    fail "persist compat idempotency (rc1=$rc1 rc2=$rc2 entries=$n out2=$out2)"
fi
# and a third identical run is a reported no-op, exit 0
out3=$(cd "$IDEM" && printf '%s\n' "$ENTRY" | "$RP" persist --issue 7 2>&1); rc3=$?
[[ "$rc3" -eq 0 && "$out3" == *"already persisted"* ]] && pass "persist compat: identical re-run after commit is a no-op (exit 0)" || fail "persist compat no-op (rc=$rc3 out=$out3)"

# --- (6) strict + WORK_PLANS_DIR_OVERRIDE: progress_append.sh can only write
#     <root>/.agent/work-plans/issue-<N>; an override elsewhere must abort
#     (rc 4), never write to the default path while claiming the override.
OV="$TMPD/override-target/not-yet-created"
out=$(cd "$MATCH" && printf '%s\n' "${ENTRY//abc1234/1111111}" | WORK_PLANS_DIR_OVERRIDE="$OV" "$RP" persist --issue 7 --strict 2>&1); rc=$?
if [[ "$rc" -eq 4 ]] && [[ ! -e "$OV" ]] && ! grep -q '1111111' "$MATCH/.agent/work-plans/issue-7/progress.md"; then
    pass "persist strict: non-standard WORK_PLANS_DIR_OVERRIDE aborts (rc 4); nothing written or created anywhere"
else
    fail "persist strict: non-standard override (rc=$rc out=$out)"
fi
# an override that IS another repo's standard issue dir works and lands there
OTHER="$TMPD/issue-workspace-7-other"; mk_repo "$OTHER" feature/issue-7
out=$(cd "$MIS" && printf '%s\n' "${ENTRY//abc1234/2222222}" | WORK_PLANS_DIR_OVERRIDE="$OTHER/.agent/work-plans/issue-7" "$RP" persist --issue 7 --strict 2>&1); rc=$?
if [[ "$rc" -eq 0 ]] && grep -q '2222222' "$OTHER/.agent/work-plans/issue-7/progress.md" \
    && [[ "$(git -C "$OTHER" log -1 --format=%s)" == "progress: local review (pre-push) for #7" ]]; then
    pass "persist strict: WORK_PLANS_DIR_OVERRIDE naming another repo's standard issue dir is honored there"
else
    fail "persist strict: standard override in another repo (rc=$rc out=$out)"
fi

# ======================================================== cold-read =====
# run-issue step 9a (issue 452): "the cold read already ran" is a complete
# PR-mode `## Local Review` whose **Depth** carries "cold read, cross-model
# only", from the current pull request's start; never a whole-file match.
cold_entry() {  # <heading> <status> <depth>
    printf '%s\n**Status**: %s\n**When**: 2026-09-17 13:00 -04:00\n**By**: t (m)\n**Verdict**: approved\n\n**PR**: #70 at `beef123`\n**Depth**: %s\n**Must-fix**: 0 | **Suggestions**: 0\n\n### Findings\n- [ ] No issues found. LGTM.\n' "$1" "$2" "$3"
}
COLD='standard (reason: cold read, cross-model only: codex, per handoff)'
cr() { "$RP" cold-read --progress "$1" 2>&1; }
HDR() { printf -- '---\nissue: 7\n---\n\n# Issue #7\n\n'; }

out=$(cr "$FIX/absent-cold.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: no progress file -> no" || fail "cold-read: absent file (out=$out)"

{ HDR; cold_entry '## Local Review' complete "$COLD"; } > "$FIX/cold1.md"
out=$(cr "$FIX/cold1.md")
[[ "$out" == "cold_read=yes" ]] && pass "cold-read: a complete PR-mode Local Review with the Depth marker -> yes" || fail "cold-read: marked entry (out=$out)"

# The words in a Checkpoint body, a Plan Review body and an ordinary
# review's finding text are not the record (issue 452's own timeline holds
# them several times).
{ HDR
  printf '## Checkpoint\n**Status**: complete\n**When**: 2026-09-17 12:00 -04:00\n**By**: t (m)\n**Decided-by**: owner\n**After**: plan\n**Decision**: proceed\n\nThe fallback records **Depth** "cold read, cross-model only".\n\n'
  printf '## Plan Review\n**Status**: complete\n**When**: 2026-09-17 12:05 -04:00\n**By**: t (m)\n**Verdict**: approved\n**Depth**: cold read, cross-model only\n\n'
  cold_entry '## Local Review' complete 'standard (reason: 120 lines)' | sed 's/No issues found. LGTM./mentions cold read, cross-model only — `x:1`/'; } > "$FIX/cold-text.md"
out=$(cr "$FIX/cold-text.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: the words in a Checkpoint, a Plan Review and a finding line do not count -> no" || fail "cold-read: whole-file text (out=$out)"

{ HDR; cold_entry '## Local Review (Pre-Push)' complete "$COLD" | sed 's/^\*\*PR\*\*: #70 at/**Branch**: feature\/issue-7 at/'; } > "$FIX/cold-prepush.md"
out=$(cr "$FIX/cold-prepush.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: a pre-push review with the marker is not the cold read -> no" || fail "cold-read: pre-push (out=$out)"

{ HDR; cold_entry '## Local Review' partial "$COLD"; printf '\n'; cold_entry '## Local Review' failed "$COLD"; } > "$FIX/cold-partial.md"
out=$(cr "$FIX/cold-partial.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: a partial or failed marked review is not a cold read that ran -> no" || fail "cold-read: partial/failed (out=$out)"

# A cold read whose verdict and count disagree (issue 777) is still the
# cold read that ran: cold-read reads no verdict or count, so run-issue
# step 9a starts no second read by itself; the retry is the only one.
{ HDR; cold_entry '## Local Review' complete "$COLD" | sed 's/^\*\*Verdict\*\*: approved/**Verdict**: changes-requested/'; } > "$FIX/cold-dis.md"
out=$(cr "$FIX/cold-dis.md")
[[ "$out" == "cold_read=yes" ]] && pass "cold-read: a cold read with changes-requested at Must-fix 0 -> yes" || fail "cold-read: disagreeing cold read (out=$out)"

{ HDR; cold_entry '## Local Review' complete 'standard (reason: 120 lines changed)'; } > "$FIX/cold-plain.md"
out=$(cr "$FIX/cold-plain.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: an ordinary PR-mode re-review -> no" || fail "cold-read: plain PR review (out=$out)"

# An earlier merged pull request's cold read does not count for the next
# pull request of the issue (pr_start.py pr_start); the next one's does.
{ HDR; cold_entry '## Local Review' complete "$COLD"; printf '\n'
  merge_checkpoint merge merge; printf '\n'
  next_plan; } > "$FIX/cold-merged0.md"
out=$(cr "$FIX/cold-merged0.md")
[[ "$out" == "cold_read=no" ]] && pass "cold-read: the merged pull request's cold read does not count after the next part's start -> no" || fail "cold-read: earlier pull request (out=$out)"
{ cat "$FIX/cold-merged0.md"; printf '\n'; cold_entry '## Local Review' complete "$COLD" | sed 's/#70/#71/'; } > "$FIX/cold-merged1.md"
out=$(cr "$FIX/cold-merged1.md")
[[ "$out" == "cold_read=yes" ]] && pass "cold-read: the next pull request's own cold read -> yes" || fail "cold-read: next pull request's cold read (out=$out)"

# A restart moves the round start, not the pull-request start: the open
# pull request's cold read still counts.
{ cat "$FIX/cold1.md"; printf '\n'; restart_checkpoint; } > "$FIX/cold-restart.md"
out=$(cr "$FIX/cold-restart.md")
[[ "$out" == "cold_read=yes" ]] && pass "cold-read: a restart does not hide the open pull request's cold read -> yes" || fail "cold-read: restart (out=$out)"

# --pr <M>: only a cold read correlated to that pull request counts (a
# pull request closed and replaced without a merge checkpoint keeps the
# same pr_start, so the replacement must not inherit the old read).
out=$("$RP" cold-read --progress "$FIX/cold1.md" --pr 70 2>&1)
[[ "$out" == "cold_read=yes" ]] && pass "cold-read --pr: the same pull request's cold read -> yes" || fail "cold-read --pr 70 (out=$out)"
out=$("$RP" cold-read --progress "$FIX/cold1.md" --pr 72 2>&1)
[[ "$out" == "cold_read=no" ]] && pass "cold-read --pr: a replaced pull request's cold read does not count for another -> no" || fail "cold-read --pr 72 (out=$out)"
"$RP" cold-read --progress "$FIX/cold1.md" --pr abc >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && pass "cold-read --pr: a non-number is a usage error (rc 2)" || fail "cold-read --pr abc (rc=$rc)"

"$RP" cold-read --progress "$FIX/bad.md" >/dev/null 2>&1; rc=$?
[[ "$rc" -ne 0 ]] && pass "cold-read: malformed progress.md fails loudly (rc=$rc), never a silent no" || fail "cold-read: malformed (rc=$rc)"
"$RP" cold-read >/dev/null 2>&1; rc=$?
[[ "$rc" -eq 2 ]] && pass "cold-read: missing --progress is a usage error (rc 2)" || fail "cold-read: usage (rc=$rc)"

# ================================================ review-code skill text =====
# A text pin, not behaviour coverage: review-code keeps both handoff-word
# paths, the round-3 convergence check and the cold read (issue 452).
RC_SKILL="$SCRIPT_DIR/../../../.claude/skills/review-code/SKILL.md"
# One line, runs of whitespace squeezed: the phrases wrap across lines.
RC_FLAT=$(tr '\n' ' ' < "$RC_SKILL" | tr -s ' ')
if [[ "$RC_FLAT" == *'no cross-model reviewers'* \
   && "$RC_FLAT" == *'cold read, cross-model only'* \
   && "$RC_FLAT" == *'skip 5a-5d, the Claude adversarial pass included'* \
   && "$RC_FLAT" == *'run 5e with only the one agent the handoff names'* ]]; then
    pass "review-code SKILL.md: keeps the round-3 words and has the cold-read words (skip 5a-5d, 5e with the one named agent)"
else
    fail "review-code SKILL.md: a handoff-word path is missing ($RC_SKILL)"
fi
# The verdict rule (issue 777): approved at zero must-fix, suggestions kept
# as open boxes; changes-requested only with a must-fix.
if [[ "$RC_FLAT" == *'`**Verdict**: approved` when `**Must-fix**: 0`, with any suggestions kept as unchecked `(suggestion)` boxes; `changes-requested` only with a must-fix.'* ]]; then
    pass "review-code SKILL.md: states the verdict rule (approved at Must-fix 0, changes-requested only with a must-fix)"
else
    fail "review-code SKILL.md: the verdict rule is missing ($RC_SKILL)"
fi
# The cold read's metadata query leaves out comments and reviews.
if grep -qxF 'gh pr view <N> --json title,body,baseRefName,headRefName,headRefOid,files,additions,deletions,url' "$RC_SKILL"; then
    pass "review-code SKILL.md: cold-read mode fetches PR metadata without comments,reviews"
else
    fail "review-code SKILL.md: no cold-read metadata query without comments,reviews ($RC_SKILL)"
fi

echo ""
echo "test_review_code_convergence: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
