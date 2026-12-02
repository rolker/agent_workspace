# Plan: Revisit CI so it keeps catching defects without stalling merges

## Issue

https://github.com/rolker/agent_workspace/issues/550

## Status of the parts (revised 2026-12-02, sixth revision: answers the plan review of `3577dd91`)

| Part | State |
|---|---|
| 1. The sit-rep shows a red main | **Delivered**: pull request 619 (`sitrep_ci_main.sh`, the sit-rep's Problems line). |
| 2a. Full local pass before the merge question, no Copilot request, `**CI**: none`, standing rules | **Delivered**: pull request 639. |
| 2b. The merge script reads each root's `ci_wait` (`wait` or `never`); the workspace's value is `never` in the tracked `.agent/workspace_settings` | **Delivered**: pull request 642, merged 2026-12-02 (main is at `43054fe3`). |
| 3. The CI workflow triggers, with the ADR rewording the owner deferred to it | **This plan: one pull request, `Closes #550`.** |

This revision answers the plan review of `3577dd91` (needs-work): F1 the
Done-when wait measurement is a plan step (step 7); F2 the hook scope is
decided (step 3a); F3 `address-findings:207-209` and a wider search; F4
verification order; F5 the `wait` coupling is written down; F6 the Serves
line; F7 and F8 go to the owner (end of this file).

The earlier plan text for parts 1 to 2b is in the history of this file (commit
`c7baaaa4` and before); it is not repeated here.

## Context

Settled by the owner, not asked again (timeline of this issue):

- **A**, 2026-11-30: "Should a merge ever wait on CI?" A = "Never. CI runs
  after the merge and on a schedule. A red main shows in the sit-rep."
  Answer: "Let's go with A."
- **O3**, 2026-11-30, yes to exactly: "CI runs on a push to main, daily on a
  schedule, and when started by hand. The pull-request trigger and the
  feature-branch and fix-branch push triggers are removed. A newer run on
  the same branch cancels the older one. Python 3.10 and 3.14 both stay. No
  path filters."
- **O4**, 2026-11-30: amend ADR-0005 and ADR-0004's row in place with a
  dated note. **O-1**, 2026-12-01: yes, for every root (text in
  `docs/decisions/0005*.md` and `0004*.md` today).
- **QA, QB**, 2026-12-01 ("Looks good"): a project waits by default; the
  workspace's `never` is its own setting, backed by its local full pass.
- **Findings checkpoint, pull request 642, 2026-12-02**: on the Codex
  cold-read suggestion about two ADR sentences, "Merge now, reword in part
  3". This part carries the rewording (below).
- **The owner's words, 2026-12-02**, as background only: "my goal is to make
  github ci a nice-to-have, but not a critical part of our pipeline. An
  agent is working on background tasks using local llms on pickerel that
  would run on a schedule, starting with daily. We could run our own CI
  there on a schedule and use that as a guard for some of the problems that
  slip by. I think 550 is the quick fix to speed up the dev cycle without
  putting in place the replacement." Part 3 is that quick fix.

**Not in this part**: a CI of our own on a schedule (the pickerel work); any
change to `merge_pr.sh`, to the sit-rep script, or to a project's CI.

## The ordering condition (owner answer O3, "pulled on every machine")

O3's words, quoted above, contain no ordering. The condition comes from the
host's decision at the 2026-12-01 15:04 checkpoint (listed for his veto, not
vetoed) and the first plan review's finding 6: Part 3 comes after the
merge-script part is merged *and pulled on every machine*, because a machine
whose main checkout still has the old `merge_pr.sh` waits for CI on a
workspace pull request, and once pull requests start no CI it waits 120 s and
refuses ("no checks registered", with a `--no-wait` hint). That is loud, not
silent, and passing `--no-wait` merges.

- **Met on this machine** (checked 2026-12-02): the main checkout is at
  `43054fe3`, equal to `origin/main` after a fetch, and
  `ci_wait.sh --root workspace --source` there prints `never (.agent/workspace_settings in the main checkout)`.
