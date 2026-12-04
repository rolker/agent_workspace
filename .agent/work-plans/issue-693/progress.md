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
