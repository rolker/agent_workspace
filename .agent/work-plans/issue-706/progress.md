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

## Plan Review
**Status**: complete
**When**: 2026-12-04 18:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #706 — The first nightly run was stopped by an unexplained TERM after 14 minutes
**Plan**: `.agent/work-plans/issue-706/plan.md` at `b595a2cc`
**Branch**: `feature/issue-706`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Five files plus two tests; one PR. |
| Issue alignment | Good | Box 1 (exact-path match in both stubs, one helper, decoy test), box 2 (reason names the repo and says a re-run clears it, per the Checkpoint, tested with a change mid-run), mark-uniqueness assertion, decoy-runner run of the suite. Serves: "A safeguard has to earn its cost, and Quality of the work (`README.md#workspace-goals`) — `docs/design.md#background-checks`", checked. |
| File targeting | Good | All exact-string reason assertions found (test_background_checks.sh 613-615, 763, 778, 780, 872, 1306, 1367, 1387); no other script parses the reason (grep of `.agent` and `docs`). |
| Consequences | Good | Design bullet (docs/design.md 1196), knowledge line 121, script_reference line 33 all listed. |
| Principle alignment | Good | Fix with a test that fails on the old code; no general signal guard; design picture named. |
| ADR compliance | Good | ADR-0013, ADR-0017 handled. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment]** Keeping the farthest match is right, and the plan says why. Checked: the runner is started as `"$d/ws/.agent/scripts/background_checks.sh" run` through `#!/usr/bin/env bash` (`bg`, test_background_checks.sh 168), so argv is exactly `bash <that path> run`, and the runner does not re-exec itself. Sandbox paths are unique per `mktemp -d`, so with argv[1] compared by string equality, the farthest match can only be the sandbox's own runner. The stub can no longer reach any process outside its own sandbox. The review's "first match" would hit the `$(...)` subshell, as the plan says.
2. **[Consequences]** The overlap section is wrong about #694's branch (origin/feature/issue-694, fetched). That branch rewrites `.agent/background_checks/test_suite` (407 lines changed; mark creation moves to about line 617) and also edits `.agent/knowledge/background_checks.md` (hunks at 31, 38 and 382 onward) and `.agent/knowledge/script_reference.md` line 28. So it edits five of this plan's files, not three, and it does touch `test_suite`. The knowledge and script-reference edits are at other lines, so no conflict is expected there. But if the mark test in step 3 fails and `test_suite` needs a fix, that fix will conflict with #694 and should be made against #694's version. Correct the section in the PR description.
3. **[Issue alignment]** The decoy in step 2 has to be started so its argv is exactly `bash <d>/outer/.agent/scripts/background_checks.sh run`: through a bash shebang, with `run` as its only argument. It also cannot call the test's `bg` function, so it repeats `bg`'s `cd` and environment inline. If its argv has any other shape, the old pattern does not match it and the test passes on the old stub. The plan's check that the test fails on the old stub catches this; keep that check.
4. **[Principle alignment]** (minor) When `snapshot_diff` lists several repos (`alpha, beta`), "if another process changed it" should read "them" or "a repo". The reason is capped at REASON_MAX=2000 characters, so the new suffix fits in normal cases.

### Summary

The plan is ready. The exact-path, farthest-match rule closes the hole, and the decoy test is designed to fail on the old stub. The one factual error is in the plan's #694 overlap note (Finding 2). It does not change the approach, but the PR description should correct it.

### Recommended Actions

- [ ] Correct the #694 overlap note in the PR description: #694 also changes `test_suite`, the knowledge file and the script reference; any `test_suite` fix goes on top of #694's version.
- [ ] Start the decoy with exactly the `bash <path> run` argv, and record in the hand-back that the decoy test failed on the old stub.
- [ ] Word the box 2 suffix so it reads correctly when several repos are listed.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review: 0 must-fix; its three suggestions go to implement as directions)
**After**: plan
**Decision**: proceed

Directions: start the decoy with exactly  (repeating the bg helper's directory and environment); fix the plural wording when several repos changed; the overlap note is corrected in the PR description (#694 also rewrites test_suite and both knowledge files; if the mark test needs a test_suite fix, say so and leave it for after #694).

## Implementation
**Status**: complete
**When**: 2026-12-04 18:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Commits**: `8aa10aa4`, `0dc3b427`, `db7a0987`

- `8aa10aa4`: `signal_runner_lines "$d"` now writes the sandbox's runner path into the stub (`printf %q`) and matches `argv[1]` against it exactly (`argv[2]` `run`), keeping the farthest match; the inline curl-stub copy calls the helper; a comment above it states the rule (a test signals only what it started, by pid or its sandbox's exact path). New `test_signal_stub_spares_an_outer_runner`: the decoy at `$d/outer/.agent/scripts/background_checks.sh` is started with exactly `bash <d>/outer/.agent/scripts/background_checks.sh run`, `cd`s to `$d/ws` and sets `BG_CHECKS_DIR`, `ROS_ROOT_DIR` and `PATH` as `bg` does, and traps TERM to a marker. Run against the old stub before the fix: 1 passed, 3 failed (sandbox runner exit 0 not 143; reason "model server not answering" not "run interrupted"; the decoy was signalled). After the fix: 4 of 4.
- `0dc3b427`: `test_reap_spares_another_runs_mark` in `test_test_suite_check.sh`: two runs record two different non-empty `TEST_SUITE_RUN_MARK`s, and a `setsid env TEST_SUITE_RUN_MARK=4242.9 sleep 300` survives a run with a stale `run.mark` of `4242.1`. It passed with no change to `.agent/background_checks/test_suite`, so nothing to leave for #694.
- `db7a0987`: the reason is `changed during check <repos>; if another process (a pull, a merge) made the change, a re-run clears it`: "made the change" reads the same for one repo or a comma-separated list (`snapshot_diff` joins with ", "). Ten exact-string assertions use a `RERUN` tail; new `test_backstop_other_process_commit` commits in alpha from outside during a clean check (failed, naming alpha) and then re-runs (ran). Design bullet, Change log row (1562 lines), knowledge note and script reference updated.

