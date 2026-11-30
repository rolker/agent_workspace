# Plan: repos-manifest: test_ctrl_c_during_the_swap fails intermittently in CI, leaving .out.old-* behind

## Issue

https://github.com/rolker/agent_workspace/issues/616

## Context

`write_output` (`tools/repos-manifest/src/repos_manifest/output.py`) holds SIGINT, SIGTERM and SIGHUP
(`signals_held`, `pthread_sigmask`, lines 251-262) only for the two renames (`with signals_held():`, line 362).
`signals_end_the_run` (`signals.py`) installs a handler that raises `Stopped`, a `BaseException`, from the Python
signal handler. A signal blocked by `pthread_sigmask` is delivered when the mask is restored, but Python runs the
handler at its next eval-breaker check, which can be after `signals_held` has exited and inside the `finally`
(line 372). There, `Stopped` is not caught by the `except OSError` clauses and the cleanup stops where it is.
Failed CI job: swap completed, stop reported, `.out.old-*` left (the previous output, aside, still marked).

Verified against the source: the review's reading holds. The catch-and-finish form works with one difference:
the window is not only inside `_discard_previous_output`. A `Stopped` landing anywhere in the `finally` after the
swap, before the discard has finished (the `os.path.lexists`, `new.exists()` or `old.exists()` checks, or the
discard's `mkdtemp`, `os.rename`, `_remove_ours`) leaves the previous output behind. So the catch goes around the
whole cleanup in the `finally`, not only around the one call. The cleanup is safe to run twice: each step
tests the disk (`lexists(out)`, `new.exists()`, `old.exists()`), and `_discard_previous_output` renames to a
`.new-` name before removing, so a half-done first pass is finished by the second.

## Approach

1. **Move the body of the `finally` into a local function `cleanup()`** (rename-back if `--out` is missing,
   remove `new`, discard `old`; `old` becomes `nonlocal`). No change to what it does.
2. **Run it once, and again if `Stopped` interrupts it**: `try: cleanup()` / `except Stopped as stop: cleanup(); raise stop`.
   The stop is delivered after the cleanup is finished, with the same exit status and message (the CLI's `_stopped`
   reads the disk: new output in place).
3. **A second interrupt during the finishing pass** is not swallowed: the signals-end-the-run handler is still
   installed, so a second `Stopped` propagates out of the second `cleanup()` and ends the run at once, as a second
   Ctrl-C should. What may then be left is what a killed run leaves: a marked `.<name>.old-*` or `.new-*` directory
   that the next `resolve` to the same place sweeps (`_sweep_leftovers`). The output itself is the new one.
   The signals-held region stays "the two moves".
4. **Tests** in `tools/repos-manifest/tests/test_output.py`, next to `test_ctrl_c_during_the_swap_...` (left as it is, no sleep, no retry):
   - `Stopped(SIGINT)` raised once from a patched `output._discard_previous_output` (first call raises, later calls run the real one):
     assert exit status 128+SIGINT, stderr is the "stopped by SIGINT after --out ... was replaced by the new output" line,
     `out/layers.txt` is the new output, and the directory holds only the manifest and `out`. Fails before the fix (`.out.old-*` left).
   - `Stopped` raised from the patched function on every call: the run ends with 128+SIGINT, the new output is in place, and a later `resolve` to the same place
     succeeds and leaves no `.out.old-*`/`.out.new-*` (the leftover is swept).
   - The same stop raised earlier in the `finally` (a patched `Path.exists` that raises once, so it lands before the discard call): same assertions.
   Run: `PYTHONPATH=tools/repos-manifest/src /home/roland/agent_workspace/.venv/bin/pytest tools/repos-manifest/tests/test_output.py`; check the new tests fail on the unfixed code first.
5. **Design text** (`tools/repos-manifest/docs/design.md`, `resolve` paragraph, about line 636): the sentence "held during the two moves and
   delivered after them" stays true; add one sentence that a stop delivered while the previous output is being removed lets the removal finish first, then ends the run.

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/output.py` | `finally` body into `cleanup()`, run again on `Stopped`, then re-raise |
| `tools/repos-manifest/tests/test_output.py` | Deterministic tests (stop inside the discard, repeated stop, stop before the discard) |
| `tools/repos-manifest/docs/design.md` | One sentence in the `resolve` paragraph |

## Prior Art

Same codebase: `build.py` closes its own finally with `stops_held()` around handler restore, and `signals_held` already
guards the two renames. Holding the signals over the cleanup (the review's other option) was rejected by the host's checkpoint:
it changes the documented held region; the catch keeps it. No outside practice needed.

## Serves

Workspace goal "Quality of the work" (a flaky test and a silent leftover); `tools/repos-manifest/docs/design.md#resolve`.

## Design Picture

No change to how the parts fit. The `resolve` paragraph of `tools/repos-manifest/docs/design.md` gains one sentence (step 5).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Quality of the work | Fix the tool, with a test that fails before it; the existing test is not loosened |
| Keep one current design | Design sentence added in the same PR |
| Only what's needed | One function wrapped; no change to the signal-holding |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0013 | Yes | Plan Authored entry |
| ADR-0017 | Yes (small) | The part's design sentence is updated with the code |
| ADR-0022 | Yes | The design is the part's own `tools/repos-manifest/docs/design.md` |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `write_output` interrupt handling | `docs/design.md` `resolve` paragraph | Yes |
| Same pattern elsewhere | see below | No, follow-up |

Same-pattern check (read, nothing changed): `output.py`'s `finally` is the only place where cleanup of work that was
done in a held region can still be reached by a late `Stopped` and then leaves a hidden directory behind.
- `sync.py` line 259 (`_remove_temporary(temporary)` after the held clone rename) and `init.py` line 276 (`rmtree(aside)` after the held rename): the same shape,
  but the thing they remove has already been renamed away on the success path, so a late stop leaves at most an empty temporary directory; named for a follow-up.
- `system.py` `replace_file`: `os.replace` is atomic and the `finally` only unlinks a temporary that no longer exists after success; a late stop leaves nothing.
- `sync.py` 365/482/547, `update.py` 160, `init.py` 273, `build.py` (`stops_held` already covers the handler restore): the held region is the whole write; no cleanup after it.

## Open Questions

None.

## Estimated Scope

Single small pull request (about 20 lines of code, about 60 of tests, one sentence of design). "Closes #616".

## Decisions made (owner may veto)

- Catch around the whole cleanup in the `finally`, not only around `_discard_previous_output`, because a stop can land just before the discard call. Undo cost: revert one function wrap.
- The cleanup runs a second time (not "resume in place"), relying on its disk checks; undo cost: none beyond the same wrap.
- A second interrupt during the finishing pass ends the run at once; the next `resolve` sweeps what is left. Undo cost: a few lines (catch a second time).
- The design sentence is added although the existing one stays true. Undo cost: delete one sentence.
