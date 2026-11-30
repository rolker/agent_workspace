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

## Plan Review
**Status**: complete
**When**: 2026-11-30 14:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #616 — repos-manifest: test_ctrl_c_during_the_swap fails intermittently in CI, leaving .out.old-* behind
**Plan**: `.agent/work-plans/issue-616/plan.md` at `25adc1c3`
**Branch**: `feature/issue-616`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One function, tests, one design sentence. |
| Issue alignment | Needs work | Serves: Workspace goal "Quality of the work"; `tools/repos-manifest/docs/design.md#resolve` (checked: the `resolve` paragraph, line 636). The catch-and-rerun choice matches the Checkpoint; the claim that a second pass finishes a half-done first pass is wrong at two cut points (finding 1). |
| File targeting | Good | `output.py`, `test_output.py`, the part's `design.md`. |
| Consequences | Good | Same-pattern check in `sync.py`/`init.py`/`system.py` is named for follow-up. |
| Principle alignment | Needs work | "Test what breaks": test 2 does not fail before the fix and cannot pass as written in-process; test 3's `Path.exists` patch fires before the swap (findings 3, 4). |
| ADR compliance | Good | ADR-0013, ADR-0017, ADR-0022 addressed. |
| ROS conventions | N/A | Workspace tool. |

### Findings