- **Not checkable from here: the other machine(s).** The owner's check, one
  command in that machine's main checkout:
  `.agent/scripts/ci_wait.sh --root workspace --source` must print `never`
  (an older checkout has no such script or prints nothing); the cause is
  `git pull` there. The host repeats the check on this machine at the merge
  checkpoint and states the other machine's status in it. Listed as **Q3**.

## Facts read from the code (2026-12-02)

- `.github/workflows/` holds one file, `validate.yml` (the sit-rep script
  and its tests refer to it only as fixtures). Triggers: `push` to `main`,
  `feature/**`, `fix/**`; `pull_request` to `main`. No `concurrency`, no
  `schedule`, no `workflow_dispatch`, no path filters. Four jobs:
  `validate-scripts` (Lint, Python 3.10), `validate-adapter-contract`
  (3.10), `validate-repos-manifest` (matrix 3.10 and 3.14, fail-fast off),
  `validate-documentation`.
- `.agent/templates/ai-review.yml` is a template for other repositories, not
  a workflow of this one: untouched. GitHub's own Copilot reviewer workflow
  (`dynamic/`) is not ours and is left out by the sit-rep and `merge_pr.sh`.
- `sitrep_ci_main.sh` already counts the events `push`, `schedule` and
  `workflow_dispatch` on the default branch (line 198) and
  `test_sitrep_ci_main.sh` has cases for all three (lines 200, 359, 370,
  379, 599). So the red-main line already reads what these triggers produce:
  no change to the script, the sit-rep, or those tests.
- Branch protection: the one ruleset on `main` (`require_pr`) has the rules
  `deletion`, `non_fast_forward`, `pull_request`; classic protection is
  absent (re-read 2026-12-02). No required status check names a job of this
  workflow, so removing the pull-request trigger cannot leave a pull request
  waiting for a check that never reports. The repository is public.
- GitHub reads a `pull_request` or `push` workflow from the version in the
  commit the event concerns. Once this part's branch carries the edited
  file, its own pushes and its pull request start **no** CI. Its first run
  is the push to `main` at merge. Nothing waits for it (`never`).
