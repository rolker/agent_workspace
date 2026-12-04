---
issue: 700
---

# Issue #700 — Nightly tests: clone from the public repository, not from the main checkout, and drop the nightly fetch

## Issue Review
**Status**: complete
**When**: 2026-12-04 16:13 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #700

### Scope Assessment

**Well-scoped?** Yes — one PR: the `test_suite` check changes where it clones from, and the runner's fetch and its fallout are deleted. The plan must restructure one thing the issue does not name: today the commit under test is read from the main checkout's `refs/remotes/origin/*` before the copy is made (`default_commit` then `make_copy`), and the finding key, log header and `failing` state all use that sha. With a clone from the public URL, the sha and default-branch name are known only after the clone (or from a cheap `git ls-remote --symref <url> HEAD` first). The plan picks one.
**Right repo?** Yes — workspace scripts, knowledge note and design section.
**Serves**: "A safeguard has to earn its cost" and Know whether it works — `docs/design.md#background-checks`.
**Design picture?** Changes the background-checks section of `docs/design.md`: the paragraph "To read origin's default branch as it is, the runner fetches the workspace's main checkout once..." goes, and the `test_suite` paragraph changes (clone from the public URL, not a copy of the main checkout). The issue records the owner's decision to change it ("Only if it simplifies things for the better", then "orchestrate both") and names the design update, so this is OK and not re-asked.
**Dependencies**: follows #693 (merged as #698). #699 (BatchMode with a wrapper ssh command) closes as no longer applying: its only caller is the fetch being deleted. #694 (projects) is unaffected but inherits the "private repo" answer below.

### Is the simplification real?

Yes for `test_suite`; one cost lands on `done_not_closed`.

