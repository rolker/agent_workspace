# Plan: repos-manifest add-distro: suggestions deferred from pull request #623 (first box only)

## Issue

https://github.com/rolker/agent_workspace/issues/624

## Context

`put_distro_state` (`tools/repos-manifest/src/repos_manifest/system.py:503`) reads `state.yaml`, sets one distro's entry and `replace_file`s the whole file with no lock. Callers hold only the per-distro build lock, so two syncs of different distros can interleave and the later replace drops the other's entry (a lost update; the file is never torn). This drive covers only the first of the issue's eight boxes; the other seven are not touched and the PR says "Part of #624".

## Approach

1. **Lock helper** — in `system.py` extract `_hold_flock(path)` (a context manager: open with `O_RDWR|O_CREAT|O_CLOEXEC|O_NOFOLLOW`, blocking `LOCK_EX`, same two `ManifestError` texts, close in `finally`) from the body of `hold_config_lock`; `hold_config_lock` becomes a call to it.
2. **State lock** — add `STATE_LOCK_FILE = "state.lock"` and `hold_state_lock(system)` using the helper; docstring: held only for the read, change and rename of `state.yaml`, takes no other lock while held. It also states that every caller runs `put_distro_state` inside `signals_held()` (`output.py:267`), so the wait for the lock happens with SIGINT/SIGTERM/SIGHUP blocked: a sync waiting on a lock holder that is stopped (Ctrl-Z, `kill -STOP`) can only be ended with SIGKILL. The callers are not restructured; the hold is short (one read and one rename).
3. **Use it** — wrap the `_read_state_data`, the change and `replace_file` in `put_distro_state` in `with hold_state_lock(system):`. Covers all three callers (`sync.py:366,442,483`), which already hold a distro lock, so the order is distro lock then state lock, never the reverse.
4. **Tests** (`tools/repos-manifest/tests/test_system.py`):
   - in-process: put A's entry; hold `hold_state_lock`; start `put_distro_state` for B in a thread; assert it has not finished after a short wait (without the fix it finishes at once); release; join; assert A's and B's entries are both in `state.yaml`.
   - two-process: `multiprocessing` (spawn) two workers, each doing e.g. 200 puts for its own distro. Right after every put the worker reads `state.yaml` back and counts a mismatch when its own distro's entry differs from what it just wrote (a stale overwrite by the other worker shows here, where an end-of-run check would be healed by the next put); the test asserts zero mismatches in both workers. The implementer must show it failing on the unfixed code (temporarily without the fix via a WIP commit, not `git stash`, run repeatedly). If it cannot be made to fail reliably there, the test is dropped and the in-process test stands alone.
   - make the comment at `tests/test_status.py:373` plural ("the ones `init`'s sync left").
   - update `test_writing_one_distros_state_leaves_the_others_as_they_were`: its last assert lists the directory as only `state.yaml`; it becomes `["state.lock", "state.yaml"]` sorted. Grep other tests that list `.repos-manifest/` contents and fix them.
5. **Design** — `tools/repos-manifest/docs/design.md`: add `state.lock` to the layout listing (line ~29); add to the `add-distro`/lock text and the `state.yaml` paragraph (~318) a sentence that `state.yaml` is replaced under `.repos-manifest/state.lock`, taken inside a distro's lock, held only for one read and one rename, never while taking another lock; and that the wait happens with SIGINT/SIGTERM/SIGHUP blocked (callers run inside `signals_held()`), so a waiting sync whose lock holder is stopped can only be ended with SIGKILL; adjust line 251 ("never together with a distro's lock") only if it is read as covering this one.
6. **Run** — `PYTHONPATH=tools/repos-manifest/src /home/roland/agent_workspace/.venv/bin/pytest tools/repos-manifest/tests/test_system.py`, then `test_sync.py`, `test_sync_distros.py`, `test_add_distro.py`, `test_update_safety.py`, `test_clone.py` with the same PYTHONPATH; pre-commit on the changed files only (full suite pass is left to CI).

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/system.py` | `_hold_flock`, `STATE_LOCK_FILE`, `hold_state_lock`, wrap `put_distro_state` |
| `tools/repos-manifest/tests/test_system.py` | two new tests (the two-process one dropped if it cannot be shown failing); directory-listing assert updated |
| `tools/repos-manifest/tests/test_status.py` | comment at line 373 made plural |
| `tools/repos-manifest/docs/design.md` | state lock in layout and lock text |

## Prior Art

`hold_config_lock` is the same pattern (blocking flock around a read-and-replace); reused through the shared helper. Reusing `config.lock` itself is rejected: its docstring says it is never held with a distro lock, and it would couple config edits to sync writes.

## Serves

Goal `README.md#quality-of-the-work` (no update is lost); design sections `tools/repos-manifest/docs/design.md#the-system-directory` and `tools/repos-manifest/docs/design.md#more-than-one-distro`.

## Design Picture

Changes the part's own design: `tools/repos-manifest/docs/design.md` layout listing and lock text, in this PR (ADR-0017). No change to the root design.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One lock, no timeout, stale handling or option; blocking flock auto-releases on process death |
| Keep one current design | Design doc updated in the same change |
| Verify before claiming | Tests run with `PYTHONPATH` on the branch's source; the new tests are shown failing without the fix |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Step 5 |
| ADR-0022 | Yes | The part's own design is the one changed |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| a new file in `.repos-manifest/` | tests that list the directory; design layout | Yes |
| `hold_config_lock` body | its docstring stays true | Yes |

## Open Questions

- The state lock file persists after use and shows in `.repos-manifest/` like `config.lock`; confirm `status`/`sync` do not treat unknown files there as an error (checked in step 4/6 by the existing suites).
- No further correctness need found: a killed holder releases the flock, so no stale-lock handling is needed.

## Estimated Scope

Single PR, "Part of #624".
