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
   unreadable" counts as cannot-tell, decided by a direct check instead of
   `grep 'Permission denied'`. Candidate: `find "$_dest" -name .git -prune -o
   -print >/dev/null` exit status (find exits non-zero when it cannot open a
   directory), run only after `git status` succeeds. Verify first, with a
   short experiment, that an unreadable directory that git ignores does not
   newly refuse removal (git status never opens it); if find is too broad,
   scope it to `git ls-files --others --exclude-standard --directory`'s
   directories. Test in the worktree_remove tests: a real `chmod 000`
   untracked folder with work in it, `git status` exiting 0, removal refused
   with the existing message; same under a changed locale (`LC_ALL=de_DE` or
   unset `LC_ALL=C`) to show wording is irrelevant. Skipped with a stated
   reason when running as root (root bypasses permissions). Update the
   comment above the loop (it says "C locale, so the text is git's own
   English").
3. **`merge_pr.sh:2499`.** Drop the `grep "not mergeable"` trigger. After any
   `gh pr merge` failure, run the existing `_wait_for_mergeable` (a
   `--json mergeable` poll that already re-polls through `UNKNOWN`) and
   retry once: `CONFLICTING` (rc 2) stops with the existing conflict error;
   `MERGEABLE` and a settle timeout (`UNKNOWN`, `LOOKUP_FAILED`) retry once.
   Rationale: the race this retry exists for ends with `MERGEABLE` by the
   time we read, so a state-only trigger would miss it; a second attempt at
   a non-transient failure fails again and shows its message, which costs
   one call. Update the header comment at line 62 and the comment at 2481.
   Tests in the merge_pr tests (fake `gh` already supports `UNKNOWN`
   sequences, line 88): first merge fails with a message that does not say
   "not mergeable" (different wording), state `MERGEABLE`, second succeeds
   -> merged; first fails and state `CONFLICTING` -> conflict error, no
   second merge; persistent failure -> one retry, then "Merge failed".
4. **`_pr_base.sh:102` and the `ros2_colcon` adapter.** Contract change:
   `repo_pin` prints `<ref><TAB><kind>` and, when the kind came from local
   refs because origin was not asked or did not answer, a third field
   `unverified` (`<ref><TAB><kind><TAB>unverified`). `_pr_base.sh` parses
   the field and no longer greps stderr; the adapter's NOTE text on stderr
   stays for people. Update the header comment (lines 34 and 41), the
   one-line-with-one-TAB validation, `adapter.sh` (3059, 3066 and the
   place that prints the pair), `test_ros2_colcon.sh:2285` (also assert the
   field), and `test_package_issue_loop.sh` (817, 910, 916; fakes of the
   adapter print the third field instead of relying on the NOTE). Check
   `script_reference.md` and the adapter protocol doc for the `repo_pin`
   line and update them.
5. **`sitrep_background.sh:205`.** Replace the `stat` message match with a
   state check: after the store and `$STORE/$NAME` loop above has shown both
   are searchable directories, a file that is neither `-e` nor `-L` is
   missing; anything else is "cannot be reached". Test: missing file ->
   `background=none`; file under a `chmod 000` run folder ->
   `background=unknown`; run under a non-C locale to show wording is
   irrelevant (skipped as root).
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
| `.agent/scripts/worktree_remove.sh` | direct readability check; comment |
| worktree_remove test (find with `grep -ln worktree_remove .agent/scripts/tests`) | chmod-000 case, locale case |
| `.agent/scripts/merge_pr.sh` | retry after any failure, via `--json` poll; comments |
| merge_pr tests | three cases above |
| `.agent/scripts/_pr_base.sh`, `.agent/project_types/ros2_colcon/adapter.sh` | third `unverified` field; header |
| `test_ros2_colcon.sh`, `test_package_issue_loop.sh` | follow the contract |
| `.agent/scripts/sitrep_background.sh` + its test | state check |
| `.agent/knowledge/principles_review_guide.md`, `github_cli_patterns.md` | the rule, the pointer |
| `.agent/knowledge/script_reference.md`, adapter protocol doc | only if they state the `repo_pin` line |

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

No change to the design picture. `docs/design.md#rules` is not edited; the
`repo_pin` field is an adapter-protocol detail, checked for mention in
`docs/design.md#registry-and-adapters` during implementation and updated
there only if the line is stated.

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
| ADR-0013 | Yes | Plan Authored entry |
| ADR-0017 | No | No design change |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `repo_pin` output | `_pr_base.sh` header, adapter and fakes in tests, script_reference | Yes |
| merge retry trigger | merge_pr header and comments, its tests | Yes |
| review guide row | pointer in github_cli_patterns.md | Yes |

## Open Questions

- Site 2: whether `find` or a git-scoped listing is the readability fact is
  settled by the experiment in step 2 (ignored unreadable folders must not
  newly block removal).
- Site 3: retry once on any failure (chosen) versus only on listed states;
  review-plan may challenge it.

## Estimated Scope

Single PR, six atomic commits; the first turns main's CI green.
