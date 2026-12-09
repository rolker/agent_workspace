---
issue: 739
---

# Issue #739 — A light-level skill to continue the light-level trial on workspace issues

## Implementation
**Status**: complete
**When**: 2026-12-09 13:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

Light-level trial (issue 544), workspace piece 1: the skill itself, on the owner's word (2026-12-09). No issue review, plan or plan review.

- New `.claude/skills/run-issue-light/SKILL.md` (workspace scope): implement with tests, one `review-code`, one fix pass, the owner's merge word with `--force-unreviewed`, the trial's counts on issue 544. A trial log in the main checkout's scratchpad keeps start, asked, answered, review and merge times, so owner waits are told from work time.
- `.agent/knowledge/skill_workflows.md`: one row, marked trial.

Suites: `run_script_tests.sh --files` on the two changed files ran 69 suites. 68 passed. `test_done_not_closed_unit.sh` failed: the git 2.43 refusal of `--end-of-options` after `-e` on this machine (issue 731), which this change does not touch.

Not checked: the skill has not been run on an issue yet. Its first use is the trial's next piece.

## Local Review
**Status**: complete
**When**: 2026-12-09 13:26 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Verdict**: changes-requested

**PR**: #740 at `98741497`
**Depth**: Standard (reason: explicit standard keyword; SKILL.md and .agent/knowledge/*.md are override-trigger files)
**Must-fix**: 3 | **Suggestions**: 7

### Findings
- [ ] (must-fix) No step sources the agent identity in the same chain as progress_append.sh, gh_create_pr.sh, git commit and the issue 544 comment (shell state does not persist; scripts exit 2 without AGENT_NAME/EMAIL/MODEL); the review sub-agent prompt also lacks worktree path, identity chain and SKIP=validate-script-tests for its progress commit — `.claude/skills/run-issue-light/SKILL.md:52-74`
- [ ] (must-fix) A failing suite in steps 2 or 5 has no rule: nothing says to hold it, or to name it in the merge question; CI does not run on PRs, so with --force-unreviewed nothing else catches it — `.claude/skills/run-issue-light/SKILL.md:57-62,75-76,86-93`
- [ ] (must-fix) Consequence missing for a new skill: skill count 24 -> 25 in docs/design.md:1196 and the skill list in .agent/AGENT_ONBOARDING.md:65-68 (principles_review_guide.md:73) — `.claude/skills/run-issue-light/SKILL.md:1`
- [ ] (suggestion) The merge question does not bind approval to the PR head SHA; a push while he decides changes what --force-unreviewed merges; re-ask if the head moves — `.claude/skills/run-issue-light/SKILL.md:86-98`
- [ ] (suggestion) Step 4 proceeds when the sub-agent returns; require a completed report, the tier actually used, and a review entry at the PR head before writing review-end (an API-error partial return would otherwise count) — `.claude/skills/run-issue-light/SKILL.md:66-74`
- [ ] (suggestion) The 'review again' / 'move to /run-issue' answers from step 5 have no path in step 6 ("do what he says") for the clock and step 7 counts, and an abandoned or escalated run posts nothing; the append-only log also has no attempt marker on a restart — `.claude/skills/run-issue-light/SKILL.md:42,77-81,99-103`
- [ ] (suggestion) merge_pr.sh removes the worktree and waits for CI; say cd "$MAIN" before the merge, write merged and post the counts from there, and report a refusal instead of retrying with other flags — `.claude/skills/run-issue-light/SKILL.md:95-103`
- [ ] (suggestion) Steps 3 and 7 give no command shape: git push -u origin HEAD, gh_create_pr.sh --title/--body-file (file under .agent/scratchpad), progress_append.sh <N> with entry on stdin and --title; the counts comment template lacks the AGENTS.md signature block, which gh issue comment does not add — `.claude/skills/run-issue-light/SKILL.md:60-65,101-118`
- [ ] (suggestion) Test commands use "<changed files>" without saying how to list them (git diff --name-only main...HEAD) and step 5 should cover files changed in both passes — `.claude/skills/run-issue-light/SKILL.md:59,75`
- [ ] (suggestion) The skill_workflows.md row omits "Claude Code only" though the skill uses the Agent tool, as the run-issue row says — `.agent/knowledge/skill_workflows.md:33`

## Implementation
**Status**: complete
**When**: 2026-12-09 13:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

The one fix pass for the review at 1a6fac5b (3 must-fix). Not reviewed again, per the light level.

- M1: an Identity section, so every command chain that commits or writes to GitHub sources the agent identity; step 4 lists what the review sub-agent's prompt carries (worktree, identity, SKIP for its progress commit, no push, no post, no fix). Commit 9eaf110c.
- M2: a Failing suites section. A failure after the change is fixed before publish, or before the merge question. One that also fails on main, unchanged, is named in the entry and the merge question. Commit 9eaf110c.
- M3: docs/design.md counts 25 skills, with a change-log row; AGENT_ONBOARDING.md lists the skill as a trial. Commit 350e2172.

Suggestions S1 to S7 are not fixed; they go to the owner with the merge question.

Suites: `run_script_tests.sh --files` on the three changed files ran 76 suites. 75 passed. `test_done_not_closed_unit.sh` failed, and fails the same way on main at f9422c0b, unchanged (8 failures; git 2.43, issue 731).