- Texts that become false or incomplete once pull requests start no CI
  (grep of `CI on each push`, `every push`, `feature/**`, `PRs to main`,
  2026-12-02; the list is the contract, re-grep at implementation):
  - `.claude/skills/address-findings/SKILL.md:275-278` names the old
    triggers ("on pushes to `main`, `feature/**` and `fix/**` and on PRs to
    main"), and `:207-209` (the sentence runs over three lines, which is why
    the first grep missed it) says "after publish CI checks every push it
    runs on (a gate on the merge only where the root's `ci_wait` is
    `wait`...)": false for the workspace once no pull-request push starts CI.
  - `.agent/scripts/dispatch_phase.sh:86` (header) and `:625` (the hook
    rule sent to every dispatched workspace pass: "and CI checks every
    push"); pinned by `test_dispatch_phase.sh:963`.
  - `.agent/scripts/tests/run_script_tests.sh:156` ("CI checks every
    push"), `.pre-commit-config.yaml:94` (comment: "on every push"),
    `.agent/knowledge/script_reference.md:65` ("CI ... checks every push").
  - `.claude/skills/run-issue/SKILL.md:1488-1489` (found by the second
    search: "so the head those phases correlate on contains the fix and CI
    checks it, step 9": true only where the root's pull requests run CI)
    and `:1499-1500` (the reason given for not
    pushing record-only commits: "each push starts CI runs"). The rule
    stays; its stated reason is true only for a root whose pull requests run
    CI.
  - `docs/design.md`: the rules row for "Hooks are not skipped" (line 199:
    "The Lint job runs `make lint`" with no word on when), the paragraph
    under the rules table that defines the `CI` value (186-192), the Merge
    gate bullet (971-973), the ADR-0004 and ADR-0005 register rows (1121,
    1122), the change log.
- **The second search (2026-12-02, line-joined and in other words)**: the
  patterns `CI (checks|runs|on each|on every)`, `check-runs`,
  `(every|each|on every|on each) push`, `pull_request` and `feature/**`
  across `.claude`, `.agent/scripts`, `.agent/knowledge`, `docs`,
  `AGENTS.md`, `README.md` and `.pre-commit-config.yaml` (excluding work
  plans, progress files and test files, which the Tests section covers),
  plus a read of every hit's neighbouring lines. New: `run-issue:1488-1489`
  (above) and the pre-commit comment at `:94-95` ("runs it on all files on
  every push", already in the table). Everything else found is scoped to
  `ci_wait` = `wait`, is about the sit-rep's or the merge script's own
  check-run reads, or is a "CI checks" in the ADR text already rewritten.
  `ADR-0014:72` ("never push, the host owns every push") is not about CI.
  The list is the contract; re-run both searches at implementation.
- **Branches cut before the merge** still carry the old `validate.yml`, so
  their pushes keep starting CI until main is merged in (run-issue step 8),
  and their `**CI**` reads `all-pass` or `failures-noted`, not `none`, for a
  while. Harmless; stated so it is not a surprise.
- Verified true as they stand (scoped by `ci_wait.sh` or about `wait` roots
  only), so not edited: `run-issue` steps 4, 9 and 11 (lines 523,
  1030-1100, 1605-1612: "where this root's `ci_wait` is `wait`", the
  `**CI**: pending` / `none` rules, the re-fetch's CI bullet);
  `triage-reviews/SKILL.md:440-460` (`none` is already "no check ran on the
  head"; `pending`'s caller re-check is scoped to `wait`);
  `host_standing_rules.md` rows 27, 32 (its CI-on-each-push clause is
  "where the root's `ci_wait` is `wait`"), 76-80; `merge_pr.sh` and its
  header (a project under `wait` whose pull request has no check-runs ends
  as `no-ci` or `never-registered`, as today, about that project's own CI;
  the workspace's workflow is not a project's); `sitrep/SKILL.md:69, 1049`.
  The roadmap's Path 3 line (`docs/roadmap.md:82`, "Whether a merge waits
  for CI is each root's choice, and CI still catches defects (#550)",
  check `gh-issue 550 closed`) is true in its words once this part lands;
  its check flips when the pull request merges and closes the issue, so no
  edit.

## Approach (one pull request)

1. **`.github/workflows/validate.yml`: the triggers, nothing else** (O3).
   - `on:` becomes `push` with `branches: [main]`, `schedule` with one cron
     entry (`17 6 * * *`, UTC, about 01:17 US Eastern: off the hour, when
     nobody is working; mechanism, for veto), and `workflow_dispatch`.
     No `pull_request`, no `feature/**` or `fix/**`, no `paths`.
   - A top-level `concurrency` with
     `group: validate-${{ github.ref }}` and `cancel-in-progress: true`: a
     newer run on the same ref cancels the older. A push and a scheduled
     run on `main` share a group, so they cancel each other; both test the
     same head, and the sit-rep treats an all-cancelled history as unknown,
     never green.
   - The four jobs, their names, steps, `SKIP` list and the Python matrix
     (3.10 and 3.14) are unchanged, so the sit-rep's per-workflow reading
     and its history stay continuous.
   - To run CI on a branch before it merges, start it by hand:
     `gh workflow run validate.yml --ref <branch>` (the manual trigger, and
     the only way now). It runs on that ref and is not a check of `main`
     for the sit-rep (it reads runs with `--branch main`).
   - Changing CI is Ask First. **Covered by O3**: the triggers, the
     cancelling group, Python versions, no path filters, "daily". **Not
     spelled out in O3, listed for veto**: the cron time `17 6 * * *`, and
     the group key `validate-${{ github.ref }}`.
2. **The ADR rewording the owner deferred, with this part's clause**, in the
   four places below (final text in the next section). Order of the clause:
   the merge-time statement first, then where CI runs.
3. **Texts made false by the triggers** (Ask First: instruction files; named
   in the table below and approved at the plan checkpoint, **Q2**):
   - `address-findings/SKILL.md:207-209`: "and after publish CI checks
     every push it runs on (a gate on the merge only where the root's
     `ci_wait` is `wait`, `run-issue` step 9)" becomes "and CI checks `main`
     after the merge (where the root's `ci_wait` is `wait`, CI on each push
     is also a gate on the merge, `run-issue` step 9)".
   - `address-findings/SKILL.md:275-278`: the sentence ends "and CI after
     the merge: the workspace's CI runs on `main` after a merge and daily,
     no longer on pull requests, and `merge_pr.sh` waits for CI only where
     the root's `ci_wait` is `wait` (`ci_wait.sh` prints a root's value)".
   - `dispatch_phase.sh` header 86 and handoff 625: "and CI checks every
     push" becomes "and CI checks `main` after the merge". The suite
     `test_dispatch_phase.sh:963` pins the old words and changes with it.
   - `run_script_tests.sh:156`, `.pre-commit-config.yaml:94` (comment
     only), `script_reference.md:65`: the same two words.
   - `run-issue/SKILL.md:1488-1489`: "contains the fix and CI checks it,
     step 9" becomes "contains the fix, and CI checks it where the root's
     pull requests run CI, step 9".
   - `run-issue/SKILL.md:1499`: "because each push starts CI runs" becomes
     "because each push can start CI runs (the workspace's start none now;
     a root whose pull requests run CI still pays for each) and on
     2026-11-13 most pushes ... carried records only"; the rule is
     unchanged. `test_skill_paths.sh:1061` pins the rule's heading, not the
     reason; re-checked at implementation.
   - `.agent/workspace_settings` (a comment line, F5): "The workspace's CI
     runs on no pull request, so no check registers on one and `wait` here
     would make the merge script wait 120 s and refuse; `wait` needs the
     pull-request trigger back in `validate.yml`." (`test_ci_wait_setting.sh`
     pins the value `never`, not the comment; re-read at implementation that
     the setting's parser ignores the line.)
   - `docs/design.md` (ADR-0017, same change): the "Hooks are not skipped"
     row (199) says the Lint job runs on `main` after the merge and daily,
     not on pull requests, so a missed `--no-verify` shows after the merge;
     the paragraph at 186-192 adds one sentence: a `CI` row is caught after
     the merge, on `main` and daily, for the workspace; Merge gate bullet
     971-973 and the register rows 1121-1122 as in the next section; a
     change-log row.
3a. **The hook scope (F2, decided)**: `\.github/workflows/` joins the
   `files:` regex of the `validate-script-tests` hook
   (`.pre-commit-config.yaml:109`, now `...|\.github/PULL_REQUEST_TEMPLATE)`,
   which does not cover it); the guard `test_script_tests_hook_scope.sh`
   gets the directory prefix `.github/workflows` in the new suite's
   `ROOT_READERS` entry (`[test_validate_workflow.sh]=".github/workflows"`,
   a directory-shaped prefix, not a `LITERAL_FILE_PREFIXES` entry; its probe
   and the `git ls-files` check then cover `validate.yml`); the header scope
   list of `run_script_tests.sh` (lines 143-146, which names
   `.github/PULL_REQUEST_TEMPLATE.md`) gains `.github/workflows/`; the hook
   comment in `.pre-commit-config.yaml` (lines 80-90) holds no list of
   paths, so it gains one clause only if the implementer finds a list there.
   Read from the files on 2026-12-02: the regex at `:109`, the guard's
   `ROOT_READERS` (`:191`) and `LITERAL_FILE_PREFIXES` (`:321`). Without it
   the new suite's entry fails the guard, and a commit that edits only
   `validate.yml` would map to no suite. A hook configuration edit (Ask
   First, **Q2**).
4. **The check that the file says what O3 approved.** A new hermetic suite
   (below) pins the `on:` block, the jobs and the matrix, because no CI
   runs on this pull request to prove the file and a broken file would show
   only on `main`.
5. **Verification before merge, since no CI runs on the branch**: the host's
   full local pass (as for every workspace pull request); a YAML parse of
   the file (`python3 -c 'import yaml,sys; yaml.safe_load(open(...))'`, a
   one-off, not a test dependency) and `actionlint` if present on the
   machine (say if absent); the new suite.
6. **Verification after merge, by the host** (recorded in `progress.md`,
   and on the issue when it closes), in this order (F4): (a) the
   push-to-main run of `validate.yml` starts and shows its four jobs
   (`gh run list --workflow validate.yml --branch main --limit 3`), and the
   host **waits until it has finished**; (b) only then one manual run on
   `main` (`gh workflow run validate.yml --ref main`) starts and ends green,
   proving `workflow_dispatch`: a manual run started earlier would sit in
   the same concurrency group (`validate-refs/heads/main`) and cancel the
   push run, so the merge commit's own run would prove only that it
   started; (c) the scheduled trigger is proved by the first daily run,
   read by its event, not by the latest verdict: `gh run list --workflow
   validate.yml --event schedule --limit 1` names a run dated after the
   merge (the sit-rep's `ci_main=` names whichever run is newest, which may
   be a later push). The host notes it on the issue; the issue closes at
   merge (`Closes #550`); (c) does not hold the close (D3).
7. **The Done-when's waits, measured and posted (F1; the clause is met, not
   dropped).** The issue's Done-when says "the median wait for a docs-only
   PR and for a code PR is measured before and after". One signed comment
   on issue 550 (the AI signature of AGENTS.md) carries both numbers, a
   table of docs-only and code, median and the count behind it. **Who and
   when**: the host posts it from this session, **before the merge**,
   because the pull request says `Closes #550` and closes the issue at
   merge; the "after" numbers it then holds are the ones known before the
   merge (below), and the first scheduled run, read the next day, is a
   follow-up line on the already-closed issue (D3). **Wait before a merge**
   means the time CI took on the pull request's final head, which is what
   `merge_pr.sh` waited for under `wait`.
   - **Before**: the workspace's pull requests merged before pull request
     642 (merged 2026-12-02 14:52 UTC, which already had `ci_wait=never` in
     its own text but was merged under the old file), over the 30 days
     before it, merged from 2026-11-02:
     `gh pr list -R rolker/agent_workspace -s merged -L 300 --json number,mergedAt,headRefOid,files`
     filtered to `mergedAt` in that window; for each, the run of the
     `validate.yml` pull-request event on the final head:
     `gh run list -R rolker/agent_workspace --workflow validate.yml --event pull_request --commit <headRefOid> --json databaseId,createdAt,updatedAt,conclusion`
     (the newest one on that head; wait = `updatedAt - createdAt`). A pull
     request is **docs-only** when every file it changed is under
     `docs/`, `.agent/work-plans/`, `.agent/knowledge/`, or is a Markdown
     file; **code** is every other (any `.sh`, `.py`, `.yml`, `.github/`,
     `.claude/`, `.pre-commit-config.yaml` or `.agent/scripts/` file).
     Pull requests with no `validate.yml` pull-request run on the final head
     (a head that was only a progress-record commit, where CI's walk-back is
     the only reading) are counted separately and said so. The run list is
     limited to what GitHub still keeps; if it cannot reach 2026-11-02 the
     comment says which period it covers.
   - **After**: pull requests merged since `ci_wait=never` took effect
     (merged 2026-12-02 14:52 UTC, with pull request 642). At the time of
     the comment there will be very few, probably only this one and the
     other work of the day, so the comment says so and gives what is known
     instead of a median: the merge script's wait for CI is none (it reads
     no CI verdict under `never`, shown by the merge line `CI wait:
     never`), and the cost moved to the host's local full pass before the
     merge, whose duration is on the timeline (the `run-issue` step 9 pass
     time; the host quotes the figure from `progress.md`). If five or more
     workspace pull requests have merged since by the time of the comment,
     the same two `gh` queries give a median for them too.
   - **Where the catch rate is looked at again**: the roadmap's Path 3
     line "Defects found after a merge are counted, so it is known what a
     lighter level or a removed step costs" (`docs/roadmap.md:84`). It has
     no issue; the comment names the line, and this plan opens nothing. The
     count is made at the next sit-rep that finds the Path 3 line due, from
     red-main runs on `main` after a merge (`sitrep_ci_main.sh`).
   Undoing it costs one deleted comment (D7).

## Final text of the ADR sentences (to approve by name, **Q1**)

Both changes are combined: the rewording the owner deferred ("the merge
script does not wait for CI; CI holds the merge only where the hosting
service itself requires the checks") and this part's clause (the workspace's
CI "runs after the merge and on a schedule", true only once the triggers
land). The workspace's repository requires no check today (ruleset above), so
for it CI holds nothing.

- **ADR-0004, third cell of the "CI + branch protection" row**
  (`docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md:33`):

  > Enforcement at merge time for a root whose `ci_wait` is `wait`; for a root that chose `never`, the merge script does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks. The workspace's CI runs after the merge and on a schedule (ADR-0005 note, 2026-12).

- **ADR-0005, the note after its Decision**
  (`docs/decisions/0005-layered-enforcement-strategy.md:43`):

  > Note (2026-12, issue 550): whether a merge waits for CI is each root's choice (`ci_wait`: `wait`, the default, or `never`). For a root that chooses `never`, the merge script does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks: the workspace, whose repository requires none, backs that with its local full pass before the merge, and its CI runs after the merge, on a push to `main`, and daily on a schedule; a project that chooses it, without required checks, has only what its own CI checks after the merge, if it runs there. The layering is otherwise unchanged.

- **`docs/design.md`, Merge gate bullet (lines 971-973)**: the sentences
  "Under `never` it reads no CI verdict: for a root that chooses it, CI is
  not a gate on the merge; the workspace backs that with its local full pass
  before the merge, and a project that chooses it has only what its own CI
  checks after the merge, if it runs there." become:

  > Under `never` it reads no CI verdict and does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks; the workspace backs that with its local full pass before the merge, and its CI (`validate.yml`) runs after the merge, on a push to `main`, daily, and when started by hand, never on a pull request, so `ci_wait=wait` no longer works for the workspace (no check registers on its pull requests, and the merge script waits 120 s and refuses) unless the pull-request trigger returns; a project that chooses `never`, without required checks, has only what its own CI checks after the merge, if it runs there.

- **`docs/design.md`, ADR-0004 register row (1121)**: "CI is a merge-time
  gate only for a root whose `ci_wait` is `wait` (note, 2026-12)" becomes
  "the merge script waits for CI only for a root whose `ci_wait` is `wait`,
  and the workspace's CI runs after the merge and on a schedule (note,
  2026-12)". **The ADR-0005 register row (1122)** ends "whether a merge waits
  for CI is each root's choice, and the workspace's CI runs after the merge
  and on a schedule (note, 2026-12)".

