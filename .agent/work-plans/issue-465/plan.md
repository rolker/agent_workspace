# Plan: Run the script test suites when a chunk of work is done, not on every commit

## Issue

https://github.com/rolker/agent_workspace/issues/465

## Context

Delivered: the rule on when suites run (pull request 490, 2026-11-17: dispatched
passes keep `SKIP=validate-script-tests` and run only the suites that test what
they changed). The issue stays open for the owner's 2026-12-09 comment, "Next
step: two tiers of test suites", items D1 to D5. D1 (two tiers), D2 (an agent
sorts, owner vetoes, the header declares the tier) and D3 (escapes recorded;
no suite ever moves up a tier by itself) are decided and not reopened. His
goal: tests do not belong on every commit; run them once a chunk of work is
done, for faster iterations.

Measured on main at 905b15a1 (suites: 80): `docs/design.md` and `docs/roadmap.md`
select ALL; a skill file 73; `merge_pr.sh` 72; `host_standing_rules.md` 2.

**This plan asks to have Part A implemented next.** Part B is planned to
review its design; Part C is described only. Each is a pull request useful
alone, "Part of #465", the last "Closes".

## Root cause of the wide fan-out (D5)

Two separate causes, from `suites_for_files.sh --dump` and its stderr:

1. **ALL for design.md and roadmap.md.** The hook's `files:` regex
   (`.pre-commit-config.yaml`) has no `docs/`; `suites_for_files.sh` builds
   its reference vocabulary only from in-scope files, and a passed file outside
   scope is a hard ALL (`run_all(... outside the hook's files:/exclude: scope)`,
   about line 652). The hook never passes such a file, so this fires only for
   direct `--files` callers (the dispatched passes, the light skill), and
   design.md, named by 11 suites, can never map.
2. **Closure through code, a hub.** A suite's closure expands through every
   code file it names, by any mention. `_project_registry.sh` names
   `worktree_create.sh` and `project_setting.sh`; `_issue_helpers.sh` and
   `session_root.sh` lead on to `sitrep_root.sh`, `dispatch_phase.sh`, and so on.
   72 of 80 suites reach the same blob (`test_capture.sh`, which tests one
   script, has 145 files in its closure, 25 of them `SKILL.md`). Two of those
   code files reach every skill: `check_design_anchors.sh:489` globs
   `.claude/skills/*/SKILL.md` and `dispatch_phase.sh:704` names
   `run-issue/SKILL.md`, and a basename mention maps every file of that name. So a
   skill file's 73 and merge_pr.sh's 72 are the blob, not dependencies. Evidence:
   only 16 suites name a skill file directly, 15 name `merge_pr.sh`, 11 name
   design.md, 14 roadmap.md (greps of `tests/test_*.sh`).

## Part A: fix the lookup (D5)

Corrected after the plan review of 2026-12-15 (findings 1 to 4, and the
checkpoint after it).