Tests: `test_background_checks.sh` 281 passed, 0 failed (2m10s); `test_test_suite_check.sh` 223 passed, 0 failed (34s). Also the whole `test_background_checks.sh` was run as a child of a decoy outer runner started as `bash <scratchpad>/decoy/.agent/scripts/background_checks.sh run`, with a TERM trap: suite exit 0, 281 passed, decoy never signalled (129s).

Not done here (the host's): the PR description must correct the plan's #694 overlap note (#694 also rewrites `test_suite` and edits both knowledge files); the hand run of the installed service after merge. No push.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-706 at `0946c7e5`
**Base**: main
**Depth**: Standard (reason: test and runner changes plus docs/design.md; about 200 lines outside the work plan)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Checked: the decoy test fails on the old glob stub (3 of 4 assertions fail; the decoy gets the TERM) and passes on the new one. test_background_checks.sh 281 passed, test_test_suite_check.sh 223 passed. shellcheck clean. Cross-model: gemini and codex completed. Gemini's design.md line-count finding is a false positive (wc -l gives 1562). The plan's wording differs slightly from the shipped reason; code, tests and docs agree, so the shipped wording is accepted.

### Findings
- [x] (must-fix) test_reap_spares_another_runs_mark uses fixed marks: `marked 4242.9` can pick up and KILL another concurrent suite run's process, and the stale run.mark 4242.1 makes the check reap test_leftover_of_a_killed_run_reaped's 4242.1 worker in a concurrent run. Use per-run marks (from $$), take the pid from $!, and drop it from $d/pids once killed (Claude adversarial, codex, gemini) — `.agent/scripts/tests/test_test_suite_check.sh:266-274`
- [x] (suggestion) The older fixed marks 4242.1 (test_leftover_of_a_killed_run_reaped) and 9999.42 (test_marked_finds_a_leftover) collide the same way across concurrent runs; make them per-run too — `.agent/scripts/tests/test_test_suite_check.sh:240,899-902`
- [x] (suggestion) test_backstop_other_process_commit: fail loudly if `$marker.started` never appears or the commit fails, instead of falling through (codex, gemini) — `.agent/scripts/tests/test_background_checks.sh:758-761`

## Implementation
**Status**: complete
**When**: 2026-12-04 18:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-706 at `2752fb73`
**Addressed**: Local Review (Pre-Push) at `0946c7e5` (2026-12-04 18:21 -05:00)
**Commits**: `6276417d`, `e0c4826f`, `2752fb73`

### Actions
- [x] (must-fix) test_reap_spares_another_runs_mark: marks built from `$$` (`$$.9` the other run's, `$$.11` the stale run.mark), the pid taken from `$!` (and checked to be the one `marked` finds), then killed, waited for and dropped from `$d/pids` — `.agent/scripts/tests/test_test_suite_check.sh` (`6276417d`)
- [x] (suggestion) The older fixed marks: `test_marked_finds_a_leftover` uses `$$.42`, `test_leftover_of_a_killed_run_reaped` uses `$$.1`, its reaped process waited for and dropped from the pid file; no fixed `4242`/`9999` mark is left in the suite — `.agent/scripts/tests/test_test_suite_check.sh` (`e0c4826f`)
- [x] (suggestion) test_backstop_other_process_commit asserts "the check started" (and returns when it did not) and "the other process's commit landed" — `.agent/scripts/tests/test_background_checks.sh` (`2752fb73`)

### Tests
- Two copies of `test_test_suite_check.sh` started together: copy A `=== Results: 224 passed, 0 failed ===`, copy B `=== Results: 224 passed, 0 failed ===`, both exit 0. In each, "the other mark's process is alive", "the old marked process is gone", "the marked process is found" and "gone once killed" passed, so neither copy found, reaped or killed the other's marked processes.
- `test_background_checks.sh`: `=== Results: 283 passed, 0 failed ===`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-706 at `5dd001b8`
**Base**: main
**Depth**: Standard (reason: whole-diff classification, unchanged from round 1)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 1), not rising; fix and ship rather than another full round

Round-1 findings: all three fixed. Marks are built from $$ and the pid comes from $! in test_reap_spares_another_runs_mark (6276417d), the older fixed marks are per-run (e0c4826f), and the backstop test's handshake and commit fail loudly (2752fb73). Checked: test_test_suite_check.sh 224 passed; test_background_checks.sh test_backstop, test_backstop_other_process_commit and test_signal_stub_spares_an_outer_runner 12 passed; shellcheck clean. Cross-model: gemini and codex completed. Dropped: gemini's design.md line count (false positive again, wc -l is 1562), parsing /proc/<pid>/stat when an ancestor's name contains a space (harmless, because the runner is found before any such ancestor), and the plan's wording drift (accepted in round 1).

### Findings
- [x] (must-fix) test_leftover_of_a_killed_run_reaped sends KILL to $pid after the check's reaper has already killed it. Bash collects a finished background child without waiting, so the pid may already belong to another process. Drop the kill; keep the wait and the `: > "$d/pids"` (Claude adversarial, gemini) — `.agent/scripts/tests/test_test_suite_check.sh:921`
- [x] (suggestion) The exit cleanup sends KILL to every pid in the fixtures' pid files, minutes after the check reaped them, so a reused pid can be hit (older code). Before killing, check that the pid still carries a TEST_SUITE_RUN_MARK, or clear each pid file at the end of its test — `.agent/scripts/tests/test_test_suite_check.sh:76-82`
- [x] (suggestion) Make the reap tests prove what they claim. In test_reap_spares_another_runs_mark, start a worker carrying $stale and assert it is reaped while $other survives (codex). In test_leftover_of_a_killed_run_reaped, assert that `marked "$mark"` finds $pid before run_check and is empty after — `.agent/scripts/tests/test_test_suite_check.sh:271-283,909-916`

## Implementation
**Status**: complete
**When**: 2026-12-04 18:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-706 at `c627a04d`
**Addressed**: Local Review (Pre-Push) at `5dd001b8` (2026-12-04 18:31 -05:00)
**Commits**: `c10033b1`, `3dc818e6`, `c627a04d`

### Actions
- [x] (must-fix) test_leftover_of_a_killed_run_reaped no longer sends KILL to the pid the check reaped; the wait and the cleared pid file stay — `.agent/scripts/tests/test_test_suite_check.sh` (`c10033b1`)
- [x] (suggestion) New `end_pidfiles`, run after every test (in the test loop) and at exit: it signals a pid only while `/proc/<pid>/environ` still holds a `TEST_SUITE_RUN_MARK`, then clears the file. The fake server now starts with `TEST_SUITE_RUN_MARK=$$.server` so it is still stopped — `.agent/scripts/tests/test_test_suite_check.sh` (`3dc818e6`)
- [x] (suggestion) test_reap_spares_another_runs_mark starts a worker carrying the stale mark and asserts it is reaped while the other run's process is still found by its mark; test_leftover_of_a_killed_run_reaped asserts the leftover carries the killed run's mark before the run and nothing carries it after — `.agent/scripts/tests/test_test_suite_check.sh` (`c627a04d`)

### Tests
- Two copies of `test_test_suite_check.sh` started together: A `=== Results: 228 passed, 0 failed ===`, B `=== Results: 228 passed, 0 failed ===`, both exit 0. In each, the four reap assertions passed: the other mark's process is alive, the stale mark's leftover is reaped, the leftover carries the killed run's mark, and nothing carries it afterwards. No `sleep` or `python3` processes were added: `sleep` 3 before and 3 after, `python3` 2 before and 1 after.
- `test_background_checks.sh`, whole: `=== Results: 283 passed, 0 failed ===`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-706 at `30e22736`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 1 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — round 3: 1 mechanical must-fix (prev 1), not rising; fix and ship rather than another full round

Cross-model: skipped (round-3 convergence check, per handoff). Round-2 findings: the kill after the reap is gone (c10033b1). The reap tests now show the stale-mark leftover reaped, the other run's process surviving, and the mark present before the run and absent after (c627a04d). The exit cleanup became end_pidfiles, run after each test, and it clears the files (3dc818e6), but see the must-fix. Checked: test_test_suite_check.sh 228 passed, 0 failed; no process carrying a TEST_SUITE_RUN_MARK was left after the run (0 before, 0 after); shellcheck clean.

### Findings
- [x] (must-fix) end_pidfiles sends KILL to any pid whose environment has some TEST_SUITE_RUN_MARK, not a mark of this run. The real nightly test_suite check gives TEST_SUITE_RUN_MARK to every process it starts, and so does a copy of this suite running at the same time. A pid reused by one of those processes passes the guard and is killed, which is the failure class of #706. Signal a pid only when it carries this run's own mark, exactly: the test's own marks start with "$$."; for processes the check started, the stubs at lines 188-196 and 451 could write "pid mark" and end_pidfiles could match that mark with grep -zxF — `.agent/scripts/tests/test_test_suite_check.sh:82-91`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one small, well-defined must-fix of the same kind as the issue itself; first host answer at rounds)
**After**: rounds
**Decision**: address

The fix: end_pidfiles kills a pid only when its environment carries this run's own mark exactly (the stubs write "pid mark" pairs to the pid files; the test's marks start with "$$."). After it, one narrow check of that diff, then publish.