If he says no to Q1, the implementation keeps 642's text in the two ADRs and
the design, adds only the clause "the workspace's CI runs after the merge and
on a schedule" in the design (not in the ADRs), and the plan notes the
Codex suggestion as declined.

## Tests

Suites that cover the changed files (the host's full pass runs all; a
dispatched pass runs these):

- **New `test_validate_workflow.sh`** (hermetic, reads the real
  `.github/workflows/validate.yml`; no YAML library needed, since CI's Lint
  job cannot assume one: it cuts the `on:` block out by text and compares it
  with the expected block). Cases: the `on:` block is exactly `push` to
  `main`, `schedule` with one cron entry, `workflow_dispatch`; no
  `pull_request`, no `feature/**` or `fix/**`, no `paths`; the
  `concurrency` group and `cancel-in-progress: true` are present; the four
  job ids and their `name:` lines are as before; the matrix is `['3.10',
  '3.14']`; the `SKIP` list of the Lint job is unchanged. A negative case
  runs the same checks on a sandbox copy with `pull_request` added and
  expects the failure. `chmod +x`; it needs a `ROOT_READERS` entry
  in `test_script_tests_hook_scope.sh` (`.github/workflows`, a
  directory-shaped prefix; step 3a decides the hook scope: `.github/workflows/`
  joins the `files:` regex, so a commit that edits `validate.yml` runs this
  suite locally). The scope guard's own run covers the new regex.
