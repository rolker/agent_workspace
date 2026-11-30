---
issue: 616
---

# Issue #616 — repos-manifest: test_ctrl_c_during_the_swap fails intermittently in CI, leaving .out.old-* behind

## Issue Review
**Status**: complete
**When**: 2026-11-30 19:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #616

### Scope Assessment

**Well-scoped?** Yes. One failing test, one cause to name, a fix of a few lines, and a test. Fits one small pull request.
**Right repo?** Yes. `tools/repos-manifest/` is workspace code.
**Serves**: "Quality of the work" (a flaky test costs trust in CI; a leftover on a user's disk is a silent half-fix), and the tool's own design: `tools/repos-manifest/docs/design.md#resolve` (the paragraph on SIGINT/SIGTERM/SIGHUP held during the two moves, and on leftovers of a killed run).
**Design picture?** No change if the fix keeps the stated behaviour. It changes `tools/repos-manifest/docs/design.md#resolve` only if the fix holds the stop signals over the cleanup too (the design says they are held "during the two moves"); then that sentence is updated in the same change.
**Dependencies**: none identified.

**What the code and the failed job's log show**

- The failed job's log (job 141989798864, `gh api --allow-escape-sequences repos/rolker/agent_workspace/actions/jobs/141989798864/logs`; `gh run view --log-failed` shows the successful re-run's job, 142002714456, instead) fails at line 678 only: `assert ['.out.old-2312-7rmt7yvg', 'm.manifest.yaml', 'out'] == ['m.manifest.yaml', 'out']`. The three assertions before it passed: the exit status was 128+SIGINT, stderr was exactly `ERROR: stopped by SIGINT after --out ... was replaced by the new output`, and `out/layers.txt` held `# role: robot`. So the swap completed, `Stopped` was raised and reported, and only the removal of the previous output (aside in `.out.old-*`) did not finish. The directory is not a half-removed one: the name is `.old-`, not the `.new-` name `_discard_previous_output` renames it to first.
- `write_output` (`output.py:281-400`): the two renames run in `with signals_held():` (line 362); the `finally` at 372 does the cleanup (`_discard_previous_output(old, ...)` at 390, which is `mkdtemp` of a `.new-` directory, `os.rename(old, doomed)`, `_remove_ours(doomed)`, lines 194-207). `signals_held` (`output.py:251-262`) blocks the signals with `pthread_sigmask` for the first thread only and restores the mask on exit. Nothing holds them over the `finally`.
- The test (`test_output.py:642-679`) sends `os.kill(os.getpid(), SIGINT)` from inside the first rename, with `signals_end_the_run` installed by `cli.py`. A process-directed signal is delivered to any thread that does not block it, and Python then runs the handler in the main thread at its next eval-breaker check, not at the `pthread_sigmask` restore. So `Stopped` can be raised after `signals_held` has exited, inside the `finally`: in `mkdtemp` (before it makes the directory) or just before the rename it leaves `.out.old-*` where it was. `Stopped` is a `BaseException`, so the `except OSError` clauses do not catch it and the cleanup stops where it is. That is consistent with the log (nothing else left behind, no warning in stderr) and is a timing race.
- The log cannot prove the exact point: the test lists the directory only after the run, and one failure in 2120 runs is the only sample. 50 local runs of this one test on Python 3.14.4 gave 0 failures, so this is not reproduced.

**Verdict: both, and the tool is the real one.** The test's pass depends on a race, but the race is a window the tool has: any stop signal that arrives after the swap, while the `finally` runs, aborts the cleanup and leaves the `.out.old-*` directory. A real Ctrl-C does that too (a second Ctrl-C, or one that lands as the swap ends). The design promises only that the output is "the previous one or the new one, never neither", and that is kept; what it also says about leftovers covers only a killed run.

**Does the leftover matter?** Little. It is a hidden `.out.old-<pid>-<random>` directory beside `--out` holding the previous output and the marker file. What removes it: the next `write_output` to the same place, through `_sweep_leftovers` (`output.py:210-226`, called at line 339), once the pid has ended and the marker is there. What reads it: only `_put_back_the_previous_output` (`output.py:229-248`), and only when `--out` is missing, to move it back. Nothing else lists or uses it. The cost is disk space and a stray hidden directory until the next run, and a test that misreports it.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Quality of the work: fix it completely, with the test | Action needed | Name the point at which `Stopped` lands (add a deterministic test that raises it inside the cleanup, e.g. by monkeypatching `tempfile.mkdtemp` or `os.rename` called from `_discard_previous_output`, so the test fails before the fix), then fix the tool; do not only loosen the test. |
| Keep one current design | Watch | If the signals are held over the cleanup, update the `resolve` paragraph at `tools/repos-manifest/docs/design.md` (it says "held during the two moves"). |
| Only what's needed | OK | The fix is a few lines. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 (progress timeline) | Yes | This entry. |
| ADR-0017 (design document is kept current) | Only if the fix holds signals over the cleanup | See the Watch row. |
| ADR-0022 (parts with their own design) | Yes | The design section is the part's own: `tools/repos-manifest/docs/design.md`. |

