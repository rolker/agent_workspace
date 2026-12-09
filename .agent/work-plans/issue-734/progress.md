---
issue: 734
---

# Issue #734 — Drop the Lines column from the design document's Change log; the sit-rep or audit reports its length

## Implementation

**Date**: 2026-12-09
**Agent**: Claude Code Agent (claude-opus-5-5)
**Level**: light-level trial (issue 544): one review, no plan.

**Owner decision (2026-12-09):** option B, drop the Change log entirely, not only its Lines column (the issue's D2). Asked with the evidence: nothing reads the counts; 29 rows since November answer the 60-line prompt, and every one read says the section stays; 77 pull requests touched the file since 2026-11-01 and 25 rows exist only to record a merge of main. Owner: "my instinct was already to drop it, so B". The design length question is left out of this issue (the owner is working on it in project11).

Done:
- `docs/design.md`: the `## Change log` section (rule and 179 rows, 194 lines) removed; the file is 1545 lines. Its one other rule, a change that builds a Target edits the sentence it makes untrue (ADR-0017), moves to the opening paragraphs of `# The design`, which now say the file's own history is git's. The Decision register's rule no longer asks for a change-log row. — `9850d9d4`
- `.claude/skills/audit-workspace/SKILL.md` step 2 and `.agent/knowledge/principles_review_guide.md` (Decision register row): the change-log row clauses removed. `.agent/scripts/tests/test_skill_paths.sh`: the host-pass marker check read design.md only up to `## Change log`; it now reads the whole file (none of the markers occur in it, checked with the same grep). — `b97cd537`

Suites: `run_script_tests.sh --files` on the four changed files ran 76 suites: 75 pass, `test_done_not_closed_unit.sh` fails (8 failures, git 2.43.0 refuses `--end-of-options` after a non-option argument). The same suite fails the same way on `main` at 458ad1d2, unchanged, so it is not this change's.

Not checked or not changed:
- `.agent/knowledge/host_standing_rules.md` line 44 lists "change log" among record kinds that may name a project, and `.claude/skills/design-discussion/SKILL.md` line 199 lists "decision record or change log" among the places any design's history may live; both are general (a project may keep one), left as written.
- `.agent/scripts/tests/test_sitrep_checks.sh` builds a synthetic design file with a `## Change log` heading to test that the register parse stops at the next section; a fixture, left as is.
- Old work plans and progress entries that mention change-log rows are history, not edited.
- No length report was added to the sit-rep or the audit (the issue's D2 part), per option B.

## Local Review
**Status**: complete
**When**: 2026-12-09 14:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #743 at `63efc1e2`
**Depth**: Standard (reason: governance-touching text: design document, a skill, the review guide, one test)

**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) design.md line 53 says `git log -p docs/design.md` is the history, but that omits patches of merge commits (edits made in merges, e.g. c725c334); `git log --full-history --diff-merges=separate -p -- docs/design.md` shows them (codex; checked) — `docs/design.md:53`
- [ ] (suggestion) the removed section's about-60-lines prompt (move detail next to the code) is neither moved nor retired in words; the issue left the length question to the owner, so say so or leave (gemini) — `docs/design.md:1493`

Outside reviewers: gemini ran, complete; codex ran, complete. Claude adversarial pass done inline by the lead, not a fresh subagent. No remaining reference to a design change-log row or `#change-log` found; the moved ADR-0017 rule is faithful; test_skill_paths.sh (298 pass) and test_design_anchors.sh (82 pass) still check what they should.
