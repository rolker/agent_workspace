# Plan: Nightly tests: clone from the public repository, not from the main checkout, and drop the nightly fetch

## Issue

https://github.com/rolker/agent_workspace/issues/700

## Context

Today the runner fetches the workspace's main checkout before the checks (`fetch_main` in
`background_checks.sh`, passed on as `BG_FETCH`), and `test_suite` copies the main checkout
(`--no-hardlinks`, alternates repacked in, origin URL copied with credentials stripped) at the
commit `default_commit` reads from `refs/remotes/origin/*`. On a failed fetch it skips a commit
in `last_pass` or carries a known failure "not re-run". The fetch fails every night on this machine
(the ssh key needs its passphrase). The repository is public, so none of this is needed: the
check can clone `https://github.com/<owner>/<repo>.git` anonymously.

Measured 2026-12-04 into the session scratchpad (anonymous, `GIT_TERMINAL_PROMPT=0`, no helper):
`ls-remote --symref` 0.25 s; full `clone --no-checkout` 0.92 s, 19 MB `.git` (40 MB with the
working tree); blobless 0.42 s, 5.6 MB. A missing or private repository fails at once with
`fatal: could not read Username for 'https://github.com': terminal prompts disabled`.

## Approach

1. **URL** — new `public_url` in `test_suite`: the root repo's configured `remote.origin.url`
   (read-only `git config --get`, no `insteadOf` rewriting) through `extract_gh_slug` (sourced from
   `_issue_helpers.sh`, as `done_not_closed` does); a slug gives `https://github.com/<slug>.git`.
   No slug (no origin, another forge, an ssh alias, a local path): skip, exit 75, reason
   `no public https address known for <name> (origin is not a github.com URL)`. No URL is built
   from a directory name and no `gh` call is made.
