---
issue: 693
---

# Issue #693 — Nightly test-suite check: run a root's tests on this machine on a schedule, starting with the workspace

## Issue Review
**Status**: complete
**When**: 2026-12-04 14:43 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #693

### Scope Assessment

**Well-scoped?** Yes, with one open design point (below). One check file, one section of `background_checks.md`, the settings switch-on as an owner step; the project case is #694.
**Right repo?** Yes. The runner, the check directory and the sit-rep are workspace infrastructure; the project part is separated into #694.
**Serves**: Trust, control and information, and "A safeguard has to earn its cost" (a check that runs the suites on the owner's machine so a merge need not wait for GitHub CI) — `docs/design.md#background-checks`
**Design picture?** No change to the picture. The Background checks section lists `done_not_closed` as the first check; a second check is added there in the same PR (ADR-0017), and the roadmap Path 3 line gets its check. The owner's words are quoted in the issue and the roadmap, so no re-ask.
**Dependencies**: #644 (merged, runner, timer and sit-rep read); #694 follows. #550 (merge-without-CI choice) is separate; this issue does not change merge gating.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Enforce what matters, as simply as possible | OK | One check file in the existing contract; no new runner or store. |
| Test what breaks | Action needed | The check needs its own test (pass, fail, same-commit repeat, pass-clears, copy leaves the main checkout unchanged), and the plan must show the suites pass in a fresh copy of main, not only in a worktree (they may lean on `.venv`, the worktree layout or git identity). |
| Know whether it works | Action needed | The issue says the check tests "the default branch as last fetched", but the read-only contract forbids a check from fetching and nothing else fetches on a schedule. Main in this checkout can be days old, so a nightly pass would not mean main passes. The plan must decide who updates the ref (for example the timer script fetches before the run, or the check reads `origin/main` via a read-only `ls-remote` and clones from the remote) and record the commit tested in the finding or counts. |
| Leave a trail; start limits strict | Watch | A skipped or failed run (timeout, clone failure) must read differently from "tests failed" in the sit-rep; the runner already records skipped and failed apart. |
| A change includes its consequences | OK | Docs, design section, roadmap line and sit-rep wording are all in the issue's list. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 design document is the current picture | Yes | Background checks section gains the second check. |
| ADR-0011 adapter contract | Not here | Touches it only in #694 (a project's test command). |
| ADR-0016 session roots | Watch | The check runs for the `_workspace` root; keep paths from `BG_*`, not the cwd. |

### Consequences

- `docs/design.md#background-checks`, `.agent/knowledge/background_checks.md`, `.agent/settings.local.example` (the `background_checks` and `background_run_limit` notes), the roadmap Path 3 line.
- The sit-rep reads findings generically; the plan should confirm a `test_suite` finding's title and summary reach the "problems to know about" list as the issue's example wording.

### Recommendations

- Decide in the plan how the tested commit gets current (see Know whether it works), since the read-only contract rules out a fetch inside the check; the answer may be a fetch step in `background_checks_timer.sh`, which then needs its own note in the contract.
- Choose the copy method by measured cost: `git clone --local` shares objects by hardlink and is cheap; state the disk cost and the suite time (`run_script_tests.sh` default is parallel at a quarter of the CPUs), and set `timeout` from the measured time with margin inside `background_run_limit`.
- Set the finding `id` to the commit and keep the failing-commit state in `BG_STATE`, so a repeat on the same commit keeps its `first_seen`.

### Actions
- [ ] The check needs its own test (pass, fail, same-commit repeat, pass-clears, copy leaves the main checkout unchanged), and the plan must show the suites pass in a fresh copy of main, not only in a worktree (they may lean on `.venv`, the worktree layout or git identity).
- [ ] The issue says the check tests "the default branch as last fetched", but the read-only contract forbids a check from fetching and nothing else fetches on a schedule, so a nightly pass could be about a stale main. The plan must decide who updates the ref and record the commit tested.
- [ ] Decide in the plan how the tested commit gets current (see Know whether it works), since the read-only contract rules out a fetch inside the check; the answer may be a fetch step in `background_checks_timer.sh`, which then needs its own note in the contract.
- [ ] Choose the copy method by measured cost: `git clone --local` shares objects by hardlink and is cheap; state the disk cost and the suite time (`run_script_tests.sh` default is parallel at a quarter of the CPUs), and set `timeout` from the measured time with margin inside `background_run_limit`.
- [ ] Set the finding `id` to the commit and keep the failing-commit state in `BG_STATE`, so a repeat on the same commit keeps its `first_seen`.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 14:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review's actions change no scope; they are directions for the plan)
**After**: issue-actions
**Decision**: proceed

Directions for the plan, from the Issue Review:
- Stale main: the check itself stays read-only and never fetches. Something before it updates origin's refs: the plan picks where (the nightly runner or its timer, before the checks run), notes it in the contract, and the check records the commit it tested. A fetch writes only remote-tracking refs, which the backstop does not compare; the plan confirms that.
- Fresh copy: show the workspace's suites pass in a fresh copy of main (not a worktree), naming what they need (.venv, git identity, layout), and test the check itself: pass, fail, the same commit again, a pass clearing a failure, and the main checkout left unchanged.
- Copy method chosen by measured disk and time; timeout fits background_run_limit; finding id from the commit, state in BG_STATE; docs/design.md's background-check section updated in the same pull request (ADR-0017). Merge gating stays as it is (#550).

### Decisions made (owner may veto)
- A fetch of origin runs before the nightly checks, so the tests are of current main; the check itself still never fetches. Undoing it: tests run on main as last fetched by hand, which may be days old.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 15:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-693/plan.md` at `c8996459`

Generic `test_suite` check runs the root's tests in a `git clone --local` copy under BG_STATE at origin's default commit; the runner (not the check) does a bounded fetch of origin before the checks. Finding id is the commit, first_seen kept in BG_STATE; step 1 measures the fresh-copy suite time and needs before setting the timeout. Single PR; the owner switch-on step goes in the PR description.

## Plan Review
**Status**: complete
**When**: 2026-12-04 14:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #693 — Nightly test-suite check: run a root's tests on this machine on a schedule, starting with the workspace
**Plan**: `.agent/work-plans/issue-693/plan.md` at `c8996459`
**Branch**: `feature/issue-693`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One check, one runner step, one suite, docs; single PR. |
| Issue alignment | Good | Covers every Issue Review action (fresh-copy measurement, fetch owner, sha recorded, id = commit, first_seen in BG_STATE, own test). Serves: "Trust, control and information (README workspace goals), and 'A safeguard has to earn its cost': `docs/design.md#background-checks`" — goal and anchor exist. |
| File targeting | Good | Right files. `run_script_tests.sh` is not changed; fine unless step 1 finds a suite that leans on the layout. |
| Consequences | Good | Contract text, design, roadmap, settings example listed. A new env var in the contract (finding 3) adds a row to the `run` table in `background_checks.md`. |
| Principle alignment | Needs work | "Know whether it works": a pass on stale main is invisible (finding 3). "Test what breaks": isolation of the real home and leftover processes is not tested (findings 1, 2). |
| ADR compliance | Good | ADR-0017 design update in the same PR; ADR-0016 paths from `BG_*`. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment: isolation]** — Step 1 sets `HOME`/git identity only "if missing", after measuring. The suites run real workspace scripts, and those read `~/.claude/agent-workspace-root` (WS_ROOT idiom), `~/.config/gh` and git's global config; under the real `HOME` a suite or a script it calls can resolve the real main checkout and write there (for example under gitignored `worktrees/`, which the backstop's `git status` does not see) or reach GitHub with the owner's credentials. Also, a `git clone --local` copy's `origin` is the main checkout's path, so any `git push origin` in a suite writes the real repo's refs. Resolution: always run the command with `HOME`, `TMPDIR`, `XDG_CONFIG_HOME`/`XDG_CACHE_HOME`/`XDG_STATE_HOME` and `GIT_CONFIG_GLOBAL` pointed into `$BG_STATE/work` (`GIT_CONFIG_NOSYSTEM=1`, identity set there), `GH_TOKEN`/`GITHUB_TOKEN`/`SSH_AUTH_SOCK` unset, cwd = the copy, and the copy's `origin` set to the main checkout's origin URL with its push URL disabled (or the remote removed if step 1 shows no suite needs it). Test: a fake real `HOME` with a marker file and an `agent-workspace-root` pointing at a fixture "main checkout" is byte-identical after a run, and the fixture main checkout gains no file, ignored ones included.
2. **[Principle alignment: leftovers]** — The contract says a check leaves nothing running and the runner kills only the check's process group. Plain `timeout` puts itself and its child in a new process group, and `run_script_tests.sh` starts each suite under `set -m` in a group of its own, so a runner cut (or the check's own `BG_DEADLINE` cut) can leave suites running and writing after the backstop looked. Resolution: run the command with `timeout --foreground -k <grace>` (or trap TERM in the check and forward it to the runner's PID, which already TERMs its suites' groups), and wait for it to exit before removing the copy. Add a test: a stub command that starts a background `sleep` in its own group; after a deadline cut and after a runner TERM, no process of it is left and the copy is gone.
3. **[Principle alignment: Know whether it works / open question 1]** — Origin is `git@github.com:...` and this machine's ssh key needs its passphrase each login, so an unattended systemd fetch will usually fail; then every nightly pass is a pass on stale main, and a pass writes no finding, so nothing in the sit-rep says so. "Noted in the run's result" has no slot `sitrep_background.sh` reads (results.json schema 1 carries per-check entries only). Resolution: the fetch runs with `GIT_TERMINAL_PROMPT=0` and `GIT_SSH_COMMAND='ssh -o BatchMode=yes'` (no passphrase prompt or askpass dialog), and its outcome reaches the check through a new contract variable (for example `BG_FETCH=ok` or `failed: <reason>`; documented in the `run` table). The check then: fetch failed and the sha equals the last tested sha (pass or fail) → exit 75 with reason `fetch failed (<reason>); <short sha> already tested <date>`, which the sit-rep shows under skipped; fetch failed and sha untested → run, and say "main as last fetched" in the finding or skip reason. Answer to open question 1: run on stale main only when that commit is untested; otherwise skip with the visible reason. The PR description's owner step names what makes the fetch work unattended (an https remote with a token helper, or an agent socket the user service can reach).
4. **[Scope: timeout, open question 2]** — `background_run_limit` (7200 s) is shared with `done_not_closed`, which runs a model. "Measured x 3" may starve whichever check runs second. Resolution: set the timeout to about 2x the measured time, state in the doc section the order the checks run in (the setting's order) and the share it leaves `done_not_closed`, and pass an explicit job count (`-j N`) to `run_script_tests.sh` rather than the CPU-derived default, so the measurement holds on this machine at night.
5. **[File targeting: test hook]** — Step 6's sentence about `BG_TEST_SUITE_CMD` is garbled ("ignored outside tests is not possible, so..."). A variable that swaps the command run nightly is fine if the check's header names it test-only and the runner never sets it; say that plainly in the plan and the header.

### Summary

The approach (runner fetches, check tests a hardlinked copy, finding keyed by sha) is sound and answers the issue review. Three things must be settled before implementing: the suites run against a sandbox home and a copy that cannot write back to the real checkout, a cut leaves no suite running, and a failed nightly fetch is visible in the sit-rep instead of producing a silent stale pass.

### Recommended Actions

- [ ] Always sandbox the command's environment (HOME, TMPDIR, XDG_*, GIT_CONFIG_GLOBAL/NOSYSTEM, unset tokens and SSH_AUTH_SOCK, copy's origin unpushable) and test that the real home and main checkout are untouched (finding 1).
- [ ] Use `timeout --foreground` or a TERM-forwarding trap so a cut stops every suite group; test no process is left (finding 2).
- [ ] Non-interactive fetch; pass its outcome to the check through a documented variable; skip with a visible reason when the fetch failed and the commit was already tested, else run and say "as last fetched" (finding 3).
- [ ] Timeout about 2x measured, explicit `-j`, and the check order and budget share written in the doc section (finding 4).
- [ ] Reword the test-hook sentence; name the variable test-only in the check's header (finding 5).

