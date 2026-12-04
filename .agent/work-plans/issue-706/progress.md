---
issue: 706
---

# Issue #706 — The first nightly run was stopped by an unexplained TERM after 14 minutes

## Issue Review
**Status**: complete
**When**: 2026-12-04 18:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Issue**: #706

### Scope Assessment

**Well-scoped?** Yes, with the cause now known. Box 1 ("find what sent the TERM") is answered by the host's two runs and the #694 code review: `signal_runner_lines` (`.agent/scripts/tests/test_background_checks.sh`, around line 1568, used by the curl stub near line 1545 and the card stub near line 1598) sends TERM to the farthest ancestor whose argv is `bash */.agent/scripts/background_checks.sh run`. Inside the real nightly run, `test_background_checks.sh` is a descendant of the real runner (`.../agent_workspace/.agent/scripts/background_checks.sh run`), so the farthest match is the real runner, not the sandbox's. That fits both runs stopping at about 280 s, just as the nested suite started. Box 2 (done_not_closed fails on a main-checkout change during the run) stays in scope; the "changed during check <repo>" backstop is in `background_checks.sh` around line 736 and fails the whole check on any difference between the two snapshots.
**Right repo?** Yes. Workspace scripts, tests and checks.
**Serves**: A safeguard has to earn its cost (a nightly check that kills itself and fails on every merge does not earn it); Quality of the work — `docs/design.md#background-checks`
**Design picture?** No change. The design says the checks are read-only and report; the fix makes the tests honour that. If box 2 is fixed by re-snapshot-and-retry, the Background checks section should say so in one line; a result naming the repo only needs no design edit.
**Dependencies**: Follows #694 (its review found the cause). The nightly run now runs every suite inside the real runner, so any further test that can reach an outer runner shows up only there.

I searched every other path that could signal an outer process (`kill`, `pkill`, `pgrep`, `killall`, `setsid`, `/proc` walks) in `.agent/scripts/tests/*.sh`, `.agent/scripts/*.sh` and `.agent/background_checks/test_suite`:

- Only the two stubs above walk ancestors. Nothing else in the tests matches on command lines.
- `test_background_checks.sh` line 526 (`kill -KILL "$PPID"` in a `mv` stub): PPID is the direct caller of `mv`, which is the sandbox runner (the stub is only on the sandbox PATH). Safe.
- `test_background_checks.sh` lines 921, 1241, 1648 (`kill "$pid"`, `kill "-$sig" "$RUNNER_PID"`): pids of processes the test started itself. Safe.
- `test_test_suite_check.sh` line 790 (`kill -TERM -- "-$PID"`): `PID` is a `setsid` leader the test started, so the group is its own. Safe. Its `marked` helper only reads `/proc/*/environ` and the check's own reaper (`.agent/background_checks/test_suite`, `marked_pids`) matches a per-run `TEST_SUITE_RUN_MARK` value, so it cannot reach another run's processes, including the real nightly one. Safe as long as the mark stays unique per run (worth one assertion).
- `background_checks.sh` group kills use `-$CHILD_PID`, the runner's own timeout child. Safe.
- `_agy_review.sh` / `_cli_review.sh` signal their own `setsid` group and PID. Safe.

