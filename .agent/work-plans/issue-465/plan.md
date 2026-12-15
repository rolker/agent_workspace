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

## Part A: fix the lookup, one answer to "which suites" (D5)

1. **Vocabulary and scope** (`suites_for_files.sh`): the vocabulary becomes
   every tracked file, not only in-scope ones. A passed file outside the hook's
   scope is mapped like any other: its suites by reference; an unreferenced
   `.md` is documentation (scans only, as since #419); any other unmapped file
   stays ALL. ALL on an error or an unknown stays fail-safe.
2. **Bounded closure**: a document (a leaf) counts for a suite only when the
   suite names it, or when a code file at distance 1 does (the script it tests).
   Code still expands through code (a changed helper must reach the suites of
   its callers, which is real) but the implementer first measures closure size
   per suite by distance from `--dump` and picks the bound (1 or 2 for code,
   1 for documents) that reaches the "after" counts below without dropping a
   suite that names the changed file. A suite that needs a farther file
   declares it with the existing `# covers:` (no new mechanism).
3. **One answer for the consumers.** Today: the hook, CI (`make lint`) and
   the light skill use the runner's lookup; the dispatched implement and fix
   passes (`dispatch_phase.sh` line 723, run-issue step 4 near line 585,
   address-findings near line 218) use a grep for the file name, which misses
   suites that reach a script through another script. Part A changes the
   three texts to: run `bash .agent/scripts/tests/suites_for_files.sh -- <changed
   files>`, and each suite it prints; if it prints `ALL` (a helper, the runner,
   config: nothing narrower is known), run the suites that name the changed
   file (the old grep) and say ALL in the entry; CI on `main` covers the rest
   (owner, 2026-12-04, issue 696, still holds). Pins in `test_dispatch_phase.sh`,
   `test_skill_paths.sh` follow. The light skill and the hook need no text
   change.
4. **Tests**: `test_run_script_tests.sh` synthetic cases for (1) an out-of-scope
   referenced doc, an out-of-scope unreferenced `.md`, an out-of-scope unmapped
   `.sh` (ALL); (2) a hub fixture: a document named only far down a code chain
   selects no suite beyond the one that names it; a helper change still reaches
   its caller's suite; `test_script_tests_hook_scope.sh` drift checks updated
   for the new derivation.
5. **Design picture**: `docs/design.md#review-loop-and-timeline` (the sentence
   that dispatched passes run "the suites that test what they changed" becomes
   "the suites the lookup selects").

Expected suite counts (80 suites), the first three estimated from the direct
greps above plus a distance-1 allowance, to be measured and tabled by the
implementer in the pull request:

| File | Now | After A |
|---|---|---|
| `docs/design.md` | ALL (80) | about 11 to 15 |
| `docs/roadmap.md` | ALL (80) | about 14 to 18 |
| `.claude/skills/sitrep/SKILL.md` | 73 | about 16 to 20 |
| `.agent/scripts/merge_pr.sh` | 72 | about 15 to 25 |
| `.agent/knowledge/host_standing_rules.md` | 2 | 2 |

## Part B: two tiers (D1, D2, D3)

- Each suite declares `# tier: every-issue` or `# tier: nightly` next to its
  `# covers:` / `# scans:` lines, read by `suites_for_files.sh` the same way.
- A scoped selection drops a `nightly` suite unless its own file changed. ALL,
  and a run without `--files`, run both tiers. No declaration reads as
  `every-issue` (today's behaviour, safe); `test_script_tests_hook_scope.sh`
  fails on any suite without one, so a new suite must choose.
- Sorting (D2): an agent lists the 80 suites by D1 and by measured run times
  (one `time` loop, not committed), posts the list for the owner's veto, then
  writes the headers. D1's every-issue class: the suite of the script changed,
  and suites of merge gate, worktree removal and publishing.
- **Main CI and nightly keep running every suite**, by two independent
  triggers, both tested: `make lint` passes all 615 in-scope files, more than
  `FILES_MAX=200`, and includes `Makefile` and `.pre-commit-config.yaml`, which
  are full-run triggers, so ALL; and a bare `run_script_tests.sh` (the nightly
  background check's command) has no `--files`. New test: the full tracked-file
  list selects ALL, and a full run's suite set equals the `test_*.sh` glob.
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

Reviews that catch the real problems, cheaply (the loop's wall-clock cost):
`docs/design.md#rules`.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | A shrinks selection by fixing its cause, not by patching paths; B adds one header word |
| Enforcement over documentation | Tier headers checked by the hook-scope suite; ALL-in-CI guarded by a test |
| Verify before claiming | Counts above measured today; "after" columns are estimates until measured |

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
| dispatched-pass rule | `dispatch_phase.sh`, run-issue, address-findings, their pins | Yes (A) |
| tier header | runner header, `script_header_convention.md` if it lists headers | Yes (B) |

## Open Questions

None for the owner. Not Ask First: AGENTS.md and CI configuration are not
touched. Host-decided, for veto: on `ALL` a dispatched pass falls back to the
name grep, not a full run (keeps the 2026-12-04 rule).

## Estimated Scope

Part A one pull request (two commits: lookup, then consumer texts); Part B one;
Part C later and separate.
