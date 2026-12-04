# Plan: Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first

## Issue

https://github.com/rolker/agent_workspace/issues/644

## Context

The owner wants one nightly job that runs every background check, a new check being one script, results the sit-rep reads, use on the workspace (one repo) and on projects (many repos), and items and evidence that do not depend on GitHub. The work is four pull requests, each "Part of #644", no sub-issues. Parts (a), (b) and (c) are delivered. This plan gives part (d), the last pull request, in full against what merged. The owner said "yes, start part c" and "yes, start part d" on 2026-12-04. Follow-up issues 648 (from pull request 647) and 687 (from pull request 659) hold the minor suggestions deferred from those pull requests; this plan does not take them in.

## The four parts

| Part | Delivers | State |
|---|---|---|
| (a) | Runner, check contract, settings keys, result format, `docs/design.md#background-checks` | Delivered: merged as pull request 647. Reference: `.agent/scripts/background_checks.sh` (its header), `.agent/knowledge/background_checks.md` and the `Now` block of the design section. |
| (b) | The done-and-never-closed check, its readers, state, mark-wrong, measure, evidence and `first_seen` validation, `BG_DEADLINE`, `background_max_items` | Delivered: merged as pull request 659. Reference: `.agent/background_checks/done_not_closed` and `done_not_closed_lib/`, the section "The done-and-never-closed check" of `.agent/knowledge/background_checks.md`, and the `Now` block of the design section. Not re-planned here. |
| (c) | The sit-rep reads the results: `sitrep_background.sh`, the skill's steps 5, 6 and 8 | Delivered: merged as pull request 688. Reference: `.agent/scripts/sitrep_background.sh` (its header), `.agent/knowledge/background_checks.md` section "How the sit-rep reads the results", `.claude/skills/sitrep/SKILL.md`, `test_sitrep_background.sh`, and the `Now` block of the design section. Not re-planned here. |
| (d) | systemd user timer and install script, the runner's stop-snapshot cap | Next; in full below |

Design-document plan (ADR-0017; status key as in `docs/design.md`): the section's `Target` block holds `decided, not built` items, each starting "Proposed:" and moving to `Now` in the pull request that builds it. (c) moved the sit-rep item (delivered); (d) moves the timer item, the last in `Target`, so the block goes. Each part adds a change-log line and runs `.agent/scripts/check_design_anchors.sh`.

## What (a) to (c) left for (d) to build on

Read from the merged code (`background_checks.sh` header and body, `.agent/settings.local.example`, `.agent/knowledge/background_checks.md`, `docs/design.md#background-checks`), not from the earlier outline:

- The runner is `.agent/scripts/background_checks.sh run`, from the main checkout (`registry_main_checkout`; it reads the settings from there). Its whole-run deadline is `background_run_limit` (default 7200); it ends by that deadline, writing the root's file after it. A second run while one holds `<background_results>/.lock` exits 0 with "already running" (`flock -n`), so overlap is already harmless.
- HUP, INT or TERM stops the running check's process group (TERM, then KILL after `GRACE`, 30 s, test hook `BG_KILL_GRACE`), records the check `failed: interrupted`, takes the backstop's second snapshot in the foreground (`bounded "$SNAPSHOT_TIMEOUT"`, 300 s, plus a KILL grace) and writes the root's file; exit 128 + signal (143 for TERM). Leftovers of a check's group get TERM, then KILL after `GRACE`, before the second snapshot. The retaken snapshot after a signal is bounded only by `SNAPSHOT_TIMEOUT` and the run's deadline, which can be hours away, so the stop can take about 330 s on top of the check's stop: this is the deferred "cap on the snapshot retaken after a signal".
- What a signal waits out: the steps that run in the foreground, which delay the runner's trap, are `adapter repos` (600 s), the model probe (up to 10 s), the card probe (up to 30 s plus the grace) and the retaken second snapshot. The first snapshot and describe run through `run_bounded` in the background and a signal cuts them at once (recorded `skipped: run interrupted`). Only `adapter repos` can outlast `TimeoutStopSec=240`: a probe is at most 30 + 30 = 60 s, and a stop during a check is 3 x 30 + the retake cap 60 = 150 s.
- `background_results` (required), `background_run_limit`, `background_model` and the rest are in `.agent/settings.local`; a check's `needs: model card` is skipped by the runner (not failed) when the model is unset, not installed or the card is busy, so a timer that fires with the model server down records skips, never findings.
- `.agent/knowledge/background_checks.md` (section "Switching checks on" and the interrupt paragraph) already says the timer is part (d) and that systemd stops the job with TERM; the design's `Target` block holds the one item left.
- Machine-local files live outside the repo (the settings file, the result store). Units are machine-local too: `~/.config/systemd/user/`, never tracked.

