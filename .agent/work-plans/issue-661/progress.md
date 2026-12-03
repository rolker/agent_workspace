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
