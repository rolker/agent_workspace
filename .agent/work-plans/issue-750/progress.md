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

## Local Review
**Status**: complete
**When**: 2026-12-10 13:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #751 at `2dfd7d20`
**Depth**: Standard (reason: user override; comments and allowlist values stating what two suites read)
**Must-fix**: 0 | **Suggestions**: 1

### Findings
- [ ] (suggestion) docs/design.md is pinned by test_inspiration_sources.sh (design.md reference check) but left out of ROOT_READERS: correct under the current hook regex, and the comment says so; whether the hook should cover docs/design.md for that suite is a separate follow-up, not this fix (codex and gemini both raised it) — `.agent/scripts/tests/test_script_tests_hook_scope.sh:267-273`

Verified: both entries' prefixes against the suites' source (inspiration: scripts, project_types copied into sandbox, SKILL.md under .claude/skills, private_research.md under .agent/knowledge; ref_fallback: rs_make copies scripts and project_types, no other real reads); scope suite 549 passed, 0 failed. Cross-model: gemini and codex ran, completed, no must-fix.
