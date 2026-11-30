# Plan: Revisit CI so it keeps catching defects without stalling merges

## Issue

https://github.com/rolker/agent_workspace/issues/550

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

Current state, read from the files at this branch's base:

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
- The sit-rep's Problems step (`.claude/skills/sitrep/SKILL.md` step 6) has no
  CI fact.

## What reaches main after this plan (the honest cost)

With no pull-request CI and no wait, a workspace merge rests on the host's
local passes. The kinds of defect that can still land on main, and what covers
each:

| Kind | Before this plan | After | Residual |
|---|---|---|---|
| Fix commits pushed after publish break a suite the fix pass did not run | Pull-request CI on each push | The host's pass re-runs before the merge question when code changed (O1) | None for what the pass covers |
| `main` merged into the branch after the last pass | CI ran the pull-request merge ref | Same re-run (a merge of main changes code since the last pass) | None |
| `main` moved on after the last pass and was not merged in | CI's merge ref caught a clash between the two | Not covered | Lands on main; the red-main line shows it |
| A defect only a different Python version shows (3.10 vs the local 3.12; 3.14) | CI, on both | Not covered locally | Lands on main; found by the next push or daily run |
| A check only CI runs: the repos-manifest `pytest` (no local hook runs it) | CI | The pass adds `pytest tools/repos-manifest/tests` when the branch touches `tools/repos-manifest/` (mechanism choice, for his veto; see 2.5) | Only the Python-version part, as above |
| A change that breaks a suite reaching a script only indirectly (the pass maps suites by the files changed) | CI's `--all-files` run | Not covered | Lands on main; found by the next push or daily run |

The owner's O1 text names the first two and "most of the third" (the manifest
work row). The manifest `pytest` line and the last two rows are stated here
because the review asked for the whole picture; the plan does not claim more
than the table says.

## Approach

Three pull requests, in this order, kept as three (the answers add work to
Part 2 but do not make a different split better: Q2's text sits in the same
run-issue steps 9 to 11 that O1 rewrites, and splitting them would edit the
same paragraphs twice). The order is the point: the red-main read is on main
before the wait goes (Part 1); the local check and the workspace-only merge
change go together (Part 2) and land, and are pulled on every machine, before
the workflow triggers change (Part 3). If Part 3 came first, the old
`merge_pr.sh` would wait for a check that never registers.

If Part 2's review finds it too large, it is cut into commits by theme (the
script and its tests; the loop's text and the standing rules; the ADR
amendments), published as one pull request; a split into two pull requests is
the fallback, with the script first and the sentences that state the new
behaviour within the same day.

### Part 1: a red main shows in the sit-rep (new code, small)

Approach: new code. A read-only script reusing the sit-rep's `gh`
conventions and the repository lookup (`extract_gh_slug` on origin, the same
reading `issue_repo.sh` makes without an issue number; verify where it lives
at implementation).

1. **`.agent/scripts/sitrep_ci_main.sh`**, read-only, prints one
   `ci_main=<state> (<detail>)` line:
   - Repository: origin names no GitHub repository gives `ci_main=skipped (no
     GitHub repository)`; `gh` missing or failing, or an answer that does not
     parse, gives `ci_main=unknown (<why>)`. Never a guess.
   - Read: `gh run list --branch <default branch> --limit 50 --json
     databaseId,workflowName,conclusion,status,event,headSha,createdAt,url`.
     Runs with event `dynamic` (the hosting service's own runs) are left out.
     The rest are grouped by `workflowName`. Per workflow, the verdict is its
     **latest completed run whose conclusion is not `cancelled` or
     `skipped`** (a cancelled run from a newer push is not a verdict).
   - Mapping: `success` and `neutral` are green; `failure`, `timed_out`,
     `startup_failure`, `action_required` and `stale` are red (the conclusion
     is named); any other value gives `unknown (unmapped conclusion <c>)`,
     never green.
   - Overall: red if any workflow's verdict is red, naming the workflow, the
     run's date, short SHA, event (push or schedule) and URL, and whether the
     red commit is still the head of the default branch; and, when the
     workflow's newest run is still queued or in progress, "a newer run is in
     progress" (so a docs merge onto a red main does not hide the red for the
     length of a run). Green when every workflow with a verdict is green.
     `running` only when no workflow has a verdict yet and one is in progress.
     `none` only when the list is empty (no run, or the root has no
     workflow). Runs exist but all are cancelled or skipped: `unknown (the
     last <n> runs were all cancelled or skipped)`, not `none`.
   - Project-agnostic: it names no project.