- `BG_FETCH` readers (grep of the tree): only `test_suite` (`cmd_run`, lines about 361-380) and the runner's two call sites (`background_checks.sh` lines about 926 and 1281), plus tests and docs. No other check reads it.
- The "fetch failed" branch in `test_suite` is the only place `last_pass` is read: the skip-an-already-passed-commit path and the carry-the-known-failure-again path both exist only for a failed fetch. With a clone every night tests the real tip, so both go, and the sit-rep shows a known failure simply because the night's run fails again. The plan should check whether the `last_pass` state file has any remaining reader; if not it goes too.
- Removed on the runner side: `fetch_main` (about 60 lines of ssh-command assembly, BatchMode placement, refspec, reason cleaning, timeout and stop handling), `FETCH_RESULT`, the `BG_FETCH_TIMEOUT` test hook and `FETCH_TIMEOUT`/`FETCH_REASON_MAX` if unused elsewhere, the `BG_FETCH` row of the contract, and the fetch tests (`test_background_checks.sh` about lines 455-590, roughly 130 lines) plus the `FETCH` plumbing of `test_test_suite_check.sh`.
- Removed in `make_copy`: `strip_userinfo`, the alternates handling, `--no-hardlinks`, the copy-origin-URL-from-the-repo block (about 40 lines in all), because the origin is the public URL as cloned.
- Added: slug-to-URL (a few lines, reusing an existing helper), the clone, a "could not clone <url>: <first line>" reason, one test-only override of the clone URL so tests clone a local bare repo instead of the network (named test-only in the header, as #693 did for its hook), and a few tests (clone failure is "could not clone", never "tests failed"; no credentials or prompt; main checkout untouched).
- Net: clearly fewer lines and, more to the point, fewer ways to fail: no ssh, no refspec, no hooks of the main checkout, no shared objects. It also tests the true tip instead of "main as last fetched".
- Cost to state honestly: `done_not_closed` reads the repos at their default refs, and `docs/design.md` says the fetch exists to read origin's default branch "as it is". Without it that check sees refs as fresh as the last fetch or pull anyone did in the main checkout. Two mitigating facts to verify in the plan: the fetch has been failing on this machine (the key needs its passphrase), so the check already runs on whatever the main checkout has; and a stale ref makes it miss a recent merge, not invent a finding. The plan should say this in the docs rather than leave "the read-only checks see current origin" implied. The issue's checkbox "if no other check needs it" resolves as: not required, degrades to staleness.
- Independence from `~/agent_workspace` (the owner's question): the copy is already made under the check's state directory, so it is independent of the main checkout's working tree; what it shared was the object store and the origin URL taken from the main checkout, which is what this removes.

### Where the public URL comes from

The tree already has one answer that is not a directory name: `sitrep_root.sh` reads origin with `git ls-remote --get-url origin` (git's own `insteadOf` rewriting, no network) and accepts it as a GitHub repository only when it is a github.com URL in one of the known forms (https, ssh, git, scp-like), yielding `owner/repo`; any other host, local path or ssh alias is "not on GitHub", never a guess (`gh_slug` / `extract_gh_slug`, the same helper `done_not_closed` already uses for `slugs.tsv`). Build `https://github.com/<owner>/<repo>.git` from that slug. This is the "main checkout's remote converted only for a known forge" option and needs no new setting and no `gh` call. A forge-answer-in-settings option would add a setting to maintain for no gain.
- A root with no github.com origin (alias, local path, other forge): the check skips with the reason "no public https address known for <name>" (never a clone of a guessed URL).
- A private repository: an anonymous clone fails fast (`GIT_TERMINAL_PROMPT=0`, no helper). Recommended: it is reported as "could not clone <url>: <git's line>", which tells the owner what to do (switch the check off for that root, which the per-root check switch already allows), instead of calling `gh repo view` to detect privacy, which would bring a token back into the check. If the owner wants a distinct skip for private repos, say so; the plan should name this choice and #694 inherits it.
- Do not clone the HTTP "tip" shallowly without checking: a suite that uses git history (`git describe`, merge-base with `origin/main`, version from tags) breaks on `--depth 1`. The plan should state full or shallow and why (measure the clone's cost; the repo is small).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | OK | Deleting the fetch and its guards removes cost; the check gets more reliable, not less. |
| Only what's needed | OK | The issue deletes before it adds. The plan states removed and added lines, as the issue asks, so "simpler" is counted. |
| Keep one current design | OK | The issue records the owner's decision and names the design update (`docs/design.md` background-checks section). |
| Look for prior art before building | OK | The URL comes from the existing `extract_gh_slug` grammar, not a new parser. |
| Know whether it works | Watch | A failed clone must be the check failing with its reason, never "tests failed" and never a silent skip; the plan's tests cover that (the issue already says so). |
| Put each thing at the level it applies to | OK | Workspace change; projects stay with #694. |
| Verify before claiming | Watch | `done_not_closed` loses the fetch's refresh; the design and knowledge note should say it reads refs as fresh as the last local fetch, not "origin as it is". |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 (design document stays current) | Yes | `docs/design.md` background-checks section updated in the same change; the issue lists it. |
| ADR-0013 (progress timeline) | Yes | Entries as usual. |
| ADR-0009 (no bare pip, `.venv`) | No | No Python dependency added. |
| Others | No | No identity, worktree or CI change. |

### Consequences

- `BG_FETCH` leaves the contract's `run` table: other roots' checks (#694 projects) must not expect it; grep shows no reader besides `test_suite`.
- `.agent/settings.local.example` and the owner's steps in the #698 description: step 1 (unattended fetch) goes. #698 is merged, so the plan says whether the PR text is edited or the step is struck in the knowledge note only.
- `.agent/scripts/tests/test_background_checks.sh` and `test_test_suite_check.sh`: fetch tests removed, clone-failure tests added; `script_reference.md` if it lists the fetch.
- Pre-commit: the script-test hook scope (`test_script_tests_hook_scope.sh`) may list files touched; the plan runs the affected suites, not the full pass (workspace rule for dispatched agents).

### Recommendations

- The plan states removed and added lines (counts from `git diff --stat` at the end), and says plainly if it does not come out simpler. My estimate: roughly 250 lines out, 60 in.
- Decide the order: read the sha and branch after the clone (rename `default_commit` use), or `git ls-remote --symref <url> HEAD` first; keep one sha for the finding key, log header and `failing` state.
- Build the URL from the origin's github.com slug using the existing helper (`extract_gh_slug`), skip with a stated reason when there is none, and report a failed clone (private included) as "could not clone <url>: <reason>".
- State full versus shallow clone with the reason, and keep the sandbox, the disabled push URL and the byte-identical stand-in HOME test.
- Remove `last_pass` if no reader remains, and say in the docs that `done_not_closed` reads refs as fresh as the main checkout's last fetch.
- Close #699 as no longer applying in the PR, with `Closes #700` and a reference to #699 stated in the PR body.

### Actions
- [ ] The plan states removed and added lines (counts from `git diff --stat` at the end), and says plainly if it does not come out simpler. My estimate: roughly 250 lines out, 60 in.
- [ ] Decide the order: read the sha and branch after the clone (rename `default_commit` use), or `git ls-remote --symref <url> HEAD` first; keep one sha for the finding key, log header and `failing` state.
- [ ] Build the URL from the origin's github.com slug using the existing helper (`extract_gh_slug`), skip with a stated reason when there is none, and report a failed clone (private included) as "could not clone <url>: <reason>".
- [ ] State full versus shallow clone with the reason, and keep the sandbox, the disabled push URL and the byte-identical stand-in HOME test.
- [ ] Remove `last_pass` if no reader remains, and say in the docs that `done_not_closed` reads refs as fresh as the main checkout's last fetch.
- [ ] Close #699 as no longer applying in the PR, with `Closes #700` and a reference to #699 stated in the PR body.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (mechanism; listed for the owner's veto)
**After**: issue-actions
**Decision**: proceed

Directions for the plan:
- The public URL comes from extract_gh_slug on origin, as the review proposes; a root without a github.com origin skips with its reason; a private repository is reported as "could not clone <url>: ..." (no token, no privacy probe; #694 may add a distinct skip).
- A full clone, not shallow, unless the plan shows no suite reads history; a blobless clone is acceptable if measured.
- The plan picks between ls-remote first (keeps "already passed, skip") and clone first; it states the choice and why.
- done_not_closed's refs are only as fresh as the main checkout's last fetch: stated plainly in the docs; no fetch is kept for it.
- #698's merged description is not edited; the owner's step 1 is struck in the knowledge note, and the hand-back tells him.
- #699 closes as no longer applying when this merges.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 16:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-700/plan.md` at `7cf516a9`

`test_suite` clones `https://github.com/<slug>.git` (slug from `extract_gh_slug` on the root repo's configured origin; none: skip with the reason) anonymously, full (0.9 s, 19 MB measured), clone first (one sha from the clone; no `last_pass`, no second network read; an unchanged main is re-tested nightly, about 6 minutes); a failed clone, a private repo included, is `could not clone <url>: ...`. The runner's fetch, `BG_FETCH`, the fetch-failed paths and the local-copy guards go; docs say `done_not_closed` reads refs as fresh as the main checkout's last fetch, and strike the owner's old step 1 in the knowledge note. Estimate about 550 lines out, 135 in: simpler.