## Part (d) in full: the nightly timer

### Interface, and what changed from the outline

Kept from the outline: `.agent/scripts/background_checks_timer.sh install|remove|status [--enable] [--dry-run]`; a oneshot service and a timer in the user's systemd; `TimeoutStartSec` of `background_run_limit` plus 600 seconds; `OnCalendar=*-*-* 02:30`, `Persistent=true`, `RandomizedDelaySec=10m`; off until `--enable`; the four items the owner deferred here on 2026-12-02. Changes, each with its reason:

1. Dropped `--after` and the `After=` line (host decision, 2026-12-04): the model server here is a system unit, a user manager's `After=` cannot order after a system unit, so the line would be silently dead; the runner already probes the model and records the model checks `skipped` when it does not answer, which the sit-rep shows. The consequence is stated in the knowledge note: a `Persistent=true` catch-up at boot, before the model server is up, skips that night's model checks. Added `--time HH:MM` (the outline said (d) takes the time as an option, but listed no flag), `--unit-dir <dir>` (default `${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user`; the tests' way of keeping every file out of the real directory) and `--force`. `--dry-run` is accepted by `install` and `remove` only; `status` always only reads.
2. `install` without `--enable` writes the two unit files and runs `systemctl --user daemon-reload`, and nothing else: it neither enables nor starts the timer. Reason: "off until `--enable`" must hold for the unit files too, and a loaded-but-disabled timer never fires. `--enable` adds `systemctl --user enable --now <timer>`; `remove` runs `disable --now` first when the timer is enabled or active, deletes the files, then runs `systemctl --user daemon-reload` (nothing stays loaded from a deleted file). Nothing ever starts the service itself: a run is the timer's, or the owner's `background_checks.sh run`.
3. `install` refuses (exit 2) when `background_results` is unset, since the nightly run would fail every night with the same message; the setting is the owner's, and the script only says so.
4. The unit records a cleaned copy of the installer's `PATH` (`Environment=PATH=...`), because a user service does not get the login shell's `PATH`, and the runner and checks need `git`, `gh`, `jq`, `python3`, `timeout`, `flock` and the card command. Cleaning: keep only absolute entries that are existing directories, drop any under `/tmp` (an agent session's scratch directories) and duplicates, in order; an empty result refuses the install (exit 2). The recorded `PATH` is the one value the unit takes from the caller's shell, so `status` and a repeat `install` read it from the installed file, compare every other line with what `install` would write, and show the `PATH` as a fact (they never call a differing `PATH` drift); a first `install` after a `remove` takes the current one, and `--force` with a new shell's `PATH` updates it. This is a decision the outline lacked.
5. Unit names are fixed, `agent-workspace-background-checks.service` and `.timer`, one pair per machine: the unit runs the main checkout's runner, which already covers the workspace and every registered project. `install` refuses to overwrite a unit whose `ExecStart` is another path unless `--force`.

### The units

Written by the script from one function, so `install`, `--dry-run` and `status`'s comparison produce the same text.

Service:
```
[Unit]
Description=Agent workspace background checks (nightly)

[Service]
Type=oneshot
WorkingDirectory=<main checkout>
ExecStart=<main checkout>/.agent/scripts/background_checks.sh run
Environment=PATH=<the installer's PATH>
Nice=10
KillMode=mixed
TimeoutStartSec=<background_run_limit + 600>
TimeoutStopSec=240
```
Timer:
```
[Unit]
Description=Agent workspace background checks (nightly timer)

[Timer]
OnCalendar=*-*-* <HH:MM, default 02:30>
Persistent=true
RandomizedDelaySec=10m
Unit=agent-workspace-background-checks.service

[Install]
WantedBy=timers.target
```
- `Persistent=true` runs a missed night when the machine is next on; a oneshot service that is already running is not started again, and the runner's lock covers a manual run beside it. The service has no `[Install]` section: only the timer is enabled.
- No `After=`: see change 1. A model server that is down, or not yet up after a boot catch-up, gives `skipped` model checks in the result file, which the sit-rep already shows; the unit does not start the server.
- `KillMode=mixed` (deferred item): at stop systemd sends TERM to the runner alone, which stops its own process groups and writes the root's file; only what remains at the stop timeout gets KILL, so a check is never killed before the runner has recorded it.
- `TimeoutStartSec` of `background_run_limit` plus 600: the runner ends itself by its deadline (writing the file takes a moment more); the 600 s margin means systemd's cut is the last resort, never the usual end.
- `TimeoutStopSec=240` (deferred item), derived in the script's header: after TERM the runner takes at most `GRACE` (stop the check's group) + `GRACE` (its leftovers) + the retaken snapshot's cap (60) + `GRACE` (that snapshot's kill) = 150 s, plus the file write and cleanup; a stop during a probe is at most 60 s. 240 leaves a margin over both. A change to the runner's grace or cap is a change to this number, and the test below holds the two together.