## Implementation
**Status**: complete
**When**: 2026-12-04 18:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-706 at `86505784`
**Addressed**: Local Review (Pre-Push) at `30e22736` (2026-12-04 18:39 -05:00)
**Commits**: `86505784`

### Actions
- [x] (must-fix) Each pid-file line is now `<pid> <mark>`. The stub's `stubborn` and `hang` workers record the check's run mark, the fake server records `$$.server`, and the tests record their own `$$.` marks. `end_pidfiles` signals a pid only while `/proc/<pid>/environ` holds exactly that mark (`grep -zxF`), and `no_leftovers` reads the first field. New `test_end_pidfiles_matches_the_recorded_mark`: a process carrying `$$.foreign` with `$$.recorded` written for its pid is left alive, one carrying its recorded mark is stopped, and the pid file is cleared — `.agent/scripts/tests/test_test_suite_check.sh` (`86505784`)

### Tests
- Two copies of `test_test_suite_check.sh` started together: A `=== Results: 231 passed, 0 failed ===`, B `=== Results: 231 passed, 0 failed ===`, both exit 0. In each copy, the five mark assertions passed: the different mark left alive, the recorded mark stopped, the other mark's process alive, the stale leftover reaped, and nothing carrying the mark afterwards.
- `test_background_checks.sh`, whole: `=== Results: 283 passed, 0 failed ===`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-706 at `75f45b18`
**Base**: main
**Depth**: Standard (reason: round 4 convergence check per handoff)
**Must-fix**: 1 | **Suggestions**: 1
**Round**: 4 | **Ship**: recommended — round 4: 1 mechanical must-fix (prev 1), not rising; fix and ship rather than another full round

