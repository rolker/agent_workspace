---
issue: 724
---

# Issue #724 — Install repos-manifest from PyPI (0.2.0) instead of the git tag

## Issue Review
**Status**: complete
**When**: 2026-12-08 13:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #724

### Scope Assessment

**Well-scoped?** Yes. One PR: pin, Makefile probe and install, two CI steps, one test file, text. The acceptance lines are checkable.
**Right repo?** Yes. Workspace infrastructure (Makefile, CI, `docs/design.md`).
**Serves**: "A safeguard has to earn its cost" (the keep/force probe must stop reinstalling a good copy) - `docs/design.md#rules`
**Design picture?** No change to how the parts fit. The tool is still installed into the shared venv at the pin; only its source changes. `docs/design.md` line 632 needs its "git tag until PyPI" clause reworded. Line 1557 is a dated history row (a record) and stays as written.
**Dependencies**: PyPI holds 0.2.0 (host-checked). rolker/repos-manifest#8 lists this as its last acceptance line.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | Only the design.md line 632 clause changes; the history row at 1557 is left alone. |
| Verify before claiming | Action needed | The probe keeps a copy today only when `direct_url.json` names the git tag. A PyPI index install writes no `direct_url.json`, so the new "keep" rule must be written from what pip really writes for an index install (inspect a real install's dist-info), and tested against a real pip install, not only fabricated metadata. |
| Only what's needed | OK | The editable `REPOS_MANIFEST_SRC` path stays unchanged. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0016 (session roots and user tier) | No | The venv location is unchanged. |
| Others | No | No ADR governs how the tool is installed. |

### Consequences

- `.agent/scripts/tests/test_repos_manifest_install.sh` (544 lines) fakes the git-tag copy; it needs cases for a PyPI copy at the pin (kept), a PyPI copy at another version (forced), and a git-tag copy at the pin (forced, the migration).
- `REPOS_MANIFEST_URL` and the CI comment at validate.yml lines 54-56 ("the check fails when the tag...") go stale.
- Tests that run the install offline now need the network or a pip mirror; check how the test file isolates pip today.

### Recommendations

- Keep the migration test explicit: a git-tag copy (0.1.0 or 0.2.0) is replaced by the PyPI copy, and a second run is a no-op.
- Reword the validate.yml comment ("tag" to "release") with the two install steps, and drop `REPOS_MANIFEST_URL` if nothing else uses it.

### Actions
- [ ] The probe keeps a copy today only when `direct_url.json` names the git tag. A PyPI index install writes no `direct_url.json`, so the new "keep" rule must be written from what pip really writes for an index install (inspect a real install's dist-info), and tested against a real pip install, not only fabricated metadata.
- [ ] Keep the migration test explicit: a git-tag copy (0.1.0 or 0.2.0) is replaced by the PyPI copy, and a second run is a no-op.
- [ ] Reword the validate.yml comment ("tag" to "release") with the two install steps, and drop `REPOS_MANIFEST_URL` if nothing else uses it.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 13:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (issue-actions: the open action is implementation direction inside the issue's scope)
**After**: issue-actions
**Decision**: proceed

The one Action-needed row (derive the probe's keep rule from what pip records for an index install, tested against a real pip install, not fabricated metadata) is carried into the plan as a requirement. No scope change.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-724/plan.md` at `83decd24`

Pin to 0.2.0 and install `repos-manifest==<pin>` from PyPI in the Makefile and both CI jobs. The probe keeps a copy at the pin only when it has no `direct_url.json` (what a real PyPI install records, checked by a real pip install) and forces any copy with one (the git-tag migration). Tests get explicit PyPI/migration cases plus a real-pip section (skipped offline, failing under CI); design.md line 632 reworded.