### Consequences

- `tools/repos-manifest/tests/test_output.py`: the existing test stays; add the deterministic one.
- `tools/repos-manifest/docs/design.md` (resolve paragraph) if the signal holding changes.

### Recommendations

- Fix in the tool, in one small pull request: keep the stop signals held through the `finally` cleanup of `write_output` (move the cleanup inside a `signals_held()` block, so a signal is delivered once the cleanup is done), or catch `Stopped` around `_discard_previous_output` and finish the removal before re-raising. Either is a few lines; the first also protects the `_remove_ours(new)` step.
- Add a test that raises `Stopped` (or sends the signal) from inside `_discard_previous_output` and asserts that no `.out.old-*` or `.out.new-*` is left and that the output is the new one; check that it fails before the fix.
- Owner's question, not mechanism: holding Ctrl-C while the previous output is removed delays an interrupt by the removal time (small for a resolved output of a few files). If that delay is not wanted, the alternative is the catch-and-finish form above; say which.
- Leave `test_ctrl_c_during_the_swap...` as it is unless the fix changes what it can see; do not add a sleep or retry.

### Actions
- [ ] Name the point at which `Stopped` lands (add a deterministic test that raises it inside the cleanup, e.g. by monkeypatching `tempfile.mkdtemp` or `os.rename` called from `_discard_previous_output`, so the test fails before the fix), then fix the tool; do not only loosen the test.
- [ ] Fix in the tool, in one small pull request: keep the stop signals held through the `finally` cleanup of `write_output` (move the cleanup inside a `signals_held()` block, so a signal is delivered once the cleanup is done), or catch `Stopped` around `_discard_previous_output` and finish the removal before re-raising. Either is a few lines; the first also protects the `_remove_ours(new)` step.
- [ ] Add a test that raises `Stopped` (or sends the signal) from inside `_discard_previous_output` and asserts that no `.out.old-*` or `.out.new-*` is left and that the output is the new one; check that it fails before the fix.
- [ ] Owner's question, not mechanism: holding Ctrl-C while the previous output is removed delays an interrupt by the removal time (small for a resolved output of a few files). If that delay is not wanted, the alternative is the catch-and-finish form above; say which.
- [ ] Leave `test_ctrl_c_during_the_swap...` as it is unless the fix changes what it can see; do not add a sleep or retry.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:24 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; the choice between the two fixes is how an interrupt is handled, not what the work is for)
**After**: issue-actions
**Decision**: proceed

The Issue Review at `c88dab91` reads the cause from the code and the failed job's log: the swap completed and the stop was reported, and `Stopped` landed inside the `finally` that removes the moved-aside previous output (`tools/repos-manifest/src/repos_manifest/output.py:372`, `_discard_previous_output` at 194-207), where no signals are held. It is a real window in the tool, not only a test fault; 50 local runs did not reproduce it. The drive runs on the owner's go-ahead of 2026-11-30 ("While I'm testing the new code, I want you to keep orchestrating progress on the rest of the manifest work") and his yes to opening this issue.

The review asks the owner to choose between holding the signals through the cleanup and catching `Stopped` around it, finishing the removal, then raising it again. Decided by the host as mechanism and listed for his veto: catch `Stopped` around the removal of the previous output, finish the removal, then raise it again. Either form finishes the removal before the stop takes effect, so the interrupt is delayed by the same short time; the catch keeps the signals-held region as the design describes it ("held during the two moves") and changes nothing else. A deterministic test raises `Stopped` inside `_discard_previous_output` and fails before the fix; the existing test is left as it is, with no sleep or retry.

Manifest work, lighter review level. One small pull request.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 19:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-616/plan.md` at `25adc1c3`

Run the whole cleanup in the swap's `finally` a second time when `Stopped` interrupts it, then re-raise the stop; a second interrupt during that pass ends the run and the next `resolve` sweeps the leftover. The catch covers the whole cleanup rather than only `_discard_previous_output`, because a late `Stopped` can land just before the discard call too. Tests raise `Stopped` deterministically; one design sentence added. Single small PR, about 20 lines of code.
