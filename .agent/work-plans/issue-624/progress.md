---
issue: 624
---

# Issue #624 — repos-manifest add-distro: suggestions deferred from pull request #623

## Issue Review
**Status**: complete
**When**: 2026-12-01 12:00 -05:00
**By**: Claude Code Agent (claude-fable-5-2)

**Issue**: #624

### Scope Assessment

**Well-scoped?** Yes, for the first checkbox only (the other seven stay open and out of this pull request) — one function, one lock, one test.
**Right repo?** Yes — `tools/repos-manifest` is in this repo.
**Serves**: Keep one current design / data not lost — `tools/repos-manifest/docs/design.md` (the lock and `state.yaml` sections, around :247 and :276-305)
**Design picture?** Changes the tool's design where it lists the locks: a new state lock must be added to the list (same pull request). Not the root design.
**Dependencies**: none identified.

Race confirmed: `put_distro_state` (`tools/repos-manifest/src/repos_manifest/system.py:503-510`) calls `_read_state_data`, sets one distro's entry, and `replace_file`s the whole file with no lock. Callers `sync.py:366`, `:442`, `:483` hold only `hold_build_lock(system, distro, holder="sync")` (`sync.py:408`, `system.py:526`), which is per distro (`build-<distro>.lock`). Two syncs of different distros therefore interleave read, change and replace, and the later replace drops the other's entry. `replace_file` is atomic per write, so the file is never torn; the loss is the lost update. `build.py` does not write `state.yaml` (its `replace_file` calls write other files). `read_state` readers (`sync.py:420`, `status.py:191`) see a whole file either way and need no lock.

Existing lock fit: `hold_config_lock` (`system.py:616`) is a blocking flock on `config.lock` and its docstring says it is "never held together with a distro's lock"; `put_distro_state` runs under the distro lock, so reusing it would break that stated rule and couple config edits to sync writes. A separate `state.lock` is the fit.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | OK | One lock, no new command or option. |
| Keep one current design | Action needed | Add the state lock to the tool design's list of locks and its ordering (taken inside a distro lock, never held while taking another lock) in the same change. |
| Verify before claiming | Watch | Run the branch's tests with `PYTHONPATH=tools/repos-manifest/src`, since the venv's editable install points at main (issue box 8). |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 (design in same change) | Yes | Covered by the design row above. |

### Consequences

- `tools/repos-manifest/docs/design.md` lock wording; the `hold_config_lock` docstring ("never held together with a distro's lock") must stay true, so state this lock's ordering separately.

### Recommendations

- Fix shape: add `STATE_LOCK_FILE = "state.lock"` and a `hold_state_lock(system)` context manager, sharing one small `_hold_flock(path)` helper with `hold_config_lock` (blocking `LOCK_EX`, same open flags and error text); wrap the read, change and `replace_file` inside `put_distro_state` in it. Taking the lock inside the function covers all three callers. No other lock is taken while it is held, so no ordering cycle with the distro or config locks.
- Test that fails without the fix: in `tools/repos-manifest/tests`, hold `hold_state_lock` in the test, start `put_distro_state` for distro B in a thread, assert it has not finished, put distro A's entry first, release, join, and assert both entries are in `state.yaml`. Add a two-process test that runs many alternating puts of different distros and checks all entries survive.
- Keep the other seven boxes untouched; the pull request says "Part of #624".

### Actions
- [ ] Add the state lock to the tool design's list of locks and its ordering (taken inside a distro lock, never held while taking another lock) in the same change.
- [ ] Fix shape: add `STATE_LOCK_FILE = "state.lock"` and a `hold_state_lock(system)` context manager, sharing one small `_hold_flock(path)` helper with `hold_config_lock` (blocking `LOCK_EX`, same open flags and error text); wrap the read, change and `replace_file` inside `put_distro_state` in it. Taking the lock inside the function covers all three callers. No other lock is taken while it is held, so no ordering cycle with the distro or config locks.
- [ ] Test that fails without the fix: in `tools/repos-manifest/tests`, hold `hold_state_lock` in the test, start `put_distro_state` for distro B in a thread, assert it has not finished, put distro A's entry first, release, join, and assert both entries are in `state.yaml`. Add a two-process test that runs many alternating puts of different distros and checks all entries survive.
- [ ] Keep the other seven boxes untouched; the pull request says "Part of #624".

## Checkpoint

