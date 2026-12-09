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
