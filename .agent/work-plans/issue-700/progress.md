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

## Plan Review
**Status**: complete
**When**: 2026-12-04 16:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #700 — Nightly tests: clone from the public repository, not from the main checkout, and drop the nightly fetch
**Plan**: `.agent/work-plans/issue-700/plan.md` at `7cf516a9`
**Branch**: `feature/issue-700`
**Repository**: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, six files, one component (background checks). |
| Issue alignment | Good | Covers every Issue Review action and Checkpoint direction: slug URL via `extract_gh_slug`, full clone with measured cost, clone-first chosen and argued, `done_not_closed` staleness stated, #698 not edited, #699 closes. Serves: "Trust, control and information (`README.md#workspace-goals`) ... `docs/design.md#background-checks`" — both anchors exist (README line 50, design.md line 1142). |
| File targeting | Good | Files match the grep: `BG_FETCH`/`fetch_main`/`FETCH_*` live only in the runner, `test_suite`, the two test files, the knowledge note and `design.md`. `last_pass` has no reader outside `test_suite` and its tests. None of #696's files are touched. |
| Consequences | Needs work | `failing.json` becomes write-only once the carry path goes (finding 3). |
| Principle alignment | Needs work | Simpler: confirmed against the code (`fetch_main` + header + constants + call sites are about 100 lines; the fetch tests at `test_background_checks.sh` 433-605 about 175; `test_suite` loses `default_commit`, `strip_userinfo`, the alternates/origin blocks and the BG_FETCH block). But one protection the removed code gave is not carried over (finding 1). |
| ADR compliance | Good | ADR-0017 (design section in the same PR) and ADR-0013 addressed; no others triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment — must-fix]** The new network clone runs through `gitw`, which replaces only git's config files; it keeps the runner's real `HOME` and environment. Over https that still lets credentials in: libcurl reads `~/.netrc` (git sets `CURLOPT_NETRC` optional), and `GIT_ASKPASS` / `SSH_ASKPASS` / `core.askPass` via `GIT_CONFIG_PARAMETERS` are consulted before `GIT_TERMINAL_PROMPT=0` applies. The deleted `fetch_main` explicitly ran with `env -u SSH_ASKPASS -u GIT_ASKPASS -u SSH_ASKPASS_REQUIRE`; the old local-path clone needed none of this. Run the clone in the same clean environment as the test command (`env -i PATH=... HOME="$WORK_HOME" GIT_CONFIG_GLOBAL=... GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0`), so "anonymous, no token" is true by construction and a private repo fails the same way on every machine. Add a test: a `~/.netrc` / `GIT_ASKPASS` in the runner's environment does not reach the clone (an askpass stub that writes a marker file is enough).
2. **[File targeting / tests — must-fix]** Step 7 says `BG_TEST_SUITE_URL` "replaces the built URL", and step 5 drops the set-origin block ("the clone makes them"), yet step 8 tests "the copy's origin is the public URL". With the hook set, the clone's origin would be `file://$d/up.git`, so that test cannot pass as planned. Decide: the hook replaces only the clone source and the copy's origin is then set to the built public URL (keeps `remote set-url origin`, then the push-disable read-back), or the test asserts the hook URL. The first keeps the test meaningful.
3. **[Consequences]** `$BG_STATE/failing.json` exists only for the carry-not-re-run path (read at `test_suite` lines 369-375; no other reader in the tree). Once that path goes it is write-only: remove it (and its `rm`, the test assert at `test_test_suite_check.sh:327`, the knowledge-note line ~496), or say why it stays.
4. **[Principle alignment]** The clone is now a network read inside the check with no bound of its own: a stalled connection runs until the runner's check timeout cuts it, and a TERM during `make_copy` is only acted on after the clone returns (`on_stop` signals only `CHILD`). Bound the clone (e.g. `timeout` well inside `BG_DEADLINE - KEEP`) so the outcome is `could not clone <url>: timed out after Ns`, and note how a stop during the clone ends within the runner's 30 s grace.
5. **[Minor]** `extract_gh_slug` also accepts a local path under `/fake_remotes/github.com/<o>/<r>` (test fixtures), so "a local path skips" is not universally true; the "no github.com origin" test should use a plain path, and the docs should not claim every local path skips.