**When**: 2026-12-01 08:10 -05:00
**After**: issue-actions
**Decision**: proceed
**Decided-by**: host (the four actions are directions for the plan and none changes scope; the drive covers the first box only, on the owner's "/orchestrator 625 and item 2")

The issue review's actions go into the plan-task handoff as directions.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 12:30 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-624/plan.md` at `bff7f620`

Add `state.lock` and `hold_state_lock` (sharing `_hold_flock` with `hold_config_lock`) around the read, change and replace in `put_distro_state`; an in-process blocking test and a two-process alternating-puts test; the lock and its order added to the tool design. First box of #624 only.

## Plan Review
**Status**: complete
**When**: 2026-12-01 08:16 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: needs-work

**Issue**: #624 — repos-manifest add-distro: suggestions deferred from pull request #623
**Plan**: `.agent/work-plans/issue-624/plan.md` at `bff7f620`
**Branch**: `feature/issue-624`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One lock, its tests, the design lines; first box only. The `_hold_flock` extraction is the issue review's own recommendation and avoids a copy; nothing to cut. |
| Issue alignment | Good | Covers box 1 and all four issue-review actions. Serves as written: "Goal 'Keep one current design' / data not lost; `tools/repos-manifest/docs/design.md` (layout and `state.yaml` sections)" — names a principle, not a goal, and cites no anchors (finding 3). |
| File targeting | Good | `put_distro_state` (`system.py:503-510`) is the only writer of `state.yaml` (grep of `STATE_FILE`/`replace_file` in `src/`: `build.py:295` and `system.py:803` write other files; `add_distro.py:170` writes `config.yaml`). Readers (`read_state`, `sync.py:420`, `status.py:191`) do no read-modify-write outside it; the in-memory `state` is per distro under the distro lock. |
| Consequences | Good | Directory-listing tests checked: only `test_system.py:244` breaks. `test_status.py:372-377` globs and unlinks every `*.lock` before `status`, so still passes (comment "the one `init`'s sync left" becomes plural). `test_interrupted.py:84` stops before any sync, so no `state.lock`. `init`'s "already set up" check (`init.py:324-333`) is `find_system`, and `sweep_asides` (`init.py:213`) only looks at `.repos-manifest-tmp-*` in the system root; neither lists `.repos-manifest/`. |
| Principle alignment | Needs work | "Test what breaks": the two-process test as described likely passes on unfixed code (finding 1). |
| ADR compliance | Good | ADR-0017 and ADR-0022 handled: the part's design changes in the same PR. |
| ROS conventions | N/A | Workspace tool. |

Lock order checked: the only nesting is build lock (`sync.py:408`) then state lock inside `put_distro_state`; `config.lock` is taken only in `add_distro.py:156` and released before `sync_distros` (`add_distro.py:179`); nothing takes another lock while holding the state lock. No cycle. Design line 251 is about `config.lock` and stays true.

### Findings

1. **[Principle alignment]** — Two-process test does not reliably fail without the fix. A lost update heals itself: each `put_distro_state` writes the worker's whole in-memory entry, so a stale overwrite of A's entry is undone by A's next put; only the very last writes racing would leave the final file wrong. Checking "both distros' last entries" at the end will mostly pass on unfixed code. Make each worker read `state.yaml` back right after every put and record a failure when its own entry is not what it just wrote (with the lock, any later writer read the file after that replace, so this holds; without it, it breaks often), then assert zero failures. Confirm the failure on unfixed code as the plan says; if it still does not fail reliably, drop the test and rely on the in-process one.
2. **[Consequences]** — The state-lock wait runs with SIGINT/SIGTERM/SIGHUP blocked: all three callers call `put_distro_state` inside `signals_held()` (`sync.py:249` path via `record`, `sync.py:364-366`, and the other two), which uses `pthread_sigmask` (`output.py:267`). A holder stopped mid-hold (Ctrl-Z, `kill -STOP`) leaves the other sync unkillable except by SIGKILL. Either take the lock before signals are held (callers wrap `signals_held` in `hold_state_lock`) or state the behaviour in the `hold_state_lock` docstring and the design sentence. Pick one in the PR.
3. **[Issue alignment]** — Serves line: name a workspace goal (`README.md#quality-of-the-work`) and anchors: `tools/repos-manifest/docs/design.md#the-system-directory` and `#more-than-one-distro`.

### Summary

The fix is right and complete in coverage; lock order is safe and the new file breaks only the one listed test. The two-process test needs a read-back check to fail without the fix, and the signals-held wait needs a decision.

### Recommended Actions

- [ ] Two-process test: per-put read-back check, assert zero mismatches; show it failing on unfixed code or drop it.
- [ ] Decide: take the state lock outside `signals_held`, or document that the wait holds stop signals.
- [ ] Fix the Serves line (goal `README.md#quality-of-the-work`, design anchors).
- [ ] Optional: pluralise the `test_status.py:373` comment.

## Checkpoint

**When**: 2026-12-01 08:17 -05:00
**After**: plan
**Decision**: revise
**Decided-by**: host (the plan review's three must-change items are mechanism)

Host directions for the revision: (1) the two-process test reads state.yaml back after each put and counts a mismatch with what it just wrote, asserting zero, and is shown failing on unfixed code; if it cannot be made to fail reliably there, it is dropped and the in-process test stands alone. (2) The wait for the state lock happens with signals blocked (callers run inside signals_held); this is stated in hold_state_lock's docstring and the design sentence, and the callers are not restructured. (3) The Serves line uses README.md#quality-of-the-work and the two design anchors the review names.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 08:30 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-624/plan.md` at `d0fa8178`

Revised after the plan review: the two-process test reads state.yaml back after each put and asserts zero mismatches (dropped if it cannot be shown failing on unfixed code); the signals-blocked lock wait is stated in the docstring and design sentence; Serves cites README.md#quality-of-the-work and the two design anchors; the test_status.py:373 comment is made plural.

## Checkpoint

**When**: 2026-12-01 08:18 -05:00
**After**: plan
**Decision**: proceed
**Decided-by**: host (manifest-work rule: one plan review)

The revised plan (d0fa8178) takes the plan review's three must-change items as the host directed; it is not sent to a second plan review.

## Implementation
**Status**: complete
**When**: 2026-12-01 08:25 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Branch**: feature/issue-624 at `f3506cfc`

First box of #624 only; the other seven are not touched.

- `system.py`: `_hold_flock` extracted from `hold_config_lock` (which now calls it); `STATE_LOCK_FILE = "state.lock"` and `hold_state_lock`, whose docstring states the lock order and that the wait happens with SIGINT/SIGTERM/SIGHUP blocked (all three `put_distro_state` call sites in `sync.py` run inside `signals_held()`, checked); `put_distro_state` reads, changes and replaces `state.yaml` inside it. Callers not restructured; no timeout or options.
- `test_system.py`: in-process test (a write waits while the lock is held, both entries kept); two-process test (spawn, 1000 writes each, read-back after every write, zero mismatches asserted); the directory-listing assert now expects `state.lock` and `state.yaml`. `test_status.py:373` comment made plural.
- `docs/design.md`: `state.lock` in the layout; the `state.yaml` paragraph drops the lost-update caveat and states the lock, its order, its hold, and the signals-blocked wait. Line 251 (about `config.lock`) left as is.
- On unfixed code (lock removed in the working tree only): the in-process test failed every run ("the write did not wait"); the two-process test failed 39/40 at 200 writes, 40/40 at 1000 (mismatches 1 to 21 per worker), so 1000 is kept (about 1.4 s with the lock; 0/20 failures with the lock).
- Tests run from the worktree with `PYTHONPATH=tools/repos-manifest/src` (confirmed `repos_manifest.__file__` is the worktree's): test_system 102, test_status 164, test_sync 36, test_sync_distros 27, test_add_distro 32, test_update_safety 69, test_clone 29: 459 passed. The rest of the repos-manifest suite was not run (CI's).
- The plan's Serves anchor `README.md#quality-of-the-work` exists (heading "### Quality of the work"); plan not edited.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 08:29 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: changes-requested

**Branch**: feature/issue-624 at `3d1de15e`
**Base**: main
**Depth**: Standard (reason: 6 files, ~100 lines of tool code plus the part's design text)
**Must-fix**: 1 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Cross-model: gemini ran (EXIT=0), codex ran (EXIT=0). Claude adversarial: no findings (it showed both new tests fail with the lock removed). Tests: test_system.py and test_status.py, 266 passed. flake8 clean on the changed Python.

### Findings
- [x] (must-fix) "can be ended only by SIGKILL" is false: SIGQUIT (Ctrl-\) is neither held by signals_held nor caught during a sync, so its default action ends the waiting process; say Ctrl-C, SIGTERM and SIGHUP do not end it, only a signal not held (SIGKILL, SIGQUIT) — `tools/repos-manifest/docs/design.md:353`, `tools/repos-manifest/src/repos_manifest/system.py:659`
- [x] (suggestion) Two-process test: a deadlocked or crashed worker is left running (non-daemon), so a regression can hang the run instead of failing; terminate and join survivors in a `finally` (gemini, codex) — `tools/repos-manifest/tests/test_system.py:297` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Two-process test: `start` is set before the spawned workers boot, so contention is weaker than it looks; a `context.Barrier(2)` makes both enter the loop together (gemini) — `tools/repos-manifest/tests/test_system.py:288` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) After the workers end, also assert state.yaml holds each distro's last entry (a final-write overwrite escapes the per-put read-back) (gemini, codex) — `tools/repos-manifest/tests/test_system.py:301` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) In-process test would still pass if `put_distro_state` read before taking the lock; change jazzy's entry while the writer is blocked to test read-under-lock directly (gemini) — `tools/repos-manifest/tests/test_system.py:257` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)

## Implementation
**Status**: complete
**When**: 2026-12-01 08:31 -05:00
**By**: Claude Code Agent (claude-fable-5-2)

**Branch**: feature/issue-624 at `adb3346c`
**Addressed**: Local Review (Pre-Push) at `3d1de15e` (2026-12-01 08:29 -05:00)
**Commits**: adb3346c

### Actions
- [x] (must-fix) false "can be ended only by SIGKILL" replaced with fewer claims: the wait happens with SIGINT, SIGTERM and SIGHUP held, so Ctrl-C does not end a waiting sync until the lock is free (verified against `_SWAP_SIGNALS` / `signals_held` in `output.py`) — `tools/repos-manifest/docs/design.md:351`, `tools/repos-manifest/src/repos_manifest/system.py:657`
- [x] (suggestion) two-process test: terminate and join surviving workers — `tools/repos-manifest/tests/test_system.py:297` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) two-process test: Barrier(2) for real contention — `tools/repos-manifest/tests/test_system.py:288` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) assert each distro's last entry in state.yaml after the workers end — `tools/repos-manifest/tests/test_system.py:301` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) in-process test: change jazzy's entry while the writer is blocked — `tools/repos-manifest/tests/test_system.py:257` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)

