---
issue: 750
---

# Issue #750 — CI on main is red: two new test suites lack a ROOT_READERS entry

## Implementation
**Status**: complete
**When**: 2026-12-10 13:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-750 at `c958f5cf`

Light-level trial (issue 544): one review, no plan.

**Done:** two `ROOT_READERS` entries in `test_script_tests_hook_scope.sh`, each with a comment saying what it reads, checked against the suite's source:
- `test_inspiration_sources.sh`: `.agent/scripts .agent/project_types .claude/skills .agent/knowledge` (copies scripts and the single_project type into a sandbox; pins text in the inspiration-tracker SKILL.md and private_research.md). It also pins one sentence of `docs/design.md`; the check refuses a prefix the hook's files: regex does not cover, so that read is left out of the entry and named in the comment (a design-only edit reaches the suite through CI only). Precedent: `test_skill_paths.sh`'s comment on docs/.
- `test_records_ref_fallback.sh`: `.agent/scripts .agent/project_types` (its sandbox comes from `rs_make`, which copies both from the real root).

**Suites:** `test_script_tests_hook_scope.sh` 549 passed, 0 failed (2 failed before). `run_script_tests.sh --files <the changed suite>`: all 5 suites passed.

**Not checked:** CI; it runs on `main` after the merge.