## Checkpoint
**Status**: complete
**When**: 2026-12-04 14:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (3 must-fix, all mechanism; revise is the host's answer at plan)
**After**: plan
**Decision**: revise

Revise the plan to take all five points of the Plan Review at 59029f44: always isolate the run (sandbox HOME, TMPDIR, XDG, git config; tokens and ssh agent unset; the copy's origin made unpushable), with a test that a stand-in home and a fixture main checkout come out byte-identical; nothing left running after a cut or TERM, with a test; the fetch run non-interactively, its outcome passed to the check as a contract variable, and a failed fetch shown in the sit-rep; timeout about twice the measured time, an explicit job count, and the check order and shares of the run limit written down; the test-hook wording fixed.

On the fetch-failure question the host takes the review's answer: if the fetch failed and origin's commit was already tested, the check skips with a reason the sit-rep shows; if that commit was never tested, it runs and says "main as last fetched". The owner step in the pull request says how to let the fetch run unattended (this machine's ssh key needs its passphrase at each login), with the choices named, not picked.

### Decisions made (owner may veto)
- A failed nightly fetch on a commit already tested skips the tests and says why, rather than re-testing an old main. Undoing it: run the tests anyway and say "main as last fetched".

## Plan Authored
**Status**: complete
**When**: 2026-12-04 15:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-693/plan.md` at `2c81bd27`

Revised for the Plan Review's five points: always-sandboxed run (HOME, XDG, git config, tokens unset, unpushable origin) with a byte-identical test; TERM-forwarding, foreground-timeout run that leaves nothing running, tested; non-interactive fetch with a `BG_FETCH` contract variable, skip with a visible reason when the commit was already tested, else run as "main as last fetched"; timeout about 2x measured with explicit `-j` and run order and shares documented; test hook named test-only.

## Plan Review
**Status**: complete
**When**: 2026-12-04 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #693 — Nightly test-suite check: run a root's tests on this machine on a schedule, starting with the workspace
**Plan**: `.agent/work-plans/issue-693/plan.md` at `2c81bd27`
**Branch**: `feature/issue-693`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Still one PR; the additions are inside the same files. |
| Issue alignment | Good | Serves line unchanged and valid: "Trust, control and information (README workspace goals), and 'A safeguard has to earn its cost': `docs/design.md#background-checks`". |
| File targeting | Good | Unchanged and right. |
| Consequences | Good | `BG_FETCH` row added to the consequences and the contract's `run` table. |
| Principle alignment | Good | Previous findings 1-5 all taken (below). |
| ADR compliance | Good | ADR-0017 and ADR-0016 as before. |
| ROS conventions | N/A | Workspace plan. |

Previous findings: (1) isolation: always-on sandbox HOME/TMPDIR/XDG/GIT_CONFIG_GLOBAL, tokens and SSH_AUTH_SOCK unset, unpushable copy origin, byte-identical stand-in HOME test: taken. (2) leftovers: `timeout --foreground -k`, TERM-forwarding trap, wait before removal, background-sleep test: taken. (3) fetch: non-interactive, `BG_FETCH` contract variable, skip with visible reason on an already-tested commit, "main as last fetched" otherwise, sit-rep shows the skip, owner step lists unattended-fetch choices: taken. (4) timeout about 2x, explicit `-j`, order and budget share documented: taken. (5) test hook reworded, test-only in the header: taken.

### Findings

Minor, no must-fix:
1. **[Consequences]** — `BG_FETCH` is a contract variable every check gets, but the runner fetches the workspace main checkout only. Define its value for roots it does not fetch (for example `not fetched`) in the `run` table, so a project check in #694 never reads an empty value as `ok`.
2. **[Principle alignment]** — The check's own `timeout` should end early enough before `BG_DEADLINE` (its `-k 30` plus the copy removal) that the check, not the runner's cut, finishes the run; otherwise a long kill turns into the runner's `timeout after <n>s`. Either outcome is not a "tests failed" finding, so this is only about which reason the sit-rep shows.
3. **[Scope]** — The `env -i`-style environment drops `LANG`/`LC_*`; if step 1 shows a suite needing a UTF-8 locale, pass `LANG=C.UTF-8` through and note it in the doc section.

### Summary

The revision takes all five earlier points without bringing in anything new to fix first. The three notes above are for the implementer. Ready for implementation.

### Recommended Actions

- [ ] Define `BG_FETCH` for roots that are not fetched (finding 1).
- [ ] End the check's own timeout at `BG_DEADLINE` minus its kill grace and cleanup (finding 2).
- [ ] Keep a UTF-8 locale in the clean environment if step 1 shows it is needed (finding 3).

## Checkpoint
**Status**: complete
**When**: 2026-12-04 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review ready, 0 must-fix)
**After**: plan
**Decision**: proceed

Directions for the implementer, from the Plan Review at cce65305: give BG_FETCH a value for roots that are not fetched ("not fetched"), documented in the run table; the check's own timeout ends at BG_DEADLINE less its kill grace and the copy removal; pass LANG=C.UTF-8 through if the measurement shows a suite needs it, and say so in the doc section.

## Implementation
**Status**: complete
**When**: 2026-12-04 15:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

Commits: `797f7291` runner fetch and `BG_FETCH`; `0a972622` the `test_suite` check and its suite; `40729ed9` docs (knowledge note, design section, settings example, roadmap Path 3 check cell).

Measurement (plan step 1, scratchpad clone of main at d4531b21, sandbox HOME/TMPDIR, `env -i`, `-j 4`): 70 suites in 340 s; one failed (`test_sitrep_background.sh`, its cut-at-a-word case) without a UTF-8 locale, passing with `LANG=C.UTF-8`, so the check passes it (plan-review note 3). Through the check itself: all 70 passed in 358 s. Disk: the copy's working tree is 22 MB, its 57 MB of objects hard-linked (79 MB when copied across file systems); `run_script_tests.sh` puts suite temp under `/tmp/run-script-tests.*` regardless of TMPDIR, up to about 130 MB, removed by it. No git identity or worktree layout needed. `timeout: 720` (about 2x); `-j 4` explicit.

Deviations from the plan, each small: `git clone` without `--local` (`--local` refuses to copy across file systems, found in step 1); `failing` holds a third field, the last tested date, so the fetch-failed skip reason says when and what the last test found (`passed` or `tests failed`), which keeps a known failure visible on a skipped night; leftovers are also reaped by an environment mark (`TEST_SUITE_RUN_MARK`), which catches a worker in a session of its own; the log is kept as `$BG_STATE/last_tests.log` since `$BG_OUT` is removed with the run. Plan-review notes 1 and 2: `BG_FETCH` is `not fetched` for other roots (run table), and the check's own timeout ends 60 s before `BG_DEADLINE`.

Sit-rep wording (step 5) checked ad hoc on fixture results: the finding's title and summary reach Problems, and the skip reason shows on the check line. Known wart, documented, reader not changed: the sit-rep adds "no mark-wrong offer: no fingerprint" after a `test_suite` finding and prints its id empty (the sha stays in the title and evidence).

Suites run: `test_test_suite_check.sh` 70/70 (and a mutation with the reap disabled fails its two leftover cases); `test_background_checks.sh` 289/289 (4 new fetch cases); `test_script_tests_hook_scope.sh` 470/470. Not run: `test_background_checks_timer.sh` (denied by the session's permission classifier; the timer script is unchanged). Owner step for the PR: pick how the fetch runs unattended (https remote with a credential helper, an ssh agent the user service can reach, or a passphrase-free deploy key), then `background_checks=done_not_closed test_suite`, then `background_checks_timer.sh install --enable`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 15:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-693 at `7f649ef9`
**Base**: main
**Depth**: Deep (reason: 1419 lines across 11 files; a new scheduled check that runs code and a runner change that fetches in the main checkout)
**Must-fix**: 5 | **Suggestions**: 8
**Round**: 1 | **Ship**: continue — round 1: 5 must-fix; first round always re-reviews after fixes

Specialists: shellcheck clean on the 5 changed shell files; governance (design.md, roadmap, knowledge note and settings example updated with the change, ADR-0017 met); plan drift none (every planned file changed); Claude adversarial; Gemini and Codex both completed. Ran test_test_suite_check.sh (70 passed) and test_background_checks.sh's four fetch tests (21 passed); nothing left running afterwards. The rest of test_background_checks.sh and test_background_checks_timer.sh were not run.

### Findings
- [x] (must-fix) make_copy runs inside `if ! err="$(make_copy ...)"`, so errexit is off in it (verified): a failed clone, checkout or push-URL set falls through to a successful return, then the check reports bogus "tests failed" or tests with origin still pushable; add `|| return 1` to each step and a test of a failed copy — `.agent/background_checks/test_suite:183-201,261`
- [x] (must-fix) remove_tree's fallback `chmod -R u+rwX` over the copy changes the modes of the main checkout's object files, which the clone hard-links; a suite leaving a read-only directory triggers it. chmod directories only, or clone with --no-hardlinks — `.agent/background_checks/test_suite:125-128,186`
- [x] (must-fix) A failing main drops out of the sit-rep's Problems on a night the fetch fails: the same sha already in `failing` makes the check skip (75), and sitrep_background.sh shows findings only for a check that ran; re-emit the finding from `failing` (exit 0, "not re-tested: fetch failed") — `.agent/background_checks/test_suite:238-252`
- [x] (must-fix) Stop path can leave suites and the copy behind: the check's KILL_GRACE (30) equals the runner's GRACE (30), so a runner interrupt can KILL the check before reap and removal; and a signal between the STOPPED test and `CHILD=$!` is not forwarded, so the tests run on to the timeout. Make the inner grace well under the runner's, recheck STOPPED after CHILD is set, and test through the runner with a TERM-resistant command — `.agent/background_checks/test_suite:72,256-290`
- [x] (must-fix) The fetch writes more than `refs/remotes/origin/*`, as the docs say it does: `git fetch origin` auto-follows tags and honours any configured refspec. Add `--no-tags` and an explicit `+refs/heads/*:refs/remotes/origin/*` refspec (or correct the header, knowledge note and design.md) — `.agent/scripts/background_checks.sh:389-393`
- [x] (suggestion) make_copy's clone and checkout run with the real global and system git config (core.hooksPath, init.templateDir, LFS filters); run them with the work home's config and `-c core.hooksPath=/dev/null` — `.agent/background_checks/test_suite:186-187`
- [x] (suggestion) design.md says a suite "cannot reach the real checkout, ~/.claude or ~/.config"; the isolation is by environment only (absolute paths still work, ssh reads the real ~/.ssh). Reword as the knowledge note does, and add `GIT_SSH_COMMAND="ssh -o BatchMode=yes"` to the suite's env — `docs/design.md:1216-1218`
- [x] (suggestion) Setting GIT_SSH_COMMAND overrides a `core.sshCommand` deploy key, one of the unattended options the owner may pick; keep an existing setting or document the limit — `.agent/scripts/background_checks.sh:391`
- [x] (suggestion) `printf | tr | head -c` under pipefail can SIGPIPE on a stderr line over the pipe buffer and abort the run; truncate with `${FETCH_RESULT:0:FETCH_REASON_MAX}` — `.agent/scripts/background_checks.sh:406`
- [x] (suggestion) marked_pids forks one grep per process per poll (up to 50 polls); one `grep -lzxF` pass keeps the reap inside its time — `.agent/background_checks/test_suite:99-123`
- [x] (suggestion) The note hardcodes "main" rather than the branch; a dangling origin/HEAD should fall back to origin/main — `.agent/background_checks/test_suite:151-152,239`
- [x] (suggestion) The fetch runs even when no workspace check uses it; a leftover copy from a killed run is removed only by make_copy, not on the skip paths — `.agent/scripts/background_checks.sh:1089-1092` (deferred: leftover removal on every path done in 415e7c5b; fetching only when a workspace check reads origin needs a new describe key in the contract, larger than this fix, and one bounded fetch a night costs little)
- [x] (suggestion) Test gaps: a failed copy, a failing command with no FAILED banner, SSH_ASKPASS stripped in the suite, a whitespace-only BG_TEST_SUITE_CMD, and a sit-rep fixture for the finding and the fetch-failed skip — `.agent/scripts/tests/test_test_suite_check.sh`

## Implementation
**Status**: complete
**When**: 2026-12-04 15:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-693 at `7e4d2c61`
**Addressed**: Local Review (Pre-Push) at `7f649ef9` (2026-12-04 15:11 -05:00)
**Commits**: 00a9a872, 415e7c5b, d38dc09c, 72cd4f95, 7e4d2c61

### Actions
- [x] Copy failures: each step of make_copy returns 1 on failure and the push URL is read back; any failure is `exit 1` "the copy ... could not be made", no test runs (test: clone, checkout and push-URL steps each made to fail through a git wrapper) — `.agent/background_checks/test_suite`
- [x] chmod fallback: only directories are made writable; test with a copy left wholly read-only shows the main checkout's object modes unchanged (and fails with the old `chmod -R`) — `.agent/background_checks/test_suite`
- [x] Known failure on a failed-fetch night: the finding is kept in `failing.json` and carried, exit 0, summary ending "(not re-run: fetch failed (...); last tested <date>)"; a commit that passed still skips (tests in test_test_suite_check.sh and test_sitrep_background.sh) — `.agent/background_checks/test_suite`
- [x] Kill grace: timeout `-k 10`, a stop waits at most 10 s for the command then KILLs it, the signal is forwarded once CHILD is set; tests: a TERM-ignoring command ends within 25 s of the TERM with nothing left, and a TERM during the copy starts no test. Tested on the check directly, not through the runner — `.agent/background_checks/test_suite`
- [x] Fetch: `--no-tags` and `+refs/heads/*:refs/remotes/origin/*`, header, knowledge note and design.md match (tests: no tag, a configured extra refspec unused, only origin's refs moved; they fail without the change) — `.agent/scripts/background_checks.sh`
- [x] Copy's git calls use the work home's config and `core.hooksPath=/dev/null` (test: a global hooksPath hook does not run; fails without) — `.agent/background_checks/test_suite`
- [x] design.md reworded as isolation by environment; suite env gets `GIT_SSH_COMMAND="ssh -o BatchMode=yes"` (asserted in the isolation test) — `docs/design.md`
- [x] core.sshCommand (or GIT_SSH_COMMAND) kept, batch mode appended (test with a deploy-key sshCommand) — `.agent/scripts/background_checks.sh`
- [x] Fetch reason cleaned and cut in bash (test: a 200 000-character ssh error line gives exit 0 and a 300-character reason) — `.agent/scripts/background_checks.sh`
- [x] marked_pids: one `grep -lzxF` pass per poll — `.agent/background_checks/test_suite`
- [x] Note names the branch; a dangling origin/HEAD falls back to origin/main (tests) — `.agent/background_checks/test_suite`
- [x] Leftover copy removed at the start on every path (test on a skip path) — `.agent/background_checks/test_suite` (deferred: fetching only when a workspace check reads origin needs a new describe key in the contract, larger than this fix; one bounded fetch a night costs little)
- [x] Test gaps: failed copy, no-banner failure, SSH_ASKPASS stripped, whitespace-only BG_TEST_SUITE_CMD, sit-rep fixture for the finding and the skip — `.agent/scripts/tests/test_test_suite_check.sh`, `.agent/scripts/tests/test_sitrep_background.sh`

Suites run (each on its own, this worktree): `test_test_suite_check.sh` 119 passed, 0 failed; `test_background_checks.sh` 297 passed, 0 failed; `test_sitrep_background.sh` 111 passed, 0 failed; `test_script_tests_hook_scope.sh` 470 passed, 0 failed. Not run: `test_background_checks_timer.sh` (denied by the permission classifier in the first pass; the timer script is unchanged). The full pass is left to the host. No process left running after the suites.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 15:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-693 at `63c8a92f`
**Base**: main
**Depth**: Deep (reason: whole-branch classification as in round 1; the fix diff since `7f649ef9` reviewed for each round-1 must-fix)
**Must-fix**: 2 | **Suggestions**: 9
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 5), not rising; fix and ship rather than another full round

All 5 round-1 must-fix items are fixed, each with a test: the failing steps in make_copy (`|| return 1` and the push URL read back); remove_tree chmods directories only; a known failure is carried on a fetch-failed night (exit 0); the stop path uses KILL_GRACE/STOP_WAIT of 10 and re-checks STOPPED after the CHILD is set; the fetch uses `--no-tags` and an explicit refspec. Round-1 suggestions were addressed as well. Ran shellcheck (clean), test_test_suite_check.sh (119 passed), test_sitrep_background.sh (111 passed) and test_background_checks.sh (297 passed); nothing was left running. Gemini and Codex both completed. A sandbox repro of the refmap and pruneTags behaviour was denied by the permission system, so must-fix 2 rests on git's documented behaviour.

### Findings
- [x] (must-fix) The copy's origin URL is read with plain `git remote get-url`, which applies the user's `url.*.insteadOf` and keeps any userinfo, so an https token can land in the copy's .git/config, where a suite can read it. Read the raw URL through gitw (`config --get remote.origin.url`), strip `user:pass@` and test it — `.agent/background_checks/test_suite:244` (Gemini, Codex)
- [x] (must-fix) The fetch can still write outside `refs/remotes/origin/*` under some configs: a configured `remote.origin.fetch` mapping is applied opportunistically to the branches fetched on the command line, and fetch.pruneTags can prune local tags. Add `--refmap=` and `--no-prune-tags`, and test a configured mapping of refs/heads/main — `.agent/scripts/background_checks.sh:400-402` (Codex, Gemini)
- [x] (suggestion) The hard-linked objects mean a suite that chmods its own tree recursively changes the main checkout's object modes; `--no-hardlinks` (57 MB vs 22 MB) closes it. This is the owner's call on cost vs isolation; otherwise note it — `.agent/background_checks/test_suite:239` (Codex, Gemini)
- [x] (suggestion) origin/HEAD is not refreshed by the fetch, so an upstream default-branch switch is not followed; `remote set-head origin --auto` inside the bounded fetch, or a doc line — `.agent/background_checks/test_suite:189` (Codex) (deferred: documented instead (knowledge note, Read-only): set-head --auto is a second network call in the runner with its own bound and failure handling; one manual set-head after a default-branch change covers it)
- [x] (suggestion) An interrupted or timed-out re-run overwrites last_tests.log while the carried finding still points at it; keep the failing run's log separately (e.g. failing.log) — `.agent/background_checks/test_suite:373` (Codex)
- [x] (suggestion) `find ... -exec chmod {} +` cannot unlock nested unsearchable directories before it descends; use `-exec ... ';'` (preorder) — `.agent/background_checks/test_suite:149` (Gemini)
- [x] (suggestion) A failure does not remove last_pass; with failing.json missing, a fetch-failed night could skip a commit that failed as "passed" — `.agent/background_checks/test_suite:397` (Gemini)
- [x] (suggestion) A stop during make_copy is reported as "the copy could not be made" and exits 1 rather than re-raising the signal (the runner records the interrupt itself) — `.agent/background_checks/test_suite:325-331` (Gemini)
- [x] (suggestion) An existing `-o BatchMode=no` in core.sshCommand wins over the appended `-o BatchMode=yes` (ssh takes the first value) — `.agent/scripts/background_checks.sh:401` (Gemini)
- [x] (suggestion) failed_suites drops a suite with no end trailer and gives no "+N more" past 10 — `.agent/background_checks/test_suite:262` (Gemini)
- [x] (suggestion) The PR description should name the plan changes: a carried failure exits 0 instead of skipping, KILL_GRACE 10 instead of 30, and no `--local`; also remove the dead `rm -f "$d/started.log"` — `.agent/scripts/tests/test_test_suite_check.sh:286` (Codex, Gemini)

## Implementation
**Status**: complete
**When**: 2026-12-04 15:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-693 at `2f291415`
**Addressed**: Local Review (Pre-Push) at `63c8a92f` (2026-12-04 15:29 -05:00)
**Commits**: 033aa2c0, 14f664b3, 459bc1c6, 2f291415

### Actions
- [x] Credentials: the copy's origin is `remote.origin.url` read raw through the work home's config (no insteadOf), http(s) userinfo and any `user:password@` stripped, ssh user kept; tested with `https://user:tok…@`, `https://tok…@`, `ssh://git@`, `ssh://me:tok…@` and a user insteadOf rule (fails without the change) — `.agent/background_checks/test_suite`
- [x] Fetch: `--refmap=`, `--no-prune`, `--no-prune-tags`; tested in the sandbox with a `remote.origin.fetch` mapping of main, fetch.prune and fetch.pruneTags on, a local tag, branch and stale origin ref: no ref outside `refs/remotes/origin/*` changes (fails without) — `.agent/scripts/background_checks.sh`
- [x] `--no-hardlinks` (host decision); the pass test asserts the copy's objects have no extra links; doc disk number now about 79 MB per copy — `.agent/background_checks/test_suite`
- [x] origin/HEAD not refreshed — `.agent/knowledge/background_checks.md` (deferred: documented, one `git remote set-head origin --auto` after a default-branch change; a second network call in the runner is more than this fix)
- [x] failing.log kept for the finding; a later cut run leaves it (test) — `.agent/background_checks/test_suite`
- [x] `find -exec chmod {} ';'` preorder; nested unsearchable directories removed (test; fails with `+`) — `.agent/background_checks/test_suite`
- [x] A failure removes last_pass (test) — `.agent/background_checks/test_suite`
- [x] A stop during the copy ends the check by the signal (test now expects 143) — `.agent/background_checks/test_suite`
- [x] BatchMode=yes placed right after the ssh program (test with a configured BatchMode=no) — `.agent/scripts/background_checks.sh`
- [x] failed_suites counts a suite with no end banner and adds "(+N more)" past ten (test with 13) — `.agent/background_checks/test_suite`
- [x] Dead `rm -f "$d/started.log"` removed. For the PR description (the host writes it), the plan changes are: a known failure on a failed-fetch night is carried with exit 0 instead of skipping; the check's kill grace is 10 s, not 30; the clone uses `--no-hardlinks`, never `--local`; the fetch adds `--no-tags`, `--refmap=`, `--no-prune`, `--no-prune-tags` and an explicit refspec — `.agent/scripts/tests/test_test_suite_check.sh`

Suites run (each on its own, this worktree): `test_test_suite_check.sh` 145 passed, 0 failed; `test_background_checks.sh` 300 passed, 0 failed; `test_sitrep_background.sh` 111 passed, 0 failed; `test_script_tests_hook_scope.sh` 470 passed, 0 failed; `test_skill_paths.sh` 293 passed, 0 failed (knowledge text changed). Not run: `test_background_checks_timer.sh` (denied by the permission classifier in pass 1; the timer script is unchanged). The full pass is left to the host. No process left running afterwards.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 15:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-693 at `c42a4b8b`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: the round-2 entry's findings and the fix diff since `bed61976` (033aa2c0, 14f664b3, 459bc1c6, 2f291415). Both round-2 must-fix items are fixed with tests: the copy's origin is `remote.origin.url` read raw through gitw and stripped of credentials; the fetch adds `--refmap=`, `--no-prune`, `--no-prune-tags`. `--no-hardlinks` (host decision) and the eight suggestion fixes are in, docs (knowledge note, design.md, script headers) match. Cross-model: skipped (round-3 convergence check, per handoff). Ran shellcheck --severity=warning on the 4 changed shell files (clean), test_test_suite_check.sh (145 passed, 0 failed), test_background_checks.sh (300 passed, 0 failed); nothing left running.

### Findings
- [ ] (suggestion) remove_tree's comment still says the copy's object files are hard links to the main checkout's; with `--no-hardlinks` that is no longer true (directories-only chmod is still right). Reword — `.agent/background_checks/test_suite:149-151`
- [ ] (suggestion) BatchMode is inserted after the first space-separated word of the ssh command, which breaks a configured command whose program is a quoted path with spaces or a wrapper (`env VAR=x ssh ...`): the fetch then fails every night. Rare; either note the limit in the knowledge note or fall back to appending when the first word is not an ssh program — `.agent/scripts/background_checks.sh:403-408`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 15:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 must-fix)
**After**: publish
**Decision**: publish

No full local pass, by the owner's decision of 2026-12-04. The round-3 review's two suggestions (a stale comment in remove_tree; BatchMode placement for an unusual ssh command) go to the merge question. The branch merges cleanly with current main (44 commits behind).

## Local Review
**Status**: complete
**When**: 2026-12-04 15:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #698 at `072f9acd`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 5

### Findings
- [x] (must-fix) The copy's clone honours an inherited GIT_TEMPLATE_DIR, so a template's hooks can land in the copy and run under the suite's git (core.hooksPath=/dev/null is only on gitw); the contract says no template of the user's runs. Clone with an empty --template= (or unset it) and test with a caller-supplied template — `.agent/background_checks/test_suite:266`
- [x] (must-fix) The runner's fetch runs the main checkout's hooks (reference-transaction fires on ref updates) before the first backstop snapshot, so a hook's change to the checkout would be taken as the baseline. Add -c core.hooksPath=/dev/null to the fetch and a test with a marker-writing hook — `.agent/scripts/background_checks.sh:413`
- [x] (suggestion) A check killed outright (no trap) leaves suites in groups of their own running; the mark lives only in the dead check's memory, so the next run removes their work dir without reaping them. Persist the mark in BG_STATE and reap it at start, or narrow the "leaves nothing running" claim — `.agent/background_checks/test_suite:325`
- [x] (suggestion) A local clone with --no-hardlinks still copies the source's objects/info/alternates (none in the workspace today; projects via #694 may have them). Repack and drop alternates in the copy — `.agent/background_checks/test_suite:266`
- [x] (suggestion) The ssh-command split at the first space breaks a quoted program path with spaces, and setting GIT_SSH_COMMAND overrides a GIT_SSH wrapper; handle or report those forms and test them — `.agent/scripts/background_checks.sh:405`
- [x] (suggestion) Plan drift: a known failure after a failed fetch exits 0 with the carried finding (plan: 75), and a first pass after a failed fetch notes the stale source only in tests.log (plan: also last_pass). Reconcile plan and code — `.agent/background_checks/test_suite:344`
- [x] (suggestion) Stale comment: remove_tree says the copy's object files are hard links to the main checkout's, but the clone now uses --no-hardlinks — `.agent/background_checks/test_suite:150`

## Implementation
**Status**: complete
**When**: 2026-12-04 15:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #698 at `d32d73ca`
**Addressed**: Local Review at `072f9acd` (2026-12-04 15:42 -05:00)
**Commits**: 6f84b5d4, f94011c7, 6b1b88c2, 67d0a6fa, d32d73ca

### Actions
- [x] Template hooks: the copy is cloned with an empty `--template=` and `GIT_TEMPLATE_DIR` removed from the copy's git calls; tested with a caller `GIT_TEMPLATE_DIR` holding post-checkout and pre-push hooks (fails without) — `.agent/background_checks/test_suite`
- [x] Fetch hooks: `git -c core.hooksPath=/dev/null` on the runner's fetch; tested with a marker-writing reference-transaction hook in a sandbox repo (fails without) — `.agent/scripts/background_checks.sh`
- [x] Killed-outright leftovers: the run's mark is kept in `$BG_STATE/run.mark` while the command runs; the next run reaps marked processes before removing the old copy (test with a marked process in its own session; fails without) — `.agent/background_checks/test_suite`
- [x] Alternates: with `--no-hardlinks`, a source's `objects/info/alternates` is repacked in and dropped; tested with a `--shared` main checkout (no alternates, fsck clean; fails without) — `.agent/background_checks/test_suite`
- [x] ssh command: git's order (GIT_SSH_COMMAND, core.sshCommand, GIT_SSH quoted); a quoted program or one with an escaped blank gets the option appended at the end, limit documented; tested with a quoted path containing a blank and with GIT_SSH — `.agent/scripts/background_checks.sh`
- [x] Plan drift: plan.md now records exit 0 for a carried failure, the stale-source note in tests.log and a failure's summary (not last_pass), and the other as-built changes — `.agent/work-plans/issue-693/plan.md`
- [x] Stale hard-link comment in remove_tree fixed — `.agent/background_checks/test_suite`

Suites run (each on its own, this worktree): `test_test_suite_check.sh` 154 passed, 0 failed; `test_background_checks.sh` 303 passed, 0 failed; `test_sitrep_background.sh` 111 passed, 0 failed; `test_script_tests_hook_scope.sh` 470 passed, 0 failed; `test_skill_paths.sh` 293 passed, 0 failed; `test_checkpoint_269.sh` 43 passed, 0 failed (plan.md changed). Not run: `test_background_checks_timer.sh` (denied in pass 1; timer unchanged). Full pass left to the host. No process left running.

## Local Review
**Status**: complete
**When**: 2026-12-04 15:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #698 at `d33303a3`
**Depth**: Deep (reason: round 4 convergence check per handoff; the cold read's findings and the fix diff 6f84b5d4..d33303a3 only)
**Must-fix**: 1 | **Suggestions**: 0

Cross-model: skipped (round-4 convergence check, per handoff). Six of the cold read's seven findings are closed by the fix diff as recorded (empty --template= plus GIT_TEMPLATE_DIR unset; core.hooksPath=/dev/null on the runner's fetch; run.mark reaped at start, exact-match mark; GIT_SSH and quoted-program handling in git's order; plan.md reconciled; remove_tree comment). The alternates fix introduces a regression. Suites run: test_test_suite_check.sh 154 passed, 0 failed; test_background_checks.sh 303 passed, 0 failed. shellcheck not installed on this machine (not run); test_background_checks_timer.sh not run (timer unchanged, real systemd).

### Findings
- [x] (must-fix) The alternates repack runs before the copy's refs point at the commit: `repack -a -d` keeps only objects reachable from the clone's refs (the main checkout's refs/heads/*), so when origin/<default> is ahead of the local branch and the fetched objects are packed, the commit is dropped and checkout fails ("unable to read tree"), failing the check. Reproduced with a --shared main checkout whose local main is behind origin/main. Move the repack-and-drop block after the checkout and update-ref lines (confirmed to work), and make test_alternates_dropped use a main checkout whose local branch is behind origin — `.agent/background_checks/test_suite:277`

## Implementation
**Status**: complete
**When**: 2026-12-04 15:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #698 at `b8eb561d`
**Addressed**: Local Review at `d33303a3` (2026-12-04 15:55 -05:00)
**Commits**: b8eb561d

### Actions
- [x] (must-fix) Alternates repack now runs after the checkout and the update-ref lines, so the tested commit is reachable when it runs; test_alternates_dropped now uses a main checkout whose local main is behind origin/main with the fetched objects in a pack, and asserts the copy's HEAD is origin's commit (it failed 4 of 4 on the old order) — `.agent/background_checks/test_suite:277`, `.agent/scripts/tests/test_test_suite_check.sh:630`

### Checks
- test_test_suite_check.sh: Results: 155 passed, 0 failed
- test_sitrep_background.sh: Results: 111 passed, 0 failed
- test_script_tests_hook_scope.sh: 470 passed, 0 failed
- Full pre-commit pass left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-04 15:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #698 at `24215571`
**Depth**: Deep (reason: round 5 convergence check per handoff; the fix diff b8eb561d only)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (round-5 convergence check, per handoff). b8eb561d moves the alternates repack after checkout, update-ref and symbolic-ref, so the detached HEAD and both refs reach the tested commit before `repack -a -d`; test_alternates_dropped now has origin ahead of the local branch with the fetched objects in a pack (fetch.unpackLimit=1) and asserts the copy is at origin's commit. Suites run: test_test_suite_check.sh 155 passed, 0 failed. Not run: the same test against the pre-fix script (the swap was denied); shellcheck (not installed here).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 15:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #698 at `098b8044`
**Sources**: 3 (Local Review @ `24215571` (covers 098b8044 via bookkeeping), approved, 0 findings; Local Review (Pre-Push) @ `c42a4b8b` (stale, 2 open boxes checked against the code by hand); CI rollup (no checks))
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments on #698; no Copilot was requested. The cold read's 7 findings (Local Review @ `072f9acd`) and the round-4 alternates must-fix (@ `d33303a3`) are all closed and re-checked by the round-5 review. Of the stale round-3 pre-push entry's two open suggestions: the remove_tree hard-link comment is gone (`.agent/background_checks/test_suite:151-155`); the BatchMode one is fixed for a quoted program and an escaped blank and documented, but its wrapper case is still open (below). Workspace CI runs only on pushes to main, so no checks ran on this head. No full local pass ran, by the owner's decision of 2026-12-04; test_background_checks_timer.sh was not run (denied; timer script unchanged).

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `c42a4b8b`) A wrapper ssh command such as `env VAR=x ssh ...` in GIT_SSH_COMMAND or core.sshCommand still has `-o BatchMode=yes` inserted after its first word (`env -o BatchMode=yes VAR=x ssh ...`), so env rejects the option and the nightly fetch fails every run; the knowledge note documents only the quoted-program limit. Append at the end when the first word is not an ssh program, or note the wrapper limit beside the quoted one — `.agent/scripts/background_checks.sh:412-420`, `.agent/knowledge/background_checks.md:119-120` (deferred: issue #699, at the owner's merge answer)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner answered "Merge" with one suggestion open (BatchMode with a wrapper ssh command), deferred to issue #699, opened by the host on that answer. The cold read ran (Codex). No full local pass, by his decision of 2026-12-04.
