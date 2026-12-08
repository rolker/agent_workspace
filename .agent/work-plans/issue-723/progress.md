---
issue: 723
---

# Issue #723 — Design discussion: research and inspiration tracking for the workspace and projects, with a private option

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:38 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #723

### Scope Assessment

**Well-scoped?** Yes. This anchor issue is a design discussion; the change under review is docs only (the `docs/design.md` section "Research and inspiration" with its change-log row, and three Path 4 roadmap lines). The implementation is split into #726 (private-path wording), #728, #729 and #730, each a single-PR size.
**Right repo?** Yes. The workspace repository owns the skills, `docs/design.md` and `docs/roadmap.md`. The project home repository question is in #393, not here.
**Serves**: Light touch on projects and Easy to use (one set of skills for every root) and Trust, control and information (private by the owner's choice) — `docs/design.md#research-and-inspiration`
**Design picture?** Changes `docs/design.md#research-and-inspiration` (new section, Now and Target blocks) — the owner's decisions D1 to D13 are on the issue and the owner approved the text item by item, so recorded as OK; no re-ask.
**Dependencies**: #393 (home repository, D4) for public project records; until it lands a project whose root is not a git repository keeps no public digest, which the Target block says. #728, #729, #730 and #726 implement; #726 and #728 touch `AGENTS.md`, which needs the owner's approval first.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | Section and change-log row are in the same change; the row's line count (1683) matches `wc -l docs/design.md`. |
| Only what's needed | OK | Each Target bullet traces to a decision D1 to D13; new sources are suggested and never added unasked, summaries only on request and at the end of a run. |
| Verify before claiming | Watch | Now-block claims were spot-checked against `.claude/skills/research/SKILL.md` (Scope, Project digest sections exist), `.agent/scripts/sitrep_root.sh` (research digest read), `project_setting.sh` and `.agent/projects.d`. The new section is 67 lines, past the 60-line prompt other long sections note in their change-log rows; this row does not say so. |
| Ask about what matters, and show how much | OK | Two choices (default folder path, private list kept in the private folder) stay marked "Proposed:" in the Target block, so they are not read as owner decisions beyond his approval of the text. |
| Put each thing at the level it applies to | OK | The home repository is left to #393; a root's private folder is named in that root's own setting file. |
| Name the rule before bending it | Watch | The Target changes `AGENTS.md`'s line that the two skills make workspace worktrees only. That is an instruction file (Ask First) and sits in the implementation issues, not in this docs change; keep it out of #725. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0017 (design is the current picture) | Yes | Met: section and change-log row together. |
| 0022 (a part owns its inside) | No | Not a part's design. |
| 0013 (progress timeline) | Yes | This review is persisted as an Issue Review entry. |
| 0011 (project registry) | Touched | Per-project private-folder setting lives in `.agent/projects.d/<name>`; the implementation, #729, should use `project_setting.sh`. |

### Consequences

- The Direction section of `docs/design.md` (row at line 105) describes the roadmap paths; the three new Path 4 lines add checks, but that row's wording on "Paths 1 to 4" tables stays true, so no change is needed.
- When #728 to #730 land, the Now block moves from the Target text in the same change as each, and the "workspace worktrees only" sentences in `AGENTS.md` and the skills change with it, after the owner's approval.
- A public text that draws on a private item (D3) needs the owner's yes; this review names no private source.

### Recommendations

- Add a clause to the change-log row noting the new section is 67 lines, past the 60-line prompt, with the detail in the issues, as earlier rows do; or trim the section.
- Keep the `AGENTS.md` line change out of draft PR #725 and ask the owner in #728 before editing it.
- When #393 lands, revisit the line "until that lands, a project whose root is not a git repository keeps no public digest" and move it to Now or delete it.

### Actions
- [ ] The Target changes `AGENTS.md`'s line that the two skills make workspace worktrees only. That is an instruction file (Ask First) and sits in the implementation issues, not in this docs change; keep it out of #725.
- [ ] Add a clause to the change-log row noting the new section is 67 lines, past the 60-line prompt, with the detail in the issues, as earlier rows do; or trim the section.
- [ ] Keep the `AGENTS.md` line change out of draft PR #725 and ask the owner in #728 before editing it.
- [ ] When #393 lands, revisit the line "until that lands, a project whose root is not a git repository keeps no public digest" and move it to Now or delete it.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the scope of the docs change)
**After**: issue-actions
**Decision**: proceed

The plan describes the docs change already on this branch (PR #725), plus: the change-log row says the section is past the 60-line prompt with the detail in the implementation issues; the design's citation of the home repository points at #726, where that decision now lives, not #393; the AGENTS.md line stays out of this pull request (it is #728's, on the owner's approval). Revisiting the "until that lands" line belongs to #726 and #728.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 15:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-723/plan.md` at `02a45ece`

The plan describes the drafted docs change (design section, change-log row, three Path 4 roadmap lines) plus three follow-ups, applied in the same commit: the row notes the section is 67 lines, past the 60-line prompt, with the detail in the implementation issues; the home repository is cited as #726, not #393; the AGENTS.md line stays out of this pull request (#728, on the owner's approval).

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #723 — Design discussion: research and inspiration tracking for the workspace and projects, with a private option
**Plan**: `.agent/work-plans/issue-723/plan.md` at `02a45ece`
**Branch**: `feature/issue-723` (draft PR #725)

Repository: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Docs only, two files (`docs/design.md`, `docs/roadmap.md`), already on the branch; implementation split into #726, #728, #729, #730 (all open, titles match their roadmap lines). |
| Issue alignment | Good | Serves: "Light touch on projects, Easy to use, and Trust, control and information: `docs/design.md#research-and-inspiration`" (anchor exists, line 1305). Target bullets trace to the issue's decisions (D2 private folder, D3 private in public text, D5 one set of skills, D7 summaries, D11 suggested sources, D12 website summaries, diplomatic wording via #378). D4 home repository is cited as #726, which #726's body confirms was split from #393 and holds the owner's words. All three issue-review actions are addressed (row clause, AGENTS.md kept out, "until that lands" left to #726/#728). |
| File targeting | Good | No AGENTS.md or skill edits on the branch (`git diff main --stat`: the two docs plus plan and progress). |
| Consequences | Good | Change-log row added with 60-line clause, matching the 2026-10-09 and 2026-12-02 precedent rows; row count 1683 = `wc -l docs/design.md`; section is 67 lines (`## Research and inspiration` at 1305 to `## Decision register` at 1372). Direction row (line 105) "Paths 1 to 4, 6 and 7 each have a table" stays true. |
| Principle alignment | Good | Now claims checked: research digests and paths, project session default, non-git root goes to inbox (`.claude/skills/research/SKILL.md` lines 83, 154-193, 241-252); inspiration-tracker registry, fork vs survey, per-repo digests beside the registry, workspace worktree only (`.claude/skills/inspiration-tracker/SKILL.md` lines 22-28, 105-112; `.agent/knowledge/inspiration_*_digest.md`; AGENTS.md Skill Worktree Exception); sit-rep reads the workspace digest (`sitrep_root.sh` line 476). "Proposed:" items inside a Target block follow the design's own rule (design.md line 63). Not a code change, so no test; pre-commit planned. |
| ADR compliance | Good | ADR-0017 (design in the same change) met; ADR-0013 entries persisted; ADR-0022 not triggered. ADR-0011: #729 should set the per-project key through `project_setting.sh` (noted in the issue review, belongs to #729). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment]** — The Now block's third bullet ("Everything both skills write is public in the repository it is committed to; neither has a private place") is the only Now line with no cited file, while design.md lines 57-58 say each Now line is followed by what it was checked against. The claim is true (both skills' digest locations are git-tracked paths in the cited SKILL.md files). Optional: append the two SKILL.md citations, with the owner's yes since he approved the text item by item.
2. **[Issue alignment]** — #723's latest status comment still says "#393 (the records lookup) brings the home repository", while the design now cites #726. Not a docs defect; optional: note the #726 split in the next #723 comment so the issue and the design agree.

### Summary

The plan matches the drafted docs, the issue's decisions and the issue review's actions; the Now-block claims are accurate against the skills and `sitrep_root.sh`, and the row count and 60-line clause are right. Ready; both findings are optional.

### Recommended Actions

- [ ] Optional: add the SKILL.md citations to the Now block's "public, no private place" bullet, on the owner's yes.
- [ ] Optional: mention the #393 to #726 split in the next #723 status comment.
- [ ] Run pre-commit on `docs/design.md` and `docs/roadmap.md` (plan step 5).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: plan review ready, no must-fix)
**After**: plan
**Decision**: proceed

Optional finding 1 (citations on the Now block's third bullet) is taken as a direction for implement: append the two SKILL.md citations as file references only, no change to the approved wording. Optional finding 2 goes in the next #723 comment.

## Implementation
**Status**: complete
**When**: 2026-12-08 14:41 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Branch**: feature/issue-723 at `8f9b7151`

- docs/design.md: appended the research and inspiration-tracker SKILL.md citations to the Now block's third bullet in Research and inspiration; wording otherwise unchanged. Line count stays 1683, so the change-log row (1683) needs no edit.
- pre-commit run --files docs/design.md docs/roadmap.md: all hooks passed or skipped (incl. design anchors, script headers).
- .agent/scripts/check_design_anchors.sh: exit 0.
- No test suites run (no script changed).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-723 at `b37c15db`
**Base**: main
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [ ] (suggestion) Proposed private-folder default `~/.local/share/agent_workspace/private/<root name>/` is "outside every repository" only while `~` is not a git worktree; Path 5 contemplates `~` as a project root. Owner's call whether the design should require the resolved folder (default or configured) to be outside any git worktree. Codex rated must-fix; lead demoted because it questions an owner-approved Proposed decision, not text accuracy — `docs/design.md:1348`
- [ ] (suggestion) The Now block carries two SKILL.md citations beyond the approved text (commit 8f9b7151); confirm the owner is fine with the added citations — `docs/design.md:1325`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: pre-push review approved, no must-fix)
**After**: publish
**Decision**: publish

Host fix before publish (e63fc019): the Now block's third bullet now names research's rule to draft a full report somewhere a project keeps private when its rules call for it, which the reviewer found the bullet contradicted; change-log line count updated to 1685. Suggestion 1 (the proposed default folder is inside a repository if the home folder itself is one) goes to the owner as a design question. Suggestion 2 (the two citations added in 8f9b7151) is listed for his veto.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 14:43 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #725 at `333f67a`
**Sources**: 1 (Local Review (Pre-Push) @ `b37c15d`, carried forward: stale by the e63fc019 Now-bullet fix, which the two findings do not touch; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, owner decision, Local Review (Pre-Push) @ `b37c15d`) The proposed private-folder default `~/.local/share/agent_workspace/private/<root name>/` is outside every repository only while the home folder is not itself a git worktree (Path 5 contemplates the home folder as a project root). Owner to decide whether the design requires the resolved folder, default or configured, to be outside any git worktree. Approved text left unchanged — `docs/design.md`
- [x] (suggestion, owner veto, Local Review (Pre-Push) @ `b37c15d`) The Now block carries two SKILL.md citations added in 8f9b7151 beyond the approved text; keep unless the owner vetoes — `docs/design.md` (deferred: stands as written; owner did not veto)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: address

Owner on finding 1 (the default private folder and repositories): "yes, add that sentence, but don't refuse git repos in case I decide to use a private repo". Drafted from his words in 121c0250: the default is outside the workspace's and every project's repositories; a private folder may be a git repository of its own; the lookup refuses only a folder inside the workspace's or a registered project's repository. Finding 2 (the two SKILL.md citations) stands unless he vetoes. Both findings are addressed.

## Implementation
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**PR**: #725 at `f5a48208`
**Addressed**: Integrated Review at `333f67a` (2026-12-08 14:43 -05:00)
**Commits**: 121c0250

### Actions
- [x] Private-folder default and git repositories: the sentence names the default as outside the workspace's and every project's repository, allows a private folder to be a repository of its own, and has the lookup refuse only a folder inside the workspace's or a project's repository (checked in 121c0250, drafted from the owner's quoted words) — `docs/design.md:1352`
- [x] Two SKILL.md citations on the Now block — `docs/design.md` (deferred: stands as written; owner did not veto)

## Local Review
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #725 at `54afc95c`
**Depth**: Standard (reason: governance doc `docs/design.md`, 347 lines; post-push read focused on the two edits since the approved `b37c15db` (e63fc019, 121c0250) per handoff; no cold read or cross-model pass, as round 1's codex cold read covered the section and these are two sentences in it)
**Must-fix**: 1 | **Suggestions**: 1

### Findings
- [x] (must-fix) Change-log row says "Section is 67 lines"; the Research and inspiration section is now 72 (the two edits added 5 lines); set it to 72 — `docs/design.md:1634`
- [x] (suggestion) Same row still says "proposed default outside every repository"; consider "outside the workspace's and every project's repositories; the private folder may be a repository of its own" so the row matches 121c0250 — `docs/design.md:1634`

## Implementation
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**PR**: #725 at `d033191e`
**Addressed**: Local Review at `54afc95c` (2026-12-08 14:47 -05:00)
**Commits**: d033191e

### Actions
- [x] Change-log row length: "Section is 67 lines" became 72 (Research and inspiration heading at line 1305 to next heading at 1377) — `docs/design.md:1634`
- [x] Row wording now "outside the workspace's and every project's repositories; the private folder may be a repository of its own" — `docs/design.md:1634`

Checks: check_design_anchors.sh passed; pre-commit run --files docs/design.md passed; wc -l docs/design.md is 1688, equal to the row's count.

## Local Review
**Status**: complete
**When**: 2026-12-08 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #725 at `df1ee73e`
**Depth**: Standard (reason: governance doc `docs/design.md`, whole-diff tier; fix-round re-review of d033191e, a one-row change to the change-log table, checked directly against the file; no cold read or cross-model pass is needed for one table row)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

Verified: since cc1e2a2c only `docs/design.md` (one row, line 1634) and progress.md changed. Research and inspiration heading at line 1305, next heading at 1377: 72 lines, as the row says. `wc -l docs/design.md` is 1688, equal to the row's count. Row wording matches the section's lines 1351-1352 (outside the workspace's and every project's repositories; may be a repository of its own). Both prior findings resolved. check_design_anchors.sh passed.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 14:49 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #725 at `7ed5a590`
**Sources**: 2 (Local Review @ `7ed5a590`, CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. The PR-mode local review at the head approved with none; the stale pre-push entry at b37c15d (touches docs/design.md) was re-read as an earlier round whose findings are checked off. No PR reviews, inline comments or conversation comments exist; no check-runs ran on the head (ci_wait=never).

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner answered "Merge" at the merge checkpoint for PR #725.
