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
