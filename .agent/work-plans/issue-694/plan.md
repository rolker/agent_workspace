# Plan: Nightly test-suite check for projects, project11 first, so their merges need not wait for GitHub CI

## Issue

https://github.com/rolker/agent_workspace/issues/694

## Context

`test_suite` (#693, #700) runs only the workspace: `test_command()` knows `_workspace` alone, the
repository is the root's own (`root_repo()`), the commit is the remote's HEAD, `TIMEOUT=720` and the
kill grace (10 s) are constants, and `describe` gets no root. A project root is "skipped: no test
command for this root". The route is settled (Checkpoint 2026-12-04, issue-actions): a per-project
setting names the project's own test command; the project's script owns ROS, containers and the
manifest (project11: rolker/unh_marine_autonomy#457, `nightly/run.sh`, rootless podman). The
`ci_wait` box is done (`never`). The sit-rep already reads `<root>/results.json` in a project
session (`sitrep_background.sh`); it needs no rebuild.

## Contract for a project command

What the project's script matches. Settings, in `.agent/projects.d/<name>` (`project_setting.sh set`):

| Setting | Value | Unset |
|---|---|---|
| `test_suite_command` | command line, split on blanks, run without a shell; first word a relative path inside the copy (no `..`, not absolute) | project skipped, as today |
| `test_suite_repo` | `owner/repo` on github.com; cloned anonymously from `https://github.com/<owner>/<repo>.git` | the root's own repo (`root_repo()`), as today |
| `test_suite_branch` | a branch name (`git check-ref-format --branch`) | the remote's HEAD, as today |
| `test_suite_timeout` | seconds, 1 to 86400 | 3600 (the runner's default check timeout) |
| `test_suite_grace` | seconds the command gets after TERM before KILL, 1 to 70 | 10, as today |

- Run from the copy's top, at the branch tip, detached: `<test_suite_command> --out <dir> --deadline <epoch> --jobs 4`.
  `<dir>` is `$BG_OUT/run` (empty, outside the copy); `<epoch>` is the check's own cut less the grace, so
  the script stops itself first; `--jobs` is the check's fixed `JOBS`. No cache argument: the script keeps
  its own cache outside the sandbox home.
- Environment: the clean one of today (`env -i`, PATH, LANG, HOME/TMPDIR/XDG_* in the work home, git
  config isolated, no token variable, no `SSH_AUTH_SOCK`), plus one variable taken from the runner's
  environment when set: `XDG_RUNTIME_DIR` (the script derives the session bus itself and exits 4 when it cannot).
  Nothing else; the list is in code, not a setting. The runtime directory holds the user's session sockets
  (agents, keyring, session bus): the command runs with the same trust as the project's script run by hand.
- Exit codes:
  - 0 pass: no finding; the known failure is cleared.
  - 1 tests failed, 3 flaky only: one `tests failed` finding (3 says "flaky only" in its summary).
  - 2 the branch is at fault (its manifest does not resolve, a pin names a ref absent from a reachable
    remote, a dependency key the branch declares does not resolve, the build fails): one `setup or build
    failed` finding, keyed like a test failure (first_seen kept for the same key).
  - 4 (agreed with the project11 session 2026-12-04) the run failed for reasons other than the branch
    (its lock held, the container tool or image store broken, `XDG_RUNTIME_DIR` missing or unusable, the
    cache unwritable or the disk full, the network down, mirror errors in an image build): check `failed`
    with summary.json's top-level `reason` string as the reason when present (else the log's last line),
    no finding, `failing` left as it was.
  - 124 the script's own deadline: `failed`, "stopped at its deadline (<n>s)", no finding.
  - 143 after the check's TERM: stopped, as today; without it, `failed: exit 143`.
  - Any other: `failed: exit <n>`, no finding.
  When distros end differently the script returns the first that applies of 124, 4, 2, 1, 3, 0; the
  check reads only the one code. Every `failed` reason names the known failure (#700). The workspace's own command keeps today's rule
  (non-zero = tests failed).
- Time: with `g` = `test_suite_grace`, the check keeps `KEEP = g + 50` seconds before `BG_DEADLINE` (the
  command's KILL after its grace, the 5 s reap, the copy's removal); the command runs under `timeout
  --foreground -k g t`, `t` ending at `BG_DEADLINE - KEEP`; `--deadline` is that end less `g`, so the script
  ends on its own first, then TERM, then KILL `g` later, done 50 s before the runner's cut. A stop sent to
  the check waits `g` (STOP_WAIT), then KILLs.
- Stop: TERM to the command (the check's, or the runner's to the group), then KILL after the grace. The
  script removes what it started (its containers) inside the grace and sweeps a killed run's leftovers
  at its next start; the check's mark reaper cannot reach processes outside its environment.
- `<dir>/summary.json`, read set (anything else ignored; missing or unreadable: the finding is made from
  the exit code and says so): `schema` = 1; optional top-level `reason` (string, set on exit 4); `distros[]` with `name`, `result`
  (`pass|fail|flaky|error|deadline|skipped`), optional `failed[]` (test or package names), `repos[]`
  (`name`, `commit`), optional `tiers[]` (`name`, `gating` bool, `result`). A non-gating tier never
  changes the exit code; it is listed in the summary only.
- Sit-rep: the `background_check=test_suite` line as today: `ran` on a pass (no extra line), or failed
  with the reason. On a failing night the finding's summary from summary.json, per distro: result, first
  failed names, non-gating tiers that failed; title "Nightly tests on <branch> failed at <short sha>"
  (or "... setup or build failed at ..." for exit 2). `counts.json`:
  `distros`, `distros_failed`, `failed`, `seconds` (kept in the file, not printed). The finding id and
  `failing` key: `<sha>` alone, or `<sha>-<12 hex of sha256 of the sorted "distro repo commit" lines>`
  when summary.json lists repos, so a member repo's new commit is a new failure.
- Kept: `$BG_STATE/last_summary.json` every run, `failing.summary.json` with `failing.log`.

## Approach

1. **Settings** — add the five keys to `_PROJECT_FILE_KEYS`, validation and the header in
   `_project_registry.sh`; `project_setting.sh` header; `.agent/projects.local.example`. Every type reads
   them (not in any `unused_settings` or `registration_refused`).
2. **Runner** — `background_checks.sh`: describe gets `BG_ROOT_NAME`, `BG_ROOT_PATH`, `BG_WORKSPACE`
   (run, dry-run and mark-wrong paths); describe may print `grace: <s>`, clamped to 1..`MAX_CHECK_GRACE`
   (a new constant, 90; a larger value is clamped with a warning). It replaces `GRACE` only for that
   check's own process group: its `timeout --kill-after`, the wait after TERM on a stop, and the grace
   kept back in its budget. The leftovers' wait, the retake's kill and every probe keep `GRACE` (30).
   Worst stop during a check: MAX_CHECK_GRACE + GRACE + STOP_SNAPSHOT_CAP + GRACE = 90 + 30 + 60 + 30 =
   210 s, under `TimeoutStopSec=240`, so no timer reinstall. The runner's Interrupts header, the timer
   script's header (lines 103-111) and `test_stop_timeout_derivation` (reads `MAX_CHECK_GRACE`;
   during_check = max_check_grace + 2 x grace + cap) change with it.
3. **Check** — `test_suite`: `test_command()` reads `test_suite_command` for a project (`project_file_get`);
   the repo from `test_suite_repo` or `root_repo()`; the ref from `test_suite_branch` or origin/HEAD;
   `describe` prints the root's timeout and `grace: <test_suite_grace + 20>` (70 + 20 = 90 at most);
   KILL_GRACE and STOP_WAIT = g, KEEP = g + 50; the arguments, `XDG_RUNTIME_DIR`, exit mapping (2 a
   finding with its own verdict, 4 a failed check), summary.json read, key and kept files above;
   `known_failure`'s key pattern accepts the new key.
4. **Tests** — `test_test_suite_check.sh`: each setting and its unset default; the arguments a fake
   command receives (`--deadline` = the cut less g); the environment it sees (`XDG_RUNTIME_DIR` when
   set, absent when not, no `DBUS_SESSION_BUS_ADDRESS`, nothing else); each exit code's outcome (2 a
   finding whose first_seen is kept on a second night, 4 failed with no finding and `failing` unchanged, its
   reason from summary.json's `reason` and from the log when that is absent); summary.json good, missing, malformed, wrong schema; the key changing with a member commit; a
   fake that starts a detached process without the mark and removes it on TERM inside the grace (TERM
   mid-run: nothing left), and one that ignores TERM (KILLed at the grace). `test_project_registry.sh`:
   each key's validation. `test_background_checks.sh`: describe sees the root; `grace:` honoured for the
   group's kill and clamped at 90, the leftovers' wait still `GRACE`. `test_background_checks_timer.sh`:
   `test_stop_timeout_derivation` with `MAX_CHECK_GRACE`. `test_sitrep_background.sh`: a project root's
   test_suite result and finding shown. Run the five with `run_script_tests.sh -j 4`.
5. **Docs** — knowledge note "The nightly test-suite check": the contract above and the settings, with
   synthetic names only (an example project, `owner/example`, `tools/nightly.sh`); no project's paths or
   times (those stay in the issue, the PR and #457). `docs/design.md#background-checks` bullet: "Projects
   are #694" becomes the setting route, and the isolation sentence ("no token or ssh agent ... through its
   environment") is corrected: a project command also gets `XDG_RUNTIME_DIR`, which reaches the user's
   session sockets (agents, keyring, bus), the same trust as running the project's script by hand; the
   same user could reach them by path anyway, so the environment is not a security boundary. A design.md
   change-log row.
6. **Switch-on (owner, after merge, recorded as a progress entry, not run by agents)** — once
   #457's PR 1 script has run by hand and the time is measured: `project_setting.sh set project11
   test_suite_command="nightly/run.sh all all" test_suite_repo=rolker/unh_marine_autonomy
   test_suite_branch=rolling test_suite_timeout=<measured x 1.5> test_suite_grace=60
   "background_checks=<the project's current checks, if any> test_suite"` (the value replaces the whole
   list; read it first with `project_setting.sh get project11 background_checks`); raise `background_run_limit` to cover the workspace plus that
   timeout and reinstall the timer (`TimeoutStartSec` follows it); one `background_checks.sh run --root
   project11 --check test_suite`, TERMed once mid-run, then `podman ps` empty; that run's record closes
   #694. The PR says `Part of #694`, not `Closes`. Jazzy (PR 2) needs nothing here.

## Files to Change

| File | Change |
|---|---|
| `.agent/background_checks/test_suite` | settings-driven command, repo, branch, timeout, grace; args, env, exit map, summary.json |
| `.agent/scripts/background_checks.sh` | describe gets the root; optional `grace:`, `MAX_CHECK_GRACE`; Interrupts header |
| `.agent/scripts/background_checks_timer.sh` | header's stop derivation (no value change) |
| `.agent/scripts/_project_registry.sh`, `project_setting.sh`, `.agent/projects.local.example` | five keys |
| `.agent/scripts/tests/test_test_suite_check.sh`, `test_background_checks.sh`, `test_background_checks_timer.sh`, `test_project_registry.sh`, `test_sitrep_background.sh` | as step 4 |
| `.agent/knowledge/background_checks.md`, `docs/design.md` | as step 5 |

## Prior Art

Taken: #693/#700's clone, sandbox, mark reap and known-failure reason; the `pytest_timeout` key's
validation pattern; the project's own contract (scratchpad facts, 2026-12-04). Rejected: the `ros2_colcon`
adapter's build/test verbs (puts ROS and podman in the workspace, ADR-0003); a per-root budget in the
runner (a per-root timeout plus the run limit covers it); container cleanup by label in the check
(names a container tool; the script owns it). JUnit/summary files as the result channel follow common CI practice.

## Serves

Trust, control and information (merges without waiting on GitHub CI, with the same care); `docs/design.md#background-checks`.

## Design Picture

Changes `docs/design.md#background-checks`: the check runs a project's own command from a named
repository and branch, with `XDG_RUNTIME_DIR` added to its environment, and the isolation text says what
that reaches; updated in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to | Project specifics live in its settings and script; no project name in workspace code or the knowledge note (synthetic names) |
| Know whether it works | Stop and leftovers tested with a mark-less detached fake; the real podman proof is the owner's hand run (step 6) |
| Only what's needed | Five keys, one describe field, one variable (the bus address is derived by the script); no runner budget, no timer value change, no passing-night line |
| Keep one current design | design.md's isolation text corrected in the same PR |
| Verify before claiming | Key covers member-repo commits; run time comes from the measured run, not the estimate |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0003 | Yes | Generic settings; ROS and podman only in the project |
| ADR-0011 | No | No adapter verb changes |
| ADR-0013 | Yes | Progress entries as usual |
| ADR-0017 | Yes | design.md section in the same PR |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| check contract (describe, grace) | knowledge note "The contract", runner header, timer header and its test | Yes |
| project keys | registry header, example file, `project_setting.sh` header | Yes |
| run limit (owner) | timer reinstall (`TimeoutStartSec`) | Yes, step 6, owner |
| summary.json schema, exit 2 and 4 | project11 #457 matches it | Yes, agreed with that session 2026-12-04 (exit 4, the precedence, `reason`, "ran" on a pass) |

## Open Questions

- `test_suite_timeout` default 3600 and run limit 7200 until the measurement; the owner sets both after the hand run.

## Estimated Scope

Single PR (workspace), `Part of #694`. The issue closes on the owner's switch-on run (step 6), after #457's PR 1 runs by hand.
