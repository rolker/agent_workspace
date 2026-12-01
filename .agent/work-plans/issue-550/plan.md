# Plan: Revisit CI so it keeps catching defects without stalling merges

## Issue

https://github.com/rolker/agent_workspace/issues/550

## Status of the parts (revised 2026-12-01)

| Part | State |
|---|---|
| 1. The sit-rep shows a red main | **Delivered**: pull request 619, merged 2026-11-30 (`sitrep_ci_main.sh`, its test suite, the sit-rep's step 6 and 8, the design's documentation-layers row). Nothing left to do. |
| 2a. The loop text: the local re-run with a trial merge, no Copilot request, `**CI**: none`, the standing rules | Remaining; next. |
| 2b. `merge_pr.sh`: a workspace merge never waits on CI; its tests; the design's merge gate; the two ADRs | Remaining; after 2a is merged. |
| 3. `validate.yml` triggers and the text true only after them | Remaining; after 2b is merged and pulled on every machine. |

## Context

The owner decided the wait policy on 2026-11-30. The host asked: "Q1. Should a
merge ever wait on CI?" Option A read: "Never. CI runs after the merge and on
a schedule. A red main shows in the sit-rep." with, under it, "Changes: your
2026-09-22 rule loses its CI half; the roadmap line and the design's rules
table are reworded; pull-request CI may go away entirely." and "Cost: a defect
only CI can see (the Python 3.10 kind) lands on main first and is fixed
afterwards." The owner answered: "Let's go with A." His earlier words behind
it (2026-11-24): "This is where CI after merge would help. I'm really leaning
towards CI on github being something that runs on a schedule, or after a merge
so it doesn't slow us down."

The issue's options B (path filters) and C (as today) are not planned. The
issue review's goal-level questions are answered: G1 = never; G2 = a red main
is told by the sit-rep line only (no notifier).

After the plan review (needs-work, findings F1 to F8) the owner answered five
more questions on 2026-11-30 ("All five as recommended"). This revision
carries every answer:

- **O1** (the wider cost of no pull-request CI): "Add one local check
  (recommended): the host re-runs the full local pass before the merge
  question whenever code changed, or main was merged in, since the last pass.
  About 4 minutes, on this machine, no GitHub wait. It covers the first two
  kinds and most of the third. Cross-Python-version failures still land on
  main first."
- **O2** (project merges): "no, workspace only. A project keeps its own CI and
  may require a check before merging; the workspace should not decide that for
  it."
- **O3** (Ask First, the workflow): "CI runs on a push to main, daily on a
  schedule, and when started by hand. The pull-request trigger and the
  feature-branch and fix-branch push triggers are removed. A newer run on the
  same branch cancels the older one. Python 3.10 and 3.14 both stay. No path
  filters." Nothing beyond this goes into the workflow.