### Checks
- `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest tools/repos-manifest/tests/test_system.py -q`: 102 passed in 2.01s
- No script in `.agent/scripts/` changed, so no script suite ran; the full pre-commit pass is left to the host.

## Checkpoint

**When**: 2026-12-01 08:31 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (manifest-work rule: fix pass, no second round)

The full pre-commit pass on the branch's changed files passed (exit 0, no SKIP) at 678b3a79. The one must-fix (the false "can be ended only by SIGKILL" in the design text and the hold_state_lock docstring) was fixed in adb3346c and is not sent to a second review round. Outside reviewers in the round: Gemini ran, Codex ran, both with findings of substance. Copilot: not requested (owner, 2026-11-30).

Suggestions, deferred by the fix pass, for the owner at the merge question:

- **S1** In the two-process test, terminate and join any worker still running in a finally, so a deadlocked worker fails the test instead of hanging it — tools/repos-manifest/tests/test_system.py:297.
- **S2** Use a Barrier(2) instead of an Event set before the spawned workers have started — tools/repos-manifest/tests/test_system.py:288.
- **S3** After the workers end, assert that state.yaml holds each distro's last entry — tools/repos-manifest/tests/test_system.py:301.
- **S4** In the in-process test, change the other distro's entry while the writer is blocked, so the test shows the read happens under the lock — tools/repos-manifest/tests/test_system.py:257.

