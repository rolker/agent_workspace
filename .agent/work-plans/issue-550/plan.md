# Plan: Revisit CI so it keeps catching defects without stalling merges

## Issue

https://github.com/rolker/agent_workspace/issues/550

## Status of the parts (revised 2026-12-01, fourth revision: plan review M1, S1-S9, O-1)

| Part | State |
|---|---|
| 1. The sit-rep shows a red main | **Delivered**: pull request 619, merged 2026-11-30 (`sitrep_ci_main.sh`, its tests, the sit-rep's steps 6 and 8). |
| 2a. The host's full local pass before the merge question (with a trial merge of main), no Copilot request, `**CI**: none`, the standing rules | **Delivered**: pull request 639, merged. Its text (run-issue steps 7, 9, 9a, 11, `orchestrator`, `address-findings`, `host_standing_rules.md`) is on main and stays. |
| 2b. The merge script reads a per-root choice of the CI wait | **Remaining, this plan's next pull request.** Replaces the old "workspace only" 2b. |
| 3. `validate.yml` triggers | **Remaining, last.** Only after 2b is merged and pulled on every machine. |

## Context

The owner's goal, restart checkpoint 2026-12-01 12:35 -05:00: "Is the ci wait
stop only for workspace merges? That goes against one of the principles." and
"The principle about how parts that can apply to both the workspace and
projects are common and behave the same." Asked "Is the goal that merges
behave the same in the workspace and in a project, with the CI wait something
each root chooses?", he answered "q1 yes". This replaces his answer O2 of
2026-11-30 ("workspace only"). At the issue-actions checkpoint (15:04 -05:00)
he answered "Looks good" to: **QA** a project's merge waits on CI by default,
as today, until the project chooses otherwise (it has no local full pass; CI
is its only check); **QB** "the workspace never waits" is the workspace's own
setting, not a rule for every root; the same code reads each root's choice;
the workspace's choice is "don't wait", backed by its local full pass. The new
setting is approved by that answer (Ask First). The work stays in issue 550;
the CI-trigger part stays last: with pull-request CI off and an unchanged
script every workspace merge would wait two minutes and then refuse. He
said "Start it" for this part.

His other answers of 2026-11-30 stand: A (a workspace merge never waits on
CI; CI runs after the merge and on a schedule; a red main shows in the
sit-rep), O1, O3 (triggers: push to main, daily schedule, manual; no
pull-request or feature-branch triggers; a newer run cancels an older one;
Python 3.10 and 3.14 stay; no path filters), O4 (amend ADR-0005 and
ADR-0004's row in place, with a dated note), Q2, P1 to P3.

## Facts read from the code (2026-12-01)

- One code path waits for every pull-request kind in
  `.agent/scripts/merge_pr.sh`: `NO_WAIT` (line 135, parsed at 174), the CI
  target decision (Step 2), the wait loop (from line 1957), "No CI configured"
  (header 87-105). Only the merge gate differs by kind (workspace enforced,
  others report-only). Kind is known as `WORKTREE_TYPE` / `REPO_KIND`
  (lines 129-131, 467-481, 526, 537) and `IS_PACKAGE_PR` (703).
- `--no-wait` skips the whole loop including the pending-review hold (header
  49-55; the comment at 148-153).
- The stale comment at 148-153 ("one the loop requested (run-issue step 9a)")
  predates pull request 639, which dropped the loop's Copilot request. Fixed
  in this part (deferred item S8 of part 2a, round 1).
- Project settings: `.agent/projects.d/<name>`, flat key=value, per machine
  and gitignored; keys are a closed list (`_PROJECT_FILE_KEYS`,
  `_project_registry.sh:843`); an unknown key is an error; read and written by
  `project_setting.sh`. There is no CI or merge key.
- The workspace has no equivalent: `.agent/settings.local` is per machine and
  gitignored and holds only `inbox` and `run_record` (`_settings.sh`).
- Text that mentions the wait or `--no-wait` today (grep, 2026-12-01):
  `run-issue/SKILL.md` lines 1492, 1543 (step 11, `--no-wait` "skip the CI
  wait"), 1558 (1087-1103 is the full-pass paragraph, not a CI paragraph);
  `host_standing_rules.md` lines 27 (relaxing flags), 32 (the Hook-rule row's
  "CI on each push is the check") and 76-78; `triage-reviews/SKILL.md` 456
  and 458-459 ("`merge_pr.sh` gates the merge on CI either way");
  `address-findings/SKILL.md` 207 and 275-277 ("`merge_pr.sh` waits for it");
  `run-issue/SKILL.md` 522-523 (step 4), 1024-1026 ("still gates the merge on
  CI regardless"), 1050-1066 (the CI re-fetch bullet and the pre-checkpoint
  confirmation), 1571-1578 ("Do not let a pending-CI triage reach
  `merge_pr.sh`"); `docs/design.md` 945 and 957-958 (Merge gate), 972 (skill
  pull requests: "CI is still awaited"), the rules-table rows at 199 (CI
  triggers: part 3 only) and 202 (the gate), the ADR-register rows at 1104
  (0004) and 1105 (0005), the changelog table's end;
  `docs/roadmap.md:82`; `script_reference.md:40`; `merge_pr.sh` header
  (6-8, 49-55, 87-105, 148-153, 156, 1746, 1764, 2167-2205);
  `_bookkeeping.sh` header (consumer list). The `inspiration_*` digests are
  history and are not edited. `orchestrator` carries no wait wording
  (grep empty); this list is the contract, re-grep at implementation for
  anything it missed.

## Approach (the merge-script part, one pull request)

The setting is **`ci_wait`**, value `wait` or `never`. `wait` is today's
behaviour for the root's pull requests; `never` reads no CI verdict. The
script resolves the root's value and acts on it identically for workspace,
project, package and skill pull requests.

1. **Where each root's value lives.**
   - Workspace: a new tracked file `.agent/workspace_settings`, flat key=value
     in the same grammar as `projects.d/<name>` (split at the first `=`,
     `#` lines ignored), holding `ci_wait=never`. Tracked, so every machine
     has the same value after a pull; the per-machine `settings.local` is
     refused for this because it would differ between machines. **The script
     reads it from `$ROOT_DIR/.agent/workspace_settings`**: the main checkout
     the script already resolves (`merge_pr.sh:236`) and where it reads
     `projects.d` and the registry, never from beside the running script.
     `merge_pr.sh` is supported run as the copy inside the PR's own worktree
     (`script_reference.md:40`), so a read beside the script would let a
     branch under review set its own merge's wait (review M1). A machine that
     has not pulled yet has no file and gets the default `wait`, the safe
     side.
   - **Why the two stores differ, and what follows** (review S6). The
     workspace's value is tracked so every machine agrees; a project's value
     lives in the per-machine `projects.d/<name>`, the only store the
     workspace keeps for a project (it leaves in a project only what the
     project chose to carry). So a project's `never` is set once on every
     machine; a machine without it waits (the safe side), and if that
     project later drops its pull-request CI, that machine's merge waits
     120 s and refuses with the never-registered hint. Said in the key's
     documentation.
   - Project (and a package pull request, which takes the value of the
     project that hosts it, found as the script already finds it; an
     unresolvable one gets `wait`): the new key `ci_wait` in
     `.agent/projects.d/<name>`, set with `project_setting.sh set <name>
     ci_wait=never`, read with `get`. It is per machine like every project
     key. Its default is absent = `wait` (QA).
2. **Reader.** One small sourced helper (`.agent/scripts/_ci_wait_setting.sh`,
   `ci_wait_for <kind> <project>` printing `wait` or `never`) so the script has
   one call and the two stores stay behind it. It reuses the registry's flat
   readers: `_project_file_parse` for `projects.d`, and for the tracked
   workspace file the existing tracked flat key=value reader
   `_registration_conf_parse` / `registration_conf_get`
   (`_project_registry.sh:2394, 2476`), the way read at implementation (S9).
   If neither can be called for the workspace file, the helper carries a
   small reader of the same grammar and a test proves they agree.
   **The project name** (S8): a single-repository project's registry name is
   not a path and `merge_pr.sh` holds only `PJ_REPO_ROOT`. The name comes from
   the same registry resolution `wt_resolve_project_repo_root`
   (`_worktree_helpers.sh:217`) uses (the `--project` argument, else the
   registry entry whose root is `PJ_REPO_ROOT`), never from a path's last
   component. A package pull request uses `PKG_WT_PROJECT`
   (`merge_pr.sh:695`). A skill pull request (`onboard-project`) takes its
   project's value the same way. A pull request classified `package` with no
   manifest (a project merged with `--repo`) has no resolvable name and
   waits.
   **One command** (S2): `.agent/scripts/ci_wait.sh --root workspace` or
   `--project <name>` prints the resolved value, one word, and with
   `--source` also where it came from. It wraps the helper; `merge_pr.sh`
   and the loop both use it. run-issue steps 4 and 9 run it and scope the
   loop's own CI holds (the re-fetch bullet, the pre-checkpoint
   confirmation, "do not let a pending-CI triage reach `merge_pr.sh`") by its
   answer; the skill never writes "the workspace never waits".
3. **Values and errors.** Only `wait` and `never`. Anything else, or a
   duplicate or empty value, refuses with exit 2 before Step 1's roadmap push and before anything is
   merged, naming the file and the allowed values. Never a silent fall back
   to `wait`: a typo that should have skipped the wait must be seen. An
   absent key or file is the default `wait`, not an error. **Every run
   prints the value in use and its source** (`ci_wait=wait (default: no key
   in projects.d/<name>)`, `ci_wait=never (.agent/workspace_settings in the
   main checkout)`), not only under `never`, so a choice that was not honoured
   is visible (S8). The header's exit-code list names exit 2 for an invalid
   setting.
4. **What `never` does** (all kinds, one path). No CI verdict is read: the
   Step 2 target decision shrinks to the SHA the pending-review hold reads
   (`HEAD_NOW`, else `HEAD_REVIEWED`; the `HEAD_NOW` fetch stays); the
   bookkeeping walk-back for the CI target, the workflow count and the
   verdicts (`success`, `failed`, `never-registered`, `no-ci`, `timeout`,
   `api-error`) are not reached; "No CI configured" is not reached. The review
   SHA's fallback when the walk does not complete is `HEAD_REVIEWED` (review
   finding 6 of the earlier revisions: not `HEAD_NOW`, which can be this
   run's own record commit). The **pending-review hold stays** as behaviour:
   one `_ci_poll_state` read of the review SHA per poll, the CI part of the
   answer ignored, an `error` read retried until the grace deadline then
   refused as `review-unreadable`; the "CI failed" stderr line is silenced in
   this mode. Limits and env names (`MERGE_PR_CI_*`) are unchanged. The
   first line reads: `  ci_wait=never for this root; checking only for a
   review still in progress on <sha>`. With `--allow-pending-review`
   under `never` there is nothing left to read and the loop is skipped (S9).
   The mergeability settle (#290) runs as today.
5. **`--no-wait`.** Accepted for every kind, as today: it skips the CI wait
   *and* the pending-review hold for one merge and is still passed only on
   the owner's answer (run-issue step 11). Not refused, not renamed. So
   `ci_wait=never` and `--no-wait` differ by the hold, stated in the header.
   Error hints at 2167-2179 name both the flag and the setting.
6. **Comment fix.** The comment at 148-153 is reworded to say a review
   check-run in flight is one a person requested by hand (the loop requests
   none since pull request 639).
7. **The workspace's own value is set in this pull request.** The tracked
   file lands with `ci_wait=never`, so this pull request's own merge (run by
   the old script from the old checkout) still waits; later merges, after the
   pull, do not.
8. **Not in this part.** No change to `validate.yml` (Part 3). The merge
   gate's difference by kind stays: enforced for workspace pull requests,
   report-only for project, package and skill ones (project timelines and the
   issue 265 follow-ups decide that), so "merges behave the same" covers the
   CI wait and not the gate. No "main is
   red" line in the script (the sit-rep owns it; decided earlier and kept).
   No new `Copilot` or review behaviour.

## Tests

`test_merge_pr_gate.sh` copies the scripts into a sandbox without the
workspace's tracked file, so every existing wait case keeps running on the
default `wait` unmoved: the earlier plan's move of about 35 cases to a
project sandbox is no longer needed. The workspace-kind calls that pass
`--no-wait` only to skip the wait keep working. New cases (project and
workspace sandboxes, same assertions in both):

- `ci_wait=never`: merges with every check-run red, with every check-run
  running, with nothing registered, with no workflow in the repository, and
  with `gh api` for the workflow list failing; the stub's call record shows
  no `actions/workflows` call and no `check-runs` read except the review
  SHA's.
- `ci_wait=never` keeps the hold: a running review check-run refuses
  (`--allow-pending-review` merges); an unreadable review state refuses at
  the grace deadline; a failed first read of the review SHA does not release
  the hold (twin of ci-33/34); an unreadable parent in the walk.
- `ci_wait=wait` explicit, key absent and file absent each behave as today.
- A bad value (`ci_wait=sometimes`), a duplicate and an empty value refuse
  with exit 2, nothing merged, nothing pushed.
- `--no-wait` is accepted with `never` and with `wait`, for workspace,
  project and package pull requests.
- A package pull request takes its project's value; an unresolvable one
  waits.
- The real `.agent/workspace_settings` holds `ci_wait=never` (a one-line test
  in a new `test_ci_wait_setting.sh`, exec bit set with `chmod +x`) and the
  helper reads both stores, including a file with CRLF and a `#` line.
- M1: a worktree copy of the script whose branch's
  `.agent/workspace_settings` says `never` while the main checkout's says
  `wait` waits; the reverse (branch `wait`, main `never`) does not.
- A single-repository project pull request whose registry name differs from
  its folder name reads its own `projects.d/<name>`; a project-side skill
  pull request takes its project's value; a project pull request merged with
  `--repo` (package, no manifest) waits; the bad-value refusal happens
  before Step 1's roadmap push (the stub shows no push).
- Every run prints the value and source line; `ci_wait.sh` prints the
  resolved value for both kinds.
- `test_project_setting.sh` (or the existing registry test): `set`, `get`,
  `unset` of `ci_wait`; a bad value refused; `list` shows it; the key is in
  the known-keys message.
- Sandbox copy lists gain `_ci_wait_setting.sh` and `ci_wait.sh`:
  `test_merge_pr.sh` (176), `test_merge_pr_gate.sh` (150) and
  `test_merge_pr_skill.sh` (106). `test_package_issue_loop.sh` copies the
  whole scripts folder and needs nothing. Their assertions about the
  workspace wait, found by grep at implementation, change with the part.

## Files to Change

| File | Change |
|---|---|
| `.agent/workspace_settings` (new, tracked) | `ci_wait=never`, one comment line saying what it is |
| `.agent/scripts/_ci_wait_setting.sh` (new) | the reader, one function |
| `.agent/scripts/ci_wait.sh` (new) | prints a root's resolved `ci_wait` (and source) for the loop and the script |
| `.agent/scripts/tests/test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_merge_pr_skill.sh` | sandbox copy lists, new cases |
| `.agent/scripts/merge_pr.sh` | read the value after the kind is known; `never` path; messages; header; comment at 148-153; usage |
| `.agent/scripts/_project_registry.sh`, `project_setting.sh` | `ci_wait` key and its validation; header text |
| `.agent/projects.local.example`, `onboard-project` text | list the key (per machine), optional, with the line "a project has no local full pass: `never` leaves CI as the only check, after the merge" |
| `.agent/scripts/_bookkeeping.sh` | header only if the consumer list changes |
| `.agent/scripts/tests/*` | as under Tests |
| `.claude/skills/run-issue/SKILL.md` | steps 4 (522-523), 9 (1024-1026, 1050-1066, 1571-1578: scoped by `ci_wait.sh`), 11 (`--no-wait` wording), the "no new CI wait" sentences |
| `.claude/skills/address-findings/SKILL.md` | 207 and 275-277 |
| `.agent/knowledge/host_standing_rules.md` | rows at 27, 32 and 76-78; the Hook-rule row's "CI on each push is the check" becomes per root |
| `.claude/skills/triage-reviews/SKILL.md` | 456 and 458-459 |
| `docs/design.md` | Merge gate bullets (945, 957-958), 972, rules row 202, ADR-register rows 1104-1105 (this part's half of the note only), the changelog; and **Registry and adapters** (settings-file keys at 468-478, the workspace's settings stores at 432-440) for the new key and file (S4) |
| `docs/decisions/0005*.md`, `0004*.md` | only if O-1 is yes: the per-root amendment below; "CI after the merge and on a schedule" is NOT in this part (S1) |
| `docs/roadmap.md` | Path 3 line at 82: wording true after this part |
| `.agent/knowledge/script_reference.md` | `merge_pr.sh` entry, the new helper |

## Part 3 (a later pull request, last): the workflow triggers

Per O3, after this part is merged and pulled on every machine: `validate.yml`
triggers become `push` to `main`, a daily `schedule`, and `workflow_dispatch`;
the `pull_request` and `feature/**` and `fix/**` push triggers are removed; a
`concurrency` group cancels an older run on the same ref; Python 3.10 and
3.14 stay; no path filters. Changing CI is Ask First and is covered by O3. The
text that is true only after the triggers (the roadmap line, the design's
rules row 199, the `**CI**: none` wording, and the ADR-0005/0004 clause "CI
runs after the merge and on a schedule" with the matching register-row
text) moves in that pull request. Its own plan
revision follows when it starts.

## Decisions made here (listed for veto; each with what undoing costs)

- **D1 name and values**: `ci_wait` = `wait` | `never`. Undo: rename in one
  helper, two stores and the tests; cheap before anyone sets it.
- **D2 workspace value in a tracked `.agent/workspace_settings`**, not
  `settings.local` (per machine) and not an env var. Undo: move one line and
  the reader's path; cheap.
- **D3 default `wait` when absent**, including on a machine that has not
  pulled. Undo: one default; it would also change what every project is told.
- **D4 a bad value refuses (exit 2)**, never falls back. Undo: cheap.
- **D5 `--no-wait` stays valid for every kind and keeps skipping the hold**;
  the old plan's refusal on workspace is dropped. Undo: cheap.
- **D6 the pending-review hold stays under `never`** (it guards a review a
  person requested, not CI). Undo: cheap, but it would let a merge go past a
  review in flight.
- **D7 a package pull request takes its hosting project's value.** Undo:
  cheap.
- **D9 one printing command (`ci_wait.sh`) is how the loop reads the
  value**, so no text hard-codes a root's choice. Undo: cheap.
- **D8 no replacement local pass is added for projects.** A project that
  chooses `never` is told that CI after the merge is then its only check.

## Prior Art

The existing wait is one path and the existing project settings are the
mechanism; both are reused. The earlier "workspace only" 2b is dropped (the
owner's restated goal). Nothing new is built beyond one key, one tracked file
and one reader.

## Serves

Goals "Modular" ("the same process and standards used on projects", the one
the owner's question appeals to), "Light touch" and "A safeguard has to earn
its cost" (README `## Workspace goals`), and the principle "Put each thing at the level it
applies to"; `docs/design.md#merge-gate` and `docs/design.md#rules`.

## Design Picture

Changes `docs/design.md#merge-gate` (the wait is a per-root setting read by
one path), the gate's rules row (202), and
`docs/design.md#registry-and-adapters` (the new `projects.d` key and the
tracked workspace file); no other section. ADR-0017 applies: the
design is edited in the same pull request.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to | One code path and one setting name for every kind; the value is per root. |
| Ask about what matters | QA and QB asked and answered; D1 to D9 listed for veto. |
| Name the rule before bending it | The new setting is Ask First and named in QB; the ADR amendments are O4's. |
| A change includes its consequences | The files table above. |
| Know whether it works | Tests for both stores and both values; the sit-rep's red-main line is the after-the-fact signal. |
| Only what's needed | One key, two values, no new review or CI behaviour. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005, ADR-0004 row | Yes | Per-root wait note: the owner's yes/no O-1 below (wider than O4). The "CI after the merge" clause moves to part 3. |
| ADR-0013 | Yes | The timeline entries. |
| ADR-0017 | Yes | Design edited in the same pull request. |
| ADR-0011 | No | A registry key, not an adapter verb. |

## Asked by name at the plan checkpoint

- The new setting itself (Ask First) is approved by his "Looks good".
- **O-1 (his, yes/no): may this part amend ADR-0005 and ADR-0004's row so the
  merge-time CI enforcement is each root's choice?** He approved in O4 an
  amendment for the workspace only. This one is wider: ADR-0005's core claim,
  CI plus branch protection as the merge-time enforcement layer, stops
  holding for every root that chooses `never`, not just the workspace.
  Proposed text, dated 2026-12 and added in place:
  - ADR-0005, a note after its Decision: "Note (2026-12, issue 550): whether
    a merge waits for CI is each root's choice (`ci_wait`: `wait`, the
    default, or `never`). A root that chooses `never` relies on its local
    full pass before the merge, and CI is then a check after the merge, not
    a gate on it. The layering is otherwise unchanged."
  - ADR-0004, the row "CI + branch protection | No | Enforcement at merge
    time" gets, in its third cell: "Enforcement at merge time, for a root
    whose `ci_wait` is `wait`; after the merge for a root that chose `never`
    (ADR-0005 note, 2026-12)."
  - Not in this text, moved to part 3 (true only after its triggers): "CI
    runs after the merge and on a schedule".

  Alternatives: (a) describe the per-root setting in `docs/design.md` and the
  setting's own documentation, and amend ADR-0005 for the workspace only (O4
  as approved), leaving the record's claim as written for projects; (b) a new
  decision record for the per-root wait, leaving ADR-0005 and ADR-0004
  untouched. If he says no, the implementation takes (a) and the files
  table's ADR row narrows to the workspace.

## Open questions for the owner

O-1 above. D1 to D9 are mechanism decisions awaiting veto only.

## Estimated Scope

Two pull requests remain: the merge-script part (a gate change, reviewed at
that level) and Part 3. The merge-script part is smaller than the earlier
"workspace only" 2b, since the existing wait cases are not moved.
