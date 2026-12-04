# Plan: Nightly test-suite check: run a root's tests on this machine on a schedule, starting with the workspace

## Issue

https://github.com/rolker/agent_workspace/issues/693

## Context

The background-check runner (#644) runs checks nightly and the sit-rep reads `results.json`. Only
`done_not_closed` exists. The owner wants a scheduled run on this machine to replace waiting on GitHub
CI. This issue adds a generic `test_suite` check and switches it on for the workspace; projects are #694.
The contract forbids a check from writing to a repo or fetching, so the tests run in a copy under
`$BG_STATE`, and something other than the check must make origin's refs current.

## Approach

1. **Measure first** — in a fresh `git clone --local` of main (no worktree, no `.venv` symlink, no git
   identity set), run `run_script_tests.sh` and record wall time, the disk the clone and the run use, and
   anything the suites need (`.venv`, git identity, worktree layout). Anything missing is fixed in the
   check's environment (set `GIT_AUTHOR_*`/`GIT_COMMITTER_*` and `HOME` inside the copy) or, if a suite
   leans on the layout, in that suite; the findings go in the check's doc section. `timeout` = measured
   time x 3, inside `background_run_limit` (default 7200 s).
2. **Fetch before the checks (the host's decision)** — `background_checks.sh run` does one bounded
   (120 s) `git -C "$WS_MAIN" fetch --quiet origin` before the first backstop snapshot, workspace main
   checkout only. A failure is not fatal: it is noted in the run's result (the checks then test main as
   last fetched, and the finding says which commit). A fetch writes only `refs/remotes/origin/*` (default
   refspec; `refs/bugs` is not fetched), which the backstop does not compare (HEAD, index, status, diff,
   checked-out branch ref); a test confirms the main checkout's snapshot is unchanged across the fetch.
   The runner header and the "Read-only" section of `background_checks.md` and the design section state
   it: the check never fetches, the runner does. `--dry-run` fetches nothing.
3. **The check `.agent/background_checks/test_suite`** — `describe`: no `needs`, `timeout` from step 1,
   summary. `run`: resolve the default branch's commit of the root's repo from `BG_REPOS` with read-only
   git (`origin/HEAD`, else `origin/main`); skip (75, reason) when none resolves. `git clone --local
   --no-checkout` into `$BG_STATE/work`, `git checkout --detach <sha>`, run the root's test command
   there under `timeout` stopping at `BG_DEADLINE`, remove the copy on exit (disk is held only while it
   runs). The command is read from a per-root hook so #694 only adds a source: the workspace's is
   `.agent/scripts/tests/run_script_tests.sh`; a root with no known command skips with
   `no test command`. Output goes to `$BG_OUT/tests.log`.
4. **Findings and state** — on failure, one finding: `id` = the full commit sha, `verdict`
   `tests failed`, title "Nightly tests on main failed at <short sha>", summary naming the failing
   suites and their first lines (from the runner's `===== FAILED: <suite>` banners), evidence = the
   repo, sha and log note. `$BG_STATE/failing` holds `sha first_seen`; the same sha again keeps its
   `first_seen`; a new failing sha takes today's date. A pass removes the file and writes no finding
   (a pass clears it). A cut by `BG_DEADLINE` or a clone failure exits non-zero or 75 (never a "tests
   failed" finding), so the sit-rep reads it as failed or skipped. `counts.json`: `suites`, `failed`, `seconds`. The commit tested is the first line of `tests.log`, in the finding's evidence on failure, and in `$BG_STATE/last_pass` (`sha date`) on a pass, so a pass is still traceable.
5. **Sit-rep wording** — run `sitrep_background.sh` on a fixture result with a `test_suite` finding and
   check the line reads plainly (title and summary reach Problems). Adjust the finding text, not the
   reader, unless the reader cuts it.
6. **Tests** — `.agent/scripts/tests/test_test_suite_check.sh` (`chmod +x`), using a fixture repo with a
   tiny stub test command via a test hook (`BG_TEST_SUITE_CMD`, ignored outside tests is not possible,
   so it is read only when `BG_TEST_SUITE_ALLOW_CMD=1`): pass; fail; same commit again keeps
   `first_seen`; pass after fail clears; new failing commit; main checkout unchanged (HEAD, index,
   status, no new files, no `.git` object change beyond none) after a run; copy removed; skip with no
   origin; deadline cut is not a failure finding. Runner test additions in `test_background_checks.sh`
   for the fetch (current ref, failure tolerated, backstop quiet, dry-run no fetch). No real systemd
   unit is installed, enabled or reloaded and the real `~/.claude` is untouched (`--unit-dir` scratch,
   `HOME` redirected).
7. **Docs and consequences** — a `test_suite` section in `.agent/knowledge/background_checks.md`
   (what it runs, copy method, measured cost, fetch note, finding shape, how to adapt it, #694);
   `docs/design.md#background-checks` gains the check and the runner's fetch (ADR-0017); the roadmap
   Path 3 line's Check cell gets a check (its grammar from the neighbouring rows);
   `.agent/settings.local.example` notes `test_suite` for `background_checks` and the run limit;
   `background_checks_timer.sh` header needs no change (the fetch is in the runner).
8. **Owner step, not done here** — in the PR description: set `background_checks=done_not_closed
   test_suite` in `.agent/settings.local`, then `background_checks_timer.sh install --enable`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/background_checks/test_suite` | New check |
| `.agent/scripts/background_checks.sh` | Bounded fetch before the first snapshot; header note |
| `.agent/scripts/tests/test_test_suite_check.sh` | New suite (executable) |
| `.agent/scripts/tests/test_background_checks.sh` | Fetch cases |
| `.agent/knowledge/background_checks.md` | Check section; Read-only note on the runner's fetch |
| `docs/design.md` | Background checks section: second check, runner fetch |
| `docs/roadmap.md` | Path 3 line Check cell |
| `.agent/settings.local.example` | Setting notes |

## Prior Art

`done_not_closed` for the contract, state use and finding shape; `run_script_tests.sh` already prints
per-suite FAILED banners and sets its job count; `git clone --local` hardlinks objects (rejected:
`git archive`, which loses the git state some suites need; running in a worktree, which breaks the
read-only backstop). GitHub CI is left as is.

## Serves

Trust, control and information (README workspace goals), and "A safeguard has to earn its cost":
`docs/design.md#background-checks`.

## Design Picture

Alters it: `docs/design.md#background-checks` gains the `test_suite` check and the runner's pre-run
fetch, in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Test what breaks | Own suite; fresh-copy measurement in step 1 |
| Know whether it works | Fetch before run; tested sha recorded; failed vs skipped vs tests failed kept apart |
| Enforce what matters, as simply as possible | One check file, one runner step, no new store |
| A change includes its consequences | Step 7 |
| Leave a trail | Finding keyed by sha, first_seen kept |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Design section updated in the same PR |
| ADR-0016 | Watch | Paths from `BG_*`, never cwd |
| ADR-0011 | No | Project test command is #694 |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Runner fetches | Contract text, design, header, runner test | Yes |
| New check | Doc section, settings example, roadmap, design | Yes |
| Projects | Their test source, fetch of project repos | No, #694 |
| Merge gating | #550 | No, unchanged |

## Open Questions

- Fetch failure: noted and continues (chosen); the owner may prefer to skip the tests instead.
- The measured time may push `timeout` high; step 1 decides whether the nightly share is acceptable.

## Estimated Scope

Single PR.