### Runner change: a cap on the snapshot retaken after a signal (deferred item)

In `background_checks.sh` the retake after a signal (`[ -n "$STOP" ]` branch of `run_one`) is bounded by `bounded "$STOP_SNAPSHOT_CAP"` with `STOP_SNAPSHOT_CAP=60` (test hook `BG_STOP_SNAPSHOT_CAP`, read as `BG_KILL_GRACE` is, at least 1) in place of `SNAPSHOT_TIMEOUT`. A snapshot cut by the cap is recorded as it is now: `failed: the backstop's second snapshot did not finish (exit 124)`, so a stop on a repo too slow to read in 60 s says so and never reports "unchanged". The header's Interrupts paragraph states the cap and the worst-case stop time; the knowledge note's interrupt paragraph the same. A stop during `adapter repos` (600 s, the one foreground step bounded by more than `TimeoutStopSec`; the first snapshot and describe are cut at once, the probes fit) is not shortened by this: if it outlasts `TimeoutStopSec`, systemd's KILL ends the runner, the previous `results.json` stays (the file is renamed into place only whole), the lock is released with the process and the next run removes the leftover work directory (existing behaviour, `background_checks.sh` start of `run`). That residual, naming `adapter repos` alone, is stated in the runner header's Interrupts paragraph, the knowledge note and the design bullet, and not engineered away here.

### `status`

Read-only; always exit 0 except a usage error. Prints, one fact per line:
- whether each unit file exists in the unit directory; for each present file whether it matches what `install` would write now with the options the file itself carries (it reads the time and the recorded `PATH` from the file), and which line differs when not; the recorded `PATH` is printed as a fact, never compared with the caller's;
- the unit's `TimeoutStartSec` against the current `background_run_limit` plus 600, and "the time limits differ (unit <a> s, settings <b> s): run `install` again" when they do (deferred item); the unit's `ExecStart` path against this main checkout's;
- the lingering setting, read-only (`loginctl show-user "$USER" -p Linger`; "not asked" when `loginctl` is absent or fails): `Linger=no` is said with what it means (the timer fires only while a session of the user exists) and that the script never changes it;
- `systemctl --user is-enabled` and `is-active` for the timer, and `NextElapseUSecRealtime` as the next run, when `systemctl` exists and the user manager answers; otherwise one line saying it could not be asked (never read as "disabled");
- how to read the log: `journalctl --user -u agent-workspace-background-checks.service`.
Never calls `daemon-reload`, `enable`, `start` or any write.

### Tests