Cross-model: skipped (round-4 convergence check, per handoff). The round-3 must-fix is fixed (86505784). end_pidfiles reads `<pid> <mark>` and kills only when /proc/<pid>/environ holds exactly TEST_SUITE_RUN_MARK=<mark> (grep -zxF). Every pid-file writer in test_test_suite_check.sh writes a mark: the stub at lines 191-199, and lines 292, 478 and 959. A one-field line leaves the mark empty and is skipped. The other kills in that suite (lines 263, 303, 328, 515, 701, 825, 856, 874) all target a child the test started and has just seen alive. Checked: test_test_suite_check.sh 231 passed, 0 failed; shellcheck clean.

### Findings
- [x] (must-fix) Older code, outside the fix diff, in another of the branch's suites: test_background_checks.sh still signals pids that may have been reused. Lines 1353, 1378 and 1688 kill a pid read from a file right after asserting that it is gone, so when the assertion passes the kill can only reach a reused pid. The exit cleanup at line 67 signals the holder that line 486 already stopped and collected. stop_leftover at line 1251 checks only that the pid runs `sleep`. Drop the three kills after "gone", drop the holder from BG_PIDS once stopped, and match stop_leftover's process exactly (for example by a marker in its environment) — `.agent/scripts/tests/test_background_checks.sh:67,486,1251,1353,1378,1688`
- [x] (suggestion) test_end_pidfiles_matches_the_recorded_mark covers a mismatched mark but not an old one-field line. Add a `<pid>` line for a live marked process and assert it survives — `.agent/scripts/tests/test_test_suite_check.sh:308-330`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second host answer at rounds; small, clear must-fix in the issue's own subject; the next rounds answer is the owner's)
**After**: rounds
**Decision**: address

Fix the older kills in test_background_checks.sh that can reach a reused pid (lines 1353, 1378, 1688; the exit cleanup after line 486; stop_leftover at 1251), plus a one-field-line test. A fresh implementer, since the first used its three resumes.

## Implementation
**Status**: complete
**When**: 2026-12-04 18:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-706 at `b91f3986`
**Addressed**: Local Review (Pre-Push) at `75f45b18` (2026-12-04 18:44 -05:00)
**Commits**: 2bc53164, b91f3986

### Actions
- [x] (must-fix) test_background_checks.sh: dropped the three kills of a pid just asserted gone; the lock holder leaves BG_PIDS (new forget_bg_pid) once stopped and collected, so the exit cleanup never signals it; stop_leftover signals only a pid whose /proc environ holds exactly BG_TEST_LEFTOVER=<sandbox dir>, which the two fixtures now set on their leftover sleep — `.agent/scripts/tests/test_background_checks.sh:67,494,1259,1278,1708`
- [x] (suggestion) test_end_pidfiles_matches_the_recorded_mark adds a live marked process on an old one-field `<pid>` line and asserts it survives — `.agent/scripts/tests/test_test_suite_check.sh:308-338`

Sweep of test_background_checks.sh: every other kill targets a process the test started and has not yet waited for (runner pids, fake model servers), the runner its stub is a child of, or the runner found by exact argv (signal_runner_lines); none reaches a collected pid.