1. **Vocabulary and scope** (`suites_for_files.sh`): the vocabulary becomes
   every tracked file minus what the hook's `exclude:` names. A passed file
   outside the hook's `files:` is mapped like any other: its suites by
   reference; an unreferenced `.md` is documentation (scans only, as since
   #419); any other unmapped file stays ALL. An excluded path
   (`.agent/work-plans/...`) is never in the vocabulary and selects nothing when
   passed, alone or in any mix. ALL on an error, on the full-run triggers and
   on an unknown stays fail-safe.
2. **Bounded closure, the bound fixed**: a document counts for a suite at
   distance 1 (the suite itself names it) or by `# covers:`; code counts at
   distance 2. The script's header defines "distance". A suite that needs a
   farther file declares it with the existing `# covers:` (no new mechanism).
   The five suites whose traced dependencies the bound drops (review finding 4:
   `test_done_not_closed.sh`, `test_done_not_closed_unit.sh`,
   `test_fresh_clone_no_project.sh`, `test_issue_repo.sh`,
   `test_package_issue_loop.sh`) get `# covers:` lines.
3. **Out of Part A: the dispatched passes' rule.** They keep today's name grep;
   `dispatch_phase.sh`, run-issue and address-findings are not touched, nor is
   the sentence in `docs/design.md#review-loop-and-timeline`. On the last 30
   merges the switch would have taken a pass from a median of 6.5 suites to
   22.5 or more (review finding 1). Reconsidered after Part B, with counts
   before and after.
4. **Tests**: `test_run_script_tests.sh` synthetic cases for an out-of-scope
   referenced doc, an out-of-scope unreferenced `.md`, an unmapped `.sh` (ALL);
   an excluded path alone and mixed; a document reachable only down a code
   chain, which selects only the suite that names it; code at distance 2 kept
   and beyond it not; a changed helper as today. `test_script_tests_hook_scope.sh`
   drift checks stay green without loosening.

The number of suites a file selects is a result, measured with the finished
script and reported in the implementation entry, not a target. Before Part A
(80 suites): `docs/design.md` and `docs/roadmap.md` ALL, sitrep's `SKILL.md` 73,
`merge_pr.sh` 72, `host_standing_rules.md` 2.

## Part B: two tiers (D1, D2, D3)

- Each suite declares `# tier: every-issue` or `# tier: nightly` next to its
  `# covers:` / `# scans:` lines, read by `suites_for_files.sh` the same way.
- A scoped selection drops a `nightly` suite unless its own file changed, or it
  is a changed script's own suite (`test_<name>.sh`, `test_<name>_*.sh`), which
  D1 keeps whatever its tier. ALL, and a run without `--files`, run both
  tiers. No declaration reads as `every-issue` (today's behaviour, safe);
  `test_script_tests_hook_scope.sh` fails on any suite without one, so a new
  suite must choose.
- Sorting (D2): an agent lists the 80 suites by D1 and by measured run times
  (one `time` loop, not committed), posts the list for the owner's veto, then
  writes the headers. D1's every-issue class: the suite of the script changed,
  and suites of merge gate, worktree removal and publishing.
- **Main CI and nightly keep running every suite**, by two independent
  triggers, both already tested (`test_script_tests_hook_scope.sh`: the full
  in-scope list selects ALL; `test_run_script_tests.sh` case (n): a full run
  skips no suite): `make lint` passes all 293 in-scope files
  (615 match `files:`, 293 are left after `exclude:`), more than
  `FILES_MAX=200`, and includes `Makefile` and `.pre-commit-config.yaml`, which
  are full-run triggers, so ALL; and a bare `run_script_tests.sh` (the nightly
  background check's command) has no `--files`. No second copy of those tests:
  case (n) gains a synthetic suite declared `# tier: nightly`, which fails if
  the tier filter leaks into a full run.
  `validate.yml` and AGENTS.md are untouched.
- **If the nightly background check is off** (this machine, workspace root),
  a nightly-tier failure is caught by main CI after the merge: it runs on every
  push to `main` and daily, runs ALL, and the sit-rep reports a failing main CI.
- **Honest cost**: a change that breaks a nightly-tier suite merges green
  and shows red on `main` afterwards, the pattern of issues 750 and 752 (CI red
  several times on 2026-12-10/11 because pull requests ran named suites). Part A
  narrows selection too, so both parts add to it; the hope is that nightly-tier
  suites (prose pins, broad scans) rarely break on a change that does not touch
  their subject. D3: each such catch is a row in
  `.agent/knowledge/test_tier_escapes.md` (date, suite, the change that let it
  through); nothing reads it automatically and no suite moves up on its own.
- Design picture: `docs/design.md#merge-gate` (what catches a bad merge: both
  tiers on main CI) and `#background-checks` (the `test_suite` check runs both
  tiers); `#review-loop-and-timeline` gains the tier sentence.

## Part C: where nightly runs (D4), described only

Check first what exists: the `test_suite` background check
(`.agent/background_checks/test_suite`, nightly user timer) and the daily CI
cron. Neither has per-OS-release images; no container tooling exists in
`.agent/` beyond `detect_cli_env.sh` mentions. Part C would add container
images for each supported OS release (the git 2.43 / Ubuntu 24.04 case from
issue 731) that run the `test_suite` check's command, generic, no machine
named. Needs its own design discussion; not planned in detail.

## Prior Art

Reused: `# covers:` / `# scans:` headers, `suites_for_files.sh` and its
`--dump`, the runner's ALL fallbacks, `test_script_tests_hook_scope.sh` drift
checks, the `test_suite` background check, main CI's daily run. Rejected: a
second declaration mechanism, automatic tier moves (owner), filtering by tier
in CI.

## Serves

README's Workspace goals, Quality of the work, "A safeguard has to earn its
cost": `docs/design.md#review-loop-and-timeline`.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | A shrinks selection by fixing its cause, not by patching paths; B adds one header word |
| Enforcement over documentation | Tier headers checked by the hook-scope suite; ALL-in-CI guarded by a test |
| Verify before claiming | Counts above measured today; the after counts are measured with the finished script |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 | Yes | CI on main stays the full check; hook is the local mirror |
| ADR-0017 | Yes | Sections named per part above |
| ADR-0004 | Yes | Hook scoping stays layered with CI |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| lookup derivation | `test_run_script_tests.sh`, hook-scope drift test, the header of `suites_for_files.sh` | Yes (A) |
| the closure bound | `# covers:` lines in the suites whose real dependencies it drops | Yes (A) |
| dispatched-pass rule | `dispatch_phase.sh`, run-issue (two places), address-findings, `host_standing_rules.md`, their pins | No: reconsidered after Part B |
| tier header | runner header, `script_header_convention.md` if it lists headers | Yes (B) |

## Open Questions

None for the owner. Not Ask First: AGENTS.md and CI configuration are not
touched.

## Estimated Scope

Part A one pull request; Part B one;
Part C later and separate.
