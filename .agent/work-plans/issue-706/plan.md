# Plan: The first nightly run was stopped by an unexplained TERM after 14 minutes

## Issue

https://github.com/rolker/agent_workspace/issues/706

## Context

The TERM came from the test suite itself (Issue Review). The curl stub in
`test_no_card_probe_after_signal_in_model_probe` and the shared
`signal_runner_lines` (`.agent/scripts/tests/test_background_checks.sh`,
around lines 1545 and 1568) send TERM to the farthest ancestor whose argv is
`bash */.agent/scripts/background_checks.sh run`. Inside the real nightly
run, the suite is a descendant of the real runner, so that farthest match is
the real runner. Box 2: `done_not_closed` (any check) is recorded
`failed: changed during check <repo>` when a pull or merge lands in the main
checkout during the run; the Checkpoint chose to keep the failure, name the
repo (already done) and say a re-run clears it. No retry.

## Approach

1. **Exact match in both stubs** — `signal_runner_lines` takes the sandbox
   runner's path (`$d/ws/.agent/scripts/background_checks.sh`) and prints it
   into the stub with `printf %q`; the ancestor walk matches `argv[1]` equal
   to that path and `argv[2]` `run`. The inline curl-stub copy is replaced by
   a call to `signal_runner_lines "$d"`, so there is one copy. The walk keeps
   "farthest match", deviating from the review's "first match": the runner's
   command-substitution subshell has the same argv and sits nearer, so the
   first match would signal the subshell, not the runner. With the exact
   path, the farthest match is always the sandbox runner. A comment above
   the helper states the rule: a test signals only its own sandbox's runner,
   by exact path or pid.
2. **Decoy-outer-runner regression test** —
   `test_signal_stub_spares_an_outer_runner`, placed after
   `test_signal_during_probe_is_interrupted`: a decoy script copied to
   `$d/outer/.agent/scripts/background_checks.sh` that traps TERM (writes a
   marker file) and runs the sandbox `bg "$d" run` with the signalling curl
   stub as its child. Assert the sandbox runner exits 143 and the decoy's
   marker does not exist. Written first and run against the old stub: it
   must fail there (the decoy is the farthest match).
3. **Mark uniqueness** — in `.agent/scripts/tests/test_test_suite_check.sh`,
   `test_reap_spares_another_runs_mark`, placed after
   `test_marked_finds_a_leftover`: the fixture's test command writes its
   `TEST_SUITE_RUN_MARK` to a file; two runs give two different, non-empty
   marks; and a process carrying another mark (`setsid env
   TEST_SUITE_RUN_MARK=4242.9 sleep 300`) alive across a run, with a stale
   `run.mark` of `4242.1`, is still alive afterwards. No change to
   `.agent/background_checks/test_suite` unless the test fails.
4. **Box 2 wording** — `background_checks.sh` line 736 becomes
   `changed during check <repo>; if another process changed it (a pull, a merge), a re-run clears it`.
   Update the exact-string assertions (lines 613-615, 763, 778, 780, 872,
   1306, 1367, 1387) and add one assertion in `test_backstop_other_process`
   style: a commit made in the repo by another process during a clean check
   gives the new reason naming that repo.
5. **Docs** — the backstop bullet in `docs/design.md#background-checks`
   (around line 1196), `.agent/knowledge/background_checks.md` (line 121) and
   `.agent/knowledge/script_reference.md` (line 33) carry the new wording; a
   Change log row.
6. **Run** `test_background_checks.sh` and `test_test_suite_check.sh` in the
   worktree, and the suite once more under a decoy outer runner (the argv
   shape of the real one) to show it completes. The run of the installed
   service after merge is the host's.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/tests/test_background_checks.sh` | Helper takes the path; curl stub uses it; new decoy test; reason assertions |
| `.agent/scripts/tests/test_test_suite_check.sh` | New mark-uniqueness test and its `ALL_TESTS` entry |
| `.agent/scripts/background_checks.sh` | Line 736: the reason says a re-run clears it |
| `docs/design.md` | Backstop bullet wording; Change log row |
| `.agent/knowledge/background_checks.md`, `.agent/knowledge/script_reference.md` | The reason's wording |

## Overlap with #694's branch

`feature/issue-694` (the test-suite check's nightly hardening) edits the same
three files. Its hunks in `background_checks.sh` are at lines 44-182,
353-406, 584-657, 751-852 and later: line 736 is outside them. In
`test_background_checks.sh` it adds after line 563 and in `ALL_TESTS` near
1672; this change touches 613-1387, 1531-1600 and adds its `ALL_TESTS` entry
next to `test_signal_during_probe_is_interrupted` (line 1725). In
`test_test_suite_check.sh` its hunks are at 1-11, 188-205, 880 onward and
920; the new test goes after line 247 and its list entry after
`test_marked_finds_a_leftover` in `ALL_TESTS`. It does not touch
`.agent/background_checks/test_suite`. Expected conflict: the `docs/design.md`
Change log, where both append a row at the table's end; resolved by keeping
both rows.

## Prior Art

The existing `test_backstop*` tests and the `marked` helper are reused. No
new mechanism: an exact path match closes the hole without a general
"never signal outside the sandbox" layer.

## Serves

A safeguard has to earn its cost, and Quality of the work (`README.md#workspace-goals`) — `docs/design.md#background-checks`

## Design Picture

No change to how the parts fit. The backstop bullet in
`docs/design.md#background-checks` changes its quoted reason in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Fix completely, with a test | Both stubs fixed; decoy test fails on the old stub |
| Only what's needed | No retry, no general signal guard; the test-suite check untouched unless its test fails |
| Verify before claiming | Suites run and named in the hand-back; the service run stays with the host |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0013 | Yes | Plan Authored entry |
| ADR-0017 | Yes | Design bullet and Change log row in the same change |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The backstop's reason | Its exact-string tests, design, knowledge, script reference | Yes |
| The signalling helper | Its two callers and the inline copy | Yes |

## Open Questions

- None. Box 2's choice is the Checkpoint's.

## Estimated Scope

Single PR.
