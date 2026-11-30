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

So the issue's options B (path filters decide the wait) and C (as today) are
not planned. The issue review's goal-level questions G1 and G2 are answered:
G1 = never; G2 = a red main is told by the sit-rep line only (no notifier).

Current state, read from the files at main `f94199a3`:

- `.github/workflows/validate.yml` has four jobs (Lint, adapter contract,
  repos-manifest tests on Python 3.10 and 3.14, documentation presence). It
  triggers on `push` to `main`, `feature/**`, `fix/**` and on `pull_request`
  to `main`, so a feature-branch push with an open pull request starts two
  full runs. It has no `concurrency` block and no `schedule`.
- `merge_pr.sh` waits for CI on the reviewed head (Step 2 "Decide the CI
  target", then the wait loop from the `if [[ "$NO_WAIT" == false ]]` block,
  about lines 1676-2210). `--no-wait` skips only the CI poll, and also opts
  in to merging under a review check-run still in progress. The same loop
  also holds the merge while a review check-run (named by
  `MERGE_PR_CI_EXCLUDE_CHECK_RUN`) is running or unreadable
  (`--allow-pending-review` opts out). That hold is not CI, but it is
  implemented inside the CI poll (`_ci_poll_state`, `_ci_review_sha`,
  `_ci_review_read`). The `main` ruleset is only `require_pr`, with no
  required status check, so the wait is in the script alone.
- Last 100 workflow runs (`gh run list`, read 2026-11-30): median 16.6
  minutes from start to finish, longest 29.4. Runs by trigger: 51 push
  success, 38 pull_request success. Failures: 9 runs, all on branches
  (issue 585, 605 and 569 feature branches; the `dynamic` event is not this
  workflow's trigger list and is read as the hosting service's own run), none
  on main.
- The sit-rep's Problems step (`.claude/skills/sitrep/SKILL.md` step 6, print
  in step 8) reads only local facts from the default branch; it has no CI
  fact. Its checks that run `gh` are the Direction rows' `gh-issue` checks
  in `sitrep_checks.sh`.

## Approach

Three pull requests, in this order. The order is the point: the red-main read
is on main before the wait goes (PR 1), and the workflow's triggers change
only after nothing waits on a pull-request run (PR 3). If PR 3 came first or
with PR 2, the old `merge_pr.sh` would wait for a check that never registers.

### PR 1: a red main shows in the sit-rep (new code, small)

Approach: new code. A small read-only script, reusing the repository lookup
and the `gh` conventions the sit-rep already follows.

1. **`.agent/scripts/sitrep_ci_main.sh`** — read-only. Finds the root's
   repository the way `issue_repo.sh` does (so no repository, no `gh` or an
   unreadable answer print `ci_main=unknown (<why>)`, never a guess), then
   `gh run list --branch <default branch> --limit 20 --json
   conclusion,status,event,headSha,createdAt,url,workflowName`. Skips runs
   with conclusion `cancelled` or `skipped` (a cancelled run from a newer push
   is not a verdict). Prints one of `ci_main=green`, `red`, `running`,
   `none` (no run, or the root has no workflow), with the newest run's date,
   short SHA, event (push or schedule) and URL, and, when red, whether the
   red commit is still the head of the default branch and how many runs in a
   row are red. Project-agnostic: it names no project.
2. **`.claude/skills/sitrep/SKILL.md`** — step 6 block calls it after the
   anchor check; Problems gets a "Main's CI" bullet: red is a problem line
   ("CI on main is red since <date>: <check names>, <run URL>"); green,
   running and none print nothing; unknown prints one line. Step 8's Problems
   list gets the bullet's format. The sit-rep only reads: no new gate, no
   notifier (G2).
3. **Tests** — `.agent/scripts/tests/test_sitrep_ci_main.sh` with a stubbed
   `gh` for each state (green, red, red then cancelled, running, none, `gh`
   failing, no repository, a non-GitHub origin), added to the suites the
   script-tests runner picks up; and the SKILL.md text checks in
   `test_sitrep_checks.sh` only if that file already checks the Problems
   list wording (verify at implementation).

