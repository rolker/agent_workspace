---
issue: 661
---

# Issue #661 — Consolidate agent CLI compatibility guidance

## Local Review
**Status**: complete
**When**: 2026-12-03 15:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #662 at `1d09fa1e`
**Depth**: Standard (governance files, 543 changed lines)
**Must-fix**: 1 | **Suggestions**: 10

No issue review or plan review ran: the scope and approach were settled with the owner in conversation on 2026-12-03, and the work was built before review.

Reviewers: Gemini via agy ran (5 suggestions), Codex ran (3 must-fix, 3 suggestions); both read a diff that includes their own earlier commits. The Claude adversarial specialist did not run in this pass. Static analysis covered the shell test text only.

### Findings
- [x] (must-fix) identity advice dropped the pinned runtime model — `.agent/knowledge/agent_cli_compatibility.md` (fixed in acfc77ca)
- [x] (suggestion) worktree example did not stop on a failed lookup; `<N>` placeholder — same file (fixed in acfc77ca)
- [x] (suggestion) loud failure must keep the workspace-session case — `docs/agent-cli/design.md` (fixed in acfc77ca)
- [x] (suggestion) who reports two disagreeing location files, where the shared lookup lives — same file (recorded as open questions in acfc77ca)
- [x] (suggestion) skills roadmap check went green after one skill — `docs/agent-cli/roadmap.md` (fixed in acfc77ca)
- [x] (suggestion) agy clash check should use the effective catalog — design (fixed in acfc77ca)
- [x] (suggestion) agy sandbox stated as a default guarantee — guide (fixed in acfc77ca)
- [x] (suggestion) checked table missed the tested agy `.agents/skills` result — guide (fixed in acfc77ca)
- [x] (suggestion) "Codex or Gemini" wording — `docs/design.md`, `.agent/knowledge/README.md` (fixed in acfc77ca)
- [x] (suggestion) "25 mentions" — counted lines, now says lines (fixed in acfc77ca)
- [ ] (suggestion, not taken) stale names of retired files in `docs/roadmap.md` backlog row 572, `docs/fork_parity.md` row 30 and `onboard-project` SKILL.md:608 — the first two are records, the third names a project's own files

## Local Review
**Status**: complete
**When**: 2026-12-03 15:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5), adversarial specialist
**Verdict**: approve

**PR**: #662 at `ebd39ee3`
**Depth**: Standard (the Claude adversarial read the first pass did not run)
**Must-fix**: 0 | **Suggestions**: 2

Fresh context, given the pull request only. Checked links after the two retirements, commands against the scripts, the design's counts, sit-rep's reading of Path 7 and the sub-roadmap, and that decided and open items read the same everywhere. It did not verify the Codex and agy test results, which were run in the owner's session on 2026-12-03 and are recorded as observed.

### Findings
- [x] (suggestion) "Codex or Gemini" still in `docs/design.md` (How it works, Review loop and timeline) and `.agent/AGENT_ONBOARDING.md` (fixed in 1f2abbb8)
- [ ] (suggestion, not taken) a pointer from ADR-0016 and ADR-0018 to the cross-CLI design: the owner chose on 2026-12-03 to write the decision record with the implementation, and decision records are his to edit

## Integrated Review
**Status**: complete
**When**: 2026-12-03 15:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #662 at `1a62f9e`
**Sources**: 4 (Local Review @ `1d09fa1e` with Codex and Gemini via agy, Local Review adversarial @ `ebd39ee3`, CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Both review rounds read together at the head. Every must-fix is fixed; the commits after the adversarial read (`1f2abbb8`) change only the wording it asked for, in `docs/design.md` and `.agent/AGENT_ONBOARDING.md`.

### Findings
- [x] (must-fix, Local Review @ `1d09fa1e`, Codex) identity advice dropped the pinned runtime model — fixed in acfc77ca — `.agent/knowledge/agent_cli_compatibility.md`
- [x] (suggestion, Local Review @ `1d09fa1e`) nine docs suggestions — fixed in acfc77ca (listed in that entry)
- [x] (suggestion, Local Review adversarial @ `ebd39ee3`) "Codex or Gemini" wording in three places — fixed in 1f2abbb8 — `docs/design.md`, `.agent/AGENT_ONBOARDING.md`

### False positives
- Stale names of retired files in `docs/roadmap.md` row 572 and `docs/fork_parity.md` row 30: records, left as written. `onboard-project` SKILL.md:608 names a project's own files.
- ADR-0016 and ADR-0018 pointers: not a defect; the owner chose to write the decision record with the implementation (2026-12-03).

## Merge (report-only)
**Status**: complete
**When**: 2026-12-03 15:47 -05:00
**By**: merge_pr.sh (Claude Code Agent)

**PR**: #684 at `c1f907b`
**Mode**: report-only
**Scope**: workspace
**Conditions**: latest Integrated Review entry is at `1a62f9e`, not the PR head `c1f907b` (stale review: touches `.agent/scripts/sitrep_carried.sh`, which is not a merge-time document file)