## Local Review
**Status**: complete
**When**: 2026-12-01 08:33 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: approved

**PR**: #633 at `6799b165`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

Codex ran (EXIT=0) on the final diff alone. It rated one finding must-fix; checked against the source and downgraded to a suggestion: a `state.lock` that cannot be opened makes `put_distro_state` fail after a clone is renamed into place, but that is the same failure class as a `state.yaml` write failing there before this change, the sync reports it ("the clone is in place but was not recorded", `sync.py:246-257`), and in Codex's own scenario (a lock made under a restrictive umask by another user) the sync's earlier read of `state.yaml` and its `build-<distro>.lock` open (same 0o666 open, `system.py:539`) fail first. Lead checks: `put_distro_state` is the only writer of `state.yaml` (`system.py:513`); all three callers in `sync.py` (247, 366, 483) run it inside `signals_held()`, so the design and docstring claim about held signals holds; `test_system.py -k state`: 26 passed.

### Findings
- [ ] (suggestion) A `state.lock` that cannot be opened is found only after the clone rename or remote change; opening it (or checking it) before those changes would fail earlier, with nothing changed — `tools/repos-manifest/src/repos_manifest/system.py:507`
- [ ] (suggestion) The two-process test leaves live non-daemon workers if the queue get or join fails; terminate and join survivors in a `finally` so a deadlock regression fails instead of hanging pytest — `tools/repos-manifest/tests/test_system.py:297`
- [ ] (suggestion) The no-lost-update guarantee holds only when every writer is this version; an older `repos-manifest` running at the same time can still drop an entry (one line in the design) — `tools/repos-manifest/docs/design.md:350`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 08:35 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Reviews-read**: none