1. **[Approach, Concern, output.py]** The cleanup is not safe to run twice at every cut point. `_discard_previous_output` is `mkdtemp(.new-)` → `os.rename(old, doomed)` → `_remove_ours(doomed)`. Cut after the `rename` (or anywhere inside `_remove_ours(doomed)`, which is Python code with many bytecode boundaries): `old` no longer exists, so the second pass's `old.exists()` is False and skips; `doomed` (the previous output plus marker, partly removed) is orphaned as `.out.new-<pid>-*` until a later run's `_sweep_leftovers`. Cut after `mkdtemp` made its directory but before the `rename`: the second pass makes a second `doomed` and the first, empty, is orphaned. Direction: make the discard resumable. Either keep `doomed` where the cleanup can see it (a `nonlocal`/holder set by the cleanup itself, then on the second pass `if doomed is not None and os.path.lexists(doomed): _remove_ours(doomed)`, guarded by the existence check, because `_remove_ours` on a missing path returns "No such file or directory" and would print a spurious warning); or drop `mkdtemp` from the discard and rename `old` to a deterministic sibling (`old`'s name with `.old-` replaced by `.new-`, same pid and random part), so each pass does "if old exists, rename it; if doomed exists, remove it" with no unnamed window. The second form leaves no orphan at any cut point; the first still leaves an empty directory if cut inside `mkdtemp` between its `os.mkdir` and its return — if that form is taken, the plan and the design sentence say so.
2. **[Reading of the code, Needs work, plan.md Context]** In a single-threaded process the held signal cannot land in the `finally`: `signal.pthread_sigmask` calls `PyErr_CheckSignals()` after changing the mask, so a signal held during the swap raises `Stopped` from inside `signals_held`'s restore, still inside the `try` body, and the `finally` then runs uninterrupted (checked here on Python 3.14.4: a self-sent SIGINT under a block lands at the unblock call, every time). The window in the `finally` opens when the signal is delivered to another thread that does not block it (the mask is per thread; the tests' `githttp.py` starts daemon server threads), whose C handler trips the flag asynchronously, so the main thread raises `Stopped` at a later eval-breaker check, anywhere — or when a real signal simply arrives during the cleanup (a first Ctrl-C just after the swap, or a second one). Direction: correct the Context paragraph; the fix does not depend on it, but the design sentence and the answer on the alternative do (see below).
3. **[Tests, Needs work, test_output.py]** Test 2 ("`Stopped` on every call", then "a later `resolve` ... leaves no `.out.old-*`/`.out.new-*`") cannot pass in-process: the leftover's name carries the test process's own pid, which is alive, so `_sweep_leftovers` (`process_has_ended`) and `_put_back_the_previous_output` skip it. It also does not fail before the fix (the unfixed code leaves the same `.old-` directory). Direction: monkeypatch `output.process_has_ended` to return True for the later resolve (or assert the leftover is marked and `.old-`/`.new-` named and stop there), and describe it as pinning the second-interrupt behaviour, not as a regression test.
4. **[Tests, Needs work, test_output.py]** Test 3's "patched `Path.exists` that raises once" fires at the first call, which is `exists = out_abs.exists()` in `write_output`'s pre-checks (and possibly earlier in `cli`/manifest loading), before the swap, so it exercises the "nothing was written" path, not the `finally`. Direction: arm the patch only after the swap (e.g. set a flag from a wrapped `output.os.rename` when `dst` is `out`, or from the second rename) and raise only for a path named `.out.new-*` or the `.out.old-*` directory; restrict it with `monkeypatch` to the `_resolve` call so pytest's own use of `Path.exists` is untouched between tests. Then it fails before the fix (old left) and passes after.
5. **[Tests, Needs work, test_output.py]** No planned test cuts the discard after its `rename`, the case of finding 1. Add one: patch `output._remove_ours` to raise `Stopped(SIGINT)` the first time it is called with a `.out.new-*` path (after a good swap `new` no longer exists, so the first such call is the discard's), then the real one; assert 128+SIGINT, the stopped-after-replace message, the new output, and `_names(tmp_path) == ["m.manifest.yaml", "out"]`. It fails on the plan as written and on the unfixed code. If the deterministic-name form of finding 1 is chosen, also cut once between the rename and the removal.
6. **[Behaviour, Good with one note, output.py]** Exit status, the stopped message and an ordinary run are unchanged: `raise stop` re-raises the same `Stopped`, `cmd_resolve` maps it through `_stopped`, and `replaced` was filled by `on_replaced` inside the held region. `OSError` handling stays inside the cleanup's steps, so warnings and exit status are unchanged in a single pass. Note: a cut between a warning's `print` and the next statement (`old = None` after the failed rename-back, or after the discard warning) prints the same warning twice on the second pass; acceptable, but set `old = None` before printing in the rename-back branch so the second pass does not retry, and say in the plan that a warning can repeat.
7. **[Placement, Minor, output.py]** Define `cleanup()` before the outer `try`, so the `finally` body is only `try: cleanup()` / `except Stopped as stop: cleanup(); raise stop`. A `Stopped` raised inside the `except` handler's `cleanup()` (a second signal) propagates as the plan says; one landing between `cleanup()` returning and `raise stop` replaces `stop` with an equal `Stopped`, cleanup done: both fine. Raising `stop` while a `ManifestError` or an earlier `Stopped` was already propagating replaces it with a `Stopped`, as before the fix.
8. **[Design text, Needs work, tools/repos-manifest/docs/design.md]** The sentence "a stop delivered while the previous output is being removed lets the removal finish first" is true only after finding 1. Write it after the code, and include that a second stop during that pass ends the run at once and leaves a marked hidden directory that a later `resolve` removes (the paragraph's leftover text covers only a killed run).

### On the alternative (holding the signals through the cleanup)

Not simpler or more certain. A second `with signals_held():` around the `finally` body leaves a gap: a signal that arrives after the swap's mask is restored is run by `pthread_sigmask`'s own `PyErr_CheckSignals()` when the cleanup's block begins, so `Stopped` would be raised from the cleanup's `__enter__` and skip the whole cleanup. Closing that needs one continuous held region from the swap through the cleanup (a restructure of `write_output`), and even then a signal delivered to another thread trips Python's flag regardless of the main thread's mask, which is the very case that produces this race. Catch-and-rerun handles both; keep it, with finding 1 fixed.

### Summary

The catch-and-rerun approach is the right one, and better than holding. The plan's claim that the cleanup is safe to run twice fails when the discard is cut after its rename (or after its `mkdtemp`). Two of the three tests do not test what they name. Fix the discard so a second pass finishes it, then fix the tests.

### Recommended Actions

- [ ] Make the discard resumable (track `doomed`, or a deterministic `.new-` sibling of `old`) and guard the second pass with an existence check (finding 1).
- [ ] Correct the Context paragraph on where `Stopped` lands (finding 2).
- [ ] Test 2: patch `output.process_has_ended` or narrow its assertions; do not call it a regression test (finding 3).
- [ ] Test 3: arm the `Path.exists` patch after the swap and for the temporary paths only (finding 4).
- [ ] Add a test that cuts the discard after its rename (finding 5).
- [ ] Set `old = None` before the rename-back warning; note that a warning can repeat (finding 6).
- [ ] Define `cleanup()` before the outer `try` (finding 7).
- [ ] Write the design sentence after the code, covering the second-stop case (finding 8).

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:29 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: one plan review; its findings are concrete directions for the implementer, none an owner question)
**After**: plan
**Decision**: proceed

The Plan Review at `30a2c76f` says needs-work, with eight findings that each give the change to make. The host answers `proceed` rather than `revise`: the approach stands (catch `Stopped`, finish the cleanup, raise it again; the review confirms that holding the signals through the cleanup is neither simpler nor more certain), every finding is a direction the implementer can follow as written, and a revised plan would not be reviewed again under the manifest-work rule. Where the plan and a finding differ, the finding wins; the implement handoff quotes all eight. Host's choice in finding 1: the fixed-name form (the previous output is renamed to a fixed hidden sibling carrying the same pid and random part, so a second pass finds it), which leaves nothing at any cut point. The plan's Context paragraph on where `Stopped` lands is superseded by finding 2 (it is raised when the mask is restored, inside the `try` body, in a single-threaded process; the window is a signal taken by another thread, or one arriving during the cleanup).

## Implementation
**Status**: complete
**When**: 2026-11-30 14:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-616 at `eab5ae19`

Commit `eab5ae19` (fix, tests and design sentence; refs #616). The eight plan-review findings were followed as the host directed; where they differ from the plan, the findings were applied.

- `output.py`: the `finally` body of `write_output` is now `cleanup()`, defined before the outer `try`. The `finally` runs it; on `Stopped` it runs it again and re-raises that stop (bare `raise`). A second stop inside the handler propagates and ends the run (findings 7, 2).
- `_discard_previous_output(old, name)` uses the fixed-name form: the previous output is renamed to `.<name>.new-<pid>-<random>`, with the same pid and random part as `old`. `os.path.lexists` checks guard the rename and the removal, so a second pass finishes a first one cut at any point, and a missing path gives no warning. `mkdtemp` was dropped from the discard (finding 1). `cleanup()` calls the discard whenever `old is not None`, without the `old.exists()` check, because after a cut following the rename `old` is gone but the `.new-` copy is not.
- Rename-back warning: `old` is cleared before the print (finding 6). The cleanup's comment says a warning can repeat if a stop lands just after it is printed. Exit status, the messages and the `OSError` handling are unchanged.
- The comment on the `finally` describes where `Stopped` lands, following finding 2 rather than the plan's Context paragraph.
- Tests in `test_output.py` (the existing `test_ctrl_c_during_the_swap_...` is unchanged):
  - `test_a_stop_before_the_previous_output_is_removed_lets_the_removal_finish`
  - `test_a_stop_after_the_previous_output_is_moved_to_be_removed_lets_the_removal_finish` (finding 5)
  - `test_a_stop_early_in_the_cleanup_lets_the_removal_finish`: a patched `Path.exists`, armed after the second rename, raises only for `.out.new-`/`.out.old-` paths and is scoped with `monkeypatch.context()` to the call under test (finding 4).
  - The three tests above failed on the unfixed `output.py`, each at the final leftover assertion (`.out.old-*`, `.out.new-*`, `.out.old-*` left).
  - `test_a_second_stop_during_the_cleanup_ends_the_run_and_a_later_run_sweeps_the_leftover` patches `output.process_has_ended` for the later run. It is not a regression test: it passed on the unfixed code (finding 3).
- `docs/design.md` (`resolve` paragraph), written after the code: a stop that arrives while the previous output is being removed lets the removal finish first; a second stop ends the run at once and can leave a marked hidden directory that a later `resolve` to the same place removes (finding 8).
- Tests run:
  - `tests/test_output.py`: `68 passed in 0.45s`
  - whole `tools/repos-manifest/tests`: `2124 passed in 729.02s (0:12:09)`
- Follow-up, not changed here: `sync.py` `_remove_temporary(temporary)` after the held clone rename, and `init.py` `rmtree(aside)` after the held rename, have the same late-stop shape.
- Residual: the fixed `.new-` name could in theory collide with the run's own `new` directory if `mkdtemp` drew the same 8-character random part for both. In that case the rename fails and is reported as the usual "could not be removed" warning.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 14:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-616 at `9403670f`
**Base**: origin/main
**Depth**: Standard (reason: a change to the replace-the-output path that every resolve, sync, init and add-distro uses; 3 code and doc files plus the work plan, about 200 lines)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 1 | **Ship**: continue. Round 1 with 1 must-fix, and the fix is mechanical. Under the manifest-work rule it gets one fix pass, which is not reviewed again before the push.

### Findings
- [x] (must-fix) After a successful put-back, which can happen with no signal at all (the second rename fails with an OSError), `cleanup()` now calls `_discard_previous_output`. Main skipped the discard at that point (`old.exists()` was False). With `old` gone, the discard recursively removes whatever sits at the derived `.<name>.new-<pid>-<random>` path, whether or not it is ours, and follows a symbolic link there. This was checked: a link at that name pointing to a directory of files left the directory empty and returned "Not a directory". Fix: set `old = None` after the put-back rename succeeds (`output.py:359`). In `_discard_previous_output`, remove `doomed` only if this call renamed `old` to it, or if it is a real directory (not a link) that holds the marker or is empty (`not doomed.is_symlink() and _is_ours_or_empty(doomed)`); otherwise return a problem and leave it in place (`output.py:206-210`). Add a test for the put-back path with a link at the derived name, and assert that its target is untouched. — `tools/repos-manifest/src/repos_manifest/output.py:206`
- [x] (suggestion) `kept, old = old, None` runs before the warning is printed. A stop between the two, including one raised while the f-string is being formatted, leaves the second pass with `old is None`. The run then says "nothing was written" while `--out` is missing and the user never learns where the previous output is. Print the warning first and clear `old` afterwards; at worst the warning repeats, which the comment already accepts. Plan review finding 6 chose this order, so this reverses that direction. — `tools/repos-manifest/src/repos_manifest/output.py:362` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The second-stop test does not assert that `discard` was called twice, so it would pass without the rerun. Add a call-count assertion. — `tools/repos-manifest/tests/test_output.py:771` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

Checked: `tests/test_output.py` 68 passed on the branch. The first three new tests failed on main's `output.py`, each at its leftover assertion (`.out.old-*`, `.out.new-*`, `.out.old-*`). The fourth passed on main, as the implementer said it would. Every cut point in `cleanup()` and the discard was traced: the second pass finishes each one. `_sweep_leftovers` matches the `.new-` name, and `_put_back_the_previous_output` matches only `.old-`. A collision with the run's own `new` cannot destroy the new output, because `new` has already been renamed to `--out` before the discard runs. The implementation notes said such a collision would cause a "could not be removed" warning; in fact the rename then succeeds without one. The design sentence matches the code. Cross-model: gemini completed and confirmed the warning-order finding. Its other must-fix (a stop raised in the body, then a second stop during the cleanup, leads to a rerun) was rejected: that matches the design sentence and plan review finding 7. Its `_remove_ours` marker-order concern was rejected because the marker is removed last. codex completed and found the must-fix above.

## Implementation
**Status**: complete
**When**: 2026-11-30 15:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-616 at `6985a461`
**Addressed**: Local Review (Pre-Push) at `9403670f` (2026-11-30 14:49 -05:00)
**Commits**: a107dadf (fix and tests), 6985a461 (the two deferrals)

### Actions
- [x] (must-fix) A put-back after a failed second rename no longer removes what sits at the derived `.<name>.new-` name. `old = None` once the put-back rename succeeds; `_discard_previous_output` removes `doomed` only when it is not a link and either a call renamed `old` to it or `_is_ours_or_empty(doomed)` holds; otherwise it returns "<name> is not a directory this tool made; it is left as it is", which the existing warning reports. A link is never followed. — `tools/repos-manifest/src/repos_manifest/output.py:195`, `:363`
- [x] (suggestion) Order of clearing `old` and printing the warning — `tools/repos-manifest/src/repos_manifest/output.py:362` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Call-count assertion in the second-stop test — `tools/repos-manifest/tests/test_output.py:771` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### How "this call renamed it" reaches the second pass
`write_output` keeps a list `moved` beside `old` and passes it to every `_discard_previous_output` call; the call appends `doomed` right after its rename succeeds, so the second cleanup pass (which did not rename) sees it. A stop between the rename and the append is covered by the ownership test: the renamed previous output holds the marker (removed last by `_remove_ours`) or is empty.

### Tests
- New, failing before the fix (on ba1dc050's output.py): `test_a_put_back_leaves_what_sits_at_the_removal_name_alone[link]` (an extra "could not be removed (Not a directory)" warning) and `[directory]` (the foreign directory's file removed). Both pass on main's output.py, which confirms main's behaviour. Also new: `test_the_removal_leaves_what_it_did_not_move_there_alone[link|directory]`, `test_a_second_call_removes_what_the_first_call_moved_there`, `test_the_removal_of_a_link_it_moved_there_does_not_follow_it` (unit tests of the new argument; they fail on main and ba1dc050 by signature).
- The three regression tests of the first commit still fail on main's output.py at their leftover assertion (`.out.old-*`, `.out.new-*` for the cut-after-rename test, `.out.old-*`) and pass here.
- `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest tools/repos-manifest/tests/test_output.py`: 74 passed in 0.51s.
- Whole `tools/repos-manifest/tests`, same way: 2164 passed in 729.30s (0:12:09).
- The full pre-commit pass is left to the host.

### No-signal paths, main vs this branch (run by a script on both)
- Swap succeeds: both exit 0, new output in place, nothing beside it, no stderr.
- First rename fails: both exit 1, previous output in place, nothing beside it, "ERROR: --out <out>: cannot be written (No space left on device)".
- Second rename fails, put-back succeeds: both exit 1, previous output in place, nothing beside it, the same single ERROR line.
- Second rename fails, put-back fails: both exit 1, no `--out`, the previous output kept in `.out.old-<pid>-<random>`, the "is now missing; the previous output is kept in ..." WARNING then the same ERROR line.
The only difference left is the intended one: a completed swap interrupted in its cleanup now finishes the removal.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 15:06 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass, no second round)
**After**: publish
**Decision**: publish

Written by the host where `next` would start a second pre-push review round (`action=review-code` after the one fix pass's `## Implementation` at `afe6318d`), under the manifest-work rule in `.agent/knowledge/host_standing_rules.md`. The fix pass (commit `a107dadf`) fixed the review's one must-fix (`tools/repos-manifest/src/repos_manifest/output.py:206` and `:359`: on the put-back path the cleanup removed whatever sat at the derived hidden name, following a symbolic link): nothing is discarded once the previous output is put back, and the discard removes only what a call of this run moved there, or what is this tool's own and not a symbolic link. Its two tests for the put-back path failed on the reviewed code and pass on main's; the three regression tests of the first commit still fail on main and pass here. The fix pass ran each no-signal path on main and on this branch and found them the same (swap succeeds; first rename fails; second rename fails with the put-back succeeding; second rename fails with the put-back failing). After it the host merged origin/main (`8748e7ed`, clean; pull request 619 had merged) and ran the full pre-commit pass on that head with no SKIP: every hook passed (exit 0). The tool's pytest suite, run by the fix pass against this branch's source before the merge: "2164 passed in 729.30s"; CI runs it on the push.

Because this code replaces an output directory on every `resolve`, `sync`, `init` and `add-distro`, the cold read after the push is asked to read the fix in particular, and the path-by-path comparison goes to the owner with the merge question.

The review's two suggestions, deferred by the fix pass, for the findings question and the one follow-up issue:

- `kept, old = old, None` runs before the rename-back warning is printed, so a stop between the two means the second pass prints nothing: the run says "nothing was written" while `--out` is missing and the user never learns where the previous output is kept; print first, then clear (at worst the warning repeats). This reverses the Plan Review's finding 6 — `tools/repos-manifest/src/repos_manifest/output.py:362`
- The second-stop test does not check that the discard ran twice, so it would pass without the rerun; add a call-count assertion — `tools/repos-manifest/tests/test_output.py:771`

Also for that issue, from the plan and implement passes: the same late-stop shape in `sync.py` (`_remove_temporary`) and `init.py` (`rmtree(aside)`), where at most an empty temporary directory is left; neither file was changed.

Outside reviewers: Codex ran in the one review round, with substance (the must-fix); Gemini ran, with some substance (the first suggestion). Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Local Review
**Status**: complete
**When**: 2026-11-30 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #626 at `66f7b38f`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

Cross-model: codex completed (EXIT=0, under a minute) on the title, URL and final diff only; Copilot not requested (owner, 2026-11-30). Lead checks: tests/test_output.py 74 passed; a scratch probe stopped the cleanup once and twice after the discard rename and inside the removal, and planted a symbolic link at the derived `.new-` name: the output stayed the new one, the stop was re-raised, nothing outside the run was removed, the link was not followed, and the next run left only `--out`.
Dismissed: codex #1 (must-fix, `output.py:212`, a directory swapped in at the `moved` name between passes is removed) needs a hostile writer in the parent between two passes; the ordinary first pass (rename, then `_remove_ours`) and the code before this pull request have the same rename-then-remove window, so the retry adds no exposure.
Downgraded: codex #2 (must-fix to suggestion) needs a foreign entry at `.<name>.new-<this pid>-<old's random part>`; the probe shows the rename then fails with a warning and the `.old-` directory is swept by the next run while `--out` exists, as any discard failure was before.

### Findings
- [ ] (suggestion) The derived `.new-` name is not reserved as the mkdtemp one was: a planted entry there makes the discard fail (warning, `.old-` left for the sweep), and an empty directory there is replaced by the rename; fall back to a fresh mkdtemp name when the rename fails — `tools/repos-manifest/src/repos_manifest/output.py:205`
- [ ] (suggestion) A stop landing after `kept, old = old, None` and before the warning is printed makes the second pass skip the warning that names where the previous output is kept; clear `old` after the print — `tools/repos-manifest/src/repos_manifest/output.py:370`

## Integrated Review
**Status**: complete
**When**: 2026-11-30 15:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #626 at `442a1462`
**Sources**: 4 (Local Review (Pre-Push) @ `9403670f` (its two deferred suggestions, via the host's `## Checkpoint`), Local Review @ `66f7b38f` (covers `442a1462` via bookkeeping; Codex cold read), CI rollup @ `66f7b38f`, PR reviews and comments: none; Copilot not requested (owner, 2026-11-30))
**Cross-source confirmations**: 0 (the warning-order suggestion is raised by both local reviews, but the pre-push one predates the fix commit `a107dadf`, so it does not cover this head; merged into one box below)
**CI**: all-pass

Checked against the code at this head and main's (`git show origin/main:.../output.py`).

Codex #1, dismissed by the cold read (`output.py:212`, a directory swapped in at the `moved` name between the two passes is removed): the dismissal holds. Main's `_discard_previous_output` renames `old` onto a mkdtemp name and then calls `_remove_ours(doomed)`, which makes the tree writable and removes everything at that path with no ownership check, so main has the same rename-then-remove window. The branch adds a second such window only when a stop lands inside the cleanup, and it lasts as long as the `Stopped` exception takes to reach `except Stopped: cleanup()` in the same thread. To be hit, something must remove this run's own marked directory at `.<name>.new-<this pid>-<random>` and put a different directory at that exact name in that gap; no ordinary accident (a user's command, another `resolve` run, whose names carry its own pid) does that. The second pass also re-checks `is_symlink()` before removing, which main never did.

Codex #2, downgraded to a suggestion (`output.py:205`): the downgrade holds. Probed `os.rename(directory, X)` on Linux for each kind of X: a symbolic link gives "Not a directory" and its target is untouched, a file gives "Not a directory", a non-empty directory gives "Directory not empty", and only an empty directory is replaced. So a file, a link or a non-empty directory there is never removed; the discard fails with the existing warning and the marked `.old-` directory is swept by a later run once this pid has ended (`--out` exists, so it is not put back). An empty directory there is replaced: nothing is lost but an empty directory's own mode, owner and times, at a name that only this tool makes (`.<name>.new-<pid>-<8 random chars>`, with this run's pid); a same-pid leftover of an earlier run is empty-or-marked and is removed by `_sweep_leftovers` at this run's start anyway. It cannot matter to a user in practice; the mkdtemp fallback stays a suggestion.

### Findings
- [x] (suggestion, Local Review @ `66f7b38f` (Codex, downgraded)) The derived `.new-` name is not reserved as main's mkdtemp one was: a foreign entry there makes the discard fail with a warning (the `.old-` directory left for the sweep), and an empty directory there is replaced by the rename; fall back to a fresh mkdtemp name when the rename fails — `tools/repos-manifest/src/repos_manifest/output.py:205` (deferred: owner, 2026-11-30: Merge; follow-up issue 628)
- [x] (suggestion, Local Review (Pre-Push) @ `9403670f` + Local Review @ `66f7b38f`) `kept, old = old, None` runs before the warning naming where the previous output is kept; a stop between the two makes the second pass print nothing, so the run says "nothing was written" while `--out` is missing; print first, then clear `old` (at worst the warning repeats). Reverses the Plan Review's finding 6 — `tools/repos-manifest/src/repos_manifest/output.py:370` (deferred: owner, 2026-11-30: Merge; follow-up issue 628)
- [x] (suggestion, Local Review (Pre-Push) @ `9403670f`) The second-stop test does not assert that the patched discard ran twice, so it would pass without the rerun; add a call-count assertion — `tools/repos-manifest/tests/test_output.py:903` (deferred: owner, 2026-11-30: Merge; follow-up issue 628)
- [x] (suggestion, Checkpoint (plan and implement passes)) The same late-stop shape in `sync.py` `_remove_temporary` and `init.py` `rmtree(aside)`, where at most an empty temporary directory is left; for the one follow-up issue, not this pull request — `tools/repos-manifest/src/repos_manifest/sync.py:260`, `tools/repos-manifest/src/repos_manifest/init.py:275` (deferred: owner, 2026-11-30: Merge; follow-up issue 628)

All four suggestions go to the one follow-up issue under the manifest-work rule (`.agent/knowledge/host_standing_rules.md`).

### False positives
- (Codex via Local Review @ `66f7b38f`, must-fix) A directory swapped in at the `moved` name between the two cleanup passes is removed — main's single pass has the same rename-then-`_remove_ours` window with no ownership check; the added window exists only after a stop inside the cleanup, lasts one exception unwind in the same thread, and is reached only by something deleting this run's own marked directory and creating another at its pid-and-random name, which no other run or ordinary user command does.

CI @ `66f7b38f`, both workflow runs (46502522648, 46502535544): Lint (pre-commit) pass, pass; Validate Adapter Contract pass, pass; Validate Documentation pass, pass; repos-manifest tests (Python 3.10) pass, pass; repos-manifest tests (Python 3.14) pass, pass. No test in `test_output.py` failed in any of the four tool jobs, `test_ctrl_c_during_the_swap_leaves_the_new_output_and_says_so` included.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 15:50 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

"Merge (Recommended)"

Asked at the findings checkpoint for pull request 626, together with the merge question as the manifest-work rule says, after the Integrated Review at `5243b099` (CI all-pass on `66f7b38f`, the interrupt test included; no must-fix; four suggestions; one Codex claim dismissed as a false positive). The dialog said that this code runs on every `resolve`, `sync`, `init` and `add-distro`, that the first version of the fix had a defect the code review caught and reproduced before anything was pushed, what was checked since (the path-by-path comparison with main, the cold read's own walk, CI), listed the four suggestions with their `file:line` and the dismissed claim with the reason, and offered a full second review round before merging as an option. The option he chose read: "I open one follow-up issue holding F1 to F4, tick them as deferred, and merge through the merge script. Issue 616 closes."

The follow-up issue for this pull request's deferred suggestions is #628 (one issue, its body naming pull request 626), opened on this answer under the standing authorization of the manifest-work rule.

Outside reviewers for this pull request: Codex and Gemini ran in the one pre-push round (Codex found the must-fix); the cold read's agent was Codex; Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").
