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
   leans on the layout, in that suite; the findings go in the check's doc section. Also choose the explicit `-j N`. `timeout` = about 2x the
   measured time, inside `background_run_limit` (default 7200 s).
2. **Fetch before the checks (the host's decision)** — `background_checks.sh run` does one bounded
   (120 s) `git -C "$WS_MAIN" fetch --quiet origin` before the first backstop snapshot, workspace main
   checkout only, non-interactive: `GIT_TERMINAL_PROMPT=0`, `GIT_SSH_COMMAND='ssh -o BatchMode=yes'`,
   `SSH_ASKPASS` unset, so no passphrase prompt or dialog (this machine's key needs its passphrase at
   each login, so an unattended fetch will often fail). As built after review: batch mode is added to
   the ssh command git would use (GIT_SSH_COMMAND, core.sshCommand, GIT_SSH), and the fetch is
   `git -c core.hooksPath=/dev/null fetch --no-tags --no-prune --no-prune-tags --refmap=
   --no-write-fetch-head --no-auto-maintenance --no-recurse-submodules origin
   '+refs/heads/*:refs/remotes/origin/*'`. Its outcome reaches every check through a new
   contract variable `BG_FETCH` (`ok`, or `failed: <reason>`, reason cleaned and cut; `not fetched` for
   a root the runner does not fetch), added to the
   `run` table of `background_checks.md`. A fetch writes only `refs/remotes/origin/*`; the backstop does
   not compare them, and a runner test confirms the main checkout's snapshot is unchanged across the
   fetch. The check never fetches; the runner header, "Read-only" section and design section say so.
   `--dry-run` fetches nothing.
3. **The check `.agent/background_checks/test_suite`** — `describe`: no `needs`, `timeout` about 2x the
   step 1 time, summary. `run`: resolve the default branch's commit from `BG_REPOS` with read-only git
   (`origin/HEAD`, else `origin/main`); skip (75, reason) when none resolves or no test command. Then:
   - `BG_FETCH` not `ok` and the sha last passed (`$BG_STATE/last_pass`): exit 75, reason
     `fetch failed (<reason>); <short sha> already tested <date>: passed`, which the sit-rep shows on
     the check's line.
   - `BG_FETCH` not `ok` and the sha last failed (`failing`, with the finding kept in `failing.json`):
     exit 0 with that finding again, its `first_seen` kept and its summary ending `(not re-run: <the
     fetch reason>; last tested <date>)`, so a known failure stays in the sit-rep's Problems (a skipped
     check's findings are not shown). Changed from exit 75 after the pre-push review.
   - `BG_FETCH` not `ok` and the sha is untested: run, and say "<branch> as last fetched" in the
     first line of `tests.log` and, on a failure, in the finding's summary (a pass writes no finding,
     and `last_pass` keeps only `sha date`).
   - `git clone --no-checkout --no-hardlinks --template=` into `$BG_STATE/work` (as built: `--local`
     refuses to copy across file systems; `--no-hardlinks` keeps the main checkout's objects out of a
     suite's reach, the host's decision; no template hooks; a source's alternates repacked in and
     dropped), its git calls with the work home's config and `core.hooksPath=/dev/null`; `git
     checkout --detach <sha>`; set the copy's `origin` to the main checkout's raw `remote.origin.url`
     (no insteadOf, credentials stripped) with its push URL set to an invalid value
     (`no-push://disabled`), read back, so nothing a suite does can write the real repo; any failed
     step fails the check before a test runs.
   - Isolation, always: the command runs with cwd = the copy, `env -i`-style clean environment plus
     PATH, and `HOME`, `TMPDIR`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_STATE_HOME` and
     `GIT_CONFIG_GLOBAL` inside `$BG_STATE/work-home`, `GIT_CONFIG_NOSYSTEM=1`, a git identity set
     there, `GH_TOKEN`, `GITHUB_TOKEN`, `SSH_AUTH_SOCK` and `SSH_ASKPASS` unset, so a suite or a script
     it calls cannot resolve the real `~/.claude/agent-workspace-root`, `~/.config/gh` or the real main
     checkout. Step 1 shows what the suites need from the environment; the list is adjusted there.
   - Command: `run_script_tests.sh -j <N>` with an explicit job count measured in step 1 (not the
     CPU-derived default), under `timeout --foreground -k 10` (as built; 30 in the first draft, now well
     under the runner's 30-second grace) bounded by `BG_DEADLINE`, with a trap that
     forwards TERM/INT/HUP to the runner's PID (which TERMs its suites' groups, each started under
     `set -m`) and the check waits for it to exit before removing the copy and the work home, so a cut
     or the runner's TERM leaves no suite running (as built: a stop waits 10 s, then KILLs; leftovers
     are reaped by an environment mark, kept in `$BG_STATE/run.mark` so a check killed outright has
     them reaped by the next run). Output goes to `$BG_OUT/tests.log`.
   - The command's source is a per-root function so #694 only adds a source: the workspace's is
     `.agent/scripts/tests/run_script_tests.sh`. `BG_TEST_SUITE_CMD` swaps the command and is
     test-only: named so in the check's header, never set by the runner or the timer, read only from the
     test's environment.
4. **Findings and state** — on failure, one finding: `id` = the full commit sha, `verdict`
   `tests failed`, title "Nightly tests on main failed at <short sha>", summary naming the failing
   suites and their first lines (from the `===== FAILED: <suite>` banners; "main as last fetched" added
   when `BG_FETCH` failed), evidence = repo, sha, log note (`$BG_STATE/failing.log`). `$BG_STATE/failing`
   holds `sha first_seen last_tested` (as built), `failing.json` the finding, and a failure removes
   `last_pass`;
   the same sha again keeps its `first_seen`; a new failing sha takes today's date. A pass removes it,
   writes no finding (a pass clears), and records `$BG_STATE/last_pass` (`sha date`). A cut by
   `BG_DEADLINE` or a clone failure exits non-zero or 75 (never a "tests failed" finding).
   `counts.json`: `suites`, `failed`, `seconds`. The tested commit is the first line of `tests.log`.
5. **Sit-rep wording** — run `sitrep_background.sh` on a fixture result with a `test_suite` finding and
   check the line reads plainly (title and summary reach Problems), and that a skipped `fetch failed (...)` reason shows under skipped checks, which makes a failed fetch visible. Adjust the finding text, not the
   reader, unless the reader cuts it.
6. **Tests** — `.agent/scripts/tests/test_test_suite_check.sh` (`chmod +x`), with a fixture repo and a
   stub command through `BG_TEST_SUITE_CMD` (test-only): pass; fail; same commit again keeps
   `first_seen`; pass after fail clears; new failing commit; fetch failed on a sha that passed skips
   with the reason, on one that failed carries its finding (exit 0); fetch failed on an untested sha runs and says "main as last fetched"; main checkout
   unchanged after a run (HEAD, index, status, ignored files); copy and work home removed; the copy's
   push URL refuses; isolation: a stand-in real `HOME` with a marker file and an
   `agent-workspace-root` pointing at a fixture main checkout comes out byte-identical and the fixture
   checkout gains no file, ignored ones included, while the stub prints its `HOME`, tokens and
   `SSH_AUTH_SOCK` into the log to show they are the sandbox values and unset; leftovers: a stub that
   starts a background `sleep` in its own group leaves no process after a `BG_DEADLINE` cut and after a
   TERM to the check, and the copy is gone. Runner tests in `test_background_checks.sh`: fetch updates
   the ref, `BG_FETCH` is `ok` or `failed: ...`, a failed fetch does not fail the run, the backstop is
   quiet, `--dry-run` fetches nothing, no prompt (`GIT_TERMINAL_PROMPT=0` seen by a stub ssh). No real
   systemd unit is installed, enabled or reloaded and the real `~/.claude` is untouched (`--unit-dir`
   scratch, `HOME` redirected).
7. **Docs and consequences** — a `test_suite` section in `.agent/knowledge/background_checks.md`
   (what it runs, copy method, isolation, measured cost, the run order from the setting's order and the share of `background_run_limit` it leaves `done_not_closed`, fetch and `BG_FETCH`, finding shape, how to adapt it, #694);
   `docs/design.md#background-checks` gains the check and the runner's fetch (ADR-0017); the roadmap
   Path 3 line's Check cell gets a check (its grammar from the neighbouring rows);
   `.agent/settings.local.example` notes `test_suite` for `background_checks` and the run limit;
   `background_checks_timer.sh` header needs no change (the fetch is in the runner).
8. **Owner step, not done here** — in the PR description: the choices for letting the fetch run unattended, named and not picked (an https remote with a token helper; an ssh agent socket the user service can reach; a passphrase-free deploy key), then set `background_checks=done_not_closed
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
| Runner fetches, `BG_FETCH` | Contract `run` table, text, design, header, runner test | Yes |
| New check | Doc section, settings example, roadmap, design | Yes |
| Projects | Their test source, fetch of project repos | No, #694 |
| Merge gating | #550 | No, unchanged |

## Open Questions

- Host decision taken: a failed fetch skips when the commit last passed, carries the known failure (exit 0, marked not re-run) when it last failed, else runs as "<branch> as last fetched" (undo: always run).
- Which unattended fetch choice the owner takes (PR owner step).

## Estimated Scope

Single PR.