Clone-first is sound: with no `last_pass`, a repeat failure keeps its `first_seen` through `failing`, a pass clears it, one sha keys header, finding and state, and the ~6 min re-run of an unchanged main also catches machine-side breakage. The test run's isolation (`env -i`, work home, `no-push://disabled` read back, mark reaping) is kept.

### Summary

The plan is a real simplification (about 550 lines out, 135 in, checked against the spans) and the clone-first choice holds up. Two must-fix items before implementing: run the network clone in the scrubbed environment so no credential can reach it, and reconcile the test URL hook with the "origin is the public URL" test.

### Recommended Actions

- [ ] Run the clone under `env -i` with the work home as `HOME` (askpass variables and `GIT_CONFIG_PARAMETERS` absent), and test that a runner-side `GIT_ASKPASS`/`.netrc` does not reach it.
- [ ] Make `BG_TEST_SUITE_URL` replace only the clone source; set the copy's origin to the built public URL, then disable and read back the push URL.
- [ ] Remove `failing.json` (now write-only) with its test assert and doc line, or state why it stays.
- [ ] Bound the clone inside the deadline and give a timed-out clone its own `could not clone` reason.
- [ ] Use a plain local path for the "no github.com origin" test; word the docs around the `fake_remotes` case.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two concrete must-fixes, passed to implement as directions)
**After**: plan
**Decision**: proceed

Directions for implement, from the Plan Review:
1. The clone runs under the same env -i and work home as the test run (no real HOME, no .netrc, no GIT_ASKPASS/SSH_ASKPASS, no credential helper, GIT_TERMINAL_PROMPT=0); test that a runner-side askpass program and a .netrc never reach it.
2. BG_TEST_SUITE_URL replaces only where the clone comes from; the copy's origin is then set to the public URL, and the push URL disabled and read back.
3. Remove failing.json if nothing reads it after the not-re-run path goes, or say why it stays.
4. Bound the clone with its own time limit, giving "could not clone <url>: timed out"; a TERM during the clone stops it promptly.
5. The "no github.com origin" test uses a plain local path; the docs say exactly which origins skip (as extract_gh_slug decides).

## Implementation
**Status**: complete
**When**: 2026-12-04 16:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

