---
issue: 509
---

# Issue #509 — repos-manifest: `add-distro` adds a distro to a system directory

## Issue Review
**Status**: complete
**When**: 2026-11-30 13:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #509

### Scope Assessment

**Well-scoped?** Not as written. The core (`add-distro <name> [--yes]`, with its refusals, on a system set up with `--distro-dirs`, sharing the manifest every distro already reads) fits one pull request. The issue also carries three things that are larger or not built, listed below; with all of them it is two pull requests.
**Right repo?** Yes: `tools/repos-manifest/` in the workspace repo.
**Serves**: "Flexibility" (README goals), the owner's aim of one project root that holds several distros, starting with one and adding more (2026-11-18) — `tools/repos-manifest/docs/design.md#adding-a-distro` (root: `docs/design.md#registry-and-adapters`).
**Design picture?** Changes `tools/repos-manifest/docs/design.md` ("Adding a distro", "Refusals", "What is built", "Open questions") and `docs/manifest/design.md` lines 339 and 564 and `docs/manifest/roadmap.md` line 28. The text is already written (#495, merged); this issue builds it and updates "What is built" in the same change (ADR-0017). Whether to build `manifest_version` now is the owner's (below).
**Dependencies**: #495 (design) and #500 part 1 (`init`, `sync`) are merged. #498 is built as well: `init` takes `--manifest-ref` and `--manifest-path`, `GitLocation` reads a manifest from git, and `show`, `status` and `build` exist. The issue's "Depends on" is met. Downstream: #503's `setup` for a distro not set up yet ("3b") waits on this issue. Nothing on the owner's first aim (p11 on a 24.04 machine using jazzy, one distro) needs it.

### What no longer matches the code and the design

| Issue says | Source on main |
|---|---|
| `[-- <vcs import arguments>]` | Not built for any command: `init` and `sync` take no `--` arguments (the design's "Not built yet" lists "arguments after `--` for `init` and `sync`"). `add-distro` cannot pass what the tool does not pass anywhere. |
| "records the distro in `config.yaml` (with `manifest_version` when `--manifest-ref` was given)" | `manifest_version` is not read or written anywhere. `read_config` accepts no key in a `distros` entry (`_check_keys(settings, ..., (), ())`); `config_text` writes `{}` for each; `Config.distros` is a list of names, with nowhere to hold a version. |
| "reads ... at `--manifest-ref` ... its own local copy afterwards" (Acceptance, third bullet) | The local copy is `local_manifest`, which is not built (not in `read_config`'s keys, in "Not built yet"); `sync`'s step 1, the manifest's own clone, is not built either. Every `sync`, `status`, `show` reads the recorded location from git afresh. The acceptance line cannot be met as written. |
| "It reuses the per-distro sync that #500 builds" | True: `sync.sync_distro(system, config, planned, env)` and `plan_distros`. But `resolve_all` reads the manifest once per run with `read_recorded_manifest(system, config, env)` for all distros; a distro with its own `manifest_version` makes that one read per distinct version, and `status.py:180` and `cli.py:124` (`show`, `resolve`, `validate`) read the same way. |
| Refusals: six rows named | The design's table has seven `add-distro` rows: the first is a name that fails the spec's name rule or differs only in case from a recorded distro. It is missing from the issue. |
| "`init` and `sync` (#500) set up the first distro" | `init` and `sync` are merged, with `status`, `build` and `show`. #498's `--manifest-ref` exists on `init`. |

Other things the plan has to meet:

- Messages that must start naming `add-distro` once it is built: refusal row 1 of `init` ("`sync`, or `add-distro <name>` for a system set up with `--distro-dirs`") and the `init` row for a `--distro` the manifest does not list, both left out on purpose ("A next step that names a command that is not built yet ... is left out"); `tests/test_init_refusals.py` has `NOT_BUILT = ["add-distro", ...]` and asserts no message names it, so the test list changes with the build. The design sentence under the Refusals table ("The `add-distro` rows are not built in this part") goes, and "What is built"'s "Not built yet" line loses `add-distro`.
- Open question the design leaves for this issue: "What a distro's manifest that lacks the system's role or one of its groups gives at `add-distro`" (design "Open questions"; also the "Not built" note at the end of the "sync" edge cases). Mechanism: resolve first, as `init` does, and refuse with nothing changed; the design text then moves from "Open questions" to the command.
- `cli.py` has no `add-distro` parser; the design's "Which distro a command uses" row gives it the distro named as its argument, and `find_system` finds the system from a distro directory too.
- The first distro must be untouched: `config.yaml` is replaced whole (written aside and moved, `replace_file`) and `state.yaml` gains an entry, so "byte-for-byte" holds for the first distro's directories, `resolved/<distro>/` and its state entry, not for those two files as a whole. The acceptance line should say so.

### What the workspace side expects

- `.agent/project_types/ros2_colcon/adapter.sh` line 1403: `setup` refuses a second `--distro` with "one --distro only (a second distro is the tool's add-distro)". It calls no `add-distro`.
- Issue 503's plan: part 3b ("`setup` for a distro not set up yet") waits for this issue and adds no adapter-side substitute; the plan expects `add-distro <x>` with `--manifest-ref` and vcs arguments "as 509 gives them", then the roadmap's "Jazzy is set up from the manifest too" line and the design's `add-distro` step. So the adapter needs `add-distro <name> --yes` at least, non-interactive, with a refusal that reads well in `setup`. `--manifest-ref` is expected by 503 only for a manifest kept on a branch per distro; vcs arguments are not needed by anything built.

### Beyond the owner's words

The owner said: "a project root that holds several distros, starting with one, adding more." That is `add-distro <name>`, its refusals, and the first sync of the new distro. Beyond that, and not asked for:

1. `--manifest-ref` and `manifest_version`: a manifest kept on a branch per distro. It is the largest piece: a per-distro version in `Config`, `config_text` and `read_config`, one manifest read per version in `sync`, `status`, `show`, `resolve`, `validate`, the `add-distro` summary, and a design decision on what `status` and `show` say for a distro on another version. #495 wrote it for the owner's later design discussion, and #503's plan names it, but nothing on p11 needs it today. Ask whether it is wanted now.
2. `[-- <vcs import arguments>]`: not built for `init` or `sync`; build it for all three together when it is asked for, not here.
3. The local-copy read ("its own local copy afterwards") rides on `local_manifest` and `sync` step 1, neither built. Drop it from this issue's acceptance.
4. The case-twin check against recorded distros is small and follows from names being directory names; keep it.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | Action needed | Split off, or ask the owner about, the three items under "Beyond the owner's words": `--manifest-ref` with `manifest_version`, the `--` pass-through, and the local-copy acceptance line. The issue as written needs the per-distro manifest read across five commands. |
| Keep one current design | Action needed | Update the issue's text against the code (table above): the acceptance's local copy, the `--` argument, `manifest_version` as not built, the seventh refusal row. Update the design's "What is built", "Refusals" note, "Open questions" and the manifest-part design/roadmap lines in the same change (ADR-0017). |
| Enforcement over documentation | Watch | A test per refusal row (the issue says this), and the existing `NOT_BUILT` test no longer lists `add-distro`; keep the helper that checks messages for unbuilt command names. |
| A change includes its consequences | Watch | Messages naming `add-distro` (init rows, `sync`'s unrecorded-distro text, the adapter's setup refusal) and the manifest-part roadmap line, as above. |
| Test what you ship | OK | Local git repositories only, as the issue says; each refusal shows nothing changed; an interrupted add-distro finished by `sync --distro` needs a test that kills it after `config.yaml` is replaced (the `signals`/`Stopped` path in `run_sync` is the model). |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 (design updated with the change) | Yes | "What is built", the Refusals note, the Open questions entry. |
| ADR-0022 (a part with its own design) | Yes | The design is `tools/repos-manifest/docs/design.md`; the root design changes only if a manifest-part line changes (`docs/manifest/design.md` 339, 564, roadmap 28). |
| ADR-0013 (progress timeline) | Yes | This entry. |

### Consequences

- `tools/repos-manifest/tests/test_init_refusals.py` `NOT_BUILT`; `init` refusal rows 1 and 9 gain the `add-distro` step.
- `docs/manifest/design.md` lines 339 and 564, `docs/manifest/roadmap.md` line 28 (the row stays open until `build`/`status` lines are all true; check it), `tools/repos-manifest/README.md` and its roadmap.
- #503 part 3b is unblocked by the core command; the adapter's setup message at `adapter.sh:1403` is already right.

### Recommendations

- Ask the owner, before the plan builds it, whether `add-distro --manifest-ref` and `manifest_version` are wanted now. Without them: the core command is one pull request, about the size of `init`'s sync half (a new module plus a parser entry, a `Config` function for adding a distro, the seven refusals, tests, design edits). With them: a second pull request that adds `manifest_version` to `Config`, `read_config`, `config_text`, and the per-version manifest read in `sync`, `status` and `cli`.
- Ask the owner whether the `-- <vcs import arguments>` pass-through is wanted at all; build it, if so, for `init`, `sync` and `add-distro` together.
- Rewrite the acceptance to what is built: drop the local-copy sentence; say the first distro's directories, `resolved/<distro>/` and state entry are unchanged, and that `config.yaml` gains one entry.
- Decide in the plan, and write into the design, the open question of a new distro whose manifest lacks the system's role or a group: resolve before writing anything, refuse with nothing changed, name the role or group.
- Plan the adapter's use: `setup`'s call is `add-distro <name> --yes`; confirm with #503's plan that no other flag is assumed.

### Actions
- [ ] Split off, or ask the owner about, the three items under "Beyond the owner's words": `--manifest-ref` with `manifest_version`, the `--` pass-through, and the local-copy acceptance line. The issue as written needs the per-distro manifest read across five commands.
- [ ] Update the issue's text against the code (table above): the acceptance's local copy, the `--` argument, `manifest_version` as not built, the seventh refusal row. Update the design's "What is built", "Refusals" note, "Open questions" and the manifest-part design/roadmap lines in the same change (ADR-0017).
- [ ] Ask the owner, before the plan builds it, whether `add-distro --manifest-ref` and `manifest_version` are wanted now. Without them: the core command is one pull request, about the size of `init`'s sync half (a new module plus a parser entry, a `Config` function for adding a distro, the seven refusals, tests, design edits). With them: a second pull request that adds `manifest_version` to `Config`, `read_config`, `config_text`, and the per-version manifest read in `sync`, `status` and `cli`.
- [ ] Ask the owner whether the `-- <vcs import arguments>` pass-through is wanted at all; build it, if so, for `init`, `sync` and `add-distro` together.
- [ ] Rewrite the acceptance to what is built: drop the local-copy sentence; say the first distro's directories, `resolved/<distro>/` and state entry are unchanged, and that `config.yaml` gains one entry.
- [ ] Decide in the plan, and write into the design, the open question of a new distro whose manifest lacks the system's role or a group: resolve before writing anything, refuse with nothing changed, name the role or group.
- [ ] Plan the adapter's use: `setup`'s call is `add-distro <name> --yes`; confirm with #503's plan that no other flag is assumed.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:23 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the scope is cut back to the owner's own words; nothing his words ask for is dropped)
**After**: issue-actions
**Decision**: proceed

The Issue Review at `44d3b156` finds the core sound and the issue over-scoped and stale against the code. The drive was started on the owner's go-ahead of 2026-11-30: "While I'm testing the new code, I want you to keep orchestrating progress on the rest of the manifest work."

Scope for this pull request, the core: `add-distro <name> [--yes]` run inside a system directory set up with `init --distro-dirs`; the seven `add-distro` rows of the design's Refusals table (the name-rule and case-twin row included); the manifest resolved for the new distro before anything is written, so a manifest that lacks the system's role or a group for it refuses with nothing changed; the distro recorded in `config.yaml`; its directory made; the first sync of that distro only, through the per-distro sync `sync` already has; tests; the design and roadmap edits that follow (ADR-0017).

Left out, as beyond what the owner asked for. His words for this feature (2026-11-18): a project root that holds several distros, "starting with one, adding more". On 2026-11-30 he said of a later part of the tool: "I just want to make sure that when http(s) support gets added, it doesn't get over-engineered from specs I didn't ask for." Read in that spirit, these three, which only the agent-written issue and design ask for, are not built here and are listed for his veto in the hand-back: `--manifest-ref` on `add-distro` with a per-distro `manifest_version` in `config.yaml` (a manifest kept on a different branch per distro; the largest piece, touching `Config`, `read_config` and the manifest read of five commands); the `-- <vcs import arguments>` pass-through (not built for `init` or `sync` either); and the acceptance line about the manifest's own local copy (it rests on parts of `sync` that are not built). The `--manifest-ref` refusal row stays as a refusal of the option until it is built.

Directions for the plan: the acceptance reworded (the first distro's directories, its `resolved/<distro>/` and its state entry are unchanged; `config.yaml` is replaced whole and `state.yaml` gains an entry); an interruption after the `config.yaml` replace is finished by `sync --distro`, tested; `init`'s refusal rows that will now name `add-distro`, and `tests/test_init_refusals.py`'s `NOT_BUILT` list; the workspace adapter will call it as `add-distro <name> --yes` in a later part of issue 503, not in this pull request.

Manifest work, lighter review level.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-509/plan.md` at `924c2738`

Core `add-distro <name> --yes` only, per the Checkpoint: refusals in the design's order, manifest resolved before anything is written, config.yaml replaced under a small config lock, first sync of that distro through `sync_distros`. `--manifest-ref`/`manifest_version`, the `--` pass-through and the local-copy line are not built (listed for veto in the plan). Tests per refusal row plus an interruption test; design, spec-side and roadmap edits in the same change.

## Plan Review
**Status**: complete
**When**: 2026-11-30 13:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #509 — repos-manifest: `add-distro` adds a distro to a system directory
**Plan**: `.agent/work-plans/issue-509/plan.md` at `924c2738`
**Branch**: `feature/issue-509`

Reviewed against the Checkpoint's scope (core `add-distro <name> [--yes]`), not the issue's older text. Repository: rolker/agent_workspace.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Core command only; one new module, ~9 files. The three cut items are listed for veto. |
| Issue alignment | Good | Covers the Checkpoint's directions (acceptance reworded, interruption test, `init` rows, `NOT_BUILT`, adapter call later). Serves, as checked: "Flexibility" (`README.md#workspace-goals`); `tools/repos-manifest/docs/design.md#adding-a-distro` (root: `docs/design.md#registry-and-adapters`); all three anchors exist. |
| File targeting | Good | Source claims verified: `Config.distros` a list of names, `read_config` refuses any key in a `distros` entry, `config_text` writes `{}` per entry, `replace_file` writes aside and renames, `sync_distro` takes `hold_build_lock(..., holder="sync")` and raises `Refusal` before changing anything, `sync_distros` catches it per distro, `resolve_for`/`plan_distros`/`fetch_from_named` as described, `manifest._NAME` exists, `init.summary`/`init.ask` importable, `cli.py` has no `add-distro` parser. Two doc targets are vague (findings 7, 8). |
| Consequences | Needs work | Design Refusals rows 1/9/279 and the sentence under the table not listed (finding 6); tool roadmap line 41 not named (finding 8). |
| Principle alignment | Good | Minimal; tests per row. `config.lock` is a mechanism choice that earns its place only as finding 1 shapes it. |
| ADR compliance | Good | ADR-0017, ADR-0022, ADR-0013 handled. |
| ROS conventions | N/A | Workspace tool plan. |

### Findings

1. **[Approach, major] `add_distro.py` step 2: write the re-read config, not `new_config`.** The plan builds `new_config` from the config read at step a and writes `config_text(new_config)` after re-reading under the lock. If another `add-distro` recorded Y meanwhile, that write drops Y: the very race the lock is for. Under the lock, write `re-read config + name` and pass that config to `sync_distros`; simpler still, compare the re-read `Config` (less `distros`) with the step-a one and refuse "config.yaml changed while this ran; run it again" if it differs. Use a blocking `flock(LOCK_EX)` for `hold_config_lock` (held for milliseconds; `Stopped` still interrupts it), which removes the "held config lock" refusal and its test. No deadlock or staleness: the config lock is released before `sync_distro` takes the distro lock, never nested, and `flock` dies with the process.
2. **[Approach, minor] `add_distro.py` step 2: repeat check e (`<name>/` exists) under the lock too**, before the replace. Otherwise something made at `<name>/` between e and `os.mkdir` records the distro, then fails with a bare `OSError` message after the record.
3. **[Approach, minor] `add_distro.py`: set the `recorded` flag inside the same `signals_held()` block as `replace_file`** (as `init.make_system_dir`'s `on_made` callback does); a signal between the replace and the flag would otherwise say "nothing was changed" over a recorded distro.
4. **[Approach, minor] `add_distro.py`/`sync.py`: the next step after a failed clone.** `closing()` prints `FINISH` = "run `repos-manifest sync` to finish", which at the system top syncs the first distro too. Print `sync --distro <name>` instead (a parameter to `closing`, or a line after it), and make the clone-failure test assert it.
5. **[Tests, minor] `tests/test_add_distro.py`: "a lock held on the new distro by another sync (nothing changed)" is wrong.** The distro lock is taken inside `sync_distros`, after the record and the `mkdir`; the result is exit 1, the distro recorded, `sync --distro <name>` the next step. Assert that, or drop the case (no real run can hold an unrecorded distro's lock: a racing `add-distro` of the same name is refused at check d under the config lock).
6. **[Consequences, minor] `tools/repos-manifest/docs/design.md` Refusals:** step 6 must also (a) rewrite `init` row 9's next step to what `init.py` will print (no `add-distro <name> --manifest-ref <ref>`), (b) rewrite `add-distro`'s "does not list the distro" row (line ~279) to "add the distro to its `distros:`" as step 1f prints, (c) change the sentence under the table (line ~281) to name `--manifest-ref` instead of `add-distro`, (d) change "Adding a distro"'s "finished with `sync`" to `sync --distro <name>`. "Which manifest a distro reads" has no "not built" note to lose; it needs one added (`manifest_version`, `--manifest-ref` and the local copy are not built).
7. **[Approach, minor] `add_distro.py` step 1f: for a path manifest, call `require_tools()` after the resolve and before the question**, as `init` does; the plan names it only for the git form.
8. **[Docs, minor] Roadmaps:** `docs/manifest/roadmap.md` line 28 becomes true; give it `file-exists tools/repos-manifest/src/repos_manifest/add_distro.py` (the vocabulary already allows `file-exists`, line 27). `tools/repos-manifest/docs/roadmap.md` line 41 ("holds more than one distro, and gains another later without moving the first") also becomes true; give it `file-exists src/repos_manifest/add_distro.py`, as line 34 does. The tool's `README.md` has no command list to edit; add an `add-distro` paragraph under "What works today" beside `init` and `sync`.
9. **[Scope, note] `--manifest-ref` via argparse (exit 2) differs from the Checkpoint's "stays as a refusal of the option".** Argparse is smaller and acceptable; if kept, the design's `add-distro` section says `--manifest-ref` is not accepted yet (a usage error, exit 2), not "the row is not built". Host's call, not the owner's.
10. **[Tests, low] `tests/test_add_distro.py` success test:** also assert `status` at the system top covers both distros and `show`/`build` at the top give the existing "several distros; name one" error, so the two-distro behaviour is pinned.

On the owner's over-engineering concern: `--yes` and the terminal row earn their place (the design already says `add-distro` asks and `--yes` skips; the row is init's four lines, and the adapter needs `--yes`). `config.lock` earns its place only shaped as finding 1; without it a lost entry leaves a cloned `<name>/` that a repeated `add-distro` refuses ("move it out of the way"). The design accepts the same race for `state.yaml`, so the veto alternative (a documented limit) is coherent. No finding is an owner question.

### Summary

The plan is sound and scoped to the Checkpoint; its claims about `system.py`, `sync.py`, `init.py` and `cli.py` hold. One real defect (finding 1: the locked write uses a stale config) and several small directions for the implementer; none needs a re-plan.

### Recommended Actions

- [ ] Finding 1: write the re-read config plus the name under a blocking `config.lock`, or refuse when it changed.
- [ ] Finding 2: recheck `<name>/` under the lock.
- [ ] Finding 3: set `recorded` inside the `signals_held()` block with the replace.
- [ ] Finding 4: name `sync --distro <name>` after a failed clone.
- [ ] Finding 5: fix the distro-lock-held test expectation, or drop it.
- [ ] Finding 6: the four design Refusals/Adding-a-distro edits, and the "not built" note in "Which manifest a distro reads".
- [ ] Finding 7: `require_tools()` for a path manifest before the question.
- [ ] Finding 8: checks on both roadmap lines; README paragraph.
- [ ] Finding 9: say in the design how `--manifest-ref` is rejected.
- [ ] Finding 10: two-distro `status`/`show`/`build` assertions.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:29 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is ready; its ten findings are directions for the implementer, none an owner question)
**After**: plan
**Decision**: proceed

The Plan Review at `fcdcfeab` found the plan ready, with one major finding and nine smaller ones; all ten go into the implement handoff as directions. Host's choices where a finding leaves one: finding 1, the `config.lock` is kept, in the form the review gives (a blocking `flock`; the config written is the one re-read under the lock plus the new name, and that config is the one passed to the sync; no "held config lock" refusal), rather than dropped with the race written down as a known limit: about twenty lines against a silently lost distro entry. Finding 9, `--manifest-ref` is not offered on `add-distro`; argparse refuses it as a usage error with exit 2, and the design says so. Finding 5, the held-distro-lock test expects exit 1 with the distro recorded.

## Implementation
**Status**: complete
**When**: 2026-11-30 13:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-509 at `ec82c098`

- `1c23c295` New `add_distro.py` (`add-distro <name> [--yes]`), `hold_config_lock` in `system.py` (blocking `flock`), `closing(results, finish)` parameter in `sync.py`, `manifest.NAME`/`NAME_RULE` made public, `cli.py` parser; `tests/test_add_distro.py` (30 tests).
- `8edd9469` `init`'s row 1 (system with `--distro-dirs`) and row 9 messages name `add-distro <name>`; `test_init_refusals.py`: `add-distro` out of `NOT_BUILT`, a check that no message names `add-distro` with `--manifest-ref`.
- `ec82c098` Tool `docs/design.md` ("Adding a distro", Refusals rows and notes, "Which manifest a distro reads" not-built note, sync edge case, "What is built", "Not built yet", Open questions), `README.md` paragraph, `file-exists` checks on the two roadmap lines (both evaluate true), `docs/manifest/design.md` lines 339 and 564.
- All ten plan-review findings applied. Departures from the plan: the config lock is blocking with no "held config lock" refusal or test (finding 1); the held-distro-lock test expects exit 1 with the distro recorded (finding 5); `init` row 9 drops the git-form distinction, since `add-distro` has no `--manifest-ref`; added tests for a distro recorded, and a `<name>/` made, while the question waits (findings 1, 2).
- Tests: `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest tools/repos-manifest/tests`: "2152 passed in 724.08s" (the venv's editable install points at the main checkout, so PYTHONPATH was needed to test this branch's source; REPOS_MANIFEST_REQUIRE_COLCON not set). `bash .agent/scripts/tests/test_sitrep_checks.sh`: "301 passed, 0 failed". The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 14:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-509 at `689abaa3`
**Base**: origin/main
**Depth**: Standard (reason: 15 files, +1095 -50, new command with a lock on config.yaml)
**Must-fix**: 1 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix (the script's rule); under the host's lighter review level the fix pass is not re-reviewed, and the must-fix is mechanical

Specialists: static analysis (flake8 clean on the changed Python), governance and plan drift (by the lead; the plan's order and the two Checkpoints' scope are followed), Claude adversarial (fresh subagent), Gemini and Codex (both completed). Tests run: `test_add_distro.py` and `test_init_refusals.py`, 62 passed. Nothing in the workspace parses the changed `init` messages (grep of `.agent/`); the adapter's only mention is a comment line.

### Findings
- [x] (must-fix) The new distro is resolved and planned against the config read before the lock (`wanted`), and only `check_system` is repeated under it. With `fetch_from`, `resolve_for` refuses two repos of one name with different urls across every recorded distro (`fetch_from._one_repo_per_name`); a distro recorded by another `add-distro` while this one waited is never checked against the new one, so both get recorded and every later `sync` refuses both. Under the lock, when the config read differs from the one read before it (its distros, or a shared setting edited meanwhile), resolve and plan again from the config read under the lock; a failure is the same "nothing was changed" error, before `replace_file`. Add a test with `fetch_from` and a conflicting repo recorded meanwhile (Claude adversarial, Codex, Gemini) — `tools/repos-manifest/src/repos_manifest/add_distro.py:135-160`
- [x] (suggestion) The Refusals table and its prose say each command checks the rows in the order listed, and `add_distro.py`'s docstring says it follows that order, but `add-distro` checks its own rows first, the tools row after the manifest read (path form) and the terminal row last, after a git fetch; `init` does the same. Say so in the design, or move the shared rows (Gemini) — `tools/repos-manifest/docs/design.md:276-305`, `tools/repos-manifest/src/repos_manifest/add_distro.py:3` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Tests: nothing makes two runs contend for `config.lock` itself (the `_Meanwhile` tests would pass with `hold_config_lock` a no-op); the two "refused meanwhile" tests compare `config.yaml` and the directory, not the whole tree; no test uses a manifest in the git form (Claude adversarial, Gemini, Codex) — `tools/repos-manifest/tests/test_add_distro.py:255-297` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) A refusal raised under the lock (same distro or `<name>/` made meanwhile) leaves a new `.repos-manifest/config.lock` behind, so "a refusal changes nothing" is not literal; say so, or accept it as the build locks are (Claude adversarial) — `tools/repos-manifest/src/repos_manifest/system.py:616-635` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `replace_file` writes `config.yaml` with the default mode, so a `config.yaml` its owner made `0600` (a `fetch_from` prefix may carry credentials) becomes world-readable on the first `add-distro`; keep the existing file's mode (Codex) — `tools/repos-manifest/src/repos_manifest/add_distro.py:162`, `tools/repos-manifest/src/repos_manifest/system.py:407` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Pre-existing, not this diff's: `put_distro_state` reads, changes and replaces `state.yaml` with no lock across distros, so syncs of two distros at once (now also an `add-distro`'s first sync beside a `sync` of the first distro) can drop each other's entry updates; its own issue (Codex) — `tools/repos-manifest/src/repos_manifest/system.py:503-510` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `init`'s row 9 next step says `add-distro <name>` though the distro is known (`unlisted[0]`), and no longer offers the simpler path of adding the distro to `distros:` and running `init` again — `tools/repos-manifest/src/repos_manifest/init.py:110-111` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

## Implementation
**Status**: complete
**When**: 2026-11-30 14:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-509 at `f330be13`
**Addressed**: Local Review (Pre-Push) at `689abaa3` (2026-11-30 14:05 -05:00)
**Commits**: 89f8ebc8 (fix), f330be13 (box checks)

### Actions
- [x] (must-fix) Under the config lock, `config.yaml` read again is compared with the one the new distro was resolved and planned from; any difference (a distro recorded meanwhile, a shared setting edited) is refused before `replace_file`: exit 1, one `ERROR:` line that the system's configuration changed while this command was waiting, nothing was changed, run `repos-manifest add-distro <name>` again. No re-resolve under the lock (the host's choice of the two fixes the reviews named). The "same name recorded meanwhile" and "`<name>/` made meanwhile" refusals are kept (checked first). Tests: the old "a distro recorded meanwhile is kept" now expects the refusal, humble still recorded and the tree otherwise unchanged; new: a shared setting (groups) edited meanwhile; new: `fetch_from` with a conflicting distro (`x/tools` vs `y/tools`) recorded meanwhile, whose second run is then refused as "both named tools". All three fail on the old code (seen: old code printed "Distro three is added."). Design "Adding a distro" and a Refusals row updated — `tools/repos-manifest/src/repos_manifest/add_distro.py:155-170`, `tools/repos-manifest/tests/test_add_distro.py`, `tools/repos-manifest/docs/design.md`
- [x] (suggestion) Check order stated in the design and the docstring — `tools/repos-manifest/docs/design.md:276-305`, `add_distro.py:3` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Test gaps: no test contends for `config.lock`; two tests compare only `config.yaml` and the directory; no git-form manifest test — `tests/test_add_distro.py:255-297` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) A refusal under the lock leaves a new `config.lock` (the new shared-setting test excludes that file from its tree comparison for this reason) — `system.py:616-635` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `replace_file` resets `config.yaml`'s mode — `add_distro.py:162`, `system.py:407` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Unlocked `state.yaml` writes across distros, older than this branch — `system.py:503-510` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `init` row 9's message — `init.py:110-111` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### Checks
- `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest tools/repos-manifest/tests/test_add_distro.py tools/repos-manifest/tests/test_init_refusals.py`: `64 passed in 19.04s`
- The same over the whole `tools/repos-manifest/tests`: `2154 passed in 740.00s (0:12:19)`
- Pre-commit hooks ran on each commit with `SKIP=validate-script-tests` (black reformatted the test file once, then all passed); the full pre-commit pass is left to the host.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:21 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass, no second round)
**After**: publish
**Decision**: publish

Written by the host where `next` would start a second pre-push review round (`action=review-code` after the one fix pass's `## Implementation` at `948222a5`), under the manifest-work rule in `.agent/knowledge/host_standing_rules.md`. The fix pass (commit `89f8ebc8`) fixed the review's one must-fix (`tools/repos-manifest/src/repos_manifest/add_distro.py:135-160`) by the host's choice of the smaller fix: when `config.yaml` changed while the command was waiting, `add-distro` refuses with nothing changed and says to run it again; its three tests failed on the old code. After it the host merged origin/main (`bb0259b3`, clean; pull request 620 had merged), and the host's full pre-commit pass ran on `bb0259b3` with no SKIP: every hook passed (exit 0). The tool's own pytest suite is not a pre-commit hook; the fix pass ran the whole of it against this branch's source ("2154 passed in 740.00s") and CI runs it on the push.

The review's six suggestions, deferred by the fix pass, for the findings question and the one follow-up issue:

- The design and the docstring say the Refusals table is checked in the order listed; `add-distro` checks its own rows first, the tools row after the manifest read, and the terminal row last (`init` does the same) — `tools/repos-manifest/docs/design.md:276-305`, `tools/repos-manifest/src/repos_manifest/add_distro.py:3`
- Test gaps: no test makes two runs contend for `config.lock`; two "refused meanwhile" tests compare only `config.yaml` and the directory, not whole trees; no test uses a manifest in the git form — `tools/repos-manifest/tests/test_add_distro.py:255-297`
- A refusal raised under the lock leaves a new `config.lock` behind, so "a refusal changes nothing" is not literally true — `tools/repos-manifest/src/repos_manifest/system.py:616-635`
- `replace_file` resets `config.yaml` to the default mode, so a file its owner made 0600 becomes world-readable; a `fetch_from` prefix may carry credentials — `tools/repos-manifest/src/repos_manifest/add_distro.py:162`, `system.py:407`
- Older than this branch: `put_distro_state` reads, changes and replaces `state.yaml` with no lock across distros, so syncs of two distros at once can drop each other's entry updates; this now includes an `add-distro`'s first sync beside a `sync` of the first distro — `tools/repos-manifest/src/repos_manifest/system.py:503-510`
- `init` row 9's message says `add-distro <name>` though the distro's name is known, and dropped the option of adding the distro to `distros:` and running `init` again — `tools/repos-manifest/src/repos_manifest/init.py:110-111`

Also for that issue, from the implement pass: the workspace venv's editable install of the tool points at the main checkout, so a plain `pytest` run from a worktree tests main's source; a branch's tests need `PYTHONPATH=tools/repos-manifest/src`.

Outside reviewers: Gemini and Codex both ran in the one review round, with substance (the must-fix). Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Local Review
**Status**: complete
**When**: 2026-11-30 14:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #623 at `316327b`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 5

Cold read of the final diff by Codex alone (about 47 s, EXIT=0), given the title, URL and diff only; Copilot not requested (owner, 2026-11-30). Lead check of the config-lock comparison: `now != config` compares the parsed `Config` dataclasses (GitLocation and FetchFrom are frozen dataclasses, so field equality), and `read_config` accepts only keys `Config` holds (distro settings must be empty), so a reformatted but equal file is accepted, any recorded change is refused, and what is written (`config` plus the name) equals the re-read file plus the name. Codex's three must-fix claims are downgraded: the state.yaml race is in the unchanged `put_distro_state` (two syncs of different distros race on main too); the mode reset gives config.yaml the mode init gives it, nothing is lost; record-before-mkdir fails only in a sub-millisecond race with a user's own sync, or for a distro name past NAME_MAX, and both say to run sync. `pytest tools/repos-manifest/tests/test_add_distro.py`: 32 passed.

### Findings
- [ ] (suggestion) The `state.yaml` read-modify-replace in `put_distro_state` is not serialized across distros, so two overlapping syncs of different distros (an add-distro's first sync among them) can drop one's update; existing on main, worth its own issue — `tools/repos-manifest/src/repos_manifest/system.py:505`
- [ ] (suggestion) Replacing `config.yaml` resets its mode to the umask default, undoing a user's `chmod 600` on a file that can hold a credential-bearing manifest url; keep the existing file's mode — `tools/repos-manifest/src/repos_manifest/add_distro.py:170`
- [ ] (suggestion) The distro is recorded before its directory is made, so an `mkdir` failure that sync cannot fix (a name past NAME_MAX) leaves a recorded distro needing a hand edit; consider making the directory first under the lock and removing it if the replace fails — `tools/repos-manifest/src/repos_manifest/add_distro.py:173`
- [ ] (suggestion) The design says a file that "differs in any way" is refused and that the lock is held "only for the read and the rename"; the code compares parsed values (comments or formatting edited meanwhile are accepted and then dropped by the rewrite) and also holds the lock for the `mkdir`; align the wording with the code — `tools/repos-manifest/docs/design.md:247`
- [ ] (suggestion) No test holds the config lock while add-distro waits on it (the "meanwhile" tests finish the other run before the lock is taken), and none shows an equal but reformatted config accepted — `tools/repos-manifest/tests/test_add_distro.py:287`

## Integrated Review
**Status**: complete
**When**: 2026-11-30 14:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #623 at `316327b`
**Sources**: 3 (Local Review (Pre-Push) @ `689abaa3`, its six deferred suggestions taken from the host's `## Checkpoint` (After: publish) since their boxes are checked; Local Review @ `316327b` (Codex cold read); CI rollup)
**Cross-source confirmations**: 4 (between the two local reviews; no pull-request reviews exist: Copilot not requested, owner 2026-11-30 "Stop asking and waiting for copilot")
**CI**: all-pass

Both runs of every check passed at `316327b`: Lint (pre-commit), Validate Adapter Contract, Validate Documentation, repos-manifest tests on Python 3.10 and 3.14 (`gh pr checks 623`). The pre-push review's one must-fix is fixed (commit `89f8ebc8`). No must-fix is open.

The cold read's three downgrades, checked against the source:
1. `state.yaml` race: holds. `system.py`'s diff against origin/main only adds `hold_config_lock` (+26 lines); `put_distro_state` on origin/main is the same read, change, `replace_file` with no lock across distros, and `sync --distro <name>` exists on main (`cli.py`, `run_sync(args.distro)`) taking only that distro's build lock, so two `sync --distro` runs of different distros race on main today.
2. Mode reset: holds. `init` writes `config.yaml` with `default_mode(0o666)` (`init.py:258`) and `replace_file` gives every caller the same mode (`state.yaml`, `built-<distro>.yaml`, `build.py:295`). New in this diff: `add-distro` is the first command that rewrites `config.yaml` after `init`, so a user's `chmod 600` is now undone where on main it lasted. Nothing is lost; a suggestion.
3. Record before `mkdir`: the downgrade's conclusion holds, its reasoning does not. Probed with a manifest listing a 300-character distro: `add-distro` exits 1 with "... is recorded: run `repos-manifest sync --distro <name>` to finish"; `sync --distro <name>` and plain `sync` then fail on every run ("`.repos-manifest/build-<name>.lock`: cannot be opened: File name too long"; plain `sync` still syncs jazzy, exit 1); `add-distro <name>` again is refused as already recorded; there is no remove command, so a hand edit of `config.yaml` is the only way out. The name rule (`manifest.py:42`) has no length bound, and the bound that matters is the lock file's, `build-<name>.lock`, so the dead end starts near 245 characters, where `mkdir` succeeds; making the directory first, as the review suggests, would not fix it. It is not this diff's: `init --distro-dirs --distro <name>` on the same code leaves the same system (probed at 250 and 300 characters: `config.yaml` written, "the system is set up: run `repos-manifest sync` to finish", `sync` fails the same way forever). Against the must-fix bar: `config.yaml` stays valid, no refusal changes anything, and the wrong next step is one `init` already gives on main for the same input; so a suggestion, with the real fix named below for the follow-up issue.

### Findings
- [x] (cross-confirmed) `put_distro_state` reads, changes and replaces `state.yaml` with no lock across distros, so two syncs of different distros at once (an `add-distro`'s first sync among them) can drop each other's update; older than this branch, its own issue (Local Review (Pre-Push) @ `689abaa3` via Checkpoint + Local Review @ `316327b`) — `tools/repos-manifest/src/repos_manifest/system.py:503-510` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (cross-confirmed) Replacing `config.yaml` resets its mode to the umask default, undoing a user's `chmod 600` on a file whose `fetch_from` prefix or manifest url may carry a credential; keep the existing file's mode (Local Review (Pre-Push) @ `689abaa3` via Checkpoint + Local Review @ `316327b`) — `tools/repos-manifest/src/repos_manifest/add_distro.py:170`, `tools/repos-manifest/src/repos_manifest/system.py:407` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (cross-confirmed) Tests: nothing holds `config.lock` while `add-distro` waits on it (the "meanwhile" tests finish the other run before the lock is taken, so they pass with `hold_config_lock` a no-op); no test shows an equal but reformatted `config.yaml` accepted; two "refused meanwhile" tests compare only `config.yaml` and the directory, not the whole tree; no test uses a manifest in the git form (Local Review (Pre-Push) @ `689abaa3` via Checkpoint + Local Review @ `316327b`) — `tools/repos-manifest/tests/test_add_distro.py:255-297` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (cross-confirmed) The design's wording against the code: the Refusals table and `add_distro.py`'s docstring say rows are checked in the order listed, but `add-distro` (and `init`) check their own rows first, the tools row after the manifest read and the terminal row last; "Adding a distro" says a file that "differs in any way" is refused, but the code compares parsed values (a comment or formatting edited meanwhile is accepted and then dropped by the rewrite), and says the lock is held "only for the read and the rename", but it is also held for the `mkdir` (Local Review (Pre-Push) @ `689abaa3` via Checkpoint + Local Review @ `316327b`) — `tools/repos-manifest/docs/design.md:247`, `tools/repos-manifest/docs/design.md:276-305`, `tools/repos-manifest/src/repos_manifest/add_distro.py:3` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (suggestion, Local Review @ `316327b`) A distro name the filesystem cannot hold is recorded and then never syncs: no length bound in the name rule, and the dead end starts near 245 characters (the `build-<name>.lock` file), not at `mkdir`; `init` does the same on main. Fix: refuse, before anything changes, a distro name whose longest derived file name (`build-<name>.lock`, `built-<name>.yaml`, `resolved/<name>`, `<name>/`) passes NAME_MAX, in `check_system` and in `init`, with a test for each — `tools/repos-manifest/src/repos_manifest/add_distro.py:173`, `tools/repos-manifest/src/repos_manifest/manifest.py:42` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (suggestion, Local Review (Pre-Push) @ `689abaa3` via Checkpoint) A refusal raised under the lock leaves a new `.repos-manifest/config.lock` behind, so "a refusal changes nothing" is not literally true; say so, or accept it as the build locks are — `tools/repos-manifest/src/repos_manifest/system.py:616-635` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (suggestion, Local Review (Pre-Push) @ `689abaa3` via Checkpoint) `init` row 9's next step says `add-distro <name>` though the distro's name is known (`unlisted[0]`), and no longer offers adding the distro to `distros:` and running `init` again — `tools/repos-manifest/src/repos_manifest/init.py:110-111` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)
- [x] (suggestion, Checkpoint note from the implement pass) The workspace venv's editable install of the tool points at the main checkout, so a plain `pytest` from a worktree tests main's source; a branch's tests need `PYTHONPATH=tools/repos-manifest/src` — `tools/repos-manifest` (deferred: owner, 2026-11-30: Merge; follow-up issue 624)

### False positives
- None. Codex's three must-fix claims are kept as suggestions (above), not dismissed.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:41 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

"Merge (Recommended)"

Asked at the findings checkpoint for pull request 623, together with the merge question as the manifest-work rule says, after the Integrated Review at `186aea4c` (CI all-pass on `316327b`, no must-fix, eight suggestions from the pre-push review, the Codex cold read and the host's publish checkpoint, four of them found by both reviews). The dialog listed all eight with their `file:line`, the three Codex must-fix ratings that two reviewers downgraded (the long-name case with what triage's test showed), what the pull request does, and the three things left out on purpose (`--manifest-ref` on `add-distro` with a per-distro manifest version, the vcs-arguments pass-through, the manifest's local copy). The option he chose read: "I open one follow-up issue holding F1 to F8, tick them as deferred, and merge through the merge script. Issue 509 closes. The three items left out on purpose stay unbuilt and listed in the design."

The follow-up issue for this pull request's deferred suggestions is #624 (one issue, its body naming pull request 623), opened on this answer under the standing authorization of the manifest-work rule.

Outside reviewers for this pull request: Gemini and Codex ran in the one pre-push round, with substance; the cold read's agent was Codex, with substance; Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").