- **`test_dispatch_phase.sh`**: the assertion at 963 changes to the new
  handoff words; add the negative (`!= *"CI checks every push"*`).
- **`test_skill_paths.sh`**: a case that `address-findings` no longer names
  `feature/**` (the old triggers) and says CI runs after the merge; the
  existing `run-issue` pins (926, 1061) still pass.
- **`test_sitrep_ci_main.sh`**, **`test_merge_pr*.sh`**,
  **`test_ci_wait_setting.sh`**: unchanged and rerun; they already cover
  `schedule` and `workflow_dispatch` runs on the branch, the `never` path
  with no check-runs, and the workspace value (`never`).
- The text edits to `docs/design.md`, the ADRs and `script_reference.md` are
  covered by `check_design_anchors.sh` and the documentation hooks in the
  pass; no suite pins their words.

## Files to Change

| File | Change |
|---|---|
| `.github/workflows/validate.yml` | triggers, `concurrency` (Ask First, O3) |
| `docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md` | the "CI + branch protection" cell, text above (Q1) |
| `docs/decisions/0005-layered-enforcement-strategy.md` | the note, text above (Q1) |
| `docs/design.md` | rules row 199, paragraph 186-192, Merge gate bullet 971-973, register rows 1121-1122, change log row |
| `.claude/skills/address-findings/SKILL.md` | lines 207-209 and 275-278 (Q2) |
| `.claude/skills/run-issue/SKILL.md` | the clause at 1488-1489 and the reason at 1499 (Q2) |
| `.agent/workspace_settings` | one comment line: `wait` needs the pull-request trigger back (Q2) |
| `.pre-commit-config.yaml` | the `validate-script-tests` `files:` regex gains `\.github/workflows/` (hook configuration, Q2), and the comment at 94 |
| `.agent/scripts/dispatch_phase.sh` | header 86 and handoff 625 (the text sent to agents; Q2) |
| `.agent/scripts/tests/run_script_tests.sh` | comment line 156 and the header scope list 143-146 |
| `.agent/knowledge/script_reference.md` | line 65 wording |
| `.agent/scripts/tests/test_validate_workflow.sh` (new), `test_script_tests_hook_scope.sh` (the `ROOT_READERS` entry), `test_dispatch_phase.sh`, `test_skill_paths.sh` | as under Tests |
| Not edited, checked: `triage-reviews`, `host_standing_rules.md`, `orchestrator`, `merge_pr.sh`, `sitrep_ci_main.sh`, `sitrep/SKILL.md`, `docs/roadmap.md`, `principles_review_guide.md` rows 39-40 (they cite ADR-0004/0005's layering, which the note leaves as is) | |

## Serves

README `## Workspace goals`, "Quality of the work": "A safeguard has to
earn its cost" (a wait that finds nothing the local pass does not is
removed, the check kept after the merge); `docs/design.md#merge-gate` and
`docs/design.md#rules`; roadmap Path 3 ("less waiting for the same care").

