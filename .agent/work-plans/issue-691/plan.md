# Plan: Decide from exit codes and structured output, not a tool's message text

## Issue

https://github.com/rolker/agent_workspace/issues/691

## Context

Five scripts decide what to do from the wording of another tool's message
(sites verified at the lines below). One already broke: `evidence.py:180`
looks for "unable to read", and git 2.56 on CI words the partial-clone case
differently, so `test_partial_clone_answers_say_short` has failed on main
since 2026-12-03. The owner: "In general, relying on the exact text like
this is not a good idea." Rule: decide from exit status, structured output,
a direct state check, or (between our own scripts) an exit code or
`key=value` line; keep a tool's text for the message a person reads.

## Approach

Atomic commits in this order; each fix's test fails before the fix.

1. **`evidence.py` `_search` (CI fix, first commit).** Replace the
   `"unable to read" in res.err` test with facts. On a partial clone
   (`r.partial`, already known from the `.promisor` pack): a failed search
   (`rc` not in `(0, no_match_rc)`) or a successful one with anything on
   stderr is "some files could not be read ... may be short" and counts in
   `short_answers`; git's text is shown only as the first-line detail. On a
   repo that is not a partial clone: a failed search stays "the search
   failed"; rc ok with non-empty stderr (git warned) says "may be short"
   with git's first line. The branch order moves so the partial-clone check
   precedes the generic failure line. Tests in
   `.agent/scripts/tests/test_done_not_closed.py`: the existing partial-clone
   test must pass on git 2.53 and 2.56 behaviour; add unit cases with
   `rx.run` returning (a) rc 0 with an invented warning, (b) rc 128 with an
   invented fatal text, for a partial and a non-partial repo, so no wording
   is relied on.