None installs a unit, starts a timer or touches the user's systemd: every test runs with `HOME` and `XDG_CONFIG_HOME` in a `mktemp -d` sandbox, `--unit-dir` in it, and a stub `systemctl` (and `loginctl`) first on `PATH`. The test's `PATH` is built, not inherited: a sandbox directory of symlinks to just the tools the script needs (`bash`, `jq`, `git`, `date`, `mktemp`, `grep`, `sed`, `cat`, `mv`, `rm`, `mkdir`, `stat`, `timeout`, `flock`, and `systemd-analyze` for its case) with no `systemctl`, then the stub directory; so the real `systemctl` cannot be reached, and the "no `systemctl` on `PATH`" case is made by leaving the stub directory out. Each case also checks that the real `~/.config/systemd/user` listing (taken before, if it exists) is unchanged afterwards.
- `.agent/scripts/tests/test_background_checks_timer.sh` (new, `chmod +x`, header in the style of `test_sitrep_background.sh`): `--dry-run` prints both units, writes no file and calls no `systemctl`; `install` writes both files with every line above (ExecStart absolute and equal to the main checkout's, `Type=oneshot`, `KillMode=mixed`, `TimeoutStartSec` for the default limit and for a set `background_run_limit` of 3600, `TimeoutStopSec=240`, the recorded `PATH` cleaned (a `PATH` with a relative entry, a missing directory, a duplicate and a `/tmp/...` directory records none of them; an all-bad `PATH` refuses, exit 2), `no After= line`, `OnCalendar` default and with `--time 03:15`, `Persistent`, `RandomizedDelaySec`, `WantedBy`), runs `daemon-reload` and neither `enable` nor `start` (the stub's log); `--enable` adds exactly `enable --now agent-workspace-background-checks.timer`; a second `install` says unchanged and rewrites nothing (mtime kept); `install` over a unit of another `ExecStart` refuses (exit 2) and with `--force` replaces it; `background_results` unset refuses (exit 2) and writes nothing; bad `--time` (`25:00`, `2:5`), `--after` as an unknown option (exit 1; it is gone) and any other unknown option exit 1; `remove` disables only when the stub says enabled, deletes both files, then runs `daemon-reload` (the stub's log shows the order: disable, then daemon-reload, files gone), is a no-op (exit 0, says so) when absent, and leaves the result store and state untouched; `status` for: not installed, installed and matching, the settings' `background_run_limit` changed after install (the differing-limits line, with both numbers), a different `ExecStart`, a hand-edited line, the units installed from one `PATH` and `status` and a repeat `install` run from a different `PATH` (reports the units as matching, shows the recorded `PATH`, rewrites nothing, mtime kept), the lingering line for `Linger=yes`, `Linger=no` and `loginctl` missing, an enabled and active stub (next run shown), a stub answering failure (said as "could not be asked", not "disabled"), and no `systemctl` on `PATH`; with `status` the stub log has no write call; `systemctl` missing makes `install` write the files and say the reload was skipped, and `install --enable` exit 2 with the files written; the derivation check: the number in `TimeoutStopSec` is at least the runner's `3 * GRACE + STOP_SNAPSHOT_CAP` read from the runner's own text, so changing one without the other fails the test.
- `systemd-analyze --user verify` runs on the two generated files in the sandbox only when `systemd-analyze` exists (it is on this machine; checked), reading the files and writing nothing; when absent the case prints `SKIP: systemd-analyze not found` and counts as skipped, never as a pass. If it complains about a `PATH` directory it cannot see, the case names the line it accepted and why, and does not weaken the rest.
- `.agent/scripts/tests/test_background_checks.sh` gains: the cap (`BG_STOP_SNAPSHOT_CAP=1`, a stub `git` on `PATH` that sleeps in `git status` once a marker file exists, a signal after the check, the run ends within the cap and the grace and the check is `failed` with "second snapshot did not finish (exit 124)" and the root's file is written); the cap does not apply without a signal (a snapshot slower than the cap but under `SNAPSHOT_TIMEOUT` completes in an ordinary run); and the header's text is checked for the cap by name.
- Hook scope: an entry for `test_background_checks_timer.sh` in `test_script_tests_hook_scope.sh` (it runs the real script and the real `background_checks.sh` text; the `.agent/scripts` prefix, plus whatever the scan finds); the suite is run to confirm.
- Developing runs only `test_background_checks_timer.sh`, `test_background_checks.sh`, `test_script_tests_hook_scope.sh`, `test_sitrep_background.sh` (unchanged reader, drift check) and the design anchor check; the full pass is left to CI, never `--no-verify`. Nothing in the pull request installs or enables a unit: the script writes units only when the owner runs it.

### Design and knowledge text (part (d))

| File | Change |
|---|---|
| `docs/design.md` `#background-checks` | The timer item moves from `Target` to `Now` as one bullet (units, the fixed names, off until `--enable`, `Persistent`, `KillMode=mixed`, the two timeouts and their derivation, the snapshot cap, the residual stop during `adapter repos` alone, units machine-local and never tracked). With it the `Target` block holds nothing, so it is removed (the key says `Target` is for decided, not built items) and the section's intro sentence "one pull request each" is made past tense; change-log line. `.agent/scripts/check_design_anchors.sh` is run. |
| `.agent/knowledge/background_checks.md` | New section "Running it nightly": install, `--enable`, `status`, `remove`, `--time`, the recorded (cleaned) `PATH` and how to refresh it, the journal command, what a down model server looks like (and that a catch-up run at boot before the model server is up skips that night's model checks; the unit has no `After=` because a user unit cannot order after a system unit such as the model server's), the lingering setting (`status` shows it, the script never sets it; `loginctl enable-linger` is the owner's choice), running again after changing `background_run_limit` (`status` says when), the stop path and its residual (`adapter repos` alone can outlast `TimeoutStopSec`); the interrupt paragraph states the 60 s cap; line 9's "once the timer of part (d) is installed" is made plain |
| `.agent/knowledge/script_reference.md` | Row for `background_checks_timer.sh` |
| `.agent/settings.local.example` | One comment line under `background_run_limit`: the installed timer's limit follows it (run `install` again after a change; `status` says when they differ) |
| `.agent/scripts/background_checks.sh` | Header (Interrupts: the cap and the worst-case stop time); `STOP_SNAPSHOT_CAP` and its use |

Not changed: `_settings.sh` (no new key), the user tier (the timer is a workspace script, not promoted to the user tier, ADR-0016), `AGENTS.md`.

### Open points for (d)

- The default time stays 02:30 (host decision); `--time` changes it.
- The residual stop during `adapter repos` (up to its 600 s bound) outlasts `TimeoutStopSec`: systemd's KILL ends the runner and the previous file stays. Shortening those waits after a signal is a runner change of its own and is left out unless the owner wants it in this pull request.

## Prior Art

The trial scripts (`tool_run.py`, `real_run2.py`, git-ignored on this machine) supply the tool loop, the schema and the instruction text; they are rewritten as small modules, not copied, and the trial's embedding and BM25 first pass is dropped (no dependency beyond the model; the model searches changes itself). Taken from outside tools in the issue: the model drafts and a person decides, a state store so a finding is not repeated and a rejected one stays rejected, unchanged items not rechecked. Rejected: a hosted confirmation pass (nothing unattended spends hosted tokens), git-bug for the state (machine-local judgements must not sync). Reused as they are: the registry, `_settings.sh`, `_issue_helpers.sh`'s slug grammar, `_resolve_default_branch.sh`, `_roadmap_issue_rows.sh`, `sitrep_root.sh`, `sitrep_carried.sh`. For (d): `user_tier_install.sh` is the existing install/check/remove script and gives the verb shape and `--dry-run` habit; its target (`~/.claude`) differs, so nothing is shared. The runner already has the lock, deadline and signal handling the unit relies on, so the unit adds no second lock or watchdog. Outside practice: systemd's `Type=oneshot` with `Persistent=true` timers for a missed night, `KillMode=mixed` for a main process that cleans up its own children. Rejected: cron or `at` (no catch-up, no journal, no stop limit), and `loginctl enable-linger` (the owner's machine decision; the unit runs while he is logged in, or lingering if he sets it; said in the knowledge note, not done by the script).

## Serves

Goals "Quality of the work" (a local model does the janitor reading), "Trust, control and information" (stale work shows without looking), "Flexibility" (readers keep issues from being tied to GitHub); `docs/design.md#background-checks`.

## Design Picture

`docs/design.md#background-checks` changes: the timer item moves to `Now` and the `Target` block is removed. No other section.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| One current design | The design section and the knowledge note are updated in (d)'s pull request; `Target` removed when empty |
| Small steps | (d) is one script, one runner constant and their tests |
| Failed is not clean | A stop cut by the snapshot cap is recorded failed, never "unchanged"; `status` says "could not be asked", never "disabled" |
| Enforce simply | The runner's lock and deadline stay the guards; systemd's limits are the last resort with a margin, derived and tested together with the runner's constants |
| Strict start | Nothing in the pull request installs or enables a unit; `install` does not enable; the job is off until `--enable` |
| Leave a trail | Output to the journal; `status` names the command |
| Only what's needed | No lingering, no `Wants=` on the model server, no second lock |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0009 | No | Bash only; `systemd-analyze` used when present |
| 0016 | Yes | A workspace script, not promoted to the user tier; units are machine-local, outside the repo |
| 0017 | Yes | Design section and change log in the same pull request |
| 0013 | No | The job writes no progress entries |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| The runner's stop path (cap) | Runner header, knowledge note's interrupt paragraph, `test_background_checks.sh`, `TimeoutStopSec` and its test | Yes, (d) |
| A new script in `.agent/scripts/` | `script_reference.md`, hook-scope entry | Yes, (d) |
| `background_run_limit` | The installed unit's `TimeoutStartSec` (`status` says when they differ) and the settings example's comment | Yes, (d) |
| The design's `Target` block | Removed when empty; change-log line; anchor check | Yes, (d) |

## Open Questions

- The `ros2_colcon` `repos` answer omits a repository at the project's root; `_root` covers it when the root is its own repository; the manifest repo, if separate, stays a named gap (from (b); unchanged).
- Owner's veto for (d): the changes to the outline (`--after` dropped; extra options `--time`, `--unit-dir`, `--force`; `install` neither enables nor starts; `install` refuses without `background_results`; the recorded cleaned `PATH`; fixed unit names, one pair per machine), the 60-second stop-snapshot cap, and `TimeoutStopSec=240`.
- Whether the owner wants the residual stop during `adapter repos` shortened in this pull request (open points above); decided by the host and standing: 02:30, no `--after`, the 60 s cap, `TimeoutStopSec=240`, lingering documented and shown, not set.

## Estimated Scope

Four pull requests (a) to (d), "Part of #644" each; the issue closes with (d), so (d)'s pull request says `Closes #644`. (d) is one pull request: one new script, one runner constant, two test suites and the documentation above.

## Changes in this revision

Revision of 2026-12-04, after parts (a), (b) and (c) merged (pull requests 647, 659 and 688):
- Part (c) marked delivered with pointers to its script, tests and knowledge section; its plan and the notes on its revisions are removed, as (a)'s and (b)'s were.
- Part (d) given in full against the merged runner: the units, the interface and five changes from the outline with reasons, the runner's stop-snapshot cap and `TimeoutStopSec` derived from it, `status` and its limit comparison, tests that install nothing (stub `systemctl`, sandbox unit directory, `systemd-analyze --user verify` only when present), and the design and knowledge text it changes.
- The owner's four deferred items (`KillMode=mixed`, `TimeoutStopSec`, the snapshot cap, `status` comparing limits) are each placed.
- Prior Art, Serves, Design Picture, self-check, ADR and consequences tables brought to (d).

Revision after the plan review of `2ee2ac5c` (part (d) only; the host's decisions stand):
- `--after` and the `After=` line dropped; the boot catch-up consequence goes in the knowledge note (review 1, host).
- The residual stop names `adapter repos` alone (the first snapshot and describe are cut at once; the probes and the retake fit inside 240 s) in the plan, runner header, knowledge note and design bullet (review 2).
- The recorded `PATH` is cleaned (absolute existing directories, none under `/tmp`); `status` and a repeat `install` read it from the file, compare the other lines and test from a different `PATH` (review 3 and a suggestion).
- `remove` runs `daemon-reload`, tested; the tests build `PATH` from a folder of links with no `systemctl`; `status` shows the lingering setting read-only (suggestions).