**PR**: #633 at `0c5973d`
**Sources**: 3 (Local Review (Pre-Push) @ `3d1de15` (fix pass adb3346c), Local Review @ `6799b16` (covers 0c5973d via bookkeeping), CI rollup); no PR reviews or comments; Copilot not requested (owner, 2026-11-30)
**Cross-source confirmations**: 1 (terminate-in-finally: pre-push gemini+codex and the cold read)
**CI**: pending

Pre-push must-fix (false "only SIGKILL" claim) is fixed in adb3346c: design.md:351-353 and the hold_state_lock docstring now say only that SIGINT, SIGTERM and SIGHUP are held. The cold read's downgrade of Codex's must-fix holds, checked independently: an unopenable `state.lock` raises ManifestError from `_hold_flock` (system.py:626-628), caught in the clone path (sync.py:254-257, "the clone is in place but was not recorded: ...state.lock: cannot be opened: ...") and the update path (sync.py:390-393), so it is reported, never silent, and nothing is lost. One route is new and not covered by the cold read's "same failure class" argument: after a sync run as root under umask 022, `state.yaml` is 0644 (readable, and still replaceable by rename in the user's directory) but `state.lock` is 0644 root-owned, so the O_RDWR open fails where the old code succeeded. That route is reported loudly, the same root run already leaves its distro's build lock and clones root-owned, and failing early is the open suggestion below; it stays a suggestion.

### Findings
- [x] (cross-confirmed) Two-process test: terminate and join surviving workers in a `finally`, so a deadlock regression fails instead of hanging pytest — `tools/repos-manifest/tests/test_system.py:297` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))
- [x] (suggestion, Local Review) Open or check `state.lock` before the clone rename or remote change, so an unopenable lock (e.g. root-owned after a `sudo` sync) fails with nothing changed — `tools/repos-manifest/src/repos_manifest/system.py:507` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))
- [x] (suggestion, Local Review (Pre-Push)) Use a `Barrier(2)` instead of an Event set before the spawned workers boot — `tools/repos-manifest/tests/test_system.py:287` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))
- [x] (suggestion, Local Review (Pre-Push)) After the workers end, assert state.yaml holds each distro's last entry — `tools/repos-manifest/tests/test_system.py:300` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))
- [x] (suggestion, Local Review (Pre-Push)) In-process test: change jazzy's entry while the writer is blocked, so it shows the read happens under the lock — `tools/repos-manifest/tests/test_system.py:259` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))
- [x] (suggestion, Local Review) Design: the no-lost-update guarantee holds only when every writer is this version — `tools/repos-manifest/docs/design.md:347` (deferred: owner answered merge; recorded on issue 624 (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478))

### False positives
- (Codex, via Local Review @ `6799b16`) unopenable `state.lock` after the clone rename as must-fix — downgraded, not dismissed: the failure is reported (sync.py:254-257, 390-393) and loses no data; kept as the suggestion above.

## Checkpoint

**When**: 2026-12-01 09:17 -05:00
**After**: merge
**Decision**: merge
**Decided-by**: owner

Asked "Merge pull request 633?" with the six open suggestions listed (F1-F6), CI at 10 of 10 passing and the cold read approved, the owner answered: "Merge (Recommended)". This answers the findings checkpoint as well: the six suggestions are deferred. They are recorded as a comment on issue 624 itself (https://github.com/rolker/agent_workspace/issues/624#issuecomment-7314009478), which stays open, instead of in a new follow-up issue; the owner was told so in the question.