## Design Picture

Changes `docs/design.md#merge-gate` (when the workspace's CI runs),
`docs/design.md#rules` (the Hooks row and the `CI` value's meaning) and
`docs/design.md#decision-register` (rows 0004 and 0005), in this pull
request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Ask about what matters | Q1 to Q3 only; the cron time, group key and the rest are listed for veto. |
| Name the rule before bending it | Changing CI and instruction files are Ask First: each file named above; O3 covers the triggers; the ADR text is asked by name. |
| A change includes its consequences | Every text found false by the triggers is in the table; the ones verified true are listed so they are not re-checked. |
| Know whether it works | A new suite pins the file; no PR CI means the push-to-main run, a manual run and the first scheduled run are read after the merge. |
| Only what's needed | Triggers and one concurrency group; no new job, no path filter, no scheduled CI of our own. |
| Verify before claiming | Triggers, ruleset and sit-rep events read from the files and `gh` on 2026-12-02. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005, ADR-0004 row | Yes | Reworded as above; owner decision, asked by name (Q1). |
| ADR-0013 | Yes | Timeline entries. |
| ADR-0017 | Yes | Design edited in the same pull request. |
| ADR-0011 | No | No adapter change; the adapter-contract job is unchanged. |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| Triggers | texts naming them (address-findings, handoff, comments, script_reference, design) | Yes |
| No PR CI | `**CI**: none` on every workspace pull request; already read as "no check ran" | Checked, no edit |
| No PR CI | a defect reaches `main` before CI sees it | Known and accepted (A, O1); the local full pass and the red-main line are the answer |
| A feature-branch run | by hand only: `gh workflow run validate.yml --ref <branch>` | In the design bullet |
| The workspace's `ci_wait=wait` | stops working (no check registers) | One comment in `.agent/workspace_settings` and a clause in the Merge gate bullet (F5) |
| The issue closes at merge | the Done-when's waits and the catch-rate look-again | Step 7: a signed comment before the merge; the roadmap line named |
| An old checkout elsewhere | its merge waits 120 s then refuses | The ordering condition, Q3 |

## Decisions made here (listed for veto; each with what undoing costs)

- **D1** cron `17 6 * * *` UTC. Undo: one line.
- **D2** concurrency group `validate-${{ github.ref }}`, `cancel-in-progress: true` on every ref. Undo: one block.
- **D3** the issue closes at merge; the first scheduled run is read the next day by the sit-rep and noted on the issue, and does not hold the close. Undo: close later.
- **D4** the check of the file is a text-pinning suite with no YAML library. Undo: replace one suite.
- **D5** no change to `sitrep_ci_main.sh` or the sit-rep (they already count the three events). Undo: n/a.
- **D6** the record-only-commit rule keeps its rule and loses only its stale reason.
- **D7** (F1) the Done-when's wait clause is met by a signed comment on the issue before the merge (before = pull requests merged 2026-11-02 to 2026-12-01 by `gh` run records; after = the merge script's wait is none, plus the host's local pass time; a median only if five or more pull requests have merged since). The catch rate is looked at again on the roadmap's Path 3 line; no issue opened. Undo: delete the comment.
- **D8** (F2) `.github/workflows/` joins the `validate-script-tests` hook's `files:` scope; the new suite gets a `ROOT_READERS` entry; the two scope lists are updated. Undo: one regex alternative and one entry.
- **D9** (F4) the manual run on `main` starts only after the push run finished; the scheduled trigger is proved with `gh run list --event schedule`.
- **D10** (F5) a comment line in `.agent/workspace_settings` and a clause in the Merge gate bullet say `ci_wait=wait` no longer works for the workspace.

## Questions for the owner at the plan checkpoint

- **Q1 (his, by name)**: approve the ADR-0004 cell and the ADR-0005 note exactly as written above (both changes combined), plus the two design echoes. An edited decision record is his decision.
- **Q2 (yes/no)**: approve editing the named instruction files and the handoff text (`address-findings` and `run-issue` skills, `dispatch_phase.sh`'s hook-rule text), the workflow file itself within O3 as listed, and the hook configuration (`.github/workflows/` added to the `validate-script-tests` hook's `files:` in `.pre-commit-config.yaml`) and the setting file's comment line (`.agent/workspace_settings`).
- **Q3 (his, one command)**: has the other machine pulled main (`ci_wait.sh --root workspace --source` there prints `never`)? If not, it must before this part merges, or its first merge after it waits 120 s and needs `--no-wait`.

## Points shown to the owner with the ADR text (not plan changes)

- **F7**: the ADR sentence "CI holds the merge only where the hosting
  service itself requires the checks" is right at the ADR's level, but in
  `merge_pr.sh` the mechanism is a refusal, not a wait: `gh pr merge`
  refuses while a required check is pending, the script retries once and
  ends "Merge failed", after it has pushed its record. And "a project that
  chooses it ... has only what its own CI checks after the merge" leaves
  out a project whose CI runs on pull requests: that result is still shown
  in the dialog, only not waited for. Both are the text you approved in 642,
  kept unchanged here unless you say otherwise.
- **F8**: branches cut before this merge still carry the old workflow, so
  their pushes keep starting CI until main is merged into them, and their
  `**CI**` line reads pass or failures instead of none for a while.
  Harmless.

## Estimated Scope

A single pull request, `Closes #550`: one workflow file, four short text
edits, two ADR sentences, design edits, one new hermetic suite, a hook-scope
change and two small test edits, and one signed measurement comment on the
issue before the merge. It is the last part of the issue.