2. **`.claude/skills/sitrep/SKILL.md`** step 6 calls it next to the other
   reads and adds a "Main's CI" Problems bullet: red is a Problems line
   ("CI on main is red since <date>: <workflow>, <run URL>"); green, running
   and none print nothing; unknown prints one line; `skipped` prints nothing
   (hosting is optional, so a root with no GitHub repository is an ordinary
   case, unlike the other `skipped` facts, which name a missing file the
   reader may want to add: a deliberate difference, stated in the bullet).
   Step 8's Problems list gets the bullet's format. The sit-rep only reads: no
   gate, no notifier (G2). It is not made a `check_*` row in
   `sitrep_checks.sh`: those cells check a Direction line's claim, and this
   is a Problems fact of the root.
3. **Tests**, `.agent/scripts/tests/test_sitrep_ci_main.sh`, with a stubbed
   `gh`, one case for each: all green; red; red with a newer green run of a
   second workflow (stays red); red then a newer cancelled run (stays red);
   red with the workflow's newest run in progress (red, newer run noted);
   green with an in-progress newer run; a `dynamic` green run beside a red
   one; each unmapped conclusion (`timed_out` red, a made-up one unknown);
   empty list (`none`); all cancelled or skipped (`unknown`); `gh` failing;
   unparseable output; origin with no GitHub repository (`skipped`); a
   non-GitHub origin. The suite is picked up by the script-tests runner; the
   SKILL.md wording is checked in `test_skill_paths.sh` by the same `has`
   pattern its other sit-rep pins use.

This works today, before any change to the wait: main's push runs exist.

### Part 2: a workspace merge never waits on CI, a local check replaces it