### Checks
- test_background_checks.sh (whole): 283 passed, 0 failed
- test_test_suite_check.sh, two copies at once: 232 passed, 0 failed each
- shellcheck -S warning on both suites: clean

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-706 at `28884d04`
**Base**: main
**Depth**: Standard (reason: round 5 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 5 | **Ship**: recommended — no must-fix findings

Cross-model: skipped (round-5 convergence check, per handoff). Scope: the round-4 entry's findings (6c39d5df) and the fix diff 2bc53164, b91f3986. Both are fixed. The three kills after "gone" are dropped; the lock holder leaves BG_PIDS through forget_bg_pid once waited, so the exit cleanup cannot signal a reused pid; stop_leftover signals only a pid whose /proc environ holds exactly BG_TEST_LEFTOVER=<mktemp sandbox dir>, which only the two fixtures' leftover sleeps carry (set by `env`, which execs sleep on the recorded pid); a pid of another user, a reused pid or the real nightly runner fails the match. The one-field-line test proves survival: a mutant end_pidfiles that kills a markless line fails "a one-field line: left alive". Checked: test_background_checks.sh on the five touched tests 34 passed, 0 failed; test_test_suite_check.sh 232 passed, 0 failed; shellcheck -S warning on both suites clean.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (pre-push review approved, 0 open findings)
**After**: publish
**Decision**: publish

## Integrated Review
**Status**: complete
**When**: 2026-12-04 18:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #707 at `bbd8390`
**Sources**: 1 (Local Review (Pre-Push) @ `28884d04`, round 5, approved with 0 findings; covers `bbd8390` only through progress-only commits, but the sources helper retained no open findings from it). No GitHub reviews, inline comments or conversation comments on the PR; no Copilot review was requested. The cold read has not run yet (`review_progress.sh cold-read --pr 707` says `cold_read=no`); it is the host's step 9a, after this triage.
**Cross-source confirmations**: 0
**CI**: none

No check-run is reported on the head (`gh pr checks 707`: none; fetch_pr_reviews.sh printed no check-run warning). The local timeline's five pre-push rounds closed every finding; the last, round 5 at `28884d04`, approved with none open. The commits since (`f11d13d7`, `bbd83903`) touch only the issue's progress.md.

### Findings
- [ ] No open findings.

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-04 18:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #707 at `8c6c81cb`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

### Findings
- [ ] (suggestion) The environ mark check and the kill are two steps, so a pid reused in between could still be signalled. The window is tiny and bash has no pidfd (Codex rated this must-fix; the lead downgraded it) — `.agent/scripts/tests/test_test_suite_check.sh:435`, `.agent/scripts/tests/test_background_checks.sh:187`
- [ ] (suggestion) test_lock_held kills the holder by bare pid (pre-existing). If `bg run` stalls past the holder's 30 s sleep, the pid could be reused before the kill (Codex rated this must-fix; the lead downgraded it) — `.agent/scripts/tests/test_background_checks.sh:493`
- [ ] (suggestion) If the stale-run reap regresses, `wait` blocks about 300 s on the surviving sleep. Run end_pidfiles before collecting — `.agent/scripts/tests/test_test_suite_check.sh:522`, `.agent/scripts/tests/test_test_suite_check.sh:613`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 18:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #707 at `9059869`
**Sources**: 2 (the cold read, a Local Review by Codex @ `8c6c81cb`, covering `9059869` via bookkeeping, approved with 0 must-fix and 3 suggestions; the prior Integrated Review @ `bbd8390`, covering via bookkeeping). The PR has no GitHub reviews or comments, and no Copilot review was requested.
**Cross-source confirmations**: 0
**CI**: none

The cold read's line numbers are off. I read the code at the head and give the real places below. The open `- [ ] No open findings.` line in the earlier Integrated Review was a placeholder, not a finding. This entry closes it. Two suggestions are fixed before the merge. Both are a few lines and follow patterns already in these suites. The third is dismissed with its reason.

### Findings
- [x] (suggestion, Local Review @ `8c6c81cb` (cold read, codex); fix before merge) If a reap regresses, a test fails its assertion and then hangs about 300 s in `wait` on the surviving `sleep 300`. Run `end_pidfiles` before the collecting `wait`. It kills only a pid still holding its recorded mark, then clears the pid files, so the trailing `: > "$d/pids"` goes. The places are test_reap_spares_another_runs_mark at lines 302-305 (`wait "$pid" "$spid"`), test_end_pidfiles_matches_the_recorded_mark at 333-334 (`$kpid` is collected unsignalled if end_pidfiles regresses) and test_leftover_of_a_killed_run_reaped at 974-977 — `.agent/scripts/tests/test_test_suite_check.sh:304,334,976`
- [x] (suggestion, Local Review @ `8c6c81cb` (cold read, codex); fix before merge) test_lock_held still kills the holder by bare pid. Bash reaps a background child on SIGCHLD without an explicit `wait`. If `bg run` stalls past the holder's 30 s sleep, the holder's pid is freed and can be reused before `kill "$holder"`. Start the holder as `exec env BG_TEST_LEFTOVER="$d" sleep 30` (`env` execs, so fd 8 and the pid stay) and write `$!` to a pid file. Stop it with `stop_leftover <pidfile> "$d"` instead of the bare kill. Keep the `wait` and `forget_bg_pid` — `.agent/scripts/tests/test_background_checks.sh:484-495`

### False positives
- (Local Review @ `8c6c81cb` (cold read, codex), suggestion; Codex rated it must-fix) The environ mark check and the kill are separate steps, so a pid could be reused between them. Dismissed because that cannot happen in the gap. The gap is one `grep` exit followed by the next builtin `kill`, within milliseconds. A wrong process gets the signal only if the marked process exits in that gap and the kernel then hands the same pid to a new process. The allocator moves upward through pid_max (4194304 on this machine) before it reuses a number, so that would take about four million forks within those milliseconds. Bash has no pidfd to close the gap fully. A pidfd helper would add a dependency to guard against something that cannot happen here. — `.agent/scripts/tests/test_test_suite_check.sh:91-92`, `.agent/scripts/tests/test_background_checks.sh:1264-1265`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two small fixes triage put before the merge)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-04 18:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #707 at `d7dda42f`
**Addressed**: Integrated Review at `9059869` (2026-12-04 18:56 -05:00)
**Commits**: a60b6282, d7dda42f