This works today, before any change to the wait: main's push runs already
exist.

### PR 2: a merge never waits on CI (changed code plus the texts that state it)

Approach: changed code in `merge_pr.sh`, and rewording of text. No new
mechanism.

1. **`merge_pr.sh` default.** Remove the CI verdict from the wait: the CI
   target decision (Step 2: `CI_TARGET_SHA`, the bookkeeping exemption and the
   walk-back `_ci_walk_bookkeeping`), the workflow-count lookup
   (`_ci_count_workflows`, `MERGE_PR_CI_WORKFLOW_LEAVE_OUT`), the `success`,
   `failed`, `never-registered`, `no-ci` and CI-timeout results and their
   messages. Nothing about CI is read before a merge.
2. **Keep the review-check-run hold exactly as behaviour.** It is not CI and
   the owner's decision does not touch it (a review in flight still holds the
   merge unless `--allow-pending-review`; an unreadable review state still
   refuses at the grace deadline). The code is what changes: the loop that
   read CI and the review check-run together becomes a loop that reads only
   the review check-run on the review SHA (the existing walk back over this
   run's own commits, `_ci_review_sha`, stays). Behaviour to preserve is
   already pinned by the `test_merge_pr_gate.sh` cases on the pending review,
   its carry-over after a failed read, and review-unreadable; those cases keep
   passing without edits to their expectations, which is the check that the
   hold was not changed. Note Copilot's automatic review is off today (owner,
   2026-11-23), so in practice the hold rarely fires; it stays because a
   requested review is still waited for.
3. **`--no-wait`.** Removed, with a clear refusal: passing it exits non-zero
   with "there is no CI wait to skip; to merge under a review still in
   progress pass --allow-pending-review". Reasoning: it used to mean two
   things (skip the CI poll, and skip the pending-review hold); keeping it
   as a silent no-op would let an old handoff believe it had skipped a review
   hold it had not. A refusal is loud and an agent can handle it (the owner's
   rule that scripts may refuse edge cases). Usage line, header, the
   `--no-wait` hints in error text and `script_reference.md` change with it.