- **O4** (ADRs): "amend both in Part 2, with a dated note of your decision"
  (ADR-0005 and the row of ADR-0004's table).
- **Q2** (the loop's one Copilot request): drop it and go straight to the
  cross-model read. His words behind it: "can you make sure the part about not
  waiting for copilot gets done? I thought it had a while ago, but it keeps on
  being reported as not done."

Host decisions listed to him for veto and kept here: no "main is red" line in
`merge_pr.sh`; a merge onto a red main is not held; the wait is measured
separately for docs-only and code pull requests.

After the second plan review (verdict scope "ready for Part 1"; findings 1 to
6 for Part 2) the owner answered three more questions on 2026-11-30, recorded
in the merge checkpoint of pull request 619. They are settled and carried here:

- **P1**: "a trial merge with main before the pre-merge local pass: yes". The
  trial merge is not pushed, the branch head is unchanged, the review does not
  go stale.
- **P2**: "the manifest tool's test suite runs locally before a merge when the
  branch touches the tool: yes". He accepted the 10+ minute cost; the plan
  makes the run test the worktree's code (2.5).
- **P3**: "under the manifest work's lighter level a pull request that changes
  no code gets no cross-model read, every day: yes". The clause stays, with
  "That day" and the Copilot condition cut as the smallest edit (2.4). The
  earlier revision of this plan dropped it; that is reversed.

The review's findings 1 to 6 are carried in 2.1 to 2.5 and in Approach (the
split order, finding 4).

Current state, read on 2026-12-01 from the files in this worktree (it contains
today's `origin/main`; `git diff 4f0dd8de HEAD` over every file this plan
changes shows only `script_reference.md`, `test_merge_pr.sh`,
`test_skill_paths.sh`, `onboard-project/SKILL.md`, `run-issue/SKILL.md` step 1
and `docs/design.md`; `merge_pr.sh`, `validate.yml`, the standing rules,
triage-reviews, dispatch_phase.sh and the ADRs are unchanged, so their facts
below stand):

- `.github/workflows/validate.yml` has four jobs (Lint with `make lint`,
  adapter contract, repos-manifest `pytest` on Python 3.10 and 3.14,
  documentation presence). It triggers on `push` to `main`, `feature/**`,
  `fix/**` and on `pull_request` to `main`; no `concurrency`, no `schedule`.
- `merge_pr.sh` waits for CI on the reviewed head (Step 2 "Decide the CI
  target", then the wait loop). The same loop holds the merge while a review
  check-run (`MERGE_PR_CI_EXCLUDE_CHECK_RUN`, `copilot-pull-request-reviewer`)
  is running or unreadable; `--allow-pending-review` opts out of that hold.
  `--no-wait` skips the whole loop, so it also skips the hold. The `main`
  ruleset requires a pull request and no status check, so the wait is in the
  script alone.
- The kind of a pull request is already known to `merge_pr.sh` before the
  wait: after the repository is resolved, `WORKTREE_TYPE` is `workspace` or
  `project` for those two, and empty for a package repository
  (`REPO_KIND=package`, `IS_PACKAGE_PR`); `--repo` derives it from the known
  remotes. A skill pull request has `WORKTREE_TYPE` of its repository's kind.
- The host's local "full pass" (run-issue step 7) is `pre-commit run --files
  <files changed against origin/main>`. It does not run `pytest
  tools/repos-manifest/tests`: no pre-commit hook does, and
  `validate-script-tests` is limited to files under `.agent/`, `.claude/` and a
  few root files. CI runs `make lint` (all files) and the manifest `pytest` on
  3.10 and 3.14.
- Last 100 workflow runs (`gh run list`, read 2026-11-30): median 16.6
  minutes, longest 29.4. Failures: 9 runs, all on branches, none on main.
- The sit-rep's Problems step now has the CI fact (Part 1, pull request 619).
- `merge_pr.sh` merges with `gh pr merge --merge` (line 2253): what lands on
  main is the branch merged with main, not the branch head alone (review
  finding 1). The run-issue step 8 merges the base only before the last
  pre-push review; merging it later makes the review stale.

## What reaches main after this plan (the honest cost)

With no pull-request CI and no wait, a workspace merge rests on the host's
local passes. The kinds of defect that can still land on main, and what covers
each:

| Kind | Before this plan | After | Residual |
|---|---|---|---|
| Fix commits pushed after publish break a suite the fix pass did not run | Pull-request CI on each push | The host's pass re-runs before the merge question when code changed (O1) | None for what the pass covers |
| `main` merged into the branch after the last pass | CI ran the pull-request merge ref | Same re-run (a merge of main changes code since the last pass) | None |
| `main` moved on after the last pass and was not merged in (the ordinary case) | CI's merge ref caught a clash between the two | A trial merge of the branch head with current `origin/main`, not pushed, head unchanged, before the pass (P1; 2.3) | A race: main can move between the pass and the merge (seconds to minutes); a clash then shows on main and in the red-main line |
| A defect only a different Python version shows (3.10 vs the local 3.12; 3.14) | CI, on both | Not covered locally | Lands on main; found by the next push or daily run |
| A check only CI runs: the repos-manifest `pytest` (no local hook runs it) | CI | The pass runs the suite on the trial-merged tree's code when the branch touches `tools/repos-manifest/` (P2; 2.5); 15 minutes or more, in the background | The Python-version part, as above; tests that need `colcon` skip where it is missing, and the pass says so |
| A change that breaks a suite reaching a script only indirectly (the pass maps suites by the files changed) | CI's `--all-files` run | Not covered | Lands on main; found by the next push or daily run |

The owner's O1 text names the first two and "most of the third" (the manifest
work row). The trial merge (P1) closes the row that the
second review found open ("main moved on ... not merged in"); its residual race is stated, not hidden. The last
two rows are stated because the review asked for the whole picture; the plan
does not claim more than the table says.

## Approach

Three parts, four pull requests, in this order. Part 1 is delivered. Part 2 is
split in two (Decision D1, for his veto; the review's finding 4 asked for this
order if it is split, and the part has grown past one reviewable change): the
loop text first (2a), the script second (2b). Part 3 follows 2b.

The order is the point. 2a is true while CI still waits: the local re-run and
the trial merge are added to the loop, the loop's Copilot request goes (Q2,
which he asked to see done), `**CI**: none` is added, and the standing rules
say so; nothing in 2a removes a wait. 2b then removes the workspace wait from
`merge_pr.sh` and scopes the CI paragraphs of the loop by kind, and the
design, roadmap and ADR text that says "a merge never waits" follows it. If the
script came first, workspace merges would have neither the CI wait nor the
re-run (finding 4). 2b and Part 3 are not reordered: the old `merge_pr.sh`
would wait for a check that never registers once the triggers change, so the
new script is merged and pulled on every machine before Part 3.

What 2a edits that 2b edits again: run-issue step 9's CI paragraphs (2a leaves
them in place and adds the re-run paragraph beside them; 2b scopes them by
kind) and the standing rules' Hook-rule row (2a adds the re-run; 2b drops "CI
on each push is the check" for a workspace pull request). Everything else is
edited once.

### Part 1: a red main shows in the sit-rep (delivered)

Delivered by pull request 619, merged 2026-11-30: `.agent/scripts/sitrep_ci_main.sh`
(read-only, per-workflow verdict of the default branch's runs, one
`ci_main=<state> (<detail>)` line), `.agent/scripts/tests/test_sitrep_ci_main.sh`,
the sit-rep skill's step 6 and 8, the design's documentation-layers row and
the script reference row. Its text describes a failing run's date as that
run's own, never as when the red began. Nothing in Part 1 is left open; the
red-main read is on main before the wait goes, which is why Part 2b may
follow.

### Part 2: a workspace merge never waits on CI, a local check replaces it

Approach: changed code in `merge_pr.sh` (workspace pull requests only), text in
the review loop, the standing rules and the design, and two ADR amendments.
No new script beyond the host's own commands in its pass: a trial merge (2.3)
and the manifest suite (2.5). Which pull request carries which item:

- **2a (loop text, merged first)**: 2.3 (the re-run and the trial merge), 2.5,
  and in 2.4 the run-issue steps 7, 9 (the re-run paragraph, Q2's removal of
  the Copilot request and its waits), 9a, the
  triage-reviews `**CI**` vocabulary and Copilot wording, the standing-rules
  rows (the Hook-rule row's re-run sentence, the outside-reviewer row, the
  "Manifest work only" row and its Step 9a bullet), `address-findings`, the
  `dispatch_phase.sh` handoff, `audit-project`, `onboard-project`,
  `review-code`, `fetch_pr_reviews.sh`'s description, the design's Independent
  review bullet and changelog row, and their tests (including
  `test_skill_paths.sh` pins and the `ci_checks: []` case).
- **2b (script, merged second)**: 2.1, 2.2, the run-issue text that scopes
  the CI paragraphs and `--no-wait` by kind (steps 9, 10, 11), the standing
  rules' merge-skip and relaxing-flag rows, the design's Merge gate and
  skill-worktree bullet, the roadmap Path 3 line, the two ADR amendments,
  `script_reference.md`, and the header of `merge_pr.sh` and `_bookkeeping.sh`.

If the owner would rather have one pull request, the same items go in one
change cut into commits in this order (loop text, then script), with the
review level of a change to the merge gate; the pull request is then the
larger one the earlier revisions planned.

#### 2.1 `merge_pr.sh`: workspace pull requests only (O2)

The kind is read where the script already derives it (`WORKTREE_TYPE ==
workspace`, after repository resolution). A project pull request (`WORKTREE_TYPE
== project`) and a package pull request (`REPO_KIND == package`) keep today's
whole wait unchanged: CI target, bookkeeping exemption and walk-back, workflow
count, the verdicts, the timeouts, and `--no-wait`. A project keeps its own CI
and may require a check; the workspace does not decide that for it.

For a **workspace** pull request:

1. **No CI verdict is read.** The Step 2 target decision shrinks to "the SHA
   the pending-review hold reads": `HEAD_NOW` (the fetch of the pull request
   branch inside Step 2, lines 1696-1706 of `merge_pr.sh`, **stays**, since
   the hold's walk starts from it), else the reviewed head (`HEAD_REVIEWED`)
   when `HEAD_NOW` cannot be read. The
   bookkeeping exemption and its `CI target:` messages, `_ci_walk_bookkeeping`,
   the workflow-count lookup (`_ci_count_workflows`,
   `MERGE_PR_CI_WORKFLOW_LEAVE_OUT`) and the verdict results (`success`,
   `failed`, `never-registered`, `no-ci`, `timeout`, `api-error`) are not
   reached. The review SHA is what the code computes today from `HEAD_NOW`
   (the walk back over this run's own commits, `_RUN_COMMITTED_SHAS`, at lines
   1999-2012 of `merge_pr.sh` today). Where the walk does not complete or does
   not run (no `HEAD_NOW`, no local worktree, or a parent that cannot be
   read) today's review SHA stays the CI target, which can be
   `HEAD_REVIEWED` (the head before this run's pushes). Review finding 6:
   that fallback becomes **`HEAD_REVIEWED`**, not `HEAD_NOW` (a `HEAD_NOW`
   that is this run's own record commit would make the hold read, and wait
   on, a commit no review runs on); `HEAD_NOW` only when `HEAD_REVIEWED`
   itself is empty. A walk that fails part way (a parent that cannot be
   read) leaves the review SHA at that fallback, as today. The test for it
   is a workspace twin of ci-33/34 (a failed first read of the review SHA
   must not release the hold) plus a case with an unreadable parent.
2. **The hold is kept as behaviour.** One `_ci_poll_state` read of the review
   SHA per poll gives the review check-run's state; the CI part of its answer
   is ignored, except that an `error` read keeps the existing meaning (not
   known, retry until the grace deadline, then refuse as `review-unreadable`).
   `_ci_poll_state`'s stderr line "CI failed: ..." is silenced in this mode
   (it would print a failure the merge then ignores). Limits and env names
   stay: `MERGE_PR_CI_POLL_SECONDS`; `MERGE_PR_CI_GRACE_SECONDS` (120 s) for an
   unreadable review state and for the mergeability settle; and
   `MERGE_PR_CI_TIMEOUT_SECONDS` (1800 s) for a review still running. The names
   keep their `CI` prefix because they still bound the project path; renaming
   is not worth the churn. A running review holds; a concluded one (a failure
   or quota notice included) and an absent one hold nothing;
   `--allow-pending-review` opts out of both holds exactly as today. Messages
   change only by the `(CI itself is green or absent)` parenthetical, which a
   workspace merge no longer says, and by a first line replacing "Waiting for
   CI on ...": `  A workspace merge does not wait on CI; checking for a review
   still in progress on <sha>`.
3. **`--no-wait`.** For a workspace pull request it now means nothing, so it
   refuses (exit 2, nothing done): "--no-wait: a workspace merge does not wait
   on CI; to merge under a review still in progress pass
   --allow-pending-review". Redone from the principles after O2: the earlier
   idea of refusing it everywhere is dropped because the flag stays valid for
   project and package pull requests. The refusal is loud rather than a silent
   no-op because the flag used to skip the pending-review hold too, and an old
   handoff would believe it had. The check runs where the kind is known and
   before anything is pushed. The usage line and header say the flag is for
   project and package pull requests only.
4. **No "main is red" line.** Decided (F8): a merge onto a red main prints
   nothing extra and is not held. It would add a `gh` call to every merge and
   make `merge_pr.sh` depend on a sit-rep script.
5. **Header and docs.** The `merge_pr.sh` header's Step 2 text, the "wait step"
   paragraph and the "No CI configured" paragraph are rewritten to say which
   kinds wait; `script_reference.md`'s `merge_pr.sh` entry; `_bookkeeping.sh`'s
   header (its consumer list; the CI-target use stays for project and package
   pull requests, so only the sentence that says the CI target is the shared
   rule's main consumer changes, if at all; checked at implementation).

#### 2.2 Tests: which cases change

`test_merge_pr_gate.sh` today drives the CI cases with `--type workspace` and no
`--no-wait`; its `run_merge` helper passes `--type workspace --no-wait`. So:

- **The CI-verdict cases keep their assertions and move to a project pull
  request** (the project-scope sandbox the file already has near the "enforce
  (the default), project scope" section; the helper takes a kind). They prove
  the wait is unchanged for projects: ci-1 to 6, 10, 11, 12, 12b, 14 to 18,
  ci-20 to 23, 28a, 28c to 28h, ci-30 (both variants), 31 to 31d, 35 and 36,
  plus ci-2b (the lowercase `docs/roadmap.md` bookkeeping exemption) and ci-9
  (zero workflows, nothing registered: a verdict case; for a workspace pull
  request it is one of the new "no CI read" cases below). ci-33 and ci-34 (the walk-back switch and its seeded carry-over, issue
  300 round 5) stay in project kind only, since the walk-back is not reached for
  a workspace pull request; their bug class (a failed first re-read of the
  review SHA must not release the hold) is ported to workspace by ci-41/42.
  The exact membership is fixed at implementation by reading each case's
  assertion: any assertion about "CI checks passed", "Waiting for CI", "CI
  target:", never-registered, no-CI or the workflow count is a verdict case.
- **A third class stays on a workspace pull request unchanged: the
  mergeability settle** (review finding 5). ci-7 (mergeable UNKNOWN settles),
  ci-8 (stays UNKNOWN for the grace window: error, no merge) and ci-13
  (CONFLICTING: clear error, no merge), and nw-2, nw-2b and nw-3, test code
  that runs after the CI wait, which the workspace path does not touch (the
  settle runs with or without `--no-wait`, #290). They keep their assertions
  and lose only the `--no-wait` flag they passed to skip a wait that is now
  gone. **nw-1** ("--no-wait: CI poll skipped, mergeability polled") asserts
  "CI wait skipped (--no-wait)" on a workspace pull request, which the script
  will refuse; it moves to project kind with its assertions, and a new case
  asserts the workspace refusal (below).
- **The hold cases run on a workspace pull request with the CI text dropped and
  the hold assertion kept verbatim.** ci-19 (concluded review: merges, the note
  that it is a review signal), ci-24 (the note printed once over two polls),
  ci-25 (a running review: no merge, review-pending error naming
  `--allow-pending-review`), ci-26 (`--allow-pending-review` merges), ci-27 (a
  running review with no workflows: held), ci-28 and ci-28b (running then
  completed; held), ci-29 (a completed and a running run on one head: held),
  ci-32 (held on the head's review), ci-37 to ci-40b (the review SHA is the
  host's commit, never this run's record commit; stale `headRefOid`), ci-41 and
  ci-42 (a one-time failed read; carry-over), ci-43 (unreadable throughout:
  refusal at the grace deadline naming the review commit), ci-44
  (`--allow-pending-review` with an unreadable state). The dropped text is
  "CI checks passed", "CI target: reviewed head" (ci-37), "Waiting for CI" and
  the "(CI itself is green or absent)" parenthetical; the kept text is every
  "in progress", review-pending, review-unreadable and merged-or-not assertion.
  These twins, passing with CI red, running or absent, are the proof that the
  hold was not changed by the workspace-only path; the project-kind runs of the
  same assertions prove it for the old path.
- **New workspace cases** (a merge goes ahead and no CI is read): every
  check-run red; every check-run running; nothing registered; no workflows
  in the repository; a failing `gh api` for the workflow list (never
  called: the stub records its calls, none for `actions/workflows`); in each,
  the only `check-runs` reads are for the review SHA. `--no-wait` on a
  workspace pull request refuses with the message and exit 2, no merge call;
  `--no-wait` on a project and on a package pull request is accepted as today
  (the existing project-scope and package cases in `test_merge_pr_gate.sh` and
  `test_merge_pr.sh`, which already pass `--no-wait`, are the proof).
- **Harness, and the parametrising the move needs** (review finding 5).
  Moving the verdict cases to a project pull request is not a flag change:
  `ci_wt` (gate suite line 200, `$sb/worktrees/workspace/issue-workspace-7`)
  names the workspace worktree, and `checkruns_path` (line 202,
  `repos//commits/<sha>/check-runs`) is built with an empty slug because the
  workspace sandbox's origin is a local path, so `extract_gh_slug` gives "".
  The project sandbox (the "enforce, project scope" section) has its own
  worktree path and an origin under `fake_remotes/github.com/owner/proj.git`
  that may resolve to a real slug. Both helpers take the kind (`ci_wt <sb>
  [workspace|project]`, `checkruns_path <sha> [slug]`); the first step of
  implementation reads the project sandbox, makes one verdict case pass
  there, and only then moves the rest. The "about 150 test lines" is an
  estimate of lines changed, not of effort: the effort sits in these helpers
  and the roughly 35 moved cases, and is measured after the first moved case
  passes. The `run_merge` helper and the workspace-kind calls that passed
  `--no-wait` only to skip the CI wait (`test_merge_pr_gate.sh` lines
  189 and 463 and the `--no-wait` call at 666 for a package pull request,
  which stays; `test_merge_pr.sh` the `--type workspace` and bare `--pr <N>`
  workspace calls, such as those at lines 660, 873 and 908 (the new
  `test_worktree_copy_removes_its_own_worktree` of issue 585 passes
  `--no-wait` and `--report-only` for a workspace pull request, so it is one
  of them). The calls at 944 and 1039 are error paths that exit on a
  repository or registry error: the `--no-wait` refusal is placed after that
  resolution, where the kind is known, so their messages and exit codes stay
  and they need no change; and `test_merge_pr_skill.sh` lines 136 and 239
  when their pull request is a workspace one; classified by reading each call
  at implementation, the line numbers read from the files of 2026-12-01) drop the
  flag, and the `gh` stub's default `gh api commits/<sha>/check-runs` and
  `/status` answers return empty lists so a workspace merge reads "no review
  in flight". Calls for package and project pull requests keep `--no-wait`
  unchanged.
- Other suites that mention the same words
  (`test_package_issue_loop.sh`, `test_triage_reviews_integration.sh`,
  `test_project_documents.sh`) change only the assertions about the CI wait of a
  workspace merge, found with `grep` at implementation.

#### 2.3 The local check (O1, P1) and where it lives (pull request 2a)

Where: `run-issue/SKILL.md`, in step 9, as a new paragraph "The full pass
again, before the merge question" placed after the "After publish, CI on each
push is the check ..." and "If CI has since *failed* ..." paragraphs (lines
1087 and 1093 today), which 2a leaves in place (CI still waits until 2b; 2b
scopes them by kind and removes "CI on each push is the check" for a workspace
pull request). Step 7's sentence "Main moving after that is left to CI's run on
the branch combined with main" (line 813) is reworded in 2a to point at the
new paragraph and at the residual race in the table above. The step 11
sentences about "no new CI wait" and the `**CI**: pending` precondition are
2b's (they are true until the script changes).

When it runs: for a **workspace** issue, at the pre-merge point: after step 9's
re-fetch for unread reviews and step 9a's cold read have nothing left to
route, and before the `merge` checkpoint is presented; and, on a `findings`
checkpoint answered `merge`, after 9a and before `merge_pr.sh`. (A fix round
the cold read causes returns to the same point, so the pass always runs on the
head that will merge.)

**The trial merge (P1; review finding 1).** `merge_pr.sh` merges with
`gh pr merge --merge` (line 2253), so the tree that lands on main is the
branch merged with main. The pass therefore runs on that tree. At the
pre-merge point the host fetches `origin/main` and, when the branch head does
not already contain it (`git merge-base --is-ancestor origin/main HEAD`
fails), makes the tree in a throw-away detached worktree under the session
scratchpad: `git worktree add --detach <scratch> HEAD`, then `git merge
--no-commit --no-ff origin/main` there. The issue's own worktree, the branch
and the pushed head are never touched, so the review does not go stale (the
owner's P1 wording: not pushed, head unchanged). The pass runs in that
worktree and the worktree is removed afterwards (`git worktree remove
--force <scratch>`, alone in its command, per the owner's rule on deletes).
If the merge conflicts: no pass runs; the host records the conflict as the
findings it is (checkpoint `address`, `**Decided-by**: host`, the conflicting
files quoted) and the fix pass merges main into the branch, which makes the
review stale, as step 8 says, and the loop reviews that merge like any other;
this is the one case where P1 costs a review round, and it is the case where
the pull request could not merge as it stood. When main is already contained
in the head, no trial merge is made and the pass runs in the issue's worktree.
Mechanism choice D2, for his veto: a throw-away worktree and not a merge in the
issue worktree followed by `git merge --abort`, because an interrupted session
would leave the issue worktree mid-merge.

**A race remains either way** and is stated in the checkpoint text and the
pull request: main can move between the pass and the merge, and the same
pass then ran on a main that is no longer the one that merges. It shows on
main and in the sit-rep's red-main line.

How "the pass must run again" is told: the host writes the passing pass's
head, and the main it ran against, into the body of the `## Checkpoint` that
records it: `Full pass: passed on <head sha>` with `, trial-merged with
main <main sha>` or `, main already contained`. Step 7's `publish` checkpoint
body gets the same line (it does not exist today; step 7 writes none), and
the pre-merge pass's line goes into the `merge` or `findings` checkpoint the
host raises next (review finding 6; a resumed loop reads it and does not run
the pass again). At the pre-merge point the host reads the newest such line
from the timeline and re-runs when any of these holds:

- the recorded head is not an ancestor-with-only-records of the current head:
  `bash _bookkeeping.sh --review <worktree> <sha> <head> <issue>` exits 1
  (anything else changed, including a merge of main) or 3 (unverifiable);
  exit 0 (only that issue's records and the roadmap changed since, with the old
  sha an ancestor) does not by itself force a re-run;
- the recorded main sha is not the current `origin/main` tip (main moved since
  the last pass; the cost of the trial merge is "the same pass whenever main
  moved since the last one", as the review put it; D3, for his veto: main
  moving by a docs-only commit also forces a re-run, since telling whether a
  file the pass reads changed is the same diff the pass would start with);
- no pass is recorded.

No new script and no new entry field: a line in an existing entry's body.
This is the same rule step 7 already uses ("if anything other than record
commits lands before the push, it runs again").

The pass: step 7's command, run in the worktree the trial merge made (or the
issue's own), with the file list taken against `origin/main` in that tree
(`git diff --name-only origin/main...HEAD` there, which is the branch's own
files as they would merge), plus the manifest suite when the branch touches
`tools/repos-manifest/` (2.5), in the background or with a 600000 ms timeout as
step 7 says (about 4 minutes at 4 jobs on a 16-CPU machine, 6 to 9 on a
smaller one; 15 minutes or more with the manifest suite). It never waits on
GitHub.

What a failure does: exactly step 7's rule. The host fixes nothing; it records
the checkpoint it was about to raise as `**Decision**: address`,
`**Decided-by**: host (the full pass failed before the merge question; the
owner's 2026-11-13 rule sends a failure back as findings)`, quoting each
failing hook or suite. `next` already routes `address` at `merge` or
`findings` to `address-findings` (run-issue step 9's "If CI has since
*failed*" paragraph, line 1093 today, uses the same routing). `address-findings`
step 2's host-failure bullet (line 107 today) names `**After**: publish` or
`rounds` only; 2a extends it to `merge` and `findings`, with a test in
`test_skill_paths.sh`. The loop then returns here with a fresh pass on the new
head. A second failure in a row goes to the owner, as in step 7 (the
"previous result" rule there is extended to name the pre-merge checkpoints).
It is not a `merge_pr.sh` concern.

#### 2.4 Text changes (smallest edits, listed for his veto)

Texts that are true after the pull request that carries them (2a or 2b, marked
on each item; unmarked items are 2a). Anything about when CI runs (push to
main, schedule) is in Part 3 (F6). Line numbers below were read on 2026-12-01;
the standing rules, triage-reviews, the audit, onboard and review-code skills,
`dispatch_phase.sh` and the ADRs are unchanged since the plan was first
written, and `docs/design.md` and run-issue `SKILL.md` moved (new lines named
where they are cited).

- **`.agent/knowledge/host_standing_rules.md`**
  - (2b) The row "A merge happens only when everything is clean, unless the owner
    says a review or CI may be skipped for that merge." (row 25) becomes "...unless the
    owner says a review may be skipped for that merge." for a workspace pull
    request, with "a project's or package's CI is still waited for (O2)" and the
    2026-11-30 words beside the 2026-09-22 ones: "Let's go with A." and the O2
    answer.
  - (2b) The row on `merge_pr.sh`'s relaxing flags (row 27): `--no-wait` is named as a flag
    for project and package merges only; the reason's "or the CI wait" is
    limited the same way.
  - The Hook-rule row (row 32). 2a adds a sentence after its last one: "Before
    the merge question the host runs the full pass again, on the branch merged
    with current main (a trial merge, nothing pushed), when code changed or main
    moved since the last one, and a failure goes back as findings the same way."
    with the owner's O1 and P1 words as further quotes; "After publish, CI on
    each push is the check, confirmed before the merge checkpoint." stays in
    2a (CI still waits). (2b) drops that last sentence for a workspace pull
    request.
  - The row "At each checkpoint and hand-back, one line per outside reviewer
    that was asked" (row 36): "after it, Copilot when the loop requested it, and the cold
    read's agent" becomes "after it, the cold read's agent (and Copilot only
    when someone requested it by hand and its review was read)"; the last
    sentence about Copilot not being named until requested stays.
  - The row "Manifest work only, ...": the parenthesis "(the pull request's one
    outside read at `run-issue` step 9a, Copilot's review or the cold read, and
    CI read the fix)" becomes "(the pull request's one outside read at
    `run-issue` step 9a, the cold read, and the host's full pass before the
    merge question read the fix)"; "and to `run-issue` step 9a's one Copilot
    request" is cut; "(on 2026-11-24 that meant no Copilot and no Gemini, with
    one Codex cold read on a pull request that changes code)" stays as dated
    history. These are the smallest edits that keep the row true; they are
    listed for his veto because the row is his.
  - The section "Manifest work: the lighter review level", the "Step 9a" bullet
    (line 62) and the paragraph below the list (line 65). P3 settles this: the
    clause "That day, a pull request that changes no code gets no cold read"
    **stays, every day**, with "That day" and the Copilot condition cut as the
    smallest edit. The bullet becomes: "Step 9a: the cold read's agent is Codex,
    or Gemini when Codex has failed that day; with both failed that day, item
    2's 'With neither agent available' applies. A cold read whose agent fails
    goes to `phase-failed` as today; the retry names the other agent if it has
    not failed that day. A pull request that changes no code gets no cold read
    (the host's reading of his example "one Codex cold read on pull requests
    that change code"; see the paragraph below the list), and the
    outside-reviewer line says so." The clauses about Copilot failing that day
    and "skipped, failed earlier today" go (there is no request to skip). The
    paragraph's third host reading stays, reworded without the Copilot
    condition: "no cold read for a pull request that changes no code, read
    from his example ...", and now carries his P3 answer ("every day: yes",
    2026-11-30) beside it, so it is his word and no longer only the host's
    reading; "Three parts ... are the host's reading" becomes "Two parts ...
    the host's reading, and a third (no cold read for a pull request that
    changes no code) he confirmed on 2026-11-30". Item numbers in the bullet
    follow 9a's renumbering below (the cold read becomes item 2).
- **`.claude/skills/run-issue/SKILL.md`** (Q2 and O1 together; line numbers of
  2026-12-01, step 9 starts at 941, 9a at 1123, 10 at 1303, 11 at 1345)
  - (2a) Step 9, line 952: the heading paragraph "No Copilot review is waited for unless the
    loop itself requested one" becomes "No Copilot review is waited for", with
    the 2026-11-23 quote kept and the sentence that a Copilot review someone
    requested by hand is read by triage like any review. The paragraphs that
    exist only for the loop's request go: "The one wait is the one after the
    loop's own request" (line 966), the could-not-review wait ("During step
    9a's wait the cold read comes first", around 972-1017), "What ends the wait,
    and what is read, are two different things", "The wait is bounded", the
    900 s measurement paragraph. Kept: that triage reads every review the pull
    request holds; that `merge_pr.sh` holds on a review check-run that is still
    running, up to `MERGE_PR_CI_TIMEOUT_SECONDS` (1800 s), and that only the
    owner grants `--allow-pending-review`, now stated for a review someone
    requested by hand; the re-fetch before every merge checkpoint ("A review
    not yet read").
  - (2a) Step 9, the new paragraph "The full pass again, before the merge
    question" (2.3), after the paragraphs at lines 1087 and 1093; step 7, line
    813, reworded; a `Full pass:` line in step 7's `publish` checkpoint body;
    the manifest suite (2.5).
  - (2b) Step 9, "**CI may still be running**" (line 962) and the `**CI**:
    pending` paragraph (around line 1057): for a workspace pull request there
    is nothing to wait for or re-check; the triage records the CI rollup as
    information. For a project or package pull request, whose merge still waits
    on its CI, the paragraph and the "do not present the checkpoint while CI is
    still running" bullet stay, and the "If CI has since *failed*" paragraph
    (line 1093) stays for them, as does "After publish, CI on each push is the
    check" (line 1087). Both texts are scoped by kind.
  - (2a) Step 9a, line 1123, retitled "The cold read". Its opening says the cold read is the one
    independent read after publish and that the loop makes no Copilot request
    (the owner's words above). Item 2 (Copilot's state on GitHub, line 1188,
    the `gh pr edit <M> --add-reviewer "@copilot"` request, its wait and "not
    available" outcomes) is deleted; item 1 (has the cold read run,
    `review_progress.sh cold-read --pr <M>`) and item 3 (the cold read; neither
    agent available, line 1234) are kept and renumbered 1 and 2, with "Copilot
    not available" and "Copilot's could-not-review notice" text removed. Line
    1140 ("says when the Copilot request is not made") becomes a pointer to the
    standing rules for what the cold read is. The two ways to the pre-merge
    point stay. The closing "outside-reviewer line" paragraph (line 1298) drops
    "Copilot requested, reviewed or not available". The
    `test_package_issue_loop.sh` check that step 9a's block for a package issue
    with no timeline stops (never `cold_read=no`) keeps passing: the `where`
    block stays.
  - (2b) Step 10, line 1309: "so the head those phases correlate on contains
    the fix and CI checks it, step 9" loses "and CI checks it" for a workspace
    pull request; the "no CI wait" tail of its last paragraph and the "each
    push starts CI runs" sentence about record pushes (line 1319) are reworded
    in Part 3 (they are true until the trigger changes).
  - (2b) Step 11: `--no-wait` (line 1383) is listed as passed only on the
    owner's answer for a project or package merge (and refused for a workspace
    merge); "no new CI wait" in the bookkeeping sentence (line 1398) is limited
    to project and package merges; the `**CI**: pending` precondition paragraph
    (line 1412) is scoped to project and package pull requests.
  - The other lines the first review named (near 499, 661, 792, 940-942,
    1035-1038, 1288-1321) are re-read for the same claims; their numbers moved
    with this file and are found with `grep -n 'Copilot\|CI wait\|CI on each
    push'` at implementation.
- **`.claude/skills/triage-reviews/SKILL.md`** (2a, except the scoping sentence
  below, which is 2b): the "No Copilot review is the
  ordinary case" paragraph (line 55) says Copilot reviews only when someone asked by hand
  (not "when `run-issue` step 9a asked it"); the **Sources** examples keep "only
  when it was requested and reviewed". The `**CI**` field's values become
  `all-pass | failures-noted | pending | none` (F4): `none` means no check ran
  on the head, and is never written as `all-pass`. (2b) The sentence at the end
  ("the caller re-checks CI before the merge checkpoint, and `merge_pr.sh`
  gates the merge on CI either way") is scoped: true for project and package
  pull requests only; for a workspace pull request `pending` and `none` are
  records only, nothing re-checks or gates on them. Its step 3 description of
  the output and `fetch_pr_reviews.sh`'s header/description say `ci_checks` is
  an empty list when no check has run, and that it is not a pass.
  `test_triage_reviews_integration.sh` gets a case for `ci_checks: []`.
  (That an empty list is the ordinary case for a workspace pull request is
  Part 3's sentence.)
- **`.claude/skills/address-findings/SKILL.md`** (2a) lines near 107 (the
  host-failure bullet: also `**After**: merge` and `findings`, 2.3), 194 and
  260 and **`.agent/scripts/dispatch_phase.sh`** lines near 84 and 624 (the
  handoff text "the host runs the full pass once before the push, and CI checks
  every push"): reworded to "the host runs the full pass before the push and
  again before the merge question when code changed", plus the pinned text in
  the dispatch tests (`test_dispatch_phase.sh` line 963 pins the old sentence;
  others found with `grep` at implementation). Handoff text that
  names when CI runs is Part 3's.
- **`.claude/skills/audit-project/SKILL.md`** (2a; the Independent review row:
  "(Copilot when asked, else one cross-model reviewer; `run-issue` step 9a)")
  and **`.claude/skills/onboard-project/SKILL.md`** (the line "by the review
  loop once per pull request (`run-issue` step 9a) or by hand") lose the
  loop's Copilot request and keep "by hand". `test_skill_paths.sh`'s audit
  pins (lines about the automatic rule never being turned back on and
  `gh pr edit <N> --add-reviewer "@copilot"` by hand) keep passing.
  `review-code/SKILL.md`'s cold-read paragraph ("when Copilot is not
  available", line 225) loses that clause. `docs/design.md` line 315 (by hand)
  stays.
- **`docs/roadmap.md`** (2b) Path 3 (line 82): "A merge does not wait on CI that the change
  cannot affect (#550)" becomes "A workspace merge does not wait on CI (#550)"
  (a project keeps its own wait, O2); the check cell is unchanged
  (`gh-issue 550 closed`). The paragraph's quoted owner words stay.
- **`docs/design.md`** (line numbers of 2026-12-01; the file changed by about
  100 lines since the plan was first written). (2a) The "Independent review:
  Gemini and Codex before the push, one cold read after it" bullet (line 870)
  loses the Copilot request and its wait (lines 874-880: "step 9a asks Copilot
  once per pull request ... and waits once, about 900 s ... When Copilot is not
  available ..."): one cold read before every merge, the same GitHub-state and
  entry check (`review_progress.sh cold-read --pr <M>`); and gains a sentence
  for the pre-merge full pass on the trial-merged tree (2.3). The line-315
  by-hand sentence stays. The changelog row for 2a is added in the same change
  (ADR-0017). (2b) The Merge gate paragraph "The script then waits for CI on the
  reviewed head ..." (line 955) is rewritten from the code: a workspace merge
  reads only the review check-run, with the hold and its limits; a project or
  package merge still waits for CI on the reviewed head. The skill-worktree
  bullet's "CI is still awaited" (line 971) is rewritten the same way (a skill
  pull request's repository kind decides). The Rules table rows that name `CI`
  as their enforcer or say "and CI run it again" (lines 206, 207, 209 and
  others found by `grep -n 'CI run it again'`) keep their text until Part 3
  (when CI runs is Part 3's sentence). The design's `merge_pr.sh` line
  citations are refreshed. The 2b changelog row and the ADR index row for
  ADR-0005 (item below) are added in the same change. OQ-5 (line 1148; a
  server-side required check) stays open and is reworded only if its text says
  the wait is today's backstop (read at implementation).
- **ADR-0005 and ADR-0004 (2b; O4, the owner's decision, 2026-11-30)**: amended in
  place, each with a dated note recording that he decided it, not a
  supersession. ADR-0008 and ADR-0013's text say a substantive change to an
  accepted ADR needs a superseding ADR; his answer overrides that for these two
  and the note says so. ADR-0005: the status line gains "Amended 2026-11-30";
  the Decision's first layer reads "CI + branch protection is the enforcement
  layer ... checked after a merge, on a schedule" (the schedule words arrive in
  Part 3; Part 2 says only "checked after a change reaches the default branch
  and no longer a gate in front of a workspace merge"); "New rules should be
  implemented CI-first" stays (where a rule is first written is unchanged; what
  changes is that a failing CI does not stop a workspace merge); the dated note
  carries his words ("amend both in Part 2, with a dated note of your
  decision") and the reason ("a merge never waits on CI", 2026-11-30). ADR-0004:
  the table row "CI + branch protection | No | Enforcement at merge time"
  becomes "Enforcement after merge (a project may still require it before)",
  with the same dated note. The design's ADR index row for ADR-0005 ("CI is the
  enforcement layer, pre-commit hooks the local mirror, framework hooks the
  early feedback; new rules go CI-first") would stay true as a summary if the
  amended ADR keeps those words; checked at implementation, edited if it goes
  false, with the changelog row. The decision register's "Re-examined" cell for
  both gets today's date after the amendment is read against the code.

#### 2.5 The manifest suite in the pre-merge pass (P2; review finding 2)

When the branch's changed files include `tools/repos-manifest/**`, the
pre-merge pass of 2.3 also runs the manifest tool's `pytest` suite, before the
merge question. The owner answered yes (P2) knowing it adds 10 minutes or more.
D4, for his veto: it runs at the pre-merge point only, not also in step 7's
pass before publish, so the 15 minutes are spent once per tree that merges
(the earlier revision put it in both).

**It must test the tree being merged, not the main checkout.** The resolver is
installed editable from the main checkout (`Makefile` line 207, `pip install -e
$(WS_ROOT)/tools/repos-manifest`), and the tests import it (`helpers.py` line
16: `from repos_manifest.cli import main`), so `<main
checkout>/.venv/bin/pytest tools/repos-manifest/tests` run from a worktree
imports the main checkout's `repos_manifest` and passes silently on main's code.
The command is therefore

```bash
cd <the tree the pass runs in> && export PYTHONPATH="$PWD/tools/repos-manifest/src" \
  && <main checkout>/.venv/bin/python -c 'import repos_manifest; print(repos_manifest.__file__)' \
  && <main checkout>/.venv/bin/python -m pytest -q tools/repos-manifest/tests
```

The `import` line is a guard, not decoration: its printed path must start with
the tested tree's `tools/repos-manifest/src`, and a path under the main
checkout (or an import error) is a failure of the pass, quoted in the
findings, never a pass. The tree is the trial-merge worktree when one was
made, else the issue's own worktree.

**Tool needs, stated so a skip is never read as a pass.** The tests need
`pytest` and `PyYAML` (both in the main venv today), `vcs` on `PATH` (the
`vcs` fixture fails, not skips, without it: `/usr/bin/vcs` exists on this
machine; the main venv has no `vcs2l`), and `colcon` and `cmake` for the tests
marked `colcon` (they skip where colcon is missing; CI sets
`REPOS_MANIFEST_REQUIRE_COLCON=1` so a missing colcon fails there). On this
machine `colcon` was present when the second review measured. The pass's
line in the checkpoint names the counts as pytest prints them ("N passed, M
skipped") and, when any test skipped for a missing tool, says so in the hand-back
and the pull request. It is `skipped`, never `passed`.

**Cost.** The second review measured the suite on this machine with the
worktree's source first on `PYTHONPATH`: it had not finished in 580 s (cut
off); CI's job takes about 12-13 minutes including setup. So a manifest pull
request's pre-merge pass is 15 minutes or more, past the Bash tool's 600000 ms
limit: it runs in the background (a background command, with the host noting the
start time and waiting for its exit, not polling). At implementation the host
runs it once to completion and records the time in the pull request and in the
standing rule text, so the cost the owner accepted is a measured number.
The Python 3.10 part stays CI's, after merge.

### Part 3: when CI runs (configuration only; Ask First, approved by O3)

Approach: configuration only, in `.github/workflows/validate.yml` (read
2026-12-01: unchanged since the plan was written; it still triggers on `push`
to `main`, `feature/**`, `fix/**` and `pull_request` to `main`, with no
`concurrency` and no `schedule`). Lands after
Part 2b is merged **and pulled on every machine**: a machine still on the old
`merge_pr.sh` would wait for a check that never registers on a workspace pull
request and refuse after the grace window with a `--no-wait` hint (loud, not
silent, but a stall). Part 3's hand-off to the host says so.

Exactly the owner's words (O3), nothing else in the file:

1. **Triggers.** Replace `push: branches: [main, 'feature/**', 'fix/**']` plus
   `pull_request: branches: [main]` with `push: branches: [main]`,
   `schedule: - cron: '17 6 * * *'` (daily, 06:17 UTC, off the hour) and
   `workflow_dispatch:`.
2. **Removed**: the `pull_request` trigger and the `feature/**` and `fix/**`
   push triggers.
3. **Added**:
   ```yaml
   concurrency:
     group: validate-${{ github.ref }}
     cancel-in-progress: true
   ```
   A newer run on the same branch cancels the older. The red-main read skips
   cancelled runs, so a cancel is never read as a verdict.
4. **Unchanged**: the four jobs and their steps, the `SKIP` list, Python 3.10
   and 3.14 both, no path filters.

Part 3 also carries the text that is true only once the triggers change: the
design's `CI` definition ("the validation workflow fails, on a push to main, on
the daily schedule, or when started by hand") and the Rules rows that say "and
CI run it again" gain that fact; ADR-0005's note gains the schedule words; the
standing rules' and run-issue's sentences that say when CI runs (step 10's
"each push starts CI runs" and the "no CI wait" tail); `dispatch_phase.sh`'s
handoff sentence that names when CI runs; triage-reviews' and run-issue's
"`ci_checks` is empty for every workspace pull request, `**CI**: none` is the
ordinary value there" sentence (the value itself is Part 2's); the sit-rep's
daily-schedule remark; and a roadmap deferral "look at the count of defects
found on main after a few weeks" (see Measurement).

## Files to Change

Part 1 (delivered, pull request 619) is not listed. "2a" and "2b" are the two
pull requests of Part 2.

| File | Part | Change |
|------|------|--------|
| `.agent/scripts/merge_pr.sh` | 2b | Workspace kind: no CI verdict, hold kept, review SHA fallback `HEAD_REVIEWED`, `--no-wait` refuses; header; project and package unchanged |
| `.agent/scripts/_bookkeeping.sh` | 2b | Header only, if its CI-target sentence changes |
| `.agent/scripts/tests/test_merge_pr_gate.sh`, `test_merge_pr.sh`, `test_merge_pr_skill.sh` | 2b | Verdict cases to project kind (helpers `ci_wt` and `checkruns_path` take the kind), settle cases ci-7/8/13 stay, nw-1 moves, hold cases twinned on workspace, new workspace and `--no-wait` cases, helper changes (2.2) |
| `.agent/scripts/tests/test_package_issue_loop.sh`, `test_project_documents.sh` | 2b | Only assertions about the workspace CI wait |
| `.agent/scripts/tests/test_triage_reviews_integration.sh` | 2a | One `ci_checks: []` case |
| `.agent/scripts/fetch_pr_reviews.sh` | 2a | Description: empty `ci_checks` is not a pass (code unchanged) |
| `.agent/scripts/dispatch_phase.sh` and `tests/test_dispatch_phase.sh` | 2a, 3 | Handoff sentence about the full pass (2a; pinned at test line 963), about when CI runs (3) |
| `.agent/knowledge/host_standing_rules.md` | 2a, 2b | 2a: the Hook-rule re-run sentence, outside-reviewer row, manifest row, Step 9a bullet and no-code paragraph (P3); 2b: the merge-skip row and relaxing-flag row |
| `.agent/knowledge/script_reference.md` | 2b | `merge_pr.sh` entry |
| `.claude/skills/run-issue/SKILL.md` | 2a, 2b, 3 | 2a: steps 7, 9 (re-run paragraph, Q2 removals), 9a; 2b: steps 9 (CI paragraphs by kind), 10, 11; 3: step 10 tail |
| `.claude/skills/triage-reviews/SKILL.md` | 2a, 2b | 2a: Copilot wording, `**CI**: none`; 2b: the scoping sentence |
| `.claude/skills/address-findings/SKILL.md` | 2a | Host-failure bullet also at `merge` and `findings`; handoff wording |
| `.claude/skills/review-code/SKILL.md`, `audit-project/SKILL.md`, `onboard-project/SKILL.md` | 2a | The lines in 2.4 |
| `.agent/scripts/tests/test_skill_paths.sh` | 2a, 2b | 2a: new pins (the re-run paragraph, the trial merge, no `--add-reviewer "@copilot"` request in run-issue, address-findings accepting `merge` and `findings`); 2b: the step 9 pin on "CI on each push is the check" (line 915) replaced |
| `docs/roadmap.md` | 2b, 3 | Path 3 line (2b); the deferral (3) |
| `docs/design.md` | 2a, 2b, 3 | Independent review bullet and changelog (2a); Merge gate, skill-worktree bullet, changelog, ADR index (2b); `CI` definition and Rules rows (3) |
| `docs/decisions/0004-*.md`, `docs/decisions/0005-*.md` | 2b, 3 | Amendment with dated note (2b); schedule words (3) |
| `.github/workflows/validate.yml` | 3 | The exact changes above |

## Prior Art

Looked at: the existing wait in `merge_pr.sh` and its tests (reused: the
review-hold behaviour and its cases, the project and package path unchanged);
the sit-rep's existing `gh` use and `issue_repo.sh` (reused for the repository
reading); `_bookkeeping.sh --review` (reused as the "only records changed since
the last pass" test, no new code); step 7's full pass and its "second failure
goes to the owner" rule (reused for the new pass); the issue's six options and
the issue review (option 1 and the duplicate-trigger fix are Part 3; options 2
path filters, 3 lint-changed-files and 6 are not planned). Outside practice:
running the whole workflow on a push to the default branch plus a daily
schedule is the usual way to keep a slow suite off the merge path. Nothing new
is built beyond one small read script.

## Serves

README goal "Quality of the work": "A safeguard has to earn its cost: one that
finds no problems, or makes the user wait for nothing, is lightened or
removed." (the lines are under `## Workspace goals`, "Quality of the work").
Roadmap Path 3 ("less waiting for the same care"). Design anchors:
`docs/design.md#rules` and `docs/design.md#merge-gate`.

## Design Picture

Yes, it changes. `docs/design.md#merge-gate` (the script waits for CI only for
project and package pull requests; the review check-run hold; the cold read as
the one independent read), the Independent review bullet in the review loop
section, the Rules table (when CI runs, Part 3), the changelog, and the ADR
index row for ADR-0005 if it goes false (ADR-0017). `OQ-5` unchanged in
substance.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Ask about what matters, and show how much | The wait policy, O1 to O4, Q2 and P1 to P3 were asked on their own and answered; the cost table above shows what reaches main, with the race that remains and the manifest suite's 15 minutes; mechanism choices (D1 to D4 below, the `--no-wait` refusal, no red-main line in the script) are listed for veto |
| Name the rule before bending it | The workflow change, the ADR amendments and each standing-rules edit are named, with his words |
| Enforce what matters, as simply as possible | The wait is replaced by one local re-run (on the branch trial-merged with main) using an existing rule, and one read-only sit-rep line (delivered); no gate on main, no notifier |
| A safeguard has to earn its cost | The pull-request runs nobody waits on are removed; the loop's Copilot request and its 900 s and 1800 s waits go |
| Test what breaks | Stubbed tests for every sit-rep state; the hold twinned on a workspace pull request with CI red, running and absent; `--no-wait` refusal; project path pinned unchanged; the settle cases kept on workspace; the import guard of the manifest suite |
| A change includes its consequences | Every text that says the merge waits on CI or that the loop asks Copilot is listed; Part 1 (delivered) before 2a before 2b before 3; "pull main everywhere" before 3 |
| Know whether it works | Measurement below |
| Only what's needed | No path filters, no notifier, no change to project merges |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005, ADR-0004 | Yes | Amended in place on the owner's decision (O4), with dated notes (2.4); his answer overrides the supersession-only rule of ADR-0008 and ADR-0013 for these two, and the note says so |
| ADR-0011 (adapter contract) | Watch | The adapter job keeps running in full; no path filter |
| ADR-0013 (timeline) | Yes | Entries on the same timeline; no new entry type; the pass sha goes in an existing Checkpoint body |
| ADR-0017 (design is the current picture) | Yes | Design edits ship in Parts 2 and 3 as listed |
| ADR-0022 | No | |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `merge_pr.sh` workspace path | header, `script_reference.md`, three test files, run-issue steps 9-11, triage-reviews, standing rules, design | Yes (Part 2) |
| `--no-wait` refuses on workspace | every doc and handoff that names it (`grep --no-wait` at implementation); project and package text keeps it | Yes (Part 2) |
| The loop stops requesting Copilot | run-issue 9, 9a, 11, triage-reviews, standing rules (outside-reviewer row, manifest rows), design bullet, audit-project, onboard-project, review-code | Yes (Part 2) |
| The `**CI**` vocabulary gains `none` | triage-reviews, `fetch_pr_reviews.sh` description, run-issue, one test | Yes (Part 2) |
| Workflow triggers | design `CI` definition, Rules rows, run-issue step 10, `dispatch_phase.sh` handoff, ADR note, roadmap deferral; a project that copies this workflow is unaffected | Yes (Part 3) |
| Red main is silent otherwise | sit-rep Problems line | Yes (Part 1, first) |
| Second machine on an old `merge_pr.sh` | pull main before Part 3 merges | Yes (Part 3's hand-off) |
| Issue 428 (CI wait with no CI) | closed already; its wait is gone for workspace and kept for projects | No action |
| Issue 539 (adapter test case CI skips) | unchanged, about what the jobs check | No, follow-up |

## Measurement

- **Wait before** (baseline from `gh run list` and `gh pr list --state merged`,
  posted on the issue when 2b is published): the median wait for a
  docs-only and for a code pull request, separately. Wait for a pull request =
  the duration of the validation run on its merged head. Docs-only = every
  changed file under `docs/`, `.agent/work-plans/`, a `*.md` file or a
  `*digest*.md` knowledge file; the rest are code. The 100-run median 16.6
  minutes (longest 29.4) read now is the upper bound the host actually waited,
  since reviews overlap it.
- **Wait after**: for a workspace pull request, 0 minutes of CI in
  `merge_pr.sh` (the new tests; the first real merge after 2b shows no
  "Waiting for CI" line). The host's re-run before the merge question is a
  local cost of about 4 minutes (15 or more when the branch touches the manifest tool), only when code changed or main moved since the last pass,
  reported separately for docs-only (a docs-only pull request still gets the pass when main moved: D3, so it is not none; its cost is the hooks and suites its files trigger, measured at implementation)  and code pull requests, so the saving is not overstated.
- **Catch rate before**: nine failed runs in the last 100, all on branches
  (issues 585, 569, 605). Whether each was a defect the local pass missed (the
  Python 3.10 kind) or one it would have caught is read at implementation from
  the run logs and the fixing commits, and posted as "N of M".
- **Catch rate after**: every red `main` or scheduled run is a defect CI found
  after a merge. `gh run list --branch main --status failure` over a window
  gives the count; the fixing pull request's description names the run. Part 3
  adds a roadmap deferral to look at the count after a few weeks, and at how
  many of them are the cross-version and indirect-suite kinds named in the cost
  table.
- **Where a defect found on main is recorded**: the fixing issue or pull
  request names the failing run's URL, so the roadmap's "Defects found after a
  merge are counted" line can count them; this plan only keeps them findable.
- **The issue's Done-when** gets the design and test updates added when 2b
  is published (the review's action), and the red-main surfacing is Part 1.

## Open Questions

Decisions made here that the owner did not settle, listed for his veto (the
host shows them to him; none changes what he approved):

- **D1**: Part 2 is split in two pull requests, loop text first (2a), script
  second (2b); one pull request in the same order is the alternative. 2a
  and 2b edit run-issue step 9 and the Hook-rule row twice.
- **D2**: the trial merge is made in a throw-away detached worktree under the
  scratchpad, not in the issue's worktree with `git merge --abort`; a conflict
  is a finding (checkpoint `address`), and its fix (merging main into the
  branch) makes the review stale and costs a review round.
- **D3**: main moving by any commit forces the pre-merge pass again, including
  a docs-only commit, since the pass is the cheap check and telling whether
  main's change touches what the pass reads is the same diff.
- **D4**: the manifest suite runs at the pre-merge point only, not also before
  publish, so the 15 minutes are spent once per tree that merges.
- **D5**: the `--no-wait` refusal for workspace pull requests only; no
  red-main line in `merge_pr.sh`; a merge onto a red main is not held (from
  the first revision, unchanged).
- **D6**: the review SHA fallback in `merge_pr.sh` is `HEAD_REVIEWED`, then
  `HEAD_NOW` (review finding 6), where the first revision had `HEAD_NOW`.

Settled, not open: the trial merge (P1), the manifest suite locally (P2) and
the no-code clause every day (P3), and the manifest rule's cold read exemption
is kept with the smallest edit; the first revision's "dropped" is reversed.

- Could not decide here, read at implementation: the manifest suite's measured
  wall time on a worktree-first import path (the second review's run did not
  finish in 580 s); whether the nine failed runs were catches the local pass
  missed. The first revision's reason for not planning a trial merge ("it
  changes what is tested without being what merges") was the reverse of the
  code: `merge_pr.sh` merges with `gh pr merge --merge` (line 2253), so the
  trial merge is what merges; the reason is withdrawn (review finding 1).

## Estimated Scope

Four pull requests remain, in order: 2a, 2b, 3 (Part 1 is delivered). 2a: run-issue,
the standing rules, triage-reviews, address-findings, the handoff and the
design's review-loop bullet; no script behaviour changes. 2b the largest: the
workspace-only change in `merge_pr.sh` with its test regrouping (helper
parametrising, about 35 moved cases, the classes in 2.2; effort measured after
the first moved case passes), the CI paragraphs scoped by kind, the design's
merge gate and two ADR amendments; its review level is that of a change to the
merge gate. 3: configuration plus the text that is true only after it. (If D1
is vetoed: three pull requests, Part 2 one.)