### Actions
- [x] (suggestion) end_pidfiles runs before the collecting wait in test_reap_spares_another_runs_mark, test_end_pidfiles_matches_the_recorded_mark (all three pids re-recorded under their own marks, replacing the bare kill) and test_leftover_of_a_killed_run_reaped; the trailing `: > pids` lines are gone — `.agent/scripts/tests/test_test_suite_check.sh:302,334,980`
- [x] (suggestion) test_lock_held starts the holder as `exec env BG_TEST_LEFTOVER="$d" sleep 30`, writes its pid to holder.pid and stops it with stop_leftover, asserting it was found by its mark ("1"); the wait and forget_bg_pid stay — `.agent/scripts/tests/test_background_checks.sh:484-500`

### Checks
- test_background_checks.sh (whole): 284 passed, 0 failed
- test_test_suite_check.sh: 232 passed, 0 failed
- shellcheck -S warning on both suites: clean

## Local Review
**Status**: complete
**When**: 2026-12-04 19:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #707 at `dd033046`
**Depth**: Standard (reason: narrow re-review of the post-triage fix diff a60b6282, d7dda42f, per handoff)
**Must-fix**: 1 | **Suggestions**: 0

Cross-model: skipped (the cold read has run, per handoff). Both fixes hold. a60b6282: each changed test records every pid with its mark in a registered pid file before end_pidfiles, so the stop is by exact mark and runs before the wait; a reaped or reused pid cannot carry the mark. d7dda42f: the holder becomes sleep via exec env on the same pid, keeps fd 8, carries BG_TEST_LEFTOVER=<sandbox>, and stop_leftover finds and stops it (asserted "1"). The implementer's gap is real: bash reaps an exited background child on SIGCHLD without a wait (checked: `sleep 0.2 &`, then /proc/<pid> is gone before `wait`), so its job-table record keeps only the status, and the kernel can hand the pid to another process. cleanup still kills BG_PIDS by bare pid: the lock holder if the test exits before forget_bg_pid (set -e abort or a signal, past its 30 s sleep), and the two fake model servers if one died early. Checked: test_background_checks.sh test_lock_held 5 passed, 0 failed; test_test_suite_check.sh 232 passed, 0 failed; shellcheck -S warning on both clean.

### Findings
- [x] (must-fix) cleanup signals BG_PIDS by bare pid, which can reach a reused pid after bash has reaped an exited child. Record each entry with its mark (pid and mark, as end_pidfiles does), start the fake model servers under env BG_TEST_LEFTOVER=<their dir>, and have cleanup kill only on an exact grep -qzxF match of /proc/<pid>/environ — `.agent/scripts/tests/test_background_checks.sh:71-74,205,222,488`

## Implementation
**Status**: complete
**When**: 2026-12-04 19:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #707 at `c8975735`
**Addressed**: Local Review at `dd033046` (2026-12-04 19:01 -05:00)
**Commits**: c8975735

### Actions
- [x] (must-fix) BG_PIDS entries are "<pid> <mark>"; the exit cleanup (stop_bg_pids) kills only when /proc/<pid>/environ holds exactly BG_TEST_LEFTOVER=<mark> (new has_mark, also used by stop_leftover); the fake model servers start under env BG_TEST_LEFTOVER=<their dir>, the lock holder is recorded with its mark. Beyond the cited lines: the runners the suite signals (test_work_dirs_cleaned, start_runner) now carry BG_TEST_LEFTOVER=<dir>/runner and are signalled only while they do (signal_runner). New test test_exit_cleanup_matches_the_mark: an entry whose process carries another mark survives the cleanup, the one carrying its own is stopped — `.agent/scripts/tests/test_background_checks.sh:62-95,242,509,525-547,1010,1294-1305`

Remaining kills in the suite that use no mark: the mv stub's kill of $PPID (the runner that is synchronously waiting on that mv), a check's kill of its own $$, and signal_runner_lines (exact argv match, earlier round).

### Checks
- test_background_checks.sh (whole): 286 passed, 0 failed
- test_test_suite_check.sh: 232 passed, 0 failed
- shellcheck -S warning: clean; after a run of test_one_root_many_outcomes (fake model server), no process with a BG_TEST_LEFTOVER mark was left