4. **Informational CI line (optional, decide at implementation, no new
   refusal).** Print one line before the merge when the default branch's
   latest CI run is red (reuse PR 1's script), so a host merging onto a red
   main sees it. It never refuses. Not part of the owner's decision, so it is
   listed as a mechanism choice for his veto, not as a requirement.
5. **Tests.** In `test_merge_pr.sh`, `test_merge_pr_gate.sh` and
   `test_merge_pr_skill.sh` (148 lines mention the CI wait, `--no-wait` or the
   CI target): delete the CI wait, CI target, no-CI, workflow-count and
   `--no-wait`-skips-CI cases; add (a) a merge with every check red or still
   running goes ahead (no `gh api` check-run read other than the review one),
   (b) `--no-wait` refuses with the message, (c) the review hold cases
   unchanged. `test_package_issue_loop.sh`, `test_triage_reviews_integration.sh`
   and `test_project_documents.sh` mention the same words; update only what
   they assert about the CI wait. `_bookkeeping.sh` keeps its rule for the
   review gate (the gate and `review_progress.sh sources` use it); only the
   CI-target half of its header and consumers goes.
6. **Texts that state the owner's rules** (smallest edit, from his quoted
   words; each is listed for his veto at the plan checkpoint):
   - `.agent/knowledge/host_standing_rules.md`:
     - the row "A merge happens only when everything is clean, unless the
       owner says a review or CI may be skipped for that merge." loses its CI
       half: "...unless the owner says a review may be skipped for that
       merge.", and gets the 2026-11-30 decision beside the 2026-09-22 words:
       "Let's go with A." (a merge never waits on CI).
     - the row on `merge_pr.sh`'s relaxing flags loses `--no-wait`, and
       "or the CI wait" in its reason.
     - the Hook-rule row's last sentence ("After publish, CI on each push is
       the check, confirmed before the merge checkpoint.") is replaced by
       CI runs after the merge, a red main shows in the sit-rep.
     - the row on "The owner decides every merge ... green CI are not his
       say" keeps its words (CI is still not his say); no edit.
     - the lines near 76-78 ("no new CI wait", "Triage may start before
       CI"): re-read and trim to what is still true.
   - `docs/roadmap.md` Path 3: the line "A merge does not wait on CI that the
     change cannot affect (#550)" becomes "A merge does not wait on CI (#550)"
     with the check unchanged (`gh-issue 550 closed`); the paragraph's quoted
     owner words stay. The line "Defects found after a merge are counted" is
     not touched (see Measurement).
   - `docs/design.md`: the Rules table rows whose Enforced-by is `CI` or whose
     source says "`make lint` and CI run it again" gain the one fact that CI
     runs after a merge, on a schedule (rows "Hooks are not skipped",
     "Design anchors resolve", the part-design row, "`AGENTS.md` stays at most
     200 lines", "Every project type implements every adapter verb"); the
     table's definition of the `CI` value ("the validation workflow fails")
     says when it runs; the Merge gate section's paragraph "The script then
     waits for CI on the reviewed head" (about lines 926-930) is rewritten:
     the script waits for the review check-run only, and for no CI; the
     skill-worktree bullet "CI is still awaited" loses that phrase; OQ-5 (a
     server-side required check) stays an open question, reworded only if its
     text says the wait is today's backstop; the changelog row and the ADR
     index row are added in the same change (ADR-0017). The line citations the
     design carries for `merge_pr.sh` are refreshed.
   - `.claude/skills/run-issue/SKILL.md`: step 9's "CI" bullet and the
     paragraph "After publish, CI on each push is the check ... confirmed
     before the merge checkpoint" (about lines 1063-1070), the paragraph on
     "If CI has since *failed*" (the merge checkpoint is no longer reached
     with a CI question; a red run on the branch is information the host
     states in the dialog, not a block), step 11's `--no-wait` and "no new CI
     wait" text, and the `**CI**: pending` precondition at the end of step 11
     are reworded; lines near 499, 661, 792, 940-942, 1035-1038 and 1288-1321
     are re-read for the same claim.
   - `.claude/skills/triage-reviews/SKILL.md`: the `**CI**` field keeps its
     values (the rollup is still information for a triage); the sentence
     "the caller re-checks CI before the merge checkpoint, and `merge_pr.sh`
     gates the merge on CI either way" (lines 438-442) is replaced: `pending`
     is a record only, nothing re-checks or gates on it.
   - `.agent/scripts/dispatch_phase.sh` and its tests, if `next` routes on CI
     text (verify at implementation; `grep` found no `**CI**` use there, so
     expected none).
   - `.agent/knowledge/script_reference.md`: the `merge_pr.sh` entry.
   - `.agent/knowledge/agent_wait_patterns.md`: its example waits on `gh pr
     checks --watch`; if it is described as part of the merge cycle, say that
     the merge no longer waits (verify; leave it if it is only an example of
     the Monitor pattern).
   - The `merge_pr.sh` header (usage line, steps 2-3, the "No CI configured"
     note from issue 428, the `--no-wait` hints) is rewritten with the code.

### PR 3: when CI runs (configuration only; Ask First, see the section below)

Approach: configuration only, in `.github/workflows/validate.yml`. Lands
after PR 2 is merged, so no pull-request check is waited on. PR 3 also
carries the design edits that describe the triggers (the `CI` definition's
"when it runs" sentence refers to the file), unless PR 2 already says "after a
merge and on a schedule" in words that match.

## Ask First: the exact workflow changes (for the owner's yes or no)

Changing CI configuration is on the AGENTS.md Ask First list. The owner's
"Let's go with A." decides the policy; this is the exact file change asked
for by name. All in `.github/workflows/validate.yml`; no job's steps change,
so what is checked is the same, only when:

1. **Triggers.** Replace
   `push: branches: [main, 'feature/**', 'fix/**']` plus
   `pull_request: branches: [main]` with:
   - `push: branches: [main]` (after a merge),
   - `schedule: - cron: '17 6 * * *'` (daily, 06:17 UTC; off the hour so it
     does not queue with everyone else's top-of-hour runs),
   - `workflow_dispatch:` (the host or owner can run it on any branch by hand,
     for the rare change that is Python-version-sensitive and worth checking
     before a merge; nothing waits on it).
2. **Removed:** the `pull_request` trigger and the `feature/**` and `fix/**`
   push triggers. Why, from the principles: nothing waits on those runs any
   more ("A safeguard has to earn its cost"); a run nobody reads is the "merge
   once CI is green statuses" noise the owner named (2026-11-23); and they
   are the duplicate push-plus-pull-request runs the issue review found. The
   owner said "pull-request CI may go away entirely" in the option text he
   chose. The cost is the one he accepted: the Python 3.10 kind of defect is
   found on main. A defect CI finds on a branch only because someone ran
   `workflow_dispatch` is a bonus, not a gate.
3. **Added:**
   ```yaml
   concurrency:
     group: validate-${{ github.ref }}
     cancel-in-progress: true
   ```
   Two merges in quick succession cancel the older main run; the newer run
   checks a tree that contains the older commit's changes. The sit-rep line
   (PR 1) skips cancelled runs, so a cancel is never read as green or red.
   A scheduled run on the same ref as a push is cancelled by a newer push
   and the push's run stands in for it.
4. **Unchanged:** the four jobs, their steps, the `SKIP` list, the Python
   versions (3.10 and 3.14 stay: the 3.10 catch is the case the owner
   weighed), and the job-level behaviour. A path filter is not added (option
   B is not planned; every run is whole).

Who is told when it fails: the sit-rep Problems line only (G2). The hosting
service also emails the person who last edited the workflow or cron, which is
not the owner by default and is not relied on.

If the owner says no to the schedule or to dropping the pull-request trigger,
PR 3 shrinks to what he allows; PRs 1 and 2 do not depend on it.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/sitrep_ci_main.sh` | New (PR 1): read the default branch's latest CI verdict |
| `.agent/scripts/tests/test_sitrep_ci_main.sh` | New (PR 1): stubbed `gh`, each state |
| `.claude/skills/sitrep/SKILL.md` | PR 1: step 6 call and Problems bullet, step 8 format |
| `.agent/scripts/tests/test_sitrep_checks.sh` | PR 1, only if it pins the Problems wording |
| `.agent/scripts/merge_pr.sh` | PR 2: no CI wait; review hold kept; `--no-wait` refuses; header |
| `.agent/scripts/_bookkeeping.sh` | PR 2: header only (CI-target consumer gone) |
| `.agent/scripts/tests/test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_merge_pr_skill.sh` | PR 2: CI cases out, merge-despite-red/running in, `--no-wait` refusal, hold cases kept |
| `.agent/scripts/tests/test_package_issue_loop.sh`, `test_triage_reviews_integration.sh`, `test_project_documents.sh` | PR 2: only assertions about the CI wait |
| `.agent/knowledge/host_standing_rules.md` | PR 2: rows listed above, for the owner's veto |
| `.agent/knowledge/script_reference.md` | PR 2: `merge_pr.sh` entry |
| `docs/roadmap.md` | PR 2: the Path 3 line; PR 3 or later: check wording stays |
| `docs/design.md` | PR 2 (and PR 3 for the workflow's trigger sentence): Rules rows, Merge gate paragraphs, changelog, ADR index |
| `.claude/skills/run-issue/SKILL.md`, `.claude/skills/triage-reviews/SKILL.md` | PR 2: the CI statements listed above |
| `.github/workflows/validate.yml` | PR 3: the exact changes above |

## Prior Art

Looked at: the existing wait in `merge_pr.sh` and its 148 test lines (reused:
the review-hold behaviour and its tests are kept; the CI verdict half is
deleted); the sit-rep's existing `gh` use (`gh-issue` checks in
`sitrep_checks.sh`) and `issue_repo.sh` for the repository (reused for the new
read); the issue's own six options and the issue review (options 1 and the
duplicate-trigger fix are in PR 3; option 2 path filters, 3 lint-changed-files
and 6 are not planned, A makes them moot); ADR-0005's own "CI first" line and
the design's decision about a server-side required check (OQ-5), which this
plan leaves open. Outside practice: running the full workflow on `push` to the
default branch plus a daily `schedule` is the usual way to keep a slow suite
off the merge path; a required status check would be the opposite and is not
chosen. Nothing new is built beyond the one small read script.

## Serves

Light touch / Easy to use and "A safeguard has to earn its cost" (README
goals); `docs/design.md#rules` and `docs/design.md#merge-gate`. Path 3 of
`docs/roadmap.md` ("less waiting for the same care").

## Design Picture

Yes, it changes. `docs/design.md#rules`: the rows backed by `CI` and the
definition of the `CI` value (CI runs after a merge and daily, not before it).
`docs/design.md#merge-gate`: the paragraph "waits for CI on the reviewed head"
and the skill-worktree bullet. The changelog and ADR-index rows change in the
same pull request (ADR-0017). `OQ-5` is unchanged in substance.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Ask about what matters, and show how much | The wait policy was asked on its own and answered ("Let's go with A."); the workflow change is asked by name (Ask First section); mechanism choices (the sit-rep line, `--no-wait` refusal, concurrency, schedule time) are listed for veto, not asked |
| Name the rule before bending it | Ask First section names the file change; the standing-rules edits are quoted from his words and listed for his veto |
| Enforce what matters, as simply as possible | The replacement for the wait is one read-only sit-rep line, no gate and no notifier |
| A safeguard has to earn its cost | The pull-request runs nobody waits on are removed; the checks themselves stay, run after a merge and daily |
| Test what breaks | The new script and the merge change have stubbed tests for every state; the review hold's existing cases are the proof it was not changed |
| A change includes its consequences | Every text that says the merge waits on CI is listed with its edit; PR 1 lands before PR 2 so "a silent break" cannot ship |
| Know whether it works | Measurement section below |
| Only what's needed | Path filters, lint-changed-files and a notifier are not built |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 (layered enforcement: "CI + branch protection is the enforcement layer", "New rules should be implemented CI-first") | Yes | CI becomes a check after the merge, not a pre-merge layer. Its decision text and ADR-0004's table row ("CI + branch protection ... Enforcement at merge time") then no longer match. Not planned as settled: see Open Questions, Q-ADR |
| ADR-0004 (enforcement hierarchy) | Yes | Same, the table row "Enforcement at merge time" |
| ADR-0011 (adapter contract) | Watch | The adapter job keeps running in full, after a merge and daily; no filter is added, so no adapter change can skip it |
| ADR-0013 (timeline) | Yes | This entry and later entries on the same timeline |
| ADR-0017 (design is the current picture) | Yes | The design edits ship in PR 2 (and the trigger sentence with PR 3) |
| ADR-0022 | No | |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `merge_pr.sh` default | header, `script_reference.md`, three test files, run-issue steps 9-11, triage-reviews, standing rules | Yes (PR 2) |
| `--no-wait` removed | every doc and handoff that names it (grep `--no-wait` at implementation); `dispatch_phase.sh` handoff text if it names it | Yes (PR 2) |
| Workflow triggers | design `CI` definition; a project that copies this workflow is unaffected | Yes (PR 3) |
| Red main is silent otherwise | sit-rep Problems line | Yes (PR 1, first) |
| Roadmap Path 3 line | check cell stays `gh-issue 550 closed`; the issue closes when PR 3 merges | Yes |
| Issue 428 (CI wait with no CI) | closed in effect: its wait is gone | Note on the issue at PR 2 |
| Issue 539 (adapter test case CI skips) | unchanged, still about what the jobs check; independent of when they run | No, follow-up |

## Measurement

- **Wait before** (baseline, read now from `gh run list`, to be posted on the
  issue when PR 2 is published): median 16.6 minutes, longest 29.4, over the
  last 100 runs (2026-11-30). The wait a host actually spent is smaller or
  equal (the host also waits on reviews in parallel) and is not recorded
  anywhere; the run duration is the upper bound.
- **Wait after**: 0 minutes of CI in `merge_pr.sh`, by construction. Check:
  the PR 2 test that merges with a red and a running run, and the first real
  merge after PR 2 (its output shows no "Waiting for CI" line).
- **Catch rate before**: in this window nine runs failed, all on feature
  branches (issues 585, 569, 605); whether each was a defect the local
  pre-commit pass missed (the Python 3.10 kind) or one the pass would have
  caught is not read here and is read at implementation from the run logs and
  the fixing commits, and posted on the issue as "N of M".
- **Catch rate after**: every red `main` or scheduled run is a defect CI
  found after a merge. `gh run list --branch main --status failure` over a
  window gives the count; the fixing pull request's description names the run.
  The sit-rep line is where it is first seen. A look at the count after a few
  weeks is a deferral in the roadmap's Path 3 section, added with PR 3.
- **Where a defect found on main is recorded**: the issue or pull request
  that fixes it names the failing run's URL; the red main is also
  recoverable from `gh run list`. The roadmap's Path 3 line "Defects found
  after a merge are counted" is related and not designed here; this plan only
  makes sure that the run URL and its fix are findable so that line can count
  them.

## Open Questions

- **Q-ADR** (for the plan checkpoint, the owner's): ADR-0005 states "CI + branch
  protection is the enforcement layer" and "New rules should be implemented
  CI-first"; ADR-0004's table says CI is "Enforcement at merge time". Under A
  CI no longer runs before a merge. A new or substantively edited ADR is his
  decision. Options: (a) amend ADR-0005 (status line and one paragraph) and
  ADR-0004's row; (b) a new ADR that supersedes the CI-timing part of
  ADR-0005; (c) leave the ADRs and let the design's Rules rows carry the
  change (the design then names the difference). Recommend (a), a short
  amendment. The plan does not edit either ADR; if he picks one it becomes a
  fourth part of PR 2 (or a separate pull request).
- **Q-WORKFLOW** (Ask First, the section above): yes or no to the three
  workflow changes in PR 3. Recommend yes.
- **Q-FLAG** (a mechanism choice for veto, not asked): `--no-wait` is removed
  with a refusal rather than kept as an alias.
- **Q-REDMAIN** (a mechanism choice for veto): the optional informational
  line in `merge_pr.sh` when main is red never refuses a merge. Not decided
  whether a merge onto a red main should ever be held; the owner's answer was
  "never wait on CI" and this plan does not add a hold.
- Could not decide here: whether the nine failed runs were catches the local
  pass missed (needs the run logs; done at implementation).

## Estimated Scope

Three pull requests, in order. PR 1 small (one script, one test, one skill
edit). PR 2 the largest: the `merge_pr.sh` loop rewrite and about 150 test
lines plus the text edits; its review level is that of a change to the merge
gate's neighbour code. PR 3 configuration only. If PR 2's review finds it too
large, the texts can go in a PR 2b right after it, with the code first and
the sentences that say the merge waits on CI changed within one day; the
default is one pull request so that no text states a rule the code does not
follow.