2. **Clone first, not ls-remote first** — `gitw clone --quiet --no-checkout --template= -- <url>
   $WORK` (work-home config only, so no user credential helper or `insteadOf`; `GIT_TERMINAL_PROMPT=0`).
   The sha and branch are then read from the clone (`refs/remotes/origin/HEAD`, which a clone sets
   from the remote's HEAD), so one sha keys the log header, finding and `failing` state with no race
   between two network reads. Why not ls-remote first: its only gain is skipping an unchanged commit
   that passed, which needs `last_pass` and a second network read; re-running costs about 6 minutes
   of a night run with nothing else waiting, and it also catches failures that come from this
   machine changing (a tool upgrade) rather than from main. Simpler and more useful, so clone first.
3. **Full clone** — 0.9 s and 19 MB here; a blobless clone would fetch blobs lazily mid-suite over
   the network, a new way to fail. Full means no question of which suite reads history.
4. **Failure reasons** — a failed clone exits 1 with `could not clone <url>: <git's first line>`
   (the runner records the check failed; never "tests failed"; `failing` state untouched, so a known
   failure's first date survives). A private repository lands here; the reason tells the owner to
   switch the check off for that root. No privacy probe (that would bring a token back); #694 may add
   a distinct skip. A clone with no `origin/HEAD`: `the clone of <url> has no default branch`, exit 1.
5. **What goes from `test_suite`** — `default_commit`, `strip_userinfo`, the `BG_FETCH` block
   (skip-if-passed, carry-not-re-run, "as last fetched" note), `last_pass` (no other reader: grep),
   `--no-hardlinks`, the alternates repack, the copy-origin-URL block and the branch `update-ref`s
   (the clone makes them). Kept: `root_repo` (to find the origin), checkout detached at the sha,
   push URL `no-push://disabled` read back, the sandboxed `env -i` run, marks, reaping, cleanup.
   Header and `describe` summary say "its default branch's tip, cloned from its public address".
6. **What goes from the runner** — `fetch_main` and its comment, `FETCH_RESULT`, `FETCH_TIMEOUT`,
   `FETCH_REASON_MAX`, the `BG_FETCH_TIMEOUT` hook, the header's "Fetch:" paragraph, `BG_FETCH` in
   the contract comment, in `check_body` and in the `mark-wrong` call, and the call before the first
   snapshot. `WS_MAIN` stays (other uses).
7. **Test-only URL hook** — `BG_TEST_SUITE_URL` replaces the built URL, named test-only in the
   header beside `BG_TEST_SUITE_CMD`; tests pass `file://<d>/up.git` (`file://`, so git's local
   hard-link shortcut is not taken and the clone goes through the transport as https would).
8. **Tests** (`test_test_suite_check.sh`): fixture's main checkout gets origin
   `https://github.com/o/r.git`, the hook points at `file://$d/up.git`. Remove `test_fetch_failed`,
   `test_alternates_dropped`, `test_credentials_never_reach_the_copy` (replaced) and the last_pass
   asserts; rewrite `test_branch_and_dangling_origin_head` as "upstream HEAD on dev: dev is tested"
   and `test_no_test_command_and_no_origin` as "no github.com origin: skipped with the reason". Add:
   a clone that fails (`file://` to a missing path) is exit 1, reason starts `could not clone`, no
   finding, `failing` unchanged; the copy's origin is the public URL and push is disabled; the main
   checkout's refs, objects and `FETCH_HEAD` are unchanged by a run; the tip tested is upstream's,
   not the main checkout's stale `origin/main`. Run `test_test_suite_check.sh` and
   `test_background_checks.sh` (fetch tests at lines ~431-605 and their list entries removed,
   `BG_FETCH_TIMEOUT` dropped from the `unset`), plus `test_sitrep_background.sh`; not the full pass.
9. **Docs** — knowledge note: the Read-only section's fetch paragraph goes and says checks and the
   runner never fetch; `done_not_closed` reads each repo's default branch as fresh as the main
   checkout's last fetch or pull (a stale ref can miss a recent merge, never invent a finding); the
   `BG_FETCH` contract row goes; the test-suite section's "Fetch" list goes, "The copy" is rewritten
   (public clone, why full, the two failure reasons), the order paragraph drops "with the fetch",
   state drops `last_pass`, the owner's old step 1 (a way for the fetch in unattended) is struck
   with one line saying no login is needed now. `docs/design.md#background-checks`: the fetch bullet
   goes, the `test_suite` bullet says clone from the public address, and a change-log row. #698's
   merged description is not edited.

## Files to Change

| File | Change |
|------|--------|
| `.agent/background_checks/test_suite` | Clone from the public URL; fetch paths, `last_pass`, local-copy guards removed |
| `.agent/scripts/background_checks.sh` | `fetch_main` and `BG_FETCH` removed |
| `.agent/scripts/tests/test_test_suite_check.sh` | Fixture via `BG_TEST_SUITE_URL`; tests as step 8 |
| `.agent/scripts/tests/test_background_checks.sh` | Fetch tests removed |
| `.agent/knowledge/background_checks.md` | As step 9 |
| `docs/design.md` | Background-checks bullets and change-log row |

## Prior Art

`extract_gh_slug` (`_issue_helpers.sh`) is the URL grammar already used by `done_not_closed` and
`sitrep_root.sh`; taken. A forge answer recorded in settings was rejected (a setting to keep for no
gain), and `gh repo view` for privacy was rejected (a token). Anonymous https clone is git's own
standard path for public repositories; nothing new is built beyond the URL line.

## Serves

Trust, control and information (`README.md#workspace-goals`): a nightly check that tests the true
tip with no login; `docs/design.md#background-checks`.

## Design Picture

Yes: `docs/design.md#background-checks` loses the runner-fetch bullet and the `test_suite` bullet
changes (clone from the public address, not a copy of the main checkout), in this PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | Deletes the fetch and the guards that existed for it; adds one URL function and one hook |
| Know whether it works | A failed clone is a failed check with its reason, never "tests failed" or a silent skip; tested |
| Verify before claiming | Docs say `done_not_closed`'s refs are as fresh as the last local fetch |
| Test what breaks | Clone failure, no-github origin, main untouched, push disabled each have a test |
| Look for prior art | `extract_gh_slug` reused; measured clone costs, above |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Design section updated in the same PR |
| ADR-0013 | Yes | Progress entries as usual |
| Others | No | No identity, worktree, CI or Python change |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `BG_FETCH` leaves the contract | Knowledge note row; #694 must not expect it | Yes |
| The runner's fetch goes | #699 (BatchMode wrapper) no longer applies | Yes: PR body says #699 closes on merge |
| `last_pass` goes | An old `last_pass` file in a live state dir is ignored (harmless); note it | Yes |
| Rules file, run-issue/orchestrator/address-findings skills, `dispatch_phase.sh` | Out of scope (#696 edits them in parallel) | Not touched |

## Simpler? Lines removed and added

Estimate from the spans read (the implementation reports the real `git diff --stat`):
`background_checks.sh` about 105 out, 3 in; `test_suite` about 95 out, 35 in; `test_background_checks.sh`
about 180 out; `test_test_suite_check.sh` about 115 out, 75 in; knowledge note about 45 out,
15 in; `design.md` about 12 out, 6 in. About 550 out and 135 in: clearly simpler, with no ssh, no
refspec, no shared objects and no fetch-failed state paths left. One cost, stated: an unchanged
main is re-tested each night (about 6 minutes).

## Open Questions

- Re-testing an unchanged commit nightly (clone first) instead of skipping it (ls-remote first):
  chosen for simplicity and to catch machine-side breakage; the owner may veto.
- Scratch clone left at `/tmp/claude-1000/s/887638162856/scratchpad/clone700` (its removal was
  denied); the implementer or host removes it.

## Estimated Scope

Single PR.