## Local Review
**Status**: complete
**When**: 2026-12-04 19:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #707 at `37e56c01`
**Depth**: Standard (reason: narrow re-review of fix diff c8975735, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Cross-model: skipped (the cold read has run, per handoff). The b7e9ac40 must-fix is fixed: every BG_PIDS entry is "<pid> <mark>", and stop_bg_pids, signal_runner, stop_leftover and the test_work_dirs_cleaned TERM all go through has_mark, an exact grep -qzxF of BG_TEST_LEFTOVER=<mark> in /proc/<pid>/environ. The fake servers, the lock holder and both runner starts set the mark on the recorded pid (env or an exec'd assignment). test_exit_cleanup_matches_the_mark asserts a wrong-mark process survives only after the own-mark one is seen stopped. The three unmarked kills reach only processes the test started. The fake mv's $PPID is the sandbox runner (or its subshell), alive while it waits for mv, and the stub is only on the PATH of that one bg run. The check's own $$ is itself. signal_runner_lines walks only live ancestors of the stub and kills the farthest one whose argv is exactly bash <this sandbox's mktemp path> run, which the real nightly runner and a parallel run do not match. Checked: test_background_checks.sh 286 passed, 0 failed; afterwards no process carried BG_TEST_LEFTOVER; shellcheck -S warning clean.

### Findings
- [ ] (suggestion) test_exit_cleanup_matches_the_mark replaces BG_PIDS wholesale while it runs, so an interrupt in that window drops the fake model server that test_model_and_card started from the exit cleanup, and the server keeps running. Pass the test's entries to stop_bg_pids without overwriting the saved entries (for example, append and then restore) — `.agent/scripts/tests/test_background_checks.sh:529-546`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 19:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #707 at `9adcfe6`
**Sources**: 1 (the PR-mode re-review, a Local Review @ `37e56c01` that covers `9adcfe6` via bookkeeping and approved with 0 must-fix and 1 suggestion). The earlier entries are closed below. The PR has no GitHub reviews or comments, and no Copilot review was requested.
**Cross-source confirmations**: 0
**CI**: none

The earlier boxes are closed by the fixes. This triage decides them; the older entries are left as written.
- Integrated Review @ `9059869` (74a7898a), the 300 s `wait`: fixed in a60b6282. `end_pidfiles` runs before each collecting `wait`; the re-review at `dd033046` confirmed it.
- Integrated Review @ `9059869`, test_lock_held's bare-pid kill: fixed in d7dda42f. The holder is stopped by its mark through `stop_leftover`; confirmed at `dd033046`.
- Integrated Review @ `bbd8390`, the "No open findings." placeholder: closed in the `9059869` entry, and is not a finding.
- The cold read @ `8c6c81cb`: two suggestions are the two fixes above. The third, the check-then-kill gap, was dismissed in the `9059869` entry.
- The Local Review @ `dd033046` must-fix (the exit cleanup kills BG_PIDS by bare pid): fixed in c8975735. BG_PIDS entries are now "<pid> <mark>", and `stop_bg_pids` stops only on an exact `has_mark` match. The re-review at `37e56c01` confirmed it.

The one open suggestion is valid. I recommend fixing it before the merge. It is a two-line change, and what it leaks is a process that never ends. test_model_and_card's fake model server is a Python HTTP server that serves until it is killed. test_exit_cleanup_matches_the_mark (lines 529-546) holds a copy of BG_PIDS in `saved` and runs with only its own two entries in BG_PIDS. An interrupt in that window (Ctrl-C, a TERM, or a `set -e` abort) runs the EXIT cleanup without the server, which then keeps running and holding its port after the suite ends. The cost is never a wrong kill. Holding the window to about a second does not make the leak harmless.

### Findings
- [x] (suggestion, Local Review @ `37e56c01`; fix before merge) Leave BG_PIDS untouched in test_exit_cleanup_matches_the_mark. Give `stop_bg_pids` the entries to check as arguments, defaulting to BG_PIDS (`local entries=("${@}")`, falling back to `"${BG_PIDS[@]-}"` when none are given). Call it as `stop_bg_pids "$pid $d/recorded" "$kpid $d/own"` and then `stop_bg_pids "$pid $d/foreign"`. Drop `saved` and the restore. While the test runs, record its two sleeps in BG_PIDS under their own marks (`BG_PIDS+=("$pid $d/foreign" "$kpid $d/own")`) and `forget_bg_pid` both after the `wait`. An interrupt then stops them too. — `.agent/scripts/tests/test_background_checks.sh:82-90,529-546`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 19:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one two-line fix triage put before the merge)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-04 19:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #707 at `874d98f9`
**Addressed**: Integrated Review at `9adcfe6` (2026-12-04 19:09 -05:00)
**Commits**: 874d98f9

### Actions
- [x] (suggestion) stop_bg_pids takes the "<pid> <mark>" entries to check as arguments, defaulting to BG_PIDS; test_exit_cleanup_matches_the_mark no longer replaces BG_PIDS (saved/restore gone): it adds its two sleeps under their own marks, calls stop_bg_pids with explicit entries, and forgets both after the wait, so an interrupt still stops them and the fake model servers — `.agent/scripts/tests/test_background_checks.sh:84-93,526-547`

### Checks
- test_background_checks.sh (whole): 286 passed, 0 failed
- shellcheck -S warning: clean

## Local Review
**Status**: complete
**When**: 2026-12-04 19:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #707 at `65badb4c`
**Depth**: Standard (reason: narrow re-review of fix diff 874d98f9, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (the cold read has run, per handoff). The 9adcfe6e suggestion is fixed. stop_bg_pids checks the entries it is given and falls back to BG_PIDS when it gets none, so the exit cleanup is unchanged. The test adds its two sleeps to BG_PIDS under their own marks and no longer replaces the array. Interrupt checked live: test_model_and_card was run with this test, and TERM was sent while the own-mark sleep ran. Three marked processes were alive (the fake server and both sleeps). The suite exited 143, and none were left afterwards. forget_bg_pid compares each entry's pid field exactly, so after the wait it drops only the two sleeps' entries. Another entry with the same pid could only belong to a process that already died, and dropping it is harmless. Checked: test_background_checks.sh 286 passed, 0 failed; no process carrying BG_TEST_LEFTOVER left afterwards; shellcheck -S warning clean.

### Findings
- [ ] No issues found. LGTM.

## Implementation
**Status**: complete
**When**: 2026-12-04 19:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Addressed**: semantic clash from merging main (PR #708, issue #694) into feature/issue-706 at `e422c358`
**Commits**: a32a69ca

### Actions
- [x] test_check_grace: its three leftover sleeps start with `env BG_TEST_LEFTOVER='$d'` (the third as `exec env ...` so the recorded pid carries the mark); every `stop_leftover "$d/w.pid"` passes "$d" (one argument aborted the suite under set -u); the bare `kill -TERM "$RUNNER_PID"` is `signal_runner TERM "$d"`. Assertions and timings unchanged — `.agent/scripts/tests/test_background_checks.sh:682-720`
- [x] test_test_suite_check.sh, 694's project fixture: the `hang` and `stubborn` modes record `<pid> ${TEST_SUITE_RUN_MARK-}` in $d/pids (they recorded a bare pid, which end_pidfiles skips, so a failed test leaked them). `detach` still records a bare pid: that process is deliberately started without the mark (the test asserts it), so end_pidfiles never signals it; the script's TERM trap removes it — `.agent/scripts/tests/test_test_suite_check.sh:1047,1055`

### Remaining kills in test_background_checks.sh, each safe
- 92 (stop_bg_pids), 1434 (stop_leftover), 1126, 1420 (signal_runner): signal only after has_mark matches the exact BG_TEST_LEFTOVER mark.
- 603: a stub `mv` KILLs its own parent ($PPID), the sandbox runner that is calling it and so still alive.
- 903: a check KILLs itself ($$).
- 1783 (signal_runner_lines): TERMs only an ancestor whose argv is exactly the sandbox's own background_checks.sh path plus `run`.
- 1535, 1559, 1868: `kill -0` probes, no signal sent.
- test_test_suite_check.sh's 694 `kill -TERM "$PID"` calls signal the test's own background check subshell before it is waited on, so the pid cannot have been reused (same as the 706-era calls there).

### Checks
- test_background_checks.sh (whole): 308 passed, 0 failed
- test_test_suite_check.sh: 421 passed, 0 failed
- shellcheck -S warning (both files): clean

## Local Review
**Status**: complete
**When**: 2026-12-04 19:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #707 at `538b1fec`
**Depth**: Standard (reason: narrow PR-mode re-review of the main merge e422c358 and a32a69ca, per handoff; no cross-model reviewers, the cold read has run)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the merge's docs/design.md resolution and a32a69ca only. The design.md Change log keeps both rows whole (the #694 and #706 rows are byte-identical to their sides, d9d24431 and 6bcb746d; no conflict markers anywhere). Every leftover main's 694 commits added carries a mark and is stopped only through the mark check: test_check_grace's three sleeps start under `env BG_TEST_LEFTOVER='$d'` (env and `exec env` keep the recorded pid), each `stop_leftover` gets "$d", the runner stop is `signal_runner TERM "$d"`; the project fixture's `hang` and `stubborn` record `<pid> <mark>` for end_pidfiles. Assertions and timing bounds are unchanged, and the "0" of stop_leftover still means gone, since the sleeps carry the mark. The `detach` exception holds: its bare-pid line is skipped by end_pidfiles (no mark), and only the stub that started it signals it in its TERM trap. The check-process kills (`kill -TERM "$PID"`) are of the test's own child while it is running, the pattern the branch already used. Cross-model: skipped (per handoff). Checked: test_background_checks.sh whole 308 passed, 0 failed (grace: 7 s, 5 s, 1 s); test_test_suite_check.sh 421 passed, 0 failed; shellcheck -S warning on both clean.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 19:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #707 at `23382c7`
**Sources**: 2 (Local Review @ `65badb4c` (d9d24431), approved with 0 findings; Local Review @ `538b1fec` (23382c73), approved with 0 findings and covers `23382c7` via bookkeeping). The PR has no GitHub reviews or comments, and no Copilot review was requested. The cold read already ran at `8c6c81cb`.
**Cross-source confirmations**: 0
**CI**: none

The earlier boxes are closed by the fixes. This triage decides them; the older entries are left as written.
- Integrated Review @ `9adcfe6` (1d330081), the suggestion that test_exit_cleanup_matches_the_mark replaced BG_PIDS: fixed in 874d98f9. `stop_bg_pids` checks the entries it is given and falls back to BG_PIDS. The test adds its two sleeps under their own marks and no longer replaces the array. The re-review at `65badb4c` confirmed it, including a live interrupt that left no marked process behind.
- The Local Review @ `37e56c01` suggestion: the same finding, closed by the same fix.
- The merge of main (e422c358, PR #708 for issue 694) and the clash fix a32a69ca: the re-review at `538b1fec` found 0 issues. It found no conflict markers. The docs/design.md change-log rows are whole. 694's new leftovers now carry marks and are stopped only through the mark check.

The older entries at `bbd8390`, `8c6c81c` and `37e56c0` show as stale in the sources helper because code changed after them. Each of their open boxes was ruled on in an earlier Integrated Review (`9059869`, `9adcfe6`) and is now fixed or dismissed. GitHub reports the PR as MERGEABLE. No CI check has run on the head.

### Findings
- [x] No open findings.

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 19:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner's answer to the merge dialog for PR 707: "Merge (Recommended)".