Approach: changed code in `merge_pr.sh` (workspace pull requests only), text in
the review loop, the standing rules and the design, and two ADR amendments.
No new mechanism beyond one extra command in the host's pass (2.5).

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
   branch inside Step 2 **stays**, since the hold's walk starts from it), else
   the reviewed head (`HEAD_REVIEWED`) when `HEAD_NOW` cannot be read. The
   bookkeeping exemption and its `CI target:` messages, `_ci_walk_bookkeeping`,
   the workflow-count lookup (`_ci_count_workflows`,
   `MERGE_PR_CI_WORKFLOW_LEAVE_OUT`) and the verdict results (`success`,
   `failed`, `never-registered`, `no-ci`, `timeout`, `api-error`) are not
   reached. The review SHA is exactly what the code computes today from
   `HEAD_NOW` (walk back over this run's own commits, `_RUN_COMMITTED_SHAS`);
   the fallback that used `CI_TARGET_SHA` is `HEAD_NOW`, else `HEAD_REVIEWED`
   (a pull request with no local worktree has no walk; today's fallback there
   is the same SHA unless the exemption moved the target, and with no CI
   exemption in this mode there is nothing to move it).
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
  ci-20 to 23, 28a, 28c to 28h, ci-30 (both variants), 31 to 31d, 35 and 36. ci-33 and ci-34 (the walk-back switch and its seeded carry-over, issue
  300 round 5) stay in project kind only, since the walk-back is not reached for
  a workspace pull request; their bug class (a failed first re-read of the
  review SHA must not release the hold) is ported to workspace by ci-41/42.
  The exact membership is fixed at implementation by reading each case's
  assertion: any assertion about "CI checks passed", "Waiting for CI", "CI
  target:", never-registered, no-CI or the workflow count is a verdict case.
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
- **Harness.** The `run_merge` helper and the workspace-kind calls that passed
  `--no-wait` only to skip the CI wait (`test_merge_pr_gate.sh` lines
  189 and 463; `test_merge_pr.sh` the `--type workspace` and bare `--pr <N>`
  workspace calls, such as those at lines 660, 873, 905 and 999; and
  `test_merge_pr_skill.sh` lines 136 and 239 when their pull request is a
  workspace one; classified by reading each call at implementation) drop the
  flag, and the `gh` stub's default `gh api commits/<sha>/check-runs` and
  `/status` answers return empty lists so a workspace merge reads "no review
  in flight". Calls for package and project pull requests keep `--no-wait`
  unchanged.
- Other suites that mention the same words
  (`test_package_issue_loop.sh`, `test_triage_reviews_integration.sh`,
  `test_project_documents.sh`) change only the assertions about the CI wait of a
  workspace merge, found with `grep` at implementation.

#### 2.3 The local check (O1) and where it lives

Where: `run-issue/SKILL.md`, in step 9 at the point that today holds the two
paragraphs "After publish, CI on each push is the check ..." and "If CI has
since *failed* ...". They are replaced by one paragraph, "The full pass again,
before the merge question", and step 7's sentence "Main moving after that is
left to CI's run on the branch combined with main" is reworded to point at it
and at the residual in the table above. Step 11's text that the bookkeeping
tail "needs no new CI wait" and the `**CI**: pending` precondition are reworded
(item 2.4).

When it runs: for a **workspace** issue, at the pre-merge point: after step 9's
re-fetch for unread reviews and step 9a's cold read have nothing left to
route, and before the `merge` checkpoint is presented; and, on a `findings`
checkpoint answered `merge`, after 9a and before `merge_pr.sh`. (A fix round
the cold read causes returns to the same point, so the pass always runs on the
head that will merge.)

How "code changed since the last pass" is told: the host writes the passing
pass's head into the body of the `## Checkpoint` that records it (step 7:
"Full pass: passed on `<sha>`"), the same entry step 7 already writes. At the
pre-merge point the host reads the newest such sha from the timeline and asks
the existing rule: `bash _bookkeeping.sh --review <worktree> <sha> <head>
<issue>`. Exit 0 (only that issue's records and the roadmap changed since, with
the old sha an ancestor) means no re-run; exit 1 (anything else changed,
**including a merge of main**, which changes files) or 3 (unverifiable) means
re-run; a pull request with no recorded pass is a re-run. No new script and no
new entry field. This is the same rule step 7 already uses ("if anything other
than record commits lands before the push, it runs again").

The pass: step 7's command unchanged, plus the manifest `pytest` line (2.5),
in the background or with a 600000 ms timeout as step 7 says (about 4 minutes
at 4 jobs on a 16-CPU machine, 6 to 9 on a smaller one). It never waits on
GitHub.

What a failure does: exactly step 7's rule. The host fixes nothing; it records
the checkpoint it was about to raise as `**Decision**: address`,
`**Decided-by**: host (the full pass failed before the merge question; the
owner's 2026-11-13 rule sends a failure back as findings)`, quoting each
failing hook or suite; `next` routes `address` at `merge` or `findings` to
`address-findings` (step 9's existing statement of that routing), which takes
the quoted failure as its open finding (verify at implementation that
`address-findings` step 2 accepts a host failure from a checkpoint with
`**After**: merge` or `findings`, as it does from `publish` and `rounds`, and
extend its text if it does not); the loop then returns here with a fresh
pass on the new head. A second failure in a row goes to the owner, as in step 7.
It is not a `merge_pr.sh` concern.

#### 2.4 Text changes (smallest edits, listed for his veto)

Texts that are true after Part 2 alone. Anything about when CI runs (push to
main, schedule) is in Part 3 (F6).

- **`.agent/knowledge/host_standing_rules.md`**
  - The row "A merge happens only when everything is clean, unless the owner
    says a review or CI may be skipped for that merge." becomes "...unless the
    owner says a review may be skipped for that merge." for a workspace pull
    request, with "a project's or package's CI is still waited for (O2)" and the
    2026-11-30 words beside the 2026-09-22 ones: "Let's go with A." and the O2
    answer.
  - The row on `merge_pr.sh`'s relaxing flags: `--no-wait` is named as a flag
    for project and package merges only; the reason's "or the CI wait" is
    limited the same way.
  - The Hook-rule row's last sentence ("After publish, CI on each push is the
    check, confirmed before the merge checkpoint.") becomes: "Before the merge
    question the host runs the full pass again when code changed or main was
    merged in since the last one, and a failure goes back as findings the same
    way." with the owner's O1 words as a second quote.
  - The row "At each checkpoint and hand-back, one line per outside reviewer
    that was asked": "after it, Copilot when the loop requested it, and the cold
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
  - The section "Manifest work: the lighter review level", the "Step 9a" bullet:
    the Copilot clauses go (there is no request to skip); what stays is that
    the cold read's agent is Codex, or Gemini when Codex failed that day, and
    the neither-agent case. The clause "That day, a pull request that changes
    no code gets no cold read" depended on Copilot being skipped that day; it is
    dropped, which means a manifest-work pull request that changes no code now
    gets the cold read like any other. If he wants the no-code exemption kept
    as a standing part of the lighter level, that is a one-line veto. The
    paragraph below the list drops its third "host's reading" (the no-cold-read
    clause) with it.
- **`.claude/skills/run-issue/SKILL.md`** (Q2 and O1 together)
  - Step 9: the heading paragraph "No Copilot review is waited for unless the
    loop itself requested one" becomes "No Copilot review is waited for", with
    the 2026-11-23 quote kept and the sentence that a Copilot review someone
    requested by hand is read by triage like any review. The paragraphs that
    exist only for the loop's request go: "The one wait is the one after the
    loop's own request", the could-not-review wait ("During step 9a's wait the
    cold read comes first"), "What ends the wait, and what is read, are two
    different things", "The wait is bounded", the 900 s measurement paragraph.
    Kept: that triage reads every review the pull request holds; that
    `merge_pr.sh` holds on a review check-run that is still running, up to
    `MERGE_PR_CI_TIMEOUT_SECONDS` (1800 s), and that only the owner grants
    `--allow-pending-review`, now stated for a review someone requested by hand;
    the re-fetch before every merge checkpoint ("A review not yet read").
  - Step 9: "**CI may still be running**" and the `**CI**: pending` paragraph:
    for a workspace pull request there is nothing to wait for or re-check; the
    triage records the CI rollup as information. For a project or package pull
    request, whose merge still waits on its CI, the paragraph and the "do not
    present the checkpoint while CI is still running" bullet stay, and the "If
    CI has since *failed*" paragraph stays for them. Both texts are scoped by
    kind.
  - Step 9a retitled "The cold read". Its opening says the cold read is the one
    independent read after publish and that the loop makes no Copilot request
    (the owner's words above). Item 2 (Copilot's state on GitHub, the `gh pr
    edit <M> --add-reviewer "@copilot"` request, its wait and "not available"
    outcomes) is deleted; item 1 (has the cold read run, `review_progress.sh
    cold-read --pr <M>`) and item 3 (the cold read; neither agent available)
    are kept and renumbered 1 and 2, with "Copilot not available" and "Copilot's
    could-not-review notice" text removed. The two ways to the pre-merge point
    stay. The closing "outside-reviewer line" paragraph drops "Copilot
    requested, reviewed or not available". The `test_package_issue_loop.sh` check
    that step 9a's block for a package issue with no timeline stops (never
    `cold_read=no`) keeps passing: the `where` block stays.
  - Step 10: "so the head those phases correlate on contains the fix and CI checks
    it, step 9" loses "and CI checks it"; the "no CI wait" tail of its
    last paragraph and the "each push starts CI runs" sentence about record
    pushes are reworded in Part 3 (they are true until the trigger changes).
  - Step 11: `--no-wait` is listed as passed only on the owner's answer for a
    project or package merge (and refused for a workspace merge); "no new CI wait"
    in the bookkeeping sentence is limited to project and package merges; the
    `**CI**: pending` precondition paragraph is scoped to project and package
    pull requests.
  - Other lines named in the review (near 499, 661, 792, 940-942, 1035-1038,
    1288-1321) are re-read for the same claims.
- **`.claude/skills/triage-reviews/SKILL.md`**: the "No Copilot review is the
  ordinary case" paragraph says Copilot reviews only when someone asked by hand
  (not "when `run-issue` step 9a asked it"); the **Sources** examples keep "only
  when it was requested and reviewed". The `**CI**` field's values become
  `all-pass | failures-noted | pending | none` (F4): `none` means no check ran
  on the head, and is never written as `all-pass`. The sentence at the end
  ("the caller re-checks CI before the merge checkpoint, and `merge_pr.sh`
  gates the merge on CI either way") is scoped: true for project and package
  pull requests only; for a workspace pull request `pending` and `none` are
  records only, nothing re-checks or gates on them. Its step 3 description of
  the output and `fetch_pr_reviews.sh`'s header/description say `ci_checks` is
  an empty list when no check has run, and that it is not a pass.
  `test_triage_reviews_integration.sh` gets a case for `ci_checks: []`.
  (That an empty list is the ordinary case for a workspace pull request is
  Part 3's sentence.)
- **`.claude/skills/address-findings/SKILL.md`** lines near 194 and 260 and
  **`.agent/scripts/dispatch_phase.sh`** lines near 84, 612 and 624 (the
  handoff text "the host runs the full pass once before the push, and CI checks
  every push"): reworded to "the host runs the full pass before the push and
  again before the merge question when code changed", plus the pinned text in
  the dispatch tests (found with `grep` at implementation). Handoff text that
  names when CI runs is Part 3's.
- **`.claude/skills/audit-project/SKILL.md`** (the Independent review row:
  "(Copilot when asked, else one cross-model reviewer; `run-issue` step 9a)")
  and **`.claude/skills/onboard-project/SKILL.md`** (the line "by the review
  loop once per pull request (`run-issue` step 9a) or by hand") lose the
  loop's Copilot request and keep "by hand". `test_skill_paths.sh`'s audit
  pins (lines about the automatic rule never being turned back on and
  `gh pr edit <N> --add-reviewer "@copilot"` by hand) keep passing.
  `review-code/SKILL.md`'s cold-read paragraph ("when Copilot is not
  available") loses that clause. `docs/design.md` line 305 (by hand) stays.
- **`docs/roadmap.md`** Path 3: "A merge does not wait on CI that the change
  cannot affect (#550)" becomes "A workspace merge does not wait on CI (#550)"
  (a project keeps its own wait, O2); the check cell is unchanged
  (`gh-issue 550 closed`). The paragraph's quoted owner words stay.
- **`docs/design.md`** (Part 2's share): the Merge gate paragraph "The script
  then waits for CI on the reviewed head ..." (about lines 926-930) is rewritten
  from the code: a workspace merge reads only the review check-run, with the
  hold and its limits; a project or package merge still waits for CI on the
  reviewed head. The skill-worktree bullet's "CI is still awaited" is
  rewritten the same way (a skill pull request's repository kind decides).
  The "Independent review: Gemini and Codex before the push, one cold read after
  it" bullet (about lines 838-852) loses the Copilot request and its wait: one
  cold read before every merge, the same GitHub-state and entry check
  (`review_progress.sh cold-read --pr <M>`). The Rules table rows that name
  `CI` as their enforcer or say "and CI run it again" keep their text in this
  part (when CI runs is Part 3's sentence). The design's `merge_pr.sh` line
  citations are refreshed. The changelog row and the ADR index row for
  ADR-0005 (item below) are added in the same change (ADR-0017). OQ-5 (a
  server-side required check) stays open and is reworded only if its text says
  the wait is today's backstop (read at implementation).
- **ADR-0005 and ADR-0004 (O4, the owner's decision, 2026-11-30)**: amended in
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

#### 2.5 The one added command in the host's pass

When the branch's changed files include `tools/repos-manifest/**`, the host's
pass (step 7 and the re-run) also runs `<main checkout>/.venv/bin/pytest
tools/repos-manifest/tests` (the venv has `pytest`; `make setup` installs the
resolver). This is a mechanism choice for his veto: without it the manifest
`pytest` would run nowhere before main once pull-request CI is gone, and the
manifest work is where the Python 3.10 defect was. Not decided here: whether
that suite runs locally at all (its CI job installs colcon for real build
tests; the local venv may lack it and skip or fail them) and how long it takes.
Measured at implementation: run it once on this machine, record the time and
any skip, and if it cannot run locally say so in the text and in the pull
request, so the cost goes back to the owner instead of the pass silently
claiming coverage. The Python 3.10 part stays CI's, after merge.

### Part 3: when CI runs (configuration only; Ask First, approved by O3)

Approach: configuration only, in `.github/workflows/validate.yml`. Lands after
Part 2 is merged **and pulled on every machine**: a machine still on the old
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

| File | Part | Change |
|------|------|--------|
| `.agent/scripts/sitrep_ci_main.sh` | 1 | New: per-workflow verdict of the default branch's runs |
| `.agent/scripts/tests/test_sitrep_ci_main.sh` | 1 | New: stubbed `gh`, each state |
| `.claude/skills/sitrep/SKILL.md`, `.agent/scripts/tests/test_skill_paths.sh` | 1 | Step 6 call and Problems bullet, step 8 format; text pins |
| `.agent/scripts/merge_pr.sh` | 2 | Workspace kind: no CI verdict, hold kept, `--no-wait` refuses; header; project and package unchanged |
| `.agent/scripts/_bookkeeping.sh` | 2 | Header only, if its CI-target sentence changes |
| `.agent/scripts/tests/test_merge_pr_gate.sh`, `test_merge_pr.sh`, `test_merge_pr_skill.sh` | 2 | Verdict cases to project kind, hold cases twinned on workspace, new workspace and `--no-wait` cases, helper changes (2.2) |
| `.agent/scripts/tests/test_package_issue_loop.sh`, `test_triage_reviews_integration.sh`, `test_project_documents.sh` | 2 | Only assertions about the workspace CI wait; one `ci_checks: []` case |
| `.agent/scripts/fetch_pr_reviews.sh` | 2 | Description: empty `ci_checks` is not a pass (code unchanged) |
| `.agent/scripts/dispatch_phase.sh` and its tests | 2, 3 | Handoff sentence about the full pass (2), about when CI runs (3) |
| `.agent/knowledge/host_standing_rules.md` | 2 | Rows and the Step 9a bullet in 2.4 |
| `.agent/knowledge/script_reference.md` | 2 | `merge_pr.sh` entry |
| `.claude/skills/run-issue/SKILL.md` | 2, 3 | Steps 7, 9, 9a, 10, 11 (2.3, 2.4); step 10 tail (3) |
| `.claude/skills/triage-reviews/SKILL.md`, `address-findings/SKILL.md`, `review-code/SKILL.md`, `audit-project/SKILL.md`, `onboard-project/SKILL.md` | 2 | The lines in 2.4 |
| `.agent/scripts/tests/test_skill_paths.sh` | 2 | The step 9 pin on "CI on each push is the check" replaced; new pins: the step 9 re-run paragraph, no `--add-reviewer "@copilot"` request in run-issue |
| `docs/roadmap.md` | 2 | Path 3 line; 3: the deferral |
| `docs/design.md` | 2, 3 | Merge gate, Independent review bullet, changelog, ADR index (2); `CI` definition and Rules rows (3) |
| `docs/decisions/0004-*.md`, `docs/decisions/0005-*.md` | 2, 3 | Amendment with dated note (2); schedule words (3) |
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
| Ask about what matters, and show how much | The wait policy and O1 to O4, Q2 were asked on their own and answered; the cost table above shows what reaches main; mechanism choices (the `--no-wait` refusal, no red-main line in the script, the manifest `pytest` line, the no-code cold-read clause, the sit-rep `skipped` case) are listed for veto |
| Name the rule before bending it | The workflow change, the ADR amendments and each standing-rules edit are named, with his words |
| Enforce what matters, as simply as possible | The wait is replaced by one local re-run using an existing rule and one read-only sit-rep line; no gate on main, no notifier |
| A safeguard has to earn its cost | The pull-request runs nobody waits on are removed; the loop's Copilot request and its 900 s and 1800 s waits go |
| Test what breaks | Stubbed tests for every sit-rep state; the hold twinned on a workspace pull request with CI red, running and absent; `--no-wait` refusal; project path pinned unchanged |
| A change includes its consequences | Every text that says the merge waits on CI or that the loop asks Copilot is listed; Part 1 before 2 before 3; "pull main everywhere" before 3 |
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
  posted on the issue when Part 2 is published): the median wait for a
  docs-only and for a code pull request, separately. Wait for a pull request =
  the duration of the validation run on its merged head. Docs-only = every
  changed file under `docs/`, `.agent/work-plans/`, a `*.md` file or a
  `*digest*.md` knowledge file; the rest are code. The 100-run median 16.6
  minutes (longest 29.4) read now is the upper bound the host actually waited,
  since reviews overlap it.
- **Wait after**: for a workspace pull request, 0 minutes of CI in
  `merge_pr.sh` (the new tests; the first real merge after Part 2 shows no
  "Waiting for CI" line). The host's re-run before the merge question is a
  local cost of about 4 minutes, only when code changed since the last pass,
  reported separately for docs-only (none, they change no code under the
  pass's rule) and code pull requests, so the saving is not overstated.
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
- **The issue's Done-when** gets the design and test updates added when Part 2
  is published (the review's action), and the red-main surfacing is Part 1.

## Open Questions

- Mechanism choices for his veto, not asked: the `--no-wait` refusal for
  workspace pull requests only; no red-main line in `merge_pr.sh`; a merge onto
  a red main is not held; the `pytest tools/repos-manifest/tests` line in the
  host's pass when `tools/repos-manifest/` changed; dropping the manifest
  rule's "no cold read for a no-code pull request" clause; the sit-rep printing
  nothing for a root with no GitHub repository.
- Could not decide here: whether `pytest tools/repos-manifest/tests` runs
  locally at all and how long it takes (2.5); whether the nine failed runs were
  catches the local pass missed (read at implementation). A kind of defect not
  covered by O1 and not by anything else: main moved on after the last pass and
  was not merged into the branch (cost table). A trial merge of the branch with
  current main before the pass would cover it; it is not planned because it
  changes what is tested without being what merges, and is a one-line add if he
  wants it.

## Estimated Scope

Three pull requests, in order. Part 1 small (one script, one test, one skill
edit). Part 2 the largest: the workspace-only change in the merge gate's
neighbour code with its test regrouping (about 150 test lines move or change),
the local re-run and Copilot-request text in run-issue, the standing-rules rows,
the design, and two ADR amendments; its review level is that of a change to the
merge gate. Part 3 configuration plus the text that is true only after it.