2. **`worktree_remove.sh:602`.** Keep the protection that "exit 0 but
   unreadable" counts as cannot-tell. The fact, the same as site 1: `git
   status` exited 0 but wrote anything on stderr (git warns and exits 0 for
   a folder it cannot open). Cannot-tell is refused like a dirty entry, with
   git's first stderr line shown; no wording is matched. First an
   experiment confirms that an unreadable ignored folder writes nothing to
   stderr (removal stays allowed, as today) and an unreadable untracked one
   does. If stderr proves noisy, fall back to `find -type d \( ! -readable
   -o ! -executable \) -print` filtered through `git check-ignore`, deciding
   from the printed paths, never find's exit code (`git ls-files --others`
   warns and exits 0 as well, so it gives no fact). Tests in the
   worktree_remove tests: a real `chmod 000` untracked folder (refused) and
   a `chmod 000` ignored folder (removal allowed), with `git status` exiting
   0; skipped with a stated reason when running as root. Update the comment
   above the loop (it says "C locale, so the text is git's own English").
3. **`merge_pr.sh:2499`.** Drop the `grep "not mergeable"` trigger. After
   any `gh pr merge` failure, first read `gh pr view --json state`: `MERGED`
   (merged by a race, or `gh` exited non-zero after the server merged) is
   success, with no second merge. Otherwise run the existing
   `_wait_for_mergeable` (a `--json mergeable` poll that re-polls through
   `UNKNOWN`) and retry once: `CONFLICTING` (rc 2) stops with the existing
   conflict error; `MERGEABLE` and a settle timeout (`UNKNOWN`,
   `LOOKUP_FAILED`) retry once. Why any failure: the race the retry exists
   for ends with `MERGEABLE` by the time we read, so a state-only trigger
   would miss it. Cost, stated: a network or auth failure now waits the
   `MERGE_PR_CI_GRACE_SECONDS` grace period before its single retry, then
   fails with its own message. Update the header comment at line 62 and the
   comment at 2481. Tests (fake `gh` supports `UNKNOWN` sequences, line 88):
   first merge fails with wording that does not say "not mergeable", state
   `MERGEABLE`, second succeeds; first fails and state `MERGED` -> success,
   no second merge; first fails and `CONFLICTING` -> conflict error, no
   second merge; persistent failure -> one retry, then "Merge failed".
4. **`_pr_base.sh:102`: message-only, no contract change.** The
   "(unverified)" match only picks which of three `unknown` refusal messages
   is shown; every branch returns 2, so no behaviour hangs on it. Remove the
   `unverified` variable and branch; one refusal message for an `unknown`
   kind covers both causes (origin not asked or not answering, or no such
   name) and says to look at the adapter's NOTE above it, which is already
   passed through on stderr. The adapter's output and ADR-0019 are not
   changed (a third field would need a new ADR superseding part of
   ADR-0019; left as a follow-up if the owner wants it). Update the header
   comment (lines 34 and 41) and `test_package_issue_loop.sh` (817, 910,
   916: they expect the unverified-specific message; the NOTE assertions
   in `test_ros2_colcon.sh:2285` check the adapter's own message and stay).
5. **`sitrep_background.sh:205`.** Replace the `stat` message match with a
   state check that walks up from `$FILE` to the first path that exists
   (`-e` or `-L`). The file is missing when that path is a searchable
   directory (`-d` and `-x`): nothing below it exists, so
   `background=none`; otherwise `background=unknown`. (No "is `$FILE`'s
   parent" condition: a run folder or store not yet made is `none`, as
   `test_sitrep_background.sh`'s two existing cases assert.) Tests: the
   two existing `none` cases keep passing; a `stat` on PATH that answers
   in other words changes nothing (failed before); a `chmod 000` run
   folder -> `unknown`; `chmod 000` on the store's parent -> `unknown`
   (the regression the plain `-e` test would cause); skipped as root.
   Revised after the pre-push review: the walk-up read a name too long
   (ENAMETOOLONG) as missing, so missing is now `lstat` failing with
   ENOENT, read as an errno through `python3` (no message read); any other
   failure is `unknown`, with a test for a name past NAME_MAX.
6. **The rule where reviews read it.** Extend the "Enforce what matters, as
   simply as possible" row of
   `.agent/knowledge/principles_review_guide.md` (Adherence: a check decides
   from exit status, structured output or a direct state check, and between
   our scripts from an exit code or `key=value` line; Watch for: a script
   that branches on the wording of another tool's message). Add a short
   pointer in `.agent/knowledge/github_cli_patterns.md` (prefer
   `--json`; after a failed `gh` call read the state, not the message).
   `AGENTS.md` and `docs/principles.md` are not touched (owner approved
   this home, 2026-12-04).

## Files to Change

| File | Change |
|------|--------|
| `.agent/background_checks/done_not_closed_lib/evidence.py` | `_search` decides from `r.partial`, rc and stderr presence |
| `.agent/scripts/tests/test_done_not_closed.py` | different-wording unit cases |
| `.agent/scripts/worktree_remove.sh` | stderr-presence check; comment |
| worktree_remove test (find with `grep -ln worktree_remove .agent/scripts/tests`) | chmod-000 ignored folder (removal allowed); a git status warning in other words (refused) |
| `.agent/scripts/merge_pr.sh` | `--json state` first, then retry once after any failure; comments |
| merge_pr tests | three cases above |
| `.agent/scripts/_pr_base.sh` | drop the `(unverified)` branch; one `unknown` message; header |
| `test_package_issue_loop.sh` | expect the one message |
| `.agent/scripts/sitrep_background.sh` + its test | state check |
| `.agent/knowledge/principles_review_guide.md`, `github_cli_patterns.md` | the rule, the pointer |

## Prior Art

Git `--porcelain` and `gh --json` are the structured outputs already in use
(`_wait_for_mergeable`, `worktree_remove.sh`'s status). `is_partial()` in
`main.py` is the existing structural fact for partial clones, taken for
site 1. `merge_pr.sh` already polls `mergeable`; taken as is. Rejected: a
mock of the tool's message in tests (the wording is exactly what is
unreliable); an automated check for the rule (ADR-0004/0005: review-time
enforcement is enough for now).

### Sweep (what was covered, repeatable)

Searched `.agent/scripts`, `.agent/background_checks`,
`.agent/project_types`, `.claude/hooks` (excluding `tests/`) for shell
`grep` with message words, `case`/`[[ == *"text"* ]]` with message words, and
`tools/repos-manifest/src`, `.agent/background_checks` and
`.agent/project_types` for Python `"..." in <err>`. Other than the five
sites, hits are: `pr_status.sh:70` (greps review-comment bodies for words;
a heuristic over human text, not a tool's message: keep). Implementation
repeats the sweep before the last commit and records the commands in the PR.

Message-only cases, keep or fix:

| Site | Decision |
|---|---|
| `main.py:163` "dubious ownership" | Keep: a rewording only makes the shown reason vaguer; the structural fix (compare owner uid) is not as cheap |
| `single_project/sync.py` "Already up to date." | Keep: shown text only |
| repos-manifest `update.py` "local refs could not be updated" | Keep: shown text only |

## Serves

Trust, control and information; Easy to use. `docs/design.md#rules`
(checks and safeguards: a safeguard has to earn its cost).

## Design Picture

No change to the design picture; `docs/design.md` is not edited (the adapter's `repo_pin` output is unchanged).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Enforce what matters, as simply as possible | Each fix is a yes/no fact; no new automated check |
| Test what breaks | Failing-first tests, different wording, real unreadable path |
| A change includes its consequences | `_pr_base` header, adapter tests, comments, script_reference in scope |
| Only what's needed | Message-only cases left, with reasons above |
| Put each thing at the level it applies to | Rule in the review guide, not AGENTS.md |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0004/0005 | Watch | Review-time enforcement only |
| ADR-0019 | Triggered, unchanged | `repo_pin` output and its stderr NOTE stay as the ADR states; only `_pr_base.sh`'s message handling changes |
| ADR-0013 | Yes | Plan Authored entry |
| ADR-0017 | No | No design change |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `_pr_base.sh` message branch | its header comment, `test_package_issue_loop.sh` | Yes |
| merge retry trigger | merge_pr header and comments, its tests | Yes |
| review guide row | pointer in github_cli_patterns.md | Yes |

## Open Questions

- Site 2: the experiment must confirm stderr is quiet for an unreadable
  ignored folder; if not, the `find` + `git check-ignore` fallback applies.
- Site 4: a third `unverified` field with a new ADR is a possible follow-up,
  if the owner wants the distinction kept.

## Estimated Scope

Single PR, six atomic commits; the first turns main's CI green.