Commits: `e265777f` runner drops `fetch_main` and `BG_FETCH` (its four fetch tests replaced by one "the runner fetches nothing"); `ec1be735` `test_suite` clones `https://github.com/<slug>.git` (slug from the root repo's configured origin through `extract_gh_slug`; none: skipped with the reason) and its suite; `17a8c6f3` knowledge note and `docs/design.md#background-checks` (bullets and a change-log row).

The five Checkpoint directions:
1. The clone runs in the same `env -i` sandbox as the tests (work home as HOME, no askpass, no `GIT_CONFIG_PARAMETERS`, no `.netrc`, no proxy, `GIT_TERMINAL_PROMPT=0`); `gitw` now uses that sandbox for every git call on the copy. Test `test_no_askpass_or_netrc_reaches_the_clone`: a 127.0.0.1 server that answers 401 records Authorization headers; a control run of plain git with the same `GIT_ASKPASS` and `.netrc` does send credentials, the check sends none and its askpass stub never runs. Mutation check: with `env -i` dropped from the sandbox the test fails (2 failures), restored after.
2. `BG_TEST_SUITE_URL` replaces only the clone source; the copy's origin is then set to the public URL and the push URL to `no-push://disabled`, read back (`test_isolation`, `test_public_url_from_the_origin` for scp, ssh and token-bearing https origins with a user `insteadOf` rule present).
3. `failing.json` removed with `last_pass` (no reader left); the docs say an old file in a state directory is ignored.
4. The clone has its own bound (`CLONE_TIMEOUT=300`, less when `BG_DEADLINE - KEEP` is nearer) and runs as `CHILD` through one `run_child` helper shared with the test command, carrying the run's mark, so a TERM reaches it at once. Test `test_clone_timed_out_and_stopped`: a stalled server gives `could not clone <url>: timed out after 2s`; a TERM during the clone ends the check with 143 within 5 s, nothing marked left, work home removed.
5. `test_no_test_command_and_no_github_origin` uses a plain path, a `file://` URL, gitlab, a look-alike host and an ssh alias, then no origin; the docs name the `fake_remotes` path as the one local form that does give an address.

Also: a failed clone exits 1 with `could not clone <url>: <git's first line>` and leaves `failing` as it was (`test_clone_fails`, also "has no default branch" when upstream's HEAD dangles); upstream's tip is tested, not the main checkout's stale `origin/main`, which stays (`test_upstream_tip_not_the_main_checkout`); the main checkout's files, refs, objects, config and `FETCH_HEAD` are compared before and after (`test_isolation`). A stop during the post-clone checkout now ends the check before the command starts. The `test_sitrep_background.sh` fixture lost its "not re-run" summary and fetch-failed skip reason, now the new skip reason.

Tests run (not the full pass): `test_test_suite_check.sh` 177 passed, 0 failed; `test_background_checks.sh` 273 passed, 0 failed; `test_sitrep_background.sh` 114 passed, 0 failed. shellcheck `--severity=warning` clean on the five changed scripts; pre-commit passed on each commit (SKIP=validate-script-tests).

Simpler: `git diff --stat origin/main...HEAD` excluding the work-plans folder: 7 files, 715 lines removed, 510 added (net 205 fewer). Without the tests: 389 removed, 267 added. The plan's estimate (550 out, 135 in) was low on additions: the new tests (askpass/.netrc with a control, clone timeout and TERM, clone failure, upstream tip, public URL forms) and the clone's bound and stop handling the review asked for. Gone: ssh-command assembly, the refspec, BatchMode placement, the fetch-failed skip and carry paths, `last_pass`, `failing.json`, `strip_userinfo`, `--no-hardlinks`, the alternates repack.

Not done: the plan's scratch clone in the session scratchpad (`clone700`) could not be removed (rm denied); the host can remove it.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-700 at `23fb8912`
**Base**: main
**Depth**: Deep (reason: security-relevant: credential isolation of a network clone; ~1100 lines incl. tests)
**Must-fix**: 2 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Verified: `test_test_suite_check.sh` 177 passed, `test_background_checks.sh` 273 passed, `test_sitrep_background.sh` 114 passed, 0 failed each; shellcheck `--severity=warning` clean on the five changed scripts. Credential isolation of the clone (env -i, work home, no askpass/.netrc/helper/GIT_CONFIG_PARAMETERS), push URL read-back and the env -i test run confirmed by reading `test_suite` and by all reviewers; removed guards (`--no-hardlinks`, alternates, `strip_userinfo`, fetch paths) no longer protect anything. Reviewers: Claude adversarial subagent, Gemini (agy), Codex: all completed.

### Findings
- [x] (must-fix) "no git of the run left" cannot fail: it reads `run.mark` after cleanup deleted it, so it greps for `=none`; read the mark before the TERM (Claude, Gemini, Codex) — `.agent/scripts/tests/test_test_suite_check.sh:398`
- [x] (must-fix) `public_url` reads the origin with plain `git config --get`: the last of several `remote.origin.url` values (git fetches from the first) and a global/system or `GIT_CONFIG_PARAMETERS` value can pick another repository to clone and run; use the repo's local config, first value (Gemini, Codex) — `.agent/background_checks/test_suite:213`
- [x] (suggestion) A clone-failure night hides a known failing main: the runner drops a failed check's findings and the sit-rep shows none for it, so the issue's "a known failure stays shown" holds only on the next good night; name the known failure (sha, first_seen from `failing`) in the clone-failure reason, or state the gap in the note — `.agent/background_checks/test_suite:400`
- [x] (suggestion) `finish_copy`'s checkout runs outside the tracked, bounded child; a TERM is deferred until it returns (Codex) — `.agent/background_checks/test_suite:411`
- [x] (suggestion) A signal during `symbolic-ref`/`rev-parse` reports "has no default branch" instead of ending by the signal; check `STOPPED` first (Gemini) — `.agent/background_checks/test_suite:404`
- [x] (suggestion) The clone reason takes git's first non-blank line, so a leading `warning:` hides the `fatal:` line; prefer the first `fatal:`/`error:` line (Gemini) — `.agent/background_checks/test_suite:307`
- [x] (suggestion) The `insteadOf = https://github.com/` rule matches none of the looped origins (all have userinfo or another scheme), so the test cannot catch rewriting; add `https://github.com/o/r.git` (Gemini) — `.agent/scripts/tests/test_test_suite_check.sh:660`
- [x] (suggestion) Leftover asserts of the old local copy (`linked_objects=0`, main checkout object modes) always pass now; drop them or reword — `.agent/scripts/tests/test_test_suite_check.sh:259`
- [x] (suggestion) `env -i` also drops `https_proxy` and CA-bundle variables: state that a machine needing a proxy fails every night with "could not clone"; `extract_gh_slug` keeps an uppercase `.GIT` suffix, giving a `.GIT.git` URL that fails like a private repo — `.agent/knowledge/background_checks.md:126`, `.agent/scripts/_issue_helpers.sh:63`

## Implementation
**Status**: complete
**When**: 2026-12-04 16:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-700 at `5a0eec2c`
**Addressed**: Local Review (Pre-Push) at `23fb8912` (2026-12-04 16:33 -05:00)
**Commits**: 6164094a, 9324617c, d4a6f4b0, 91bc8264, 4d407fa9, 73677a53, 5a0eec2c

### Actions
- [x] (must-fix) "No git of the run left" could never fail. The test now reads the mark while the clone hangs, first asserts that the clone's processes carry it, and after the TERM asserts that none is left. A new test, `test_marked_finds_a_leftover`, shows the finder catches a process that carries a mark. A mutation (forward KILL in place of the signal, no reap) makes the assert fail with the leftover git pids. — `.agent/scripts/tests/test_test_suite_check.sh:398`
- [x] (must-fix) `public_url` now reads `git config --local --no-includes --get-all remote.origin.url` and takes the first value, with `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`, `GIT_CONFIG`, `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_SYSTEM` cleared. New test `test_origin_from_the_repo_config_first_value`: a second local value, a global value and env-injected values (PARAMETERS and COUNT) are all ignored. The no-origin test also checks that an origin set only globally or by the environment is skipped. Against the old code these tests fail 3 asserts. — `.agent/background_checks/test_suite:213`
- [x] (suggestion; the coordinator's decision) When the clone fails or the clone has no default branch, the reason now ends `; <branch> was failing at <sha> since <date>, last tested <date>`. `failing` now records the branch as a fourth field; an older file without it says "the default branch". Tested with a preset file, with a failure recorded by a run, and with no known failure (nothing added). Docs updated. — `.agent/background_checks/test_suite:400`
- [x] (suggestion) The checkout now runs as a tracked, bounded child that carries the mark (`finish_copy` is no longer in a subshell). `test_signal_before_the_command_starts` now requires the stop within 2 s while the wrapped checkout sleeps 3 s. The old code took 2971 ms and failed it. — `.agent/background_checks/test_suite:411`
- [x] (suggestion) `STOPPED` is checked before reporting "no default branch". New test `test_group_signal_while_reading_the_default_branch` sends TERM to the check's whole group during a slowed `symbolic-ref`. It failed before the fix (exit 1, "no default branch") and passes after (143). — `.agent/background_checks/test_suite:404`
- [x] (suggestion) The clone reason now takes git's first `fatal:` or `error:` line, else its first non-blank line. In `test_copy_failures` the wrapper now prints `warning:` before `fatal:`; that test fails 2 asserts on the old code. — `.agent/background_checks/test_suite:307`
- [x] (suggestion) `https://github.com/o/r.git` added to the public-URL loop, so the user's `insteadOf` rule matches an origin. — `.agent/scripts/tests/test_test_suite_check.sh:660`
- [x] (suggestion) Dropped the `linked_objects` line and its assert, and the main checkout's object-modes assert. The test is now `test_read_only_copy_removed`. — `.agent/scripts/tests/test_test_suite_check.sh:259`
- [x] (suggestion) Knowledge note: `env -i` drops the proxy and CA-bundle variables, so a machine that needs a proxy fails every night with `could not clone`. An origin written `.GIT` gives `r.GIT.git`. `extract_gh_slug` is not changed: its grammar is shared with `done_not_closed` and the sit-rep, and I could not check with the network how GitHub treats an uppercase suffix. — `.agent/knowledge/background_checks.md:126`, `.agent/scripts/_issue_helpers.sh:63`

Suites run (each on its own; the full pass is left to the host): `test_test_suite_check.sh` 196 passed, 0 failed; `test_sitrep_background.sh` 114 passed, 0 failed; `test_script_tests_hook_scope.sh` 470 passed, 0 failed; `test_skill_paths.sh` 293 passed, 0 failed. `test_background_checks.sh` was not re-run, because the runner did not change in this pass (273 passed in the implement pass). shellcheck `--severity=warning` is clean on `test_suite` and its suite.

`git diff --stat origin/main...HEAD` without the work-plans folder: 7 files, 735 lines removed, 675 added. Most of the 165 lines added in this pass are tests.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-700 at `d2c6a67b`
**Base**: main
**Depth**: Deep (reason: security-relevant: credential isolation of a network clone; whole-diff classification kept for the fix round)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 2), not rising — fix and ship rather than another full round

Round-1 findings: all 9 fixed and confirmed in 6164094a..5a0eec2c. The run's mark is read before the TERM and a new `marked` self-test shows the finder can fail. The origin now comes from the repo's own config, first value, with the environment and global config ignored (tested). A clone failure names the known failure. Checkout is a tracked, bounded child. A group signal is no longer "no default branch". The `fatal:` line is preferred over a leading warning. An origin the insteadOf rule matches is in the loop. The old local-copy asserts are gone. Proxy/CA and `.GIT` are documented.

Verified: `test_test_suite_check.sh` 196 passed, `test_background_checks.sh` 273 passed, `test_sitrep_background.sh` 114 passed, 0 failed each; shellcheck `--severity=warning` clean. Reviewers: Gemini (agy) and Codex completed. Simpler: production code net 70 lines fewer (runner +4/-109, `test_suite` +215/-180); docs and tests roughly even. The added check lines (bounded clone and checkout, `public_url`, `known_failure`) each close a gap the removed fetch path left, so they earn their place.

### Findings
- [x] (must-fix) The known-failure notice can be cut out of the sit-rep. The clone error is cut at 400 characters before the notice is appended, but `sitrep_background.sh` shows only the first 300 characters of a reason, so a long git error hides the notice. Cut the error so error plus notice fit in 300, and test the rendered length (Codex) — `.agent/background_checks/test_suite:436`
- [x] (suggestion) `BG_TEST_SUITE_URL` (new) and `BG_TEST_SUITE_CMD` are honoured if the runner inherits them, so a stray export would clone and run another repository while the log names the public URL. The fix is one line: the runner unsets both (Codex) — `.agent/scripts/background_checks.sh:1174`
- [x] (suggestion) A checkout that times out reads "git checkout exited 124", not "timed out". A copy failure, or tests cut at the deadline, do not name the known failure; one helper for every exit-1 path would cover all of them (Gemini) — `.agent/background_checks/test_suite:338`
- [x] (suggestion) `run_check` sets `SSH_ASKPASS=/bin/true` after the caller's value, so the askpass test never exercises an `SSH_ASKPASS` leak (git consults it for https too). `GIT_ASKPASS` and `.netrc` are still covered (Gemini) — `.agent/scripts/tests/test_test_suite_check.sh:199`
- [x] (suggestion) `public_url` uses `--get-all | head -n 1` under pipefail. Taking the first line of the captured output in bash avoids any SIGPIPE or multiline-value doubt (Gemini, Codex) — `.agent/background_checks/test_suite:218`
- [x] (suggestion) `run_child` still spawns the clone, checkout or command when a stop came before it, then signals it. It could return at once instead. The wait itself stays bounded by `timeout -k` (Gemini) — `.agent/background_checks/test_suite:270`

## Implementation
**Status**: complete
**When**: 2026-12-04 16:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-700 at `85a54b1c`
**Addressed**: Local Review (Pre-Push) at `d2c6a67b` (round 2)
**Commits**: 8e3d9330 (runner), 85a54b1c (test_suite, its suite and the note; findings 0, 2, 3, 4 and 5 share `test_suite` and its test file, so they are one commit)

### Actions
- [x] (must-fix) The known-failure notice is now kept within the 300-character reason. A new `fail_with` helper cuts the message so that the runner's `exit 1: `, the message and the whole notice fit in 290 characters. New test `test_reason_fits_with_the_known_failure` runs a 1000-character git error on the clone and on the checkout. Each time the line ends with the whole notice and is at most 300 characters with `exit 1: `. Against the previous code this test fails (lines of 475 and 452 characters). — `.agent/background_checks/test_suite:436`
- [x] (suggestion) The runner unsets `BG_TEST_SUITE_CMD` and `BG_TEST_SUITE_URL` at its start. New test `test_runner_drops_test_suite_hooks` exports both and finds them unset in a check; it fails with the unset commented out. — `.agent/scripts/background_checks.sh:1174`
- [x] (suggestion) A checkout past its bound now says `the checkout timed out after <n>s` (test `test_checkout_timed_out`). Every exit-1 path now goes through `fail_with`, so it names the known failure: the clone, no default branch, the copy, no time left and a cut run. `test_deadline_cut_leaves_nothing` and `test_checkout_timed_out` assert the notice. — `.agent/background_checks/test_suite:338`
- [x] (suggestion) `run_check` now keeps the caller's `SSH_ASKPASS`. The askpass test gained a second round with `SSH_ASKPASS` alone and no `.netrc`: in the control, plain git runs it; in the check it never runs, and no request carries credentials. — `.agent/scripts/tests/test_test_suite_check.sh:199`
- [x] (suggestion) `public_url` now captures the `--get-all` output and keeps its first line in bash (`${origin%%$'\n'*}`); `head` and the pipe are gone. It is covered by `test_origin_from_the_repo_config_first_value`. — `.agent/background_checks/test_suite:218`
- [x] (suggestion) `run_child` now returns at once (RC=1, no child started) when a stop came first. There is no test: no current path reaches it, because each caller already checks `STOPPED` before the next `run_child`. It is a guard against a future path. — `.agent/background_checks/test_suite:270`

Suites run (each on its own; the full pass is left to the host): `test_test_suite_check.sh` 216 passed, 0 failed; `test_background_checks.sh` 275 passed, 0 failed; `test_sitrep_background.sh` 114 passed, 0 failed; `test_script_tests_hook_scope.sh` 470 passed, 0 failed; `test_skill_paths.sh` 293 passed, 0 failed. shellcheck `--severity=warning` is clean on the four changed scripts.

`git diff --stat origin/main...HEAD` without the work-plans folder: 7 files, 734 lines removed, 766 added. The branch now adds 32 lines more than it removes; most of the additions are the tests that the two review rounds asked for.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-700 at `2a0d901e`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: the round-2 findings and the fix diff 8e3d9330, 85a54b1c only. Cross-model: skipped (round-3 convergence check, per handoff).

All six round-2 findings are fixed and confirmed:
- `fail_with` cuts the message to 290 characters minus the notice. Every exit-1 path uses it. The runner records "exit 1: " plus the stderr tail, so the line fits in the sit-rep's 300 characters with the notice whole. Tested for clone and checkout with a 1000-character git error.
- The runner unsets `BG_TEST_SUITE_CMD` and `BG_TEST_SUITE_URL` (tested).
- The checkout says "timed out", and the deadline cut names the known failure (both tested).
- `run_check` now passes the caller's `SSH_ASKPASS`, with a control.
- `public_url` takes the first line in bash, with no pipe.
- `run_child` starts nothing after a stop; every caller checks `STOPPED` first.

Verified: `test_test_suite_check.sh` 216 passed, `test_background_checks.sh` 275 passed, `test_sitrep_background.sh` 114 passed, 0 failed each; shellcheck `--severity=warning` clean. Production code against main: `test_suite` +234/-182 and the runner +7/-109, so 50 lines fewer. The net growth is in the tests (+74) and docs (+8).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 findings)
**After**: publish
**Decision**: publish

No full local pass (owner's decision, 2026-12-04). The branch merges cleanly with main; it conflicts with #696's branch (PR 702) in docs/design.md's change log, expected and resolved by keeping both rows in whichever merges second.

## Local Review
**Status**: complete
**When**: 2026-12-04 16:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #703 at `2605b521`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 5

### Findings
- [ ] (suggestion) A local origin path shaped like the test fixtures' (.../fake_remotes/github.com/<owner>/<repo>) on a real checkout is taken as that public repo and cloned and run; consider accepting it only under the test hook (Codex rated must-fix; downgraded: documented exception, needs a contrived real origin) — `.agent/background_checks/test_suite:223`
- [ ] (suggestion) The first origin value is cut at its first newline; a value with an embedded newline (quoted "\n" in config) yields its first line as the URL; read with `--null` and validate the whole value (Codex rated must-fix; downgraded: needs a malformed config the owner wrote) — `.agent/background_checks/test_suite:222`
- [ ] (suggestion) known_failure cuts the whole note at 200 characters, so a very long branch name pushes out the sha and dates; shorten the branch name alone — `.agent/background_checks/test_suite:371`
- [ ] (suggestion) The anonymous-clone test's control clones inherit the caller's proxy, XDG_CONFIG_HOME and system git config, which can make the control pass or fail for the wrong reason; give them an explicit environment — `.agent/scripts/tests/test_test_suite_check.sh:452`
- [ ] (suggestion) Plan step 4 says a private repository's failure reason tells the owner to switch the check off for that root; the reason carries only git's line (the hint is in the knowledge note only); add it for an auth failure — `.agent/background_checks/test_suite:327`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 16:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #703 at `5e3e09b`
**Sources**: 2 (Local Review @ `2605b52` (covers 5e3e09b via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot requested; workspace CI runs only on pushes to main, so no checks ran on this head). The five open suggestions of the Local Review (cold read by Codex, approved, 0 must-fix) were checked against the code at this head; all five still apply and none is a false positive. None is must-fix.

### Findings
- [x] (suggestion, Local Review @ `2605b52`) A local origin path shaped like the test fixtures' (.../fake_remotes/github.com/<owner>/<repo>) on a real checkout is taken as that public repo; accept it only under the test hook (extract_gh_slug in _issue_helpers.sh:56 matches any absolute path with that shape) — `.agent/background_checks/test_suite:223` (deferred: issue #704, at the owner's merge answer)
- [x] (suggestion, Local Review @ `2605b52`) The first origin value is cut at its first newline, so a value with an embedded newline yields its first line as the URL; read with `--null` and validate the whole value — `.agent/background_checks/test_suite:222` (deferred: issue #704, at the owner's merge answer)
- [x] (suggestion, Local Review @ `2605b52`) known_failure cuts the whole note at 200 characters, so a very long branch name pushes out the sha and dates; shorten the branch name alone — `.agent/background_checks/test_suite:371` (deferred: issue #704, at the owner's merge answer)
- [x] (suggestion, Local Review @ `2605b52`) The anonymous-clone test's control clones inherit the caller's proxy, XDG_CONFIG_HOME and system git config; give them an explicit environment — `.agent/scripts/tests/test_test_suite_check.sh:452` (deferred: issue #704, at the owner's merge answer)
- [x] (suggestion, Local Review @ `2605b52`) Plan step 4 (plan.md:42-43) says a private repository's failure reason tells the owner to switch the check off for that root; the reason carries only git's line; add the hint for an auth failure — `.agent/background_checks/test_suite:327` (deferred: issue #704, at the owner's merge answer)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 17:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner answered "Merge" with 5 suggestions open, deferred to issue #704, opened by the host on that answer. The cold read ran (Codex). No full local pass, by his decision of 2026-12-04.