So the defect is confined to `signal_runner_lines`, plus the same loop written out inline in the curl stub.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Fix completely, with a test | Action needed | Fix `signal_runner_lines` and the inline curl-stub copy to match the sandbox's own runner path exactly (argv[1] equal to `$d/ws/.agent/scripts/background_checks.sh`, argv[2] `run`), not a pattern. Add a regression test that runs the stub with a decoy outer process whose argv is `bash <other>/.agent/scripts/background_checks.sh run` above the sandbox runner and asserts the decoy is not signalled (it is how the real nightly differs from a bare test run; without it the suite passes the same way before and after the fix). |
| Reproduce before claiming | Action needed | Verify the fix by running the nightly service by hand once the change is on main (or the suite under a decoy runner locally), and report the result; two earlier runs stopped at 13m47s and 13m53s. |
| A safeguard has to earn its cost | Action needed | Box 2: the check should not fail the whole nightly on a merge. Name the repo that changed in the result and say a re-run clears it, or re-snapshot and retry once; pick one and test it. Retrying needs a bound so the second snapshot still fits the deadline reserve. |
| Only what's needed | Watch | Do not add a general "never signal outside the sandbox" layer; matching the sandbox's own path closes this hole. One assertion that the test-suite check's mark is unique per run covers the other candidate. |
| Keep one current design | Watch | If retry-once is chosen, update the one line in `docs/design.md#background-checks` that describes the backstop. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 (progress.md entries) | Yes | This review is the Issue Review entry. |
| ADR-0017 (design document is the current picture) | Maybe | Only if the backstop's behaviour changes (retry once). |
| ADR-0005 (layered enforcement) | No | A bug in a test stub, not a new rule. |

### Consequences

- Any test that walks ancestors or signals by pattern must name the sandbox's own pid or exact path; add the rule as a comment above `signal_runner_lines`.
- `.agent/knowledge/background_checks.md` should mention the result wording for a changed repo, if box 2 changes it.
- Both stubs must be fixed together; leaving the inline curl copy would keep the hole.

### Recommendations

- Replace the "farthest ancestor with matching argv shape" rule in both stubs with an exact match on the sandbox runner's path (pass `$d/ws/.agent/scripts/background_checks.sh` into the stub), and stop at the first match, not the farthest.
- Add the decoy-outer-runner regression test described above, and run `test_background_checks.sh` once from inside a real `background_checks.sh run` (or a copy of the real argv shape) to show it no longer signals the outer runner.
- For `done_not_closed`, report which repo changed and that a re-run clears it; choose retry-once only if it fits the deadline reserve, and test the chosen behaviour with a main-checkout change mid-run.
- After merge, run the installed service by hand once and report whether it completes; keep #706 open until it does.

### Actions
- [ ] Fix `signal_runner_lines` and the inline curl-stub copy to match the sandbox's own runner path exactly (argv[1] equal to `$d/ws/.agent/scripts/background_checks.sh`, argv[2] `run`), not a pattern. Add a regression test with a decoy outer runner above the sandbox runner, asserting the decoy is not signalled.
- [ ] Verify the fix by running the nightly service by hand once the change is on main (or the suite under a decoy runner locally), and report the result.
- [ ] Box 2: name the repo that changed in the result and say a re-run clears it, or re-snapshot and retry once within the deadline reserve; pick one and test it.
- [ ] Replace the "farthest ancestor with matching argv shape" rule in both stubs with an exact match on the sandbox runner's path, and stop at the first match.
- [ ] Add the decoy-outer-runner regression test described above, and run `test_background_checks.sh` once from inside a real `background_checks.sh run` (or a copy of the real argv shape).
- [ ] For `done_not_closed`, report which repo changed and that a re-run clears it; choose retry-once only if it fits the deadline reserve, and test the chosen behaviour with a main-checkout change mid-run.
- [ ] After merge, run the installed service by hand once and report whether it completes; keep #706 open until it does.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (mechanism; listed for the owner's veto)
**After**: issue-actions
**Decision**: proceed

The review's Actions are accepted. Box 2 decision: the backstop's failure names the changed repo and says a re-run clears it (no retry): simpler, and at 02:30 a change during the run is rare. The verification run by hand after merge is the host's, with the owner's yes for touching the real service.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 18:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-706/plan.md` at `b595a2cc`

Both signalling stubs in test_background_checks.sh match the sandbox runner's exact path (one helper, the inline curl copy removed; farthest match kept, since the runner's subshell has the same argv), with a decoy-outer-runner regression test; a mark-uniqueness and other-mark-survives test in test_test_suite_check.sh; the backstop reason says a re-run clears it when another process made the change, with its tests, the design bullet, knowledge and script reference. Overlap with #694's branch named in the plan (expected conflict: the design.md Change log row). No draft PR: the host owns every push.
