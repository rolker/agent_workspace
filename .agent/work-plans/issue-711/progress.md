---
issue: 711
---

# Issue #711 — Generate the script reference from script headers, with a hook that keeps it current

## Issue Review
**Status**: complete
**When**: 2026-12-07 15:00 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #711

### Scope Assessment

**Well-scoped?** Mostly, with one risk. The generator, the hook and the follow-on edits fit one PR. Moving the detail is the large part: the current file is about 66 KB, and many rows run to several hundred words (the `worktree_create.sh`, `project_setting.sh`, `register_project.sh` rows). Those paragraphs go into about 70 script headers, so that part is a bulk edit of nearly every script. Consider two PRs on one issue (or a sub-issue): generator, convention and hook first, header migration second.
**Right repo?** Yes: workspace scripts, hooks and knowledge file.
**Serves**: "A safeguard has to earn its cost" and Keep one current design / Only what's needed: cuts a hand-kept table that drifts (11 scripts plus `lib/` missing) — `docs/design.md#rules` (the hook is a new row there)
**Design picture?** No change to how the parts fit. `docs/design.md` has no description of the table, only change-log lines that cite it, so nothing needs updating. If the hook is added to the enforcement table (the `hook` rows near design.md#rules), add one row there in the same change.
**Dependencies**: none blocking. #402 (docs drift) is driven in parallel and leaves this file to #711; make sure it does not also edit the table, and close or edit #402's script-table item to point here.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | Watch | The hook must run only when a script header or the generated file is staged (as `agents-md-line-budget` does), not on every commit. Header checks are cheap; keep it that way. |
| Enforcement over documentation (ADR-0004/0005) | OK | Replacing a "remember to add a row" rule with a hook is the intended direction. |
| Only what's needed | Action needed | "One line per script" and "nothing is lost" pull against each other. Decide where the long detail lives: in the header (as the issue says) and the generated line takes only the first summary sentence, or the long text appears in the reference too. State the rule in the convention, or the generated file and the headers will disagree about what a summary is. |
| Keep one current design / verify before claiming | Action needed | The header convention has to cover files that are not `.sh` with a `#!/bin/bash` and a path line: `.py` scripts (`identity_base.py`, `_plan_approach.py`, `pr_start.py`, ...), the extensionless `adapter` and `agent`, `lib/` (`git_helpers.sh`, `workspace.py`, `__init__.py`), and `tests/`. Headers today open in several shapes (`#!/usr/bin/env bash` then prose, `#!/bin/bash` then a path line then prose). Define the rule for each (shebang, path line optional or not, `"""` docstring for Python) and test the generator against all of them before the hook goes in. |
| Don't leave a half-fix | Action needed | The current table has rows that are not one file (`.agent/scripts/agent start-task <N>`) and a **(source)** marker that is prose in the row. The generator needs a reliable way to read "must be sourced": a header tag, or detection from the header's own "Source it" line. Pick one explicit marker and enforce it in the hook, or the marker silently drops. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 / ADR-0005 (enforcement hierarchy, layers) | Yes | The hook is a layer-2 check; CI must run it too (`make lint` runs pre-commit on all files), so it is covered if it is a normal pre-commit hook. |
| ADR-0017 (design document is the current picture) | Weak | Only if the enforcement table in design.md lists hooks one by one; check and add the row. |
| ADR-0013 | No | No progress.md shape change. |

### Consequences

- Update `principles_review_guide.md` line 69 (the consequences-map row) from "script reference table" to "give it a header" (in the issue).
- Update `audit-workspace/SKILL.md` line 75 (drop the table comparison) and its "be specific" example at line 158 that cites `script_reference.md`.
- Update `.agent/knowledge/README.md` line 20: it still says "Add a row when you add a script".
- Update the table's own preamble ("Add a row when you add a script"): it becomes a generated-file banner saying "do not edit, run <generator>".
- `test_skill_paths.sh` lines 937-939 grep the file for the `run_script_tests.sh` row; move that assertion to the script's header (in the issue). Run that suite, since the move changes what it greps.
- `AGENTS.md` line 198 ("every script in `.agent/scripts/`") stays true; no edit needed, and AGENTS.md stays under its 200-line budget.
- Add tests for the generator itself (a header it must read, one it must refuse, the source marker, `lib/` and Python), per the "with tests" standard.
- Parallel PRs: a generated file changes whenever a header does, so two PRs editing different scripts' headers do not conflict, but one edit to the file itself would. Make the output sorted and deterministic and say in the convention that a conflict in the file is resolved by re-running the generator.

### Recommendations

- Split into two PRs (convention, generator and hook, then the header migration) so the review of the generator is not buried under about 70 header edits.
- Write the header convention in one place, linked from the generated file's banner and from the hook's failure message, so a failing commit says what to write.
- Have the hook's failure message print the exact command that regenerates the file.
- Check the generator output against the old table before replacing it: list every script path and every concept the old rows name, so the "nothing is lost" item is a diff, not a read-through.
- Coordinate with #402 so only one issue edits `script_reference.md`.

### Actions
- [ ] "One line per script" and "nothing is lost" pull against each other. Decide where the long detail lives and say so in the convention.
- [ ] The header convention has to cover Python scripts, the extensionless `adapter` and `agent`, `lib/` and `tests/`, not only `.sh` files; test the generator against all of them before the hook goes in.
- [ ] Pick one explicit marker for "must be sourced" and enforce it in the hook.
- [ ] Split into two PRs (convention, generator and hook, then the header migration) so the review of the generator is not buried under about 70 header edits.
- [ ] Write the header convention in one place, linked from the generated file's banner and from the hook's failure message, so a failing commit says what to write.
- [ ] Have the hook's failure message print the exact command that regenerates the file.
- [ ] Check the generator output against the old table before replacing it: list every script path and every concept the old rows name, so the "nothing is lost" item is a diff, not a read-through.
- [ ] Coordinate with #402 so only one issue edits `script_reference.md`.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the actions are mechanism; none changes the scope the owner chose)
**After**: issue-actions
**Decision**: proceed

The actions go to plan-task as directions. On "one line versus nothing lost": the detail lives in each script's header comment, and the generated reference carries one line per script. The host told the owner this on 2026-12-07 ("The long explanations would stay in the script headers, where most of them are already"), and he chose this route. Two pull requests are accepted: the first holds the convention, generator and hook; the second migrates the headers (the first says Part of #711, the last Closes #711). Issue 402 does not touch script_reference.md.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 15:20 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-711/plan.md` at `0e228320`

Two PRs. PR 1: a header convention (`# Summary:` and `# Sourced: yes` tags for shell, first docstring line for Python), a generator with `--write`/`--check`/`--lint`, a scoped `script-header-check` hook with a shrink-only pending list, tests, and the follow-on edits. PR 2: diff the old table against the headers, migrate about 80 headers, switch to the generated file.

## Plan Review
**Status**: complete
**When**: 2026-12-07 10:47 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: ready

**Issue**: #711 — Generate the script reference from script headers, with a hook that keeps it current
**Plan**: `.agent/work-plans/issue-711/plan.md` at `0e228320`
**Branch**: `feature/issue-711`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Two PRs as the issue review and checkpoint asked: PR 1 about 10 files (convention, generator, hook, tests, follow-on edits), PR 2 the header migration and switch. |
| Issue alignment | Needs work | All eight issue-review actions are addressed (detail stays in headers, all file shapes covered, explicit `Sourced: yes`, split, convention in one place, regenerate command in the failure message, old table diffed, #402 kept to the script row). Serves line as written: "Goal 'Only what's needed' / keep one current design, `docs/design.md#rules`". "Only what's needed" is a principle, not a section under `README.md#workspace-goals` (finding 2). `docs/design.md#rules` resolves. |
| File targeting | Good | Cited lines verified: `principles_review_guide.md` 69, `audit-workspace/SKILL.md` 75 and 158, `knowledge/README.md` 20, `test_skill_paths.sh` 937-939, design.md Rules rows 207-210. The text the moved assertion greps is already in `run_script_tests.sh` line 156. New suite is auto-discovered by `run_script_tests.sh` (glob `test_*.sh`). |
| Consequences | Needs work | The deletion-only commit case is not covered (finding 1). Otherwise complete. |
| Principle alignment | Good | Hook scoped by `files:`; one explicit marker each for summary and sourced; shrink-only pending list; tests planned for every header shape; prior art named (`check_agents_md_budget.sh`, `generate_make_skills.sh`, PEP 257) with rejections stated. Design picture: no change beyond one Rules row and a change-log line, stated. |
| ADR compliance | Good | ADR-0004/0005 (layer-2 hook) and ADR-0017 (Rules row and change log in PR 1) addressed; ADR-0013 not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** A commit that only deletes (or renames away) a script never runs `script-header-check`: pre-commit passes no deleted paths, and with `pass_filenames: false` the hook only runs when a matching file is staged. The generated table then keeps a row for a script that no longer exists until some later in-scope commit or the daily `make lint`, and the pending list can keep a stale entry for a deleted file. Fix in PR 1: have `--check` refuse a pending entry naming a missing file, and add a case to the new suite that runs `generate_script_reference.sh --check` on the real tree, so `validate-script-tests` (which does see deleted in-scope paths and then runs every suite) catches it. (Drift checking of the real tree turns on in PR 2, so that case belongs with step 9.)
2. **[Issue alignment]** Serves names a principle as the goal. Name a section of `README.md#workspace-goals`, for example "Quality of the work" (concise documentation; a safeguard has to earn its cost) or "The long view" (no extra baggage), keeping `docs/design.md#rules` as the design section.
3. **[File targeting]** Step 4's `files:` filter says "`.agent/scripts/` non-test files", but the scope includes `tests/run_script_tests.sh` and `tests/suites_for_files.sh`; the regex has to match those two as well, or a header edit there skips the hook. Also include `script_header_pending.txt` in `files:`.
4. **[Scope]** Small accuracy points for the convention: "every executable or sourced file" does not match `pr_start.py` (mode 644, not executable) or `lib/__init__.py`; define scope as every file directly in `.agent/scripts/` and `lib/` except named non-scripts (the pending list itself, `__pycache__`). `lib/git_helpers.sh` does have a `#!/bin/bash` shebang (the plan says it has none). For Python, take the first line of `ast.get_docstring()` (cleaned): `lib/__init__.py`'s docstring opens with a blank line.
5. **[Consequences]** Minor: the plan says CI runs the hook through `make lint`; per `.pre-commit-config.yaml` that runs on main after merge and daily, not on pull requests (issue 550). Word the design.md Rules row the same way as the neighbouring rows ("`make lint` and CI run it again").

### Summary

A sound plan that answers every issue-review action and the host decisions (the `# Summary:` tag, the test-scope boundary). Finding 1 is a real gap in "keeps it current" and should be closed in PR 1/PR 2 as described; the rest are wording and regex details to fold in during implementation. Ready for implementation.

### Recommended Actions

- [ ] Cover deletion-only commits: `--check` refuses pending entries for missing files, and the new suite runs `--check` on the real tree once drift checking is on (PR 2)
- [ ] Change the Serves line to name a `README.md#workspace-goals` section
- [ ] Make the hook's `files:` regex include `tests/run_script_tests.sh`, `tests/suites_for_files.sh` and `script_header_pending.txt`
- [ ] Define scope as files, not "executable or sourced"; fix the `git_helpers.sh` shebang note; use cleaned docstrings for Python summaries
- [ ] Word the design.md Rules row like its neighbours on when CI runs it

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the plan review's verdict is ready; its findings are directions that need no new plan)
**After**: plan
**Decision**: proceed

The plan review's five findings go into the implement handoff as directions:
- The deletion-only gap. In PR 1, --check refuses a pending entry whose file is missing. In PR 2, the suite runs --check on the real tree.
- The Serves line names the README goal "Quality of the work".
- The hook's file filter also matches the two tests/ runners and the pending list.
- Scope wording covers non-executable .py files and lib/__init__.py, and Python summaries take the first line of the cleaned docstring.
- The design.md Rules row says "make lint and CI run it again".

## Implementation
**Status**: complete
**When**: 2026-12-07 10:52 -05:00
**By**: claude-code (claude-opus-5-5)
**Branch**: feature/issue-711 at `80e69210`

Part 1 of the plan (PR 1, `Part of #711`); part 2 (header migration and the switch to the generated file) is a later pass.

- `.agent/knowledge/script_header_convention.md` (new): scope as files (directly in `.agent/scripts/` and `lib/`, executable or not, plus the two `tests/` runners), `# Summary:` (one line, then a bare `#`, a tag or the block's end) and `# Sourced: yes` for shell and extensionless files, the first line of the cleaned docstring for Python, what fails, the regenerate command, the pending list.
- `.agent/scripts/generate_script_reference.sh` (new): `--write` / `--check` / `--lint`, `--root`. `--check` validates headers and the pending list (a listed file that has a header, is missing, is out of scope or is listed twice fails); its drift check turns on when the pending list is gone; `--write` is refused while the list exists. Failures name each file and the convention; drift prints `bash .agent/scripts/generate_script_reference.sh --write`.
- `.agent/scripts/script_header_pending.txt` (new): the 75 shell and extensionless files without a header. Every Python file already has a valid docstring summary, so none is listed.
- `.pre-commit-config.yaml`: `script-header-check` hook; `files:` matches files directly in `.agent/scripts/` and `lib/` (generator and pending list included), `tests/run_script_tests.sh`, `tests/suites_for_files.sh`, `script_reference.md`, the convention and the config.
- `.agent/scripts/tests/test_generate_script_reference.sh` (new, 32 cases). Case (h) runs `--check` on the real tree already in PR 1, so a deletion-only commit leaving a stale pending entry fails through `validate-script-tests` (the plan review placed that case in PR 2; it costs nothing now).
- Follow-on edits: `principles_review_guide.md` script row only; `knowledge/README.md` (reference line, new convention line); `script_reference.md` preamble note; `audit-workspace/SKILL.md` step 3 rewritten as a header audit plus `--check`, and the "Be specific" example replaced with a hypothetical; `docs/design.md` Rules row ("`make lint` and CI run it again") and a 2026-12-07 change-log row (1602 lines).
- Plan: Serves line names README goal "Quality of the work"; scope, `git_helpers.sh` shebang, docstring cleaning, hook `files:` and CI wording folded in.

Suites run:
- `test_generate_script_reference.sh`: `Results: 32 passed, 0 failed`
- `test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- `test_script_tests_hook_scope.sh` (reads `.pre-commit-config.yaml`): `test_script_tests_hook_scope: 480 passed, 0 failed`

Not run here (left to CI on `main`): `test_run_script_tests.sh` and `test_triage_reviews_integration.sh`, which also name `.pre-commit-config.yaml`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 10:58 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-711 at `481fb278`
**Base**: main
**Depth**: Standard (reason: governance-touching files: `.pre-commit-config.yaml`, a skill, `docs/design.md`; about 1000 lines)
**Must-fix**: 4 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) The pending list can grow: a new headerless script added to `script_header_pending.txt` passes `--check` (reproduced), though the script header, the convention, the pending file and the design row say it only shrinks; check entries against the committed list (e.g. `git show HEAD:<pending>`) or reword all four places (adversarial, codex) — `.agent/scripts/generate_script_reference.sh:189`
- [x] (must-fix) audit-workspace step 3 drops the table-versus-scripts comparison and says the hook checks the generated reference, but in part 1 the table is hand-written and its drift is unchecked; keep the comparison until part 2 (codex, gemini) — `.claude/skills/audit-workspace/SKILL.md:73`
- [x] (must-fix) `--root ""` is accepted and falls back to the real checkout, so a caller with an empty variable checks (and after part 2 overwrites) the real reference; refuse an empty value (gemini) — `.agent/scripts/generate_script_reference.sh:52`
- [x] (must-fix) A pending list that exists with no entries (empty or comments only) keeps the drift check off silently; fail and say to delete the file (gemini) — `.agent/scripts/generate_script_reference.sh:284`
- [x] (suggestion) A deletion-only commit runs neither hook (pre-commit passes no deleted paths; `run_script_tests.sh:115` says so), yet plan step 3 and the implementation entry say `validate-script-tests` catches it via case (h); correct the claim and name CI's all-files run as the backstop (codex, gemini, adversarial) — `.agent/work-plans/issue-711/plan.md`
- [x] (suggestion) Scope comes from the filesystem: an untracked `foo.sh.orig` or scratch file in `.agent/scripts/` fails a commit that does not contain it, and a symlink to an outside file is pulled in; intersect with `git ls-files` when the root is a checkout (adversarial) — `.agent/scripts/generate_script_reference.sh:92`
- [x] (suggestion) Python detection matches `python` anywhere on the shebang line (`#!/opt/python-tools/bin/bash` would be parsed as Python); match the interpreter name (codex) — `.agent/scripts/generate_script_reference.sh:111`
- [x] (suggestion) Robustness: `UnicodeDecodeError` reading the reference gives a traceback; `read_pending` does not catch read errors; `--write` opens the file before a failure could leave it truncated (render first or write via `os.replace`) (codex, gemini) — `.agent/scripts/generate_script_reference.sh:289`
- [x] (suggestion) An empty Python docstring is reported as "no header" (so a pending-listed one passes) rather than an empty summary, and the `if not summary` branch after it is unreachable (gemini) — `.agent/scripts/generate_script_reference.sh:122`
- [x] (suggestion) The hand-written table has no row for `generate_script_reference.sh` while still saying "Add a row when you add a script"; the convention says "every file in lib/" where the code scans `lib/` non-recursively (adversarial, gemini) — `.agent/knowledge/script_reference.md:4`
- [x] (suggestion) Tests to add with the fixes: duplicate `Sourced:`, non-UTF-8 file, empty docstring, empty pending list, empty `--root`, a grown pending list; and a write just before `rm` of the same file around line 220 (gemini) — `.agent/scripts/tests/test_generate_script_reference.sh`

## Implementation
**Status**: complete
**When**: 2026-12-07 11:03 -05:00
**By**: claude-code (claude-opus-5-5)

**Branch**: feature/issue-711 at `d1d3897e`
**Addressed**: Local Review (Pre-Push) at `481fb278` (2026-12-07 10:58 -05:00)
**Commits**: 588154e9, b9526236, b2c9701c, 85e0a271, 49cb66a3, 7dec7f32, 449be302, fcfd2d76, 1367633d, 8591f037, d1d3897e

### Actions
- [x] (must-fix) Pending list could grow: `--check` now refuses an entry not in the list as committed at HEAD (`git show HEAD:<pending>`, GIT_* env dropped; a list re-created after HEAD dropped it may name nothing); skipped outside a git checkout (test trees). Docs (convention, pending-file comment, script header) now match — `.agent/scripts/generate_script_reference.sh`
- [x] (must-fix) audit-workspace step 3 keeps the table-versus-scripts comparison while the pending list exists — `.claude/skills/audit-workspace/SKILL.md`
- [x] (must-fix) `--root ""` refused with exit 2 — `.agent/scripts/generate_script_reference.sh`
- [x] (must-fix) A pending list naming no file (empty or comments only) fails, saying to delete it — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Deletion-only claim corrected in plan step 3 and the suite header: neither hook runs on such a commit; the real-tree case catches it on the next suite run, CI's all-files run on main is the backstop. The earlier Implementation entry's claim is superseded by this one (timeline left append-only) — `.agent/work-plans/issue-711/plan.md`
- [x] (suggestion) Scope intersected with `git ls-files` in a checkout; symlinks skipped — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Python detected by the shebang interpreter's name (after `env` and its options) — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Non-UTF-8 reference treated as drift; pending-list read errors reported; `--write` renders first and swaps in via `os.replace` — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Empty docstring reported as "the module docstring is empty"; unreachable branch removed — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Row for `generate_script_reference.sh` added to the hand-written table; convention says `lib/` is scanned one level deep — `.agent/knowledge/script_reference.md`
- [x] (suggestion) Tests added for each fix (grown/shrunk/re-created list, empty list, empty `--root`, untracked file and symlink, shebang cases, non-UTF-8 script/pending/reference, failed write, empty docstring, two `Sourced:` lines); dead write before `rm` dropped — `.agent/scripts/tests/test_generate_script_reference.sh`

### Suites run
- `bash .agent/scripts/tests/test_generate_script_reference.sh` — Results: 50 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_paths.sh` — test_skill_paths: 298 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:10 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent adf7ba5a14919dfe0, resume 1 of 3)

**Branch**: feature/issue-711 at `28ef614a`
**Base**: main
**Depth**: Standard (reason: governance-touching files: `.pre-commit-config.yaml`, a skill, `docs/design.md`; whole-diff classification, fix round)
**Must-fix**: 1 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

All four round-1 must-fix items and the seven suggestions are addressed (checked against commits 588154e9..d1d3897e); `test_generate_script_reference.sh` 50 passed, 0 failed; `--check` on the real tree exits 0.

### Findings
- [x] (must-fix) The shrink-only baseline reads the list from HEAD only. Completing a merge of main into a branch cut before this change (HEAD has no list, so every entry is "not in the committed list") fails `script-header-check` when the merge conflicted in an in-scope file (reproduced with real pre-commit, adversarial); same when main's list still names an entry the branch removed. Accept an entry in the list at HEAD or at `MERGE_HEAD` and add a merge case to the suite (adversarial; codex and gemini raise the related squash/bootstrap case) — `.agent/scripts/generate_script_reference.sh:255`
- [x] (suggestion) Non-UTF-8 names and paths: `git ls-files` and `rev-parse --show-toplevel` output are decoded with `replace` (and the toplevel stripped), so a non-UTF-8 script name is silently dropped from the check (reproduced) and a checkout path ending in a space is taken for a non-git tree; use `surrogateescape` / `os.fsdecode` and strip only the newline (adversarial, codex) — `.agent/scripts/generate_script_reference.sh:120`
- [x] (suggestion) `env` options that take an argument (`env -u NAME python3`, `env -S -u FOO python3`) leave the argument as the interpreter word (adversarial, codex, gemini) — `.agent/scripts/generate_script_reference.sh:175`
- [x] (suggestion) `--write` uses a fixed `<reference>.tmp`: a symlink there is followed and concurrent runs share it; use `tempfile.mkstemp` in the same directory and guard the cleanup (codex, gemini) — `.agent/scripts/generate_script_reference.sh:387`
- [x] (suggestion) Table escaping: an already-escaped `\|` in a summary becomes `\\|`, which splits the row; the hand table has such rows that part 2 may copy into headers; a filename with `|` or a backtick is not escaped either (gemini, codex) — `.agent/scripts/generate_script_reference.sh:333`
- [x] (suggestion) A docstring whose leading lines are whitespace-only (`"""\n  \n\nSummary."""`) survives `clean=True` and yields an empty summary; skip leading whitespace-only lines (gemini) — `.agent/scripts/generate_script_reference.sh:186`
- [x] (suggestion) `ast.parse` raises `ValueError` (not `SyntaxError`) on a NUL byte under Python < 3.12 (Ubuntu 22.04 ships 3.10); catch both (gemini, carried from round 1) — `.agent/scripts/generate_script_reference.sh:182`

## Implementation
**Status**: complete
**When**: 2026-12-07 11:12 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a05ed833fc1edf0af, resume 1 of 3)

**Branch**: feature/issue-711 at `fcc3fe29`
**Addressed**: Local Review (Pre-Push) at `28ef614a` (2026-12-07 11:10 -05:00)
**Commits**: 31a55ce0, 8e256134, 5fede8e1, 9c1dd675, 6bc3f598, 134bd402, fcc3fe29

### Actions
- [x] (must-fix) Shrink-only baseline accepts entries in the list at HEAD or, while a merge is being concluded, at MERGE_HEAD; suite adds a merge case (branch cut before the list merges main with `--no-commit`: passes; same entries without a merge: refused). Convention and pending-file comment updated — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Git output decoded with `os.fsdecode`, toplevel stripped of its newline only; a tracked non-UTF-8 file name is now refused (not silently dropped); tests for both — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) `env` options that take an argument (`-u`, `--unset`, `-C`, `--chdir`, `-P`) skip it; tests for `env -S -u FOO python3` and `env -u X bash` — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) `--write` uses `tempfile.mkstemp` in the reference's directory (no symlink followed, unique per run), keeps the reference's mode, guarded cleanup; test with a symlink at `<ref>.tmp` — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Only bare `|` is escaped (an existing `\|` stays); file names with `|` or a backtick are refused; convention says so — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) Leading whitespace-only docstring lines skipped; test added — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) `ValueError` from `ast.parse` caught (NUL byte, Python < 3.12); NUL test added (it exercises the SyntaxError path on this machine's Python 3.14) — `.agent/scripts/generate_script_reference.sh`

### Suites run
- `bash .agent/scripts/tests/test_generate_script_reference.sh` — Results: 58 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_paths.sh` — test_skill_paths: 298 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:16 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent adf7ba5a14919dfe0, resume 2 of 3)

**Branch**: feature/issue-711 at `44e7c12d`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Cross-model: skipped (round-3 convergence check, per handoff). Scope: the round 2 findings and the fix diff 15525936..fcc3fe29. The round 2 must-fix (MERGE_HEAD baseline) and all six suggestions are addressed; a fresh Claude adversarial pass on the fix diff found no regression. `test_generate_script_reference.sh` 58 passed, 0 failed; `--check` on the real tree exits 0; shellcheck clean on the generator and its suite.

### Findings
- [ ] (suggestion) `ENV_TAKES_ARG` misses `env` options `-a`/`--argv0` and `-f`/`--file`, so `#!/usr/bin/env -S -a name python3` is read as shell and fails loudly as "no header" (reproduced); add them to the tuple (adversarial) — `.agent/scripts/generate_script_reference.sh:171`

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (pre-push review approved at round 3, 0 must-fix)
**After**: publish
**Decision**: publish

Round 3 approved with one suggestion: the env options -a/--argv0 and -f/--file are not skipped. It fails loudly and no current script uses them. It is left for Part 2, which edits the generator's inputs anyway.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:16 -05:00
**By**: Claude Code (claude-opus-5-5)
**Reviews-read**: none

**PR**: #712 at `f6070fa`
**Sources**: 1 (Local Review (Pre-Push) @ `44e7c12` (covers f6070fa via bookkeeping))
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR; no check-runs on the head (the workspace runs no pull-request CI). The one open item from round 3 was checked against the code: `ENV_TAKES_ARG` at line 171 is still `("-u", "--unset", "-C", "--chdir", "-P")`, so the finding stands. It fails loudly (a "no header" error, not a wrong entry) and no current script uses those env options; it stays open as a suggestion for part 2, which edits the generator's inputs.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ 44e7c12) `ENV_TAKES_ARG` misses `env` options `-a`/`--argv0` and `-f`/`--file`, so `#!/usr/bin/env -S -a name python3` is read as shell and fails loudly as "no header"; add them to the tuple (deferred to part 2) — `.agent/scripts/generate_script_reference.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (a one-line fix is cheaper than asking the owner to merge past an open finding)
**After**: findings
**Decision**: address

Fix the one open suggestion: add -a/--argv0 and -f/--file to ENV_TAKES_ARG in generate_script_reference.sh, with a test case.

## Implementation
**Status**: complete
**When**: 2026-12-07 11:17 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a05ed833fc1edf0af, resume 2 of 3)

**PR**: #712 at `77a589a1`
**Addressed**: Integrated Review at `f6070fa` (2026-12-07 11:16 -05:00)
**Commits**: 77a589a1

### Actions
- [x] (suggestion) `ENV_TAKES_ARG` now includes `-a`/`--argv0` and `-f`/`--file`; row-shape test adds `#!/usr/bin/env -S -a name python3` (read as Python) — `.agent/scripts/generate_script_reference.sh`

### Suites run
- `bash .agent/scripts/tests/test_generate_script_reference.sh` — Results: 58 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-07 11:18 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent adf7ba5a14919dfe0, resume 3 of 3)

**PR**: #712 at `e956e5f2`
**Depth**: Light (reason: fix-diff scope per handoff: one-line tuple change plus a test case in 77a589a1; not the cold read)
**Must-fix**: 0 | **Suggestions**: 0

The round-3 suggestion is addressed: `ENV_TAKES_ARG` now skips the argument of `-a`/`--argv0` and `-f`/`--file`, and the suite's new `env -S -a name python3` fixture must produce a Python row (it is in the expected row list). `test_generate_script_reference.sh` 58 passed, 0 failed; `--check` on the real tree exits 0.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:18 -05:00
**By**: Claude Code (claude-opus-5-5)
**Reviews-read**: none
**Dispatch**: resumed (agent ac08699754f8968a7, resume 1 of 3)

**PR**: #712 at `e956e5f`
**Sources**: 1 (Local Review @ `e956e5f`, approved)
**Cross-source confirmations**: 0
**CI**: none

The PR still has no GitHub reviews, conversation comments or check-runs. The earlier suggestion (`ENV_TAKES_ARG` missing `env -a`/`--argv0` and `-f`/`--file`) was fixed in 77a589a1. The tuple now lists them, and a test case covers it. The PR-mode Local Review at e956e5f approved with no findings, so the round-3 pre-push entry is stale (the code changed since then), and the fix closes it.

### Findings

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-07 11:20 -05:00
**By**: Claude Code (claude-opus-5-5)
**Verdict**: approved

**PR**: #712 at `e956e5f2`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

### Findings
- [ ] (suggestion) The hook drops GIT_INDEX_FILE, so under `git commit --only <path>` it judges the default index's tracked set, not the commit's; an unrelated staged new script can cause a false failure, or after part 2 a false drift pass that CI on main then catches. Keep the active index when ROOT is this checkout — `.agent/scripts/generate_script_reference.sh:104`
- [ ] (suggestion) The pending list is read from disk even when `git rm --cached` has removed it from the commit, so an untracked leftover copy still exempts headers and skips drift; check its presence in the index, or note it for part 2's deletion commit — `.agent/scripts/generate_script_reference.sh:302`
- [ ] (suggestion) A file name with a newline, or a docstring summary with a \\r escape, passes the checks and splits the rendered table row; refuse control characters in names and summaries, as `|` and backtick already are — `.agent/scripts/generate_script_reference.sh:380`

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:21 -05:00
**By**: Claude Code (claude-opus-5-5)
**Reviews-read**: none
**Dispatch**: resumed (agent ac08699754f8968a7, resume 2 of 3)

**PR**: #712 at `e956e5f`
**Sources**: 1 (Local Review @ `e956e5f`, codex cold read, approved)
**Cross-source confirmations**: 0
**CI**: none

The PR still has no GitHub reviews, conversation comments or check-runs. The cold read approved with three suggestions. I checked each against `generate_script_reference.sh` at the head, and all three describe real behaviour. None of them causes a silent wrong result in part 1: today the pending list keeps the drift check off, and every failure mode is either a loud false failure or a visibly broken table row. Each one matters more in part 2 (the header migration that turns the drift check on and regenerates the reference), so I ruled that all three be fixed there, not in this PR. None is must-fix.

### Findings
- [x] (suggestion, Local Review @ e956e5f) `GIT_ENV` drops every `GIT_*` variable, including `GIT_INDEX_FILE`, so `git ls-files` (line 133) reads the default index rather than the temporary index of `git commit <paths>` / `--only`. Risk in part 1: low. An unrelated staged script without a header fails the commit loudly, which is safe but confusing. In part 2, once drift is checked, the check could judge the wrong file set and pass, and nothing but a later run would catch it. Fits part 2: keep `GIT_INDEX_FILE` when ROOT is the hook's own checkout, and add a test using `git commit --only` — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion, Local Review @ e956e5f) `read_pending` decides that the list exists from the file on disk (line 302), so after `git rm --cached` an untracked leftover copy still exempts headers and keeps drift off. Risk: only during part 2's deletion commit, and only if the list is removed from the index but not from disk; a plain `git rm` does not trigger it. Fits part 2 exactly, since that commit is where the list goes away: check the list's presence in the index when ROOT is a git checkout — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion, Local Review @ e956e5f) Control characters (a newline in a file name, a `\r`/`\n` escape in a docstring summary) pass the checks and split the rendered table row (line 380 onward checks only `|` and backtick). Risk: low. No current script has one, and a broken row shows up in the reference diff; the drift check stays self-consistent, so nothing passes silently. Fits part 2, because the migration writes summaries in bulk: refuse any character below 0x20 (and 0x7f) in names and summaries, like the existing `|`/backtick refusal, and add a test case — `.agent/scripts/generate_script_reference.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: address

The owner answered the merge question for PR #712: "Fix F1-F3 first".
- F1: GIT_INDEX_FILE is dropped at generate_script_reference.sh:104.
- F2: the pending list is read from disk at :302.
- F3: control characters in names and summaries at :380.

## Implementation
**Status**: complete
**When**: 2026-12-07 11:35 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a05ed833fc1edf0af, resume 3 of 3)

**PR**: #712 at `23fa423f`
**Addressed**: Integrated Review at `e956e5f` (2026-12-07 11:21 -05:00)
**Commits**: 3956bae3, d9595bb1, 23fa423f

### Actions
- [x] F1: `GIT_INDEX_FILE` is kept (made absolute) when ROOT is the hook's own checkout (cwd is ROOT), so a `git commit --only <path>` hook checks the temporary index; test with a real pre-commit hook in a sandbox repo: a `--only` commit leaving a staged headerless script out passes, a plain commit with it is refused (the `--only` case fails with the fix disabled) — `.agent/scripts/generate_script_reference.sh`
- [x] F2: in a checkout the pending list counts only while it is in the index; test: `git rm --cached` with the copy left on disk no longer exempts headers. The "re-created list" test now stages the list. Convention updated — `.agent/scripts/generate_script_reference.sh`
- [x] F3: control characters (below 0x20 and 0x7f) refused in file names and summaries; tests: a newline in a file name, a tab in a Summary, a `\x0c` escape in a docstring summary. Convention updated — `.agent/scripts/generate_script_reference.sh`

### Suites run
- `bash .agent/scripts/tests/test_generate_script_reference.sh` — Results: 64 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_paths.sh` — test_skill_paths: 298 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-07 11:45 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**PR**: #712 at `4bffc75b`
**Depth**: Standard (reason: whole-diff classification, fix round; governance-touching files `.pre-commit-config.yaml`, a skill, `docs/design.md`; focus the F1-F3 fix diff 3956bae3, d9595bb1, 23fa423f)
**Must-fix**: 0 | **Suggestions**: 4

F1-F3 are fixed as the Integrated Review asked, each with tests. `test_generate_script_reference.sh`: 64 passed, 0 failed; shellcheck clean on both changed scripts. The adversarial pass confirmed with real hooks that `GIT_INDEX_FILE` is relative in a main checkout and absolute in a linked worktree (plain, `-a`, `--only`), and that the cwd guard plus `abspath` handles both; the test runner unsets `GIT_INDEX_FILE`, so an outer hook's index never reaches a sandbox tree. Cross-model: gemini and codex completed; their findings on code outside the fix diff (TAG indentation, `\\|`, symlinked list, `tracked()` fallback, mode bits, sparse checkouts, `-Spython3`, the reference preamble) were judged out of scope or speculative and dropped.

### Findings
- [ ] (suggestion) `sgit` reads the host's global git config: a global `core.hooksPath` skips the sandbox hook, so the `--only` test's plain-commit case fails (reproduced: 63/64), and `commit.gpgsign=true` breaks every sandbox commit; pass `-c core.hooksPath=.git/hooks -c commit.gpgsign=false` or set `GIT_CONFIG_GLOBAL=/dev/null` in `sgit` (adversarial + gemini) — `.agent/scripts/tests/test_generate_script_reference.sh:349`
- [ ] (suggestion) The control-character message and the convention name a tab and a `\n` escape in a docstring, but `get_docstring(clean=True)` turns tabs into spaces and a `\n` escape hits the wrap error; only escapes like `\x0c` reach the check; reword both (adversarial + gemini) — `.agent/scripts/generate_script_reference.sh:416`, `.agent/knowledge/script_header_convention.md:20`
- [ ] (suggestion) A docstring summary with an escaped lone surrogate (`\ud800`) passes `--check`; once the list is gone `--write` raises `UnicodeEncodeError` (not caught by `except OSError`) and leaves its temp file; refuse a summary that does not encode as UTF-8 next to the control-character check (codex) — `.agent/scripts/generate_script_reference.sh:415`
- [ ] (suggestion) Same class as F2, for part 2: `--check` reads the reference from disk, so after `git rm --cached .agent/knowledge/script_reference.md` the untracked copy still passes the drift check while the commit deletes the reference; check the reference is in the index when ROOT is a checkout (codex) — `.agent/scripts/generate_script_reference.sh:479`

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:46 -05:00
**By**: Claude Code (claude-opus-5-5)
**Reviews-read**: none
**Dispatch**: resumed (agent ac08699754f8968a7, resume 3 of 3)

**PR**: #712 at `4bffc75`
**Sources**: 1 (Local Review @ `4bffc75` (covers 41f92aa via bookkeeping), approved)
**Cross-source confirmations**: 0
**CI**: none

The PR still has no GitHub reviews, conversation comments or check-runs. F1-F3 are fixed and tested, which the re-review confirmed. I checked its four suggestions against the code. In part 1, `--write` refuses while the pending list exists (lines 433-441), and the drift check returns early while it exists (line 475). Findings 3 and 4 can therefore only bite once part 2 removes the list. Findings 1 and 2 apply now: the test and the documentation ship in this PR.

### Findings
- [x] (suggestion, part 1, Local Review @ 4bffc75) `sgit` in the test inherits the host's global git config. A global `core.hooksPath` bypasses the sandbox pre-commit hook (the `--only` test's plain-commit case then fails, reproduced 63/64 by the reviewer), and `commit.gpgsign=true` breaks every sandbox commit. Neither is set on this machine, so the suite passes here, but it would fail on another host or in CI. Fix: set `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1` in `sgit`, or pass `-c core.hooksPath=.git/hooks -c commit.gpgsign=false` — `.agent/scripts/tests/test_generate_script_reference.sh` (deferred: owner, 2026-12-07: Merge, F4-F7 to part 2)
- [x] (suggestion, part 1, Local Review @ 4bffc75) The control-character error at line 416 and the convention name "a tab, a newline escape" / "an escape such as `\n` in a docstring". A tab does apply to a shell `# Summary:` line, but in a docstring `get_docstring(clean=True)` expands tabs and a `\n` escape hits the wrap error first, so only escapes like `\x0c` reach this check. The documentation overstates it. Fix: reword both, for example "a tab in a `# Summary:` line, or an escape such as `\x0c` in a docstring" — `.agent/scripts/generate_script_reference.sh`, `.agent/knowledge/script_header_convention.md` (deferred: owner, 2026-12-07: Merge, F4-F7 to part 2)
- [x] (suggestion, part 2, Local Review @ 4bffc75) A docstring summary with an escaped lone surrogate (`\ud800`) passes `--check`. Once the list is gone, `--write` raises an uncaught `UnicodeEncodeError` and leaves its temp file behind. It cannot fire in part 1 (`--write` refuses), but the fix is one line next to the CONTROL check: refuse a summary that does not encode as UTF-8, with a test — `.agent/scripts/generate_script_reference.sh` (deferred: owner, 2026-12-07: Merge, F4-F7 to part 2)
- [x] (suggestion, part 2, Local Review @ 4bffc75) The drift check reads the reference from disk (line 479), so after `git rm --cached` of the reference an untracked copy passes while the commit deletes the file. This is the same class as F2. The check is off in part 1 (it returns at line 475), so it only matters in part 2. Fix: in a checkout, read the reference from the index (`git show :<path>`) or require it to be tracked, with a test — `.agent/scripts/generate_script_reference.sh` (deferred: owner, 2026-12-07: Merge, F4-F7 to part 2)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 12:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner answered the merge question for PR #712: "Merge, F4-F7 to part 2 (Recommended)". F4 to F7 are deferred into Part 2's plan:
- F4: the sandbox git reads the host's global config.
- F5: the control-character wording.
- F6: a lone-surrogate summary.
- F7: the reference is read from disk.

## Implementation
**Status**: complete
**When**: 2026-12-07 12:41 -05:00
**By**: claude-code (claude-sonnet-5-5)
**PR**: #712 at `ba2a9326`
**Addressed**: merge conflict with main (PR #713)

Merged origin/main into feature/issue-711. One conflict, in docs/design.md's change log: kept both 2026-12-07 rows, #402's first then #711's, and set #711's last column to the merged file's line count (1611). #711's Rules row and #402's two principles_review_guide.md rows plus #711's script-row change are present.
- check_design_anchors.sh: exit 0
- generate_script_reference.sh --check: exit 0
- tests/test_generate_script_reference.sh: 64 passed, 0 failed
- tests/test_skill_paths.sh: 298 passed, 0 failed
Committed with SKIP=validate-script-tests; not pushed.

## Local Review
**Status**: complete
**When**: 2026-12-07 12:45 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #712 at `6adc2749` (scope: merge commit `ba2a9326`, origin/main into the branch)
**Depth**: Light (reason: merge-only re-review after a docs conflict; no cross-model per handoff)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM. Checked: docs/design.md has both 2026-12-07 change-log rows (#402 at 1609, #711 at 1611) and `wc -l` is 1611 (main's side was 1609, plus the 2 rows #711 adds); the #711 Rules row and `script-header-check` text are kept; principles_review_guide.md holds both sides (main's two added rows and #711's script row); no conflict markers; `generate_script_reference.sh --check` and `check_design_anchors.sh` both exit 0 on the merged tree.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 12:50 -05:00
**By**: Claude Code (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #712 at `8fcadd05`
**Sources**: 1 (Local Review @ `6adc2749` (covers 8fcadd05 via bookkeeping), approved with 0 findings)
**Cross-source confirmations**: 0
**CI**: none

The PR still has no GitHub reviews, conversation comments or check-runs (fetch_pr_reviews.sh --pr 712: 0 reviews, 0 comments, 0 checks). The `sources` helper returns no open local findings at this head. The merge of main and its Light Local Review raised nothing new. The four suggestions from the earlier Integrated Review (F4-F7: git config isolation in the test's `sgit`, the control-character wording, the lone-surrogate check, the drift check reading the index) were deferred to part 2 by the owner ("Merge, F4-F7 to part 2") and carry forward as deferred, not open.

### Findings
- [x] (suggestion, deferred to part 2, carried from the earlier Integrated Review) F4-F7 stay deferred by the owner, 2026-12-07; no new finding at this head — `.agent/scripts/generate_script_reference.sh`, `.agent/scripts/tests/test_generate_script_reference.sh`, `.agent/knowledge/script_header_convention.md`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 12:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner answered "Merge (Recommended)" after the conflict with main was fixed (PR #713 had merged first). F4 to F7 stay deferred to Part 2.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 13:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (run-issue step 13: plan.md changed since its last review, 0e228320 to 49cb66a3, and Part 2 must take in the deferred F4-F7)
**After**: plan
**Decision**: revise

Part 1 merged as PR #712. The owner said "Yes" to starting Part 2. Refresh the plan for Part 2: the header migration, deleting the pending list, regenerating the reference, and moving the test_skill_paths.sh assertion. It must also take in F4-F7, which the owner deferred to Part 2:
- F4: the sandbox git reads the host's global config.
- F5: the control-character wording.
- F6: a lone-surrogate summary.
- F7: the reference is read from disk.
The plan must also keep closing keywords out of every commit message.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 13:52 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-711/plan.md` at `c58ecae5`

Part 2 is one PR: F4-F7 fixes with tests first, then verified header migration of the 74 pending scripts in area batches (removing each from the pending list), then deleting the list, regenerating the reference with the unconditional drift check, moving the test_skill_paths.sh assertion, and dropping the "until part 2" text in design.md, audit-workspace and the knowledge README.

## Plan Review
**Status**: complete
**When**: 2026-12-07 13:53 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #711 — Generate the script reference from script headers, with a hook that keeps it current
**Plan**: `.agent/work-plans/issue-711/plan.md` at `c58ecae5`
**Branch**: `feature/issue-711`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Needs work | One PR is right, but 75 header migrations plus F4-F7 plus the switch in one implement pass needs resumable stop points (finding 5) |
| Issue alignment | Good | Covers the migration, deletion of the list, regeneration and F4-F7. Serves: README goal "Quality of the work" (`README.md#quality-of-the-work`); design section `docs/design.md#rules` (both anchors resolve) |
| File targeting | Needs work | Misses the 13 pending scripts that print their own header as `--help` (finding 2), the `.pre-commit-config.yaml` comment and the design.md row's "its pending list" clause (finding 6) |
| Consequences | Needs work | `--help` output of 13 scripts; pre-merge test coverage given no PR CI (finding 3) |
| Principle alignment | Needs work | "Test what breaks": the F4 generator test cannot fail without the fix (finding 1) |
| ADR compliance | Good | ADR-0017 change-log line planned; ADR-0004/0005 hook unchanged in kind |
| ROS conventions | N/A | Workspace plan |

### Findings

1. **[Principle alignment / must-fix]** F4 widens the owner's deferral (test sandbox `sgit` only) to the generator's own git calls. That buys nothing and adds a silent failure. The generator runs only `rev-parse`, `ls-files -z` and `show` of a blob; with `-z` no global setting (`core.quotepath` included) changes their output, and `core.hooksPath`/signing never apply to read commands. But `safe.directory` is honoured only from global, system or `-c` config: in a checkout owned by another uid (a container, a shared mount, the `safe.directory` that actions/checkout writes to global config), `rev-parse` fails, `is_git_root()` returns False, and the generator silently drops into test-tree mode (untracked files in scope, pending HEAD check off, F7's index read off). The planned test also cannot fail without the fix: `GIT_ENV` already strips every `GIT_*` variable (generate_script_reference.sh:107), so a hostile `GIT_CONFIG_GLOBAL` never reaches the generator. Fix: keep F4 to `sgit` in the test, as deferred; its test sets a `GIT_CONFIG_GLOBAL` file with `core.hooksPath=/nonexistent` and `commit.gpgsign=true` around one sandbox-commit case, which fails without the fix.
2. **[Consequences / must-fix]** 13 pending scripts print their own header as `--help`: `skill_prefix`, `register_session_root`, `sitrep_root`, `session_root`, `user_tier_install` and `agent_status` with `sed -n '2,/^set -u.../p'` (the new `# Summary:`/`# Sourced:` lines will appear in help); `register_project`, `background_checks_timer`, `project_setting`, `registration_verify`, `background_checks` and `project_integration_audit` between `# Usage:` and a named end line (`# Registering, in order`, `# The units:`, `# Records keys`, `# Checks,`, `# run:`, `# Severity:`); `dashboard.sh` until `# Note: do not use`. Moving detail into the prose can break or move those end markers. The generator's own `--help` prints lines 12-21 by number (line 43), and step 3 edits that header's pending text. Fix: name these 14 files in the plan, keep each end marker, place moved detail outside the printed range (or accept the Summary line in help deliberately), and check `--help` of each after its batch.
3. **[Consequences / must-fix]** "The full suite pass is left to CI" means after the merge here: `validate.yml` runs on push to main, nightly and `workflow_dispatch`, never on pull requests, and `ci_wait` is `never`. `suites_for_files.sh` over the 75 pending files returns `ALL` (`_*.sh` are shared helpers), so "run the suites the change reaches" is the full pass, and nothing but the generator and skill-paths suites would run before the merge question. Fix: step 6 states the choice: trigger `validate.yml` on the branch (`gh workflow run validate.yml --ref feature/issue-711`, no local wait) and report its result, or say plainly in the hand-back that 73 suites run only after the merge.
4. **[File targeting / suggestion]** The pending list holds 75 entries, not 74 (counted from `script_header_pending.txt`, comment lines excluded). Take the count from the file.
5. **[Scope / suggestion]** 75 headers with a per-row diff is realistic only if the pass can stop and resume: commit each area batch as it is verified, keep the scratch diff script and its per-batch output in `.agent/scratchpad/` (not the session scratchpad) so a fresh agent can continue, and record a checkpoint after each batch. Running the switch commit only after all batches land is already implied; say it.
6. **[File targeting / suggestion]** The hook's `files:` pattern names no pending list (`\.agent/scripts/[^/]+` covers it), so step 3's "drop the pending list from the `files:` pattern" is a no-op; the edit belongs in the hook comment (`.pre-commit-config.yaml` lines 83-84). The `docs/design.md` row (line 211) also says "a script, its pending list, the reference ..."; drop that clause with the "Until issue 711 part 2" sentence. The generator's own header (lines 25-31, 10-21) and usage text name the list too.
7. **[Coherence / note]** Deleting the list leaves the hook and generator coherent if the deletion, code removal and regenerated reference are one commit (step 3 implies this; the drift check turns on the moment the list is gone). Once the exclusion for the list is removed, a re-created `script_header_pending.txt` is an in-scope file without a header and fails loudly, which is the right outcome; no extra guard needed.

### Summary

The plan is close. F4 should stay on the test sandbox as the owner deferred it; the migration must account for the 13 scripts whose `--help` prints their header; and step 6 must say what runs before the merge, since CI here never runs on pull requests.

### Recommended Actions

- [ ] Scope F4 to `sgit` only, with a test that fails without the fix (finding 1)
- [ ] List the header-printing scripts and keep their `--help` working (finding 2)
- [ ] State the pre-merge test run: branch `workflow_dispatch` or an explicit post-merge note (finding 3)
- [ ] Fix the count to 75; add batch checkpoints; correct the `files:`/comment and design-row edits (findings 4-6)

## Checkpoint
**Status**: complete
**When**: 2026-12-07 13:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review needs-work: 3 must-fix findings, all mechanism)
**After**: plan
**Decision**: revise

Revise the plan for all 3 must-fix findings and the 4 suggestions:
- F4 applies to the test's sgit only, as the owner deferred it, with a test that fails without the fix.
- List the 13 self-printing --help scripts and keep their end lines intact.
- Before the merge question, the host triggers `gh workflow run validate.yml --ref feature/issue-711` (once the branch is pushed) and reports its result. This is a host decision, listed for the owner's veto.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 14:05 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Dispatch**: resumed (agent ad4c1f0c0d0b144c3, resume 1 of 3)
**Plan**: `.agent/work-plans/issue-711/plan.md` at `7033e71f`

Revised for the plan review: F4 only on the test's sgit (test sets hooksPath and gpgsign in a global config and fails without the fix); the 13 scripts whose --help prints their header are listed with end lines kept and checked per batch, plus the generator's line-number help; the pending list has 75 entries; each area batch is committed with the scratch diff in .agent/scratchpad/; the pending list's deletion, code removal and regeneration are one commit; no-op files: edit replaced by the hook comment, design.md line 211 and generator header text; step 6 says only the generator and skill-paths suites run in the implement pass and the host runs validate.yml on the branch after pushing.

## Plan Review
**Status**: complete
**When**: 2026-12-07 13:55 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent aec549b1f42b594dc, resume 1 of 3)
**Verdict**: needs-work

**Issue**: #711 — Generate the script reference from script headers, with a hook that keeps it current
**Plan**: `.agent/work-plans/issue-711/plan.md` at `7033e71f`
**Branch**: `feature/issue-711`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Needs work | Batch stop points now planned, but step 2 names the wrong record for them (finding 1) |
| Issue alignment | Good | Unchanged from the last review. Serves: README goal "Quality of the work" (`README.md#quality-of-the-work`); design section `docs/design.md#rules` |
| File targeting | Needs work | Step 2 plans to commit files under `.agent/scratchpad/`, which `.gitignore` line 45 ignores (finding 2) |
| Consequences | Good | All 13 `--help` scripts are listed with their end lines, plus the generator's line-number help; step 6 names the pre-merge `validate.yml` dispatch |
| Principle alignment | Good | F4's test now fails without the fix |
| ADR compliance | Good | ADR-0013: an implement pass writes its own `## Implementation` entry, not `## Checkpoint` (finding 1) |
| ROS conventions | N/A | Workspace plan |

### Earlier findings (Plan Review at c58ecae5)

- F4 scoped to the generator: answered. Step 1 limits F4 to `sgit`, keeps the generator's git calls as they are (with the `safe.directory` reason), and the test uses a `GIT_CONFIG_GLOBAL` file with `core.hooksPath` and `commit.gpgsign=true`.
- 13 self-printing `--help` scripts: answered. The plan names them with their end lines, checks `--help` after each batch, finds any missed ones with a grep, and points the generator's lines-12-21 range at its new header in the switch commit.
- Pre-merge suites: answered. Step 6 says only the generator and skill-paths suites run in the implement pass, and the host runs `validate.yml` on the branch through `workflow_dispatch` before the merge question (a host decision, open to the owner's veto).
- Count 75: answered.
- Resumable batches: answered in intent, but the two mechanisms named are wrong (findings 1 and 2).
- `files:` no-op, hook comment, design.md "its pending list", generator header text: answered (steps 3 and 5).
- Switch as one commit: answered (step 3).

### Findings

1. **[ADR compliance / must-fix]** Step 2 says "Commit each area batch once verified, then record a checkpoint". `## Checkpoint` entries belong to the host (they carry `**Decided-by**`, `**After**`, `**Decision**`, and the loop routes on them), so an implement pass writing them would confuse routing. Fix: the batch commits are the resume points; the implement pass writes one `## Implementation` entry at the end, or with **Status**: partial if it stops early. That entry lists the batches done, by area and commit, and the ones still to do. A fresh agent reads what is left from that entry and from the pending list, which only shrinks.
2. **[File targeting / must-fix]** Step 2 says the scratch diff script is "committed with each batch together with its per-batch output", but `.agent/scratchpad/*` is gitignored (`.gitignore:45`, confirmed with `git check-ignore`). Committing it would need `git add -f` and would put scratch files in the PR. Fix: keep the script and its output in `.agent/scratchpad/`, uncommitted. That folder survives on this machine for a resumed or fresh agent in the same worktree. Name the script's path in the `## Implementation` entry so the next agent can find it, and rely on the pending list for what is left, since the script can be rerun.

Both are one-sentence edits to step 2. The host can carry them as implement-handoff directions instead of re-planning.

### Summary

All three earlier must-fix findings and all four suggestions are answered. What remains is step 2's resume mechanics: use batch commits plus one `## Implementation` entry, not `## Checkpoint`, and keep the scratch files uncommitted in the gitignored `.agent/scratchpad/`.

### Recommended Actions

- [ ] Step 2: replace "record a checkpoint" with "the batch commit; the `## Implementation` entry lists batches done and left" (finding 1)
- [ ] Step 2: the scratch diff script and its output stay uncommitted in `.agent/scratchpad/`; the entry names their path (finding 2)

## Checkpoint
**Status**: complete
**When**: 2026-12-07 13:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan re-review: every earlier finding answered; the two remaining fixes are wording in step 2, passed on as directions)
**After**: plan
**Decision**: proceed

Implement the plan at 7033e71f, with two directions that override step 2:
1. Record no `## Checkpoint` entries. The batch commits are the resume points, and one `## Implementation` entry at the end lists the batches done and those left. If the pass stops early, that entry says Status: partial.
2. The scratch diff script and its output stay uncommitted in `.agent/scratchpad/`, and the entry names the script's path.

## Implementation
**Status**: partial
**When**: 2026-12-07 14:07 -05:00
**By**: claude-code (claude-opus-5-5)
**Branch**: feature/issue-711 at `f201ece6`

Stopped before the switch (step 3) and the docs (step 5): one pending file is `.agent/scripts/framework_config.sh`, and CLAUDE.md says "Do NOT edit `framework_config.sh`". Adding its `# Summary:` / `# Sourced: yes` lines is an edit, so it waits for the owner's word. Until it has a header the pending list cannot be deleted (the hook would refuse the file). Proposed lines, after `#!/usr/bin/env bash`: `# Summary: Framework names, agent email suffixes and default models, plus framework_email <key> (via identity_base.py)`, then `# Sourced: yes` and `#`. They were checked against the file: it is sourced by set_git_identity_env.sh, configure_git_identity.sh, detect_agent_identity.sh and worktree_create.sh.

Done:
- Step 1, F4-F7 with tests, `e917aa13`. F4 is the test's `sgit` only (GIT_CONFIG_GLOBAL=/dev/null, GIT_CONFIG_NOSYSTEM=1). Its test puts the hostile config (hooksPath=/nonexistent, gpgsign=true) in a fake HOME and XDG_CONFIG_HOME, not in GIT_CONFIG_GLOBAL, because `sgit` unsets every GIT_* variable; the plan notes this. F5: one wording in both errors and the convention. F6: a summary with a lone surrogate is refused, and `--write` no longer crashes on it. F7: in a checkout `--check` reads the staged reference. All 11 new or changed cases fail against the old generator and the old `sgit` (checked on a scratch copy).
- Step 2, headers, 74 of 75, one commit per area: worktree `ec36a649`; project registration `003c677a`, plus `8acde84f`, which fixes the `_project_registry.sh` header's single_project unused-key list (it lacked pytest_timeout and test_layer_timeout); review/progress `a59d21b4`; PR/issue `8184bb70`; status/sit-rep `7ad772d2`; background checks and repo checks `88bf80e4`; helpers, lib and lock `935ca4d1`; build/test/runner `02388b6d`; adapter/agent/identity `f40a6428`. The old row "agent start-task <N>" went into the `agent` header. Every summary was written from the script itself. Where the old row had detail the header lacked, it was moved into the header prose after checking it against the code.
- Step 4, `f201ece6`: test_skill_paths.sh reads the issue 696 sentence from the header of tests/run_script_tests.sh.

Left:
- After the owner answers, framework_config.sh gets its header.
- Step 3, the switch: delete the pending list and its code, tests and convention text; make the drift check unconditional; re-aim the generator's `--help` line range; fix the hook comment; `--write`; check the old rows and the 11 missing scripts.
- Step 5, docs: audit-workspace step 3, docs/design.md row and change log, knowledge/README.md line 20.

`--help` before and after each batch (34 scripts, with exit codes) was identical except:
- skill_prefix, register_session_root, session_root, user_tier_install, agent_status and sitrep_root print their whole header, so they now show the Summary line. The plan accepts this. The first four also show the one sentence added at the end of their header.
- dashboard.sh's help opens with the Summary line in place of its old title.
- All six named end lines are untouched, and those scripts' help is byte-identical.

Scratch files, uncommitted, in `.agent/scratchpad/`:
- `issue711_header_diff.py`: diffs the old rows at 32b5ee6a against the headers.
- `issue711_apply.py` and `issue711_batch_*.py`: the per-batch header specs.
- `issue711_help_capture.sh` and `issue711_batch_check.sh`: the `--help` comparison.
- `issue711_help_before/` and `issue711_help_after/`, plus `issue711_diff_<batch>.txt` for each batch.

Checks:
- `pre-commit run script-header-check --all-files` (the workspace .venv's pre-commit): `Check script headers and the generated script reference (issue 711)....Passed`
- `bash .agent/scripts/generate_script_reference.sh --check`: exit 0. The drift check is still off while the pending list exists.
- `tests/test_generate_script_reference.sh`: `Results: 69 passed, 0 failed`
- `tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`

Not run here: the other suites, which validate.yml runs on the branch.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 14:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: phase-failed
**Phase**: implement
**Decision**: retry

The implement pass stopped partway because CLAUDE.md says "Do NOT edit framework_config.sh". The owner answered "Yes, add the comment". Part 2 may add the two header comment lines to framework_config.sh, after the shebang, and no code may change. The retry finishes the remaining steps: that header, then step 3 (the switch, as one commit) and step 5 (the docs).

## Implementation
**Status**: complete
**When**: 2026-12-07 14:56 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a8c737e8c556844f4, resume 1 of 3)
**Branch**: feature/issue-711 at `5c2b7169`

Part 2 is complete: steps 1 to 5 of the plan, the earlier partial pass included.

Batches done:
- Step 1, F4-F7 with tests: `e917aa13`.
  - F4 changes only the test's `sgit`. Its test uses a fake HOME and XDG_CONFIG_HOME, because `sgit` unsets GIT_*; the plan records this.
  - The new cases fail against the old code.
- Step 2, headers, one commit per area:
  - worktree: `ec36a649`
  - project registration: `003c677a`, plus the `_project_registry.sh` key-list fix `8acde84f`
  - review/progress: `a59d21b4`
  - PR/issue: `8184bb70`
  - status/sit-rep: `7ad772d2`
  - background checks and repo checks: `88bf80e4`
  - helpers, lib and lock: `935ca4d1`
  - build/test/runner: `02388b6d`
  - adapter/agent/identity: `f40a6428`
  - Every summary was written from the script. Detail the old rows had and the headers lacked was checked against the code and moved into the header prose.
- `framework_config.sh`'s header and step 3 (the switch) are one commit, `6f93a57a`.
  - The header is two lines plus `#`, after the shebang, with the owner's "Yes, add the comment"; no code changed.
  - Deviation, noted in the plan: they share the commit because the generator refuses a pending list that names no file, so the last entry and the list could only leave together.
  - The pending list and its code are gone, and the drift check is unconditional.
  - The generator's header, usage and `--help` range are fixed (lines 12-20, checked by running `--help`).
  - The tests' pending cases are gone; the git-checkout, F4 and F7 cases are kept without the list, and a re-created `script_header_pending.txt` fails as a file without a header.
  - The convention and the hook comment are updated.
  - `--write` regenerated `script_reference.md`: 85 rows. Every old row's path is present, and the `agent start-task <N>` row is now the `agent` row. The 17 files the old table lacked are listed, lib/ included.
- Step 4, the test_skill_paths.sh assertion reads the run_script_tests.sh header: `f201ece6`.
- Step 5, docs: `5c2b7169`.
  - docs/design.md: the Rules row loses "its pending list" and the "Until issue 711 part 2" sentence, and a change-log row is added (1613 lines).
  - audit-workspace step 3 and knowledge/README.md are updated.
- Left: none.

`--help` before and after each batch, for 34 scripts with their exit codes, was identical except:
- The six scripts that print their whole header (skill_prefix, register_session_root, session_root, user_tier_install, agent_status, sitrep_root) now show the Summary line, as the plan accepts.
- dashboard.sh opens with the Summary line in place of its old title.
- The six scripts with a named end line print byte-identical help.

Scratch files, uncommitted, in `.agent/scratchpad/`:
- `issue711_header_diff.py`: the row diff.
- `issue711_apply.py` and `issue711_batch_*.py`: the per-batch header specs.
- `issue711_help_capture.sh` and `issue711_batch_check.sh`: the `--help` comparison.
- Outputs: the `issue711_help_before/` and `issue711_help_after/` folders and `issue711_diff_<batch>.txt`.

Checks:
- `pre-commit run script-header-check --all-files` (the workspace .venv's pre-commit): `Check script headers and the generated script reference (issue 711)....Passed`
- `bash .agent/scripts/generate_script_reference.sh --check`: exit 0, with the drift check now on.
- `tests/test_generate_script_reference.sh`: `Results: 52 passed, 0 failed`
- `tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`

Not run here: the other suites, which validate.yml runs on the branch.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 15:03 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-711 at `9564d88e`
**Base**: origin/main
**Depth**: Deep (reason: 87 files, +824 -557; touches .pre-commit-config.yaml, a skill and docs/design.md)
**Must-fix**: 2 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Verified: comment-only edits outside the generator and its tests (no non-`#` +/- line in any other script; line 1 unchanged everywhere; `bash -n` clean); `framework_config.sh` gains 3 comment lines only; `--help` of the 13 self-printing scripts compared with origin/main: the 6 named-end-line scripts are byte-identical, the 6 whole-header scripts add the Summary line and moved prose, dashboard.sh's title is replaced by the Summary line; the generator's `--help` prints exactly its Usage block. `test_generate_script_reference.sh` 52/0, `test_skill_paths.sh` 298/0, `test_checkpoint_269.sh` 43/0, `test_records_write_gate.sh` 68/0 (the suites `suites_for_files.sh` names for the generator, run one at a time); `--check` exit 0; `--write` leaves no diff; shellcheck clean on the changed code. Old-table rows token-diffed against headers: no lost detail found (remaining tokens are usage-string formatting or live in background_checks.md). design.md change-log row 1613 matches `wc -l`. Cross-model: gemini and codex complete (EXIT=0).

### Findings
- [ ] (must-fix) A commit that only deletes a script skips `script-header-check` (pre-commit passes no deleted paths) and leaves a stale row; validate.yml does not run on PRs. Add `always_run: true` (the check takes ~0.06 s), update the hook comment and the design.md Rules row's "run only when ..." text, and the test-file note at lines 6-8 — `.pre-commit-config.yaml:85-91` (codex, Claude adversarial)
- [ ] (must-fix) docs/design.md line citations now off by the inserted header lines: `register_project.sh` lines 825-829 (now 827-831) at :565; `progress_append.sh` lines 78, 93-94, 107-108 (+1) at :673 and :786; `review_progress.sh` 163-165, 366-376 (+4) at :673; Table 1's Lines column (worktree_create +41, merge_pr +28, worktree_enter +12, worktree_remove +11, dispatch_phase +4, worktree_list +4, _project_registry +3, gh_create_pr +2, agent +3) at :662-671. Re-derive them — `docs/design.md:565,662-673,786` (gemini, lead)
- [ ] (suggestion) `--check` reads the reference from the index but script headers from the working tree; inside the hook pre-commit's stash makes them agree, but a direct `--check` (and the audit-workspace step that relies on it) can judge a mixed snapshot. Read the script blobs from the same index in git mode, or say so in the convention — `.agent/scripts/generate_script_reference.sh:315,383` (gemini, codex)
- [ ] (suggestion) Bare `<placeholder>` tokens in summaries render as HTML and vanish on GitHub: `<ref>`, `<issue>`, `<base>`, `<key>`, `<target>`, `<name>`; wrap them in backticks in the headers and regenerate (or escape `<` in `render()`) — `.agent/knowledge/script_reference.md:26,33,41,52,53,70` (gemini, codex)
- [ ] (suggestion) "The other keys (build, test, ...)" reads as the full list but `_project_registry.sh:901` has more; say "for example" — `.agent/scripts/project_setting.sh:98-100` (Claude adversarial)
- [ ] (suggestion) "Used by /run-issue and /start-task" copied from the old row; seven skills use it — `.agent/scripts/session_root.sh` header end (Claude adversarial)
- [ ] (suggestion) dashboard.sh `--help` now opens with "Summary: ..." in place of its "Agent Workspace Dashboard" title; restore a title line inside the printed range if wanted — `.agent/scripts/dashboard.sh:42` (lead)

## Implementation
**Status**: complete
**When**: 2026-12-07 15:08 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a8c737e8c556844f4, resume 2 of 3)

**Branch**: feature/issue-711 at `f7599be7`
**Addressed**: Local Review (Pre-Push) at `9564d88e` (2026-12-07 15:03 -05:00)
**Commits**: f7599be7

### Actions
- [x] (must-fix) script-header-check is `always_run: true`, and its `files:` filter is removed. The hook comment, the design.md Rules row ("run on every commit") and the test-file notes match. New tests: a sandbox commit that only deletes a script is refused while its row is stale and passes once the reference is regenerated, and the real config's stanza is pinned as always_run with no files: — `.pre-commit-config.yaml:80-89`
- [x] (must-fix) The design.md citations the added header lines moved are re-derived. I mapped each cited line from main (0ccc94ab) to the branch with a diff and checked that the code at the new line is the code the text describes. `register_project.sh` 825-829 is now 827-831. Table 1 is updated: worktree_create, enter/remove, merge_pr, dispatch_phase, gh_create_pr, worktree_list, _project_registry and `agent`; the run-issue SKILL.md lines are unchanged. The no-branch list is now review_progress 167-169 and 370-380, progress_append 79, 94-95 and 108-109. The records passage's progress_append lines are 108-109. `adapter` line 90 is unchanged (`_WORKSPACE_ONLY_SYNC_TYPE`). The change-log row says so. — `docs/design.md:565,662-673,786`
- [x] (suggestion) In a checkout, `--check` and `--lint` now read the script headers from the index, as the reference already was, through one `git cat-file --batch`. An unmerged path is an error. `--write` still reads the working copies of tracked files, since it runs before staging. Tests: a working copy that lost its header passes while the staged copy has one, the reverse fails, `--write` reads the working copy, and staging both passes. The usage text (help range now lines 12-22, checked with `--help`), the convention and audit-workspace step 3 say so — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) The six summaries with placeholders now put them in backticks. `render()` also writes a `<` outside a code span as `&lt;`, with a test and a line in the convention. The reference has no bare `<` left — `.agent/knowledge/script_reference.md`
- [x] (suggestion) project_setting.sh now says every key and its rules are in `_project_registry.sh`'s header, and names the keys its own header does not describe. I checked that the registry header names all 23 keys in `_PROJECT_FILE_KEYS` — `.agent/scripts/project_setting.sh:98-100`
- [x] (suggestion) session_root.sh now names its real callers, found by grep: the skills run-issue, start-task, onboard-project, audit-project, research and design-discussion, and the scripts sitrep_root.sh, registration_verify.sh and project_integration_audit.sh — `.agent/scripts/session_root.sh`
- [x] (suggestion) dashboard.sh's header keeps the Summary line and has its old title and description back. Its `--help` awk skips the Summary line and the bare `#` after it, so the help is byte-identical to before the branch — `.agent/scripts/dashboard.sh:42`

Found, not fixed: the records passage's `merge_pr.sh` line citations (design.md lines 776-792: PKG_OWN_REL 649-672, 848-872, 313-358, 1611/1628 and others) were already off on main at 0ccc94ab, before this branch. Re-deriving them means re-reading each claim against merge_pr.sh, so they are left for a docs-drift pass; the change-log row names them.

One fix commit, not one per finding: the generator test file, the convention and design.md each carry changes from several findings.

`--help` re-checked for agent, check_branch_updates, project_setting and dashboard: identical to before the branch. session_root prints its whole header, so it shows the Summary line and the new caller list.

Checks, run one at a time:
- `pre-commit run script-header-check --all-files` (the workspace .venv's pre-commit): `Check script headers and the generated script reference (issue 711)....Passed`
- `bash .agent/scripts/generate_script_reference.sh --check`: `exit 0`
- `tests/test_generate_script_reference.sh`: `Results: 59 passed, 0 failed`
- `tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- `tests/test_checkpoint_269.sh`: `test_checkpoint_269: 43 passed, 0 failed`
- `tests/test_records_write_gate.sh`: `test_records_write_gate: 68 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 15:11 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a563ab63bd25eb67f, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-711 at `de96687e`
**Base**: origin/main
**Depth**: Deep (reason: whole-branch classification, 87+ files incl. .pre-commit-config.yaml, a skill and docs/design.md; fix-round re-review)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 2), not rising — fix and ship rather than another full round

All 7 round-1 actions verified in f7599be7: `always_run: true` with no `files:` (yamllint clean); design.md Table 1, :565, :673 and :786 citations spot-checked against the code at the new lines (shifts match the added header lines; change-log row 1613 = `wc -l`); headers read from the index in `--check`/`--lint`; `&lt;` escaping (sandbox: `a <x> \`<y>\` b` renders `a &lt;x> \`<y>\` b`); project_setting, session_root and dashboard headers. The adversarial pass found no wrong pass: `git commit --only`, `commit -a`, a linked worktree, partial staging, unmerged paths, symlinks/submodules, CRLF and the 0.07 s cost all behave. Tests, one at a time: test_generate_script_reference 59/0, test_skill_paths 298/0, test_checkpoint_269 43/0, test_records_write_gate 68/0; `--check` exit 0; `--write` leaves no diff; shellcheck clean. Cross-model: codex complete; gemini failed (empty response, a headless Bash tool call auto-denied).

### Findings
- [ ] (must-fix) The convention says "`--write` reads the working copies, so it runs before staging", but `--write` takes its file list from the index, so a new (or renamed) script not yet `git add`ed gets no row and the documented order fails the hook. Say to `git add` a new or renamed script before `--write` (or have `--write` include untracked in-scope files), and add a test for the new-script flow — `.agent/knowledge/script_header_convention.md:82-83`, `.agent/scripts/generate_script_reference.sh:356-368` (Claude adversarial, codex)
- [ ] (suggestion) In a checkout, a failed `git ls-files` falls back to the disk scan, so `--lint` can pass and `--write` can include untracked files; report an index error instead — `.agent/scripts/generate_script_reference.sh:357` (codex)
- [ ] (suggestion) The `&lt;` split treats ``` `` ``` as an empty span, so a double-backtick span (RST docstrings use them; `_plan_approach.py`, `progress_read.py`) gets `&lt;` inside the code; match equal-length backtick runs and test it — `.agent/scripts/generate_script_reference.sh:344-347` (codex, Claude adversarial)
- [ ] (suggestion) A missing blob makes `read_blobs` end in a `ValueError` traceback (fails closed, no message); handle `<sha> missing` and short output as a named error — `.agent/scripts/generate_script_reference.sh:176-187` (Claude adversarial)
- [ ] (suggestion) An intent-to-add entry (`git add -N`) reads as the empty blob, so `--check` reports "no header" for a file with one, though the file is not in the commit; skip such entries or name them — `.agent/scripts/generate_script_reference.sh:149-165` (Claude adversarial, lead reproduced)
- [ ] (suggestion) The plan's step 3 still says the hook's `files:` needs no edit; record the `always_run` deviation and why — `.agent/work-plans/issue-711/plan.md:32` (codex)

## Implementation
**Status**: complete
**When**: 2026-12-07 15:14 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a8c737e8c556844f4, resume 3 of 3)

**Branch**: feature/issue-711 at `038fb510`
**Addressed**: Local Review (Pre-Push) at `de96687e` (2026-12-07 15:11 -05:00)
**Commits**: 741ccea3, 038fb510

### Actions
- [x] (must-fix) `--write` now also reads untracked in-scope files git does not ignore (`git ls-files --others --exclude-standard`) and intent-to-add files, so a new script gets its row before its first `git add`. The documented order (write, then stage both) is now true. An ignored scratch file is left out. The test covers a new script end to end: write, stage both, `--check` passes, and an ignored `*.orig` gets no row. The convention and the usage text describe the flow (help range now lines 12-23, checked with `--help`) — `.agent/scripts/generate_script_reference.sh`, `.agent/knowledge/script_header_convention.md`
- [x] (suggestion) In a checkout, a failed git listing stops the run with "cannot read git's index" instead of scanning the disk. Tested with a corrupt `.git/index` — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) The `&lt;` escaping follows CommonMark code spans: a span closes at the next backtick run of the same length, so a ``double`` span holding a single backtick stays code, and an unclosed backtick is text. Tested in the row-shape case — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) `read_blobs` handles a "missing" answer and output that is cut short. The file is named with the fix (`git fsck`, or stage it again) and there is no traceback. Tested by deleting a staged loose object — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) `--check` and `--lint` leave out intent-to-add entries; `--write` reads their working copy. Why skip rather than read the working copy: the entry is the empty-blob placeholder and a commit does not hold its content, so the index-based checks judge only what a commit holds, the same rule as everywhere else. They are found through `git --no-optional-locks status --porcelain=v2` (`.A`). Tested — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion) The plan's step 3 now records the switch from the `files:` filter to `always_run`, and why — `.agent/work-plans/issue-711/plan.md`

All seven new cases fail against the previous generator (`f7599be7`), checked on a scratch copy.

Checks, run one at a time:
- `pre-commit run script-header-check --all-files` (the workspace .venv's pre-commit): `Check script headers and the generated script reference (issue 711)....Passed`
- `bash .agent/scripts/generate_script_reference.sh --check`: `exit 0`
- `tests/test_generate_script_reference.sh`: `Results: 65 passed, 0 failed`
- `tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- `tests/test_checkpoint_269.sh`: `test_checkpoint_269: 43 passed, 0 failed`
- `tests/test_records_write_gate.sh`: `test_records_write_gate: 68 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 15:15 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a563ab63bd25eb67f, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-711 at `0c1da7b1`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Cross-model: skipped (round-3 convergence check, per handoff). Scope: round 2's six findings and the fix diff 741ccea3, 038fb510.

All six round-2 findings are fixed. (1) `--write` adds untracked, non-ignored in-scope files and the convention says so; sandbox: new script, `--write`, `git add -A`, `--check` exits 0. (2) A failed index listing is a hard "cannot read git's index" error, no disk fallback. (3) `escape_outside_code` follows CommonMark backtick runs; checked ``` ``<n> ` x`` ```, an unclosed run, a longer-run skip and the existing rows. (4) A missing blob is a named error. (5) Intent-to-add entries are left out of `--check`/`--lint` (sandbox exit 0). (6) The plan records the `always_run` deviation. Checks: test_generate_script_reference 65/0; `--check` exit 0; `--write` leaves no diff; `--help` prints the full Usage block (lines 12-23); shellcheck clean.

### Findings
- [ ] (suggestion) The drift message says only "Run --write and stage the result". After `--write` picks up an untracked or intent-to-add script, staging only the reference keeps failing with the same message (sandbox: `git add -N i.sh`, `--write`, stage the reference, `--check` exits 1). Add "and any new script" to the message — `.agent/scripts/generate_script_reference.sh` (drift message)

## Checkpoint
**Status**: complete
**When**: 2026-12-07 15:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, with 0 must-fix and 1 suggestion)
**After**: publish
**Decision**: publish

The suggestion is the stale-reference message: it should add "and any new script". It is carried into the PR-mode pass together with the cold read's findings, so one more fix and review cycle covers both.

## Local Review
**Status**: complete
**When**: 2026-12-07 15:17 -05:00
**By**: claude-code (claude-opus-5-5), cold read
**Verdict**: approved

**PR**: #715 at `be3ceadb`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 4

Codex completed (EXIT=0). Codex's two must-fix findings are judged suggestions by the lead: no tracked symlink exists in scope, and sparse checkouts are not used here. Lead checks: test_generate_script_reference.sh 65 passed, 0 failed; --check passes on this checkout; script diffs change only comments, apart from dashboard.sh's help awk, which still prints the right help; no script prints help by fixed line numbers except generate_script_reference.sh, whose range 12-23 matches its usage block; 8 sampled summaries match the code.

### Findings
- [ ] (suggestion) --write leaves out a tracked path whose staged mode is a symlink or submodule even when the working copy is now a regular script, so the hook rejects the commit until the script is staged and --write is run again (codex) — `.agent/scripts/generate_script_reference.sh:459`
- [ ] (suggestion) In a sparse checkout, --write drops rows for tracked scripts not on disk while --check still expects them from the index (codex) — `.agent/scripts/generate_script_reference.sh:462`
- [ ] (suggestion) The backtick scanner does not treat a backslash-escaped backtick as escaped, so a `<name>` after it can be left unescaped (codex) — `.agent/scripts/generate_script_reference.sh:380`
- [ ] (suggestion) The convention says untracked files are out of scope, but --write includes untracked files git does not ignore. Because of this, an unstaged new or scratch script causes a drift failure, and the hook's message ("run --write and stage the result") does not fix it. State the scope per mode, and name the untracked file in the drift message (codex plus lead) — `.agent/knowledge/script_header_convention.md:15`

## Integrated Review
**Status**: complete
**When**: 2026-12-07 15:18 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #715 at `7984f72`
**Sources**: 2 (Local Review (Pre-Push) @ `0c1da7b` covers head via bookkeeping, Local Review @ `be3cead` covers head via bookkeeping; no PR reviews, no comments; CI run 47909366116 in progress)
**Cross-source confirmations**: 0
**CI**: pending

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ 0c1da7b + Local Review @ be3cead, same defect from two local reads) The drift message says only "stage the result"; after --write picks up an untracked or intent-to-add script, staging only the reference keeps failing. Say "and any new script", and name the untracked file; state the scope per mode in the convention (it says untracked files are out of scope, but --write includes them) — `.agent/scripts/generate_script_reference.sh`, `.agent/knowledge/script_header_convention.md`
- [x] (suggestion, Local Review @ be3cead) --write drops a tracked path whose staged mode is a symlink or submodule even when the working copy is now a regular script; --check then rejects until it is staged — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion, Local Review @ be3cead) Sparse checkout: --write drops rows for skip-worktree tracked scripts missing on disk while --check expects them from the index; read those from the index — `.agent/scripts/generate_script_reference.sh`
- [x] (suggestion, Local Review @ be3cead) escape_outside_code does not treat a backslash-escaped backtick as escaped, so a following `<name>` can be left unescaped — `.agent/scripts/generate_script_reference.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 15:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (4 valid suggestions, all mechanism, each cheap to fix)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-07 15:22 -05:00
**By**: claude-code (claude-opus-5-5)

**PR**: #715 at `78b49f1e`
**Addressed**: Integrated Review at `7984f72` (2026-12-07 15:18 -05:00)
**Commits**: 75aa5053, 57562720, 78b49f1e

### Actions
- [x] Drift message says to stage any new script and lists each untracked or intent-to-add script in scope; the convention states each mode's files (`--write` versus `--check`/`--lint`) — `.agent/scripts/generate_script_reference.sh`, `.agent/knowledge/script_header_convention.md` (78b49f1e)
- [x] `--write` takes every tracked path whose working copy is a regular file, whatever its staged mode, so a symlink or submodule entry now a script keeps its row and `--check` agrees once staged — `.agent/scripts/generate_script_reference.sh` (57562720)
- [x] `--write` reads a skip-worktree entry's header from the index (sparse checkout) — `.agent/scripts/generate_script_reference.sh` (57562720)
- [x] A backslash-escaped backtick opens no code span in `escape_outside_code` — `.agent/scripts/generate_script_reference.sh` (75aa5053)

### Checks
- Each new test failed against the code before this pass (7 failures there, 6 new cases plus (h) from running outside the checkout) and passes now.
- `pre-commit run script-header-check --all-files`: Passed
- `generate_script_reference.sh --check`: exit 0
- `tests/test_generate_script_reference.sh`: Results: 71 passed, 0 failed
- `tests/test_skill_paths.sh`: 298 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-07 15:23 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**PR**: #715 at `ac37b663`
**Depth**: Standard (reason: fix-round re-review of 75aa5053, 57562720, 78b49f1e; no cross-model reviewers, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

All four Integrated Review findings are fixed correctly. Checks: test_generate_script_reference.sh 71 passed, 0 failed; --check exit 0 on this checkout. In a scratch clone's linked worktree: a header edit then --write, stage and commit passes --check at each step; a new untracked script fails --check with the reference alone staged and passes once the script is staged; a skip-worktree script removed from disk keeps its row (--write changes nothing, --check passes); a path staged as a symlink and now a regular script gets its row and --check agrees once staged; `\`a <name>` renders `&lt;name>` while `\\` before a real span still opens it. Usage range 12-24 matches the header. Cross-model: skipped, per handoff.

### Findings
- [ ] (suggestion) The drift message's "Not staged yet (--write counts them)" list includes an untracked symlink, which --write does not count and --check never needs; filter unstaged_new() with on_disk() — `.agent/scripts/generate_script_reference.sh:250`

## Integrated Review
**Status**: complete
**When**: 2026-12-07 15:25 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #715 at `95ed604b`
**Sources**: 1 (Local Review @ `95ed604b`; no GitHub reviews or comments exist on the PR)
**Cross-source confirmations**: 0
**CI**: pending

### Findings
- [x] (suggestion, Local Review @ `95ed604b`) The drift message's "Not staged yet" list names an untracked symlink, which `--write` does not count (`write_scope` gates untracked and intent-to-add paths with `on_disk()`, `unstaged_new()` does not). Valid: filter `unstaged_new()` with `on_disk()` — `.agent/scripts/generate_script_reference.sh` (line 250), with a test for an untracked symlink

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 15:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (1 valid suggestion: a one-line filter plus a test)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-07 15:25 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent afdda85f63d71ebdf, resume 1 of 3)

**PR**: #715 at `1a6b8d70`
**Addressed**: Integrated Review at `95ed604b` (2026-12-07 15:25 -05:00)
**Commits**: 1a6b8d70

### Actions
- [x] `unstaged_new()` filters with `on_disk()`, so the drift message's "Not staged yet" list no longer names an untracked symlink `--write` gives no row — `.agent/scripts/generate_script_reference.sh:250` (1a6b8d70)

### Checks
- The new untracked-symlink case failed against the code before the fix (Results: 71 passed, 1 failed) and passes now.
- `tests/test_generate_script_reference.sh`: Results: 72 passed, 0 failed
- `generate_script_reference.sh --check`: exit 0
- `pre-commit run script-header-check --all-files`: Passed

## Local Review
**Status**: complete
**When**: 2026-12-07 15:26 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a48cbcf6b69f98221, resume 1 of 3)
**Verdict**: approved

**PR**: #715 at `64150091`
**Depth**: Light (reason: the fix commit 1a6b8d70 only, per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

unstaged_new() now applies the same on_disk() filter as write_scope, so the drift list names only what --write gives a row. The (e) case adds an untracked symlink and asserts it is not named. Checks: test_generate_script_reference.sh 72 passed, 0 failed; --check exit 0. Static analysis: shellcheck not installed here, so not run (pre-commit's shellcheck hook covers the test file).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 15:40 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Dispatch**: resumed (agent a5fce231f94ac4c26, resume 1 of 3)
**Reviews-read**: none

**PR**: #715 at `b88f138d`
**Sources**: 1 (Local Review @ `64150091`, Light, approved, 0 findings; no GitHub reviews or comments on the PR)
**Cross-source confirmations**: 0
**CI**: pending

### Findings
No open findings. The earlier suggestion (the "Not staged yet" list named an untracked symlink) was fixed in 1a6b8d70: `unstaged_new()` now filters with `on_disk()` (generate_script_reference.sh:257), and a test covers the case.

### False positives

## Implementation
**Status**: complete
**When**: 2026-12-07 15:43 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent afdda85f63d71ebdf, resume 2 of 3)

**PR**: #715 at `b398e4dc`
**Addressed**: CI failure at `95ed604b` (run 47911009183: `test_script_tests_hook_scope.sh`, 480 passed, 1 failed)
**Commits**: b398e4dc

### Actions
- [x] `test_generate_script_reference.sh` derives the real repo root without a ROOT_READERS entry. It now declares `.pre-commit-config.yaml` (the always_run stanza pin, which it needs to read from the real file), `.agent/scripts` and `.agent/knowledge` (case (h)'s `--check` on this checkout). `.pre-commit-config.yaml` was added to LITERAL_FILE_PREFIXES so it is checked as a file — `.agent/scripts/tests/test_script_tests_hook_scope.sh` (b398e4dc)

### Checks
- `tests/test_script_tests_hook_scope.sh`: test_script_tests_hook_scope: 489 passed, 0 failed
- `tests/test_generate_script_reference.sh`: Results: 72 passed, 0 failed
- `tests/test_skill_paths.sh`: test_skill_paths: 298 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-07 15:44 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a48cbcf6b69f98221, resume 2 of 3)
**Verdict**: approved

**PR**: #715 at `f4b29d55`
**Depth**: Light (reason: the fix commit b398e4dc only, per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

The ROOT_READERS entry matches what test_generate_script_reference.sh reads outside its sandbox: `.pre-commit-config.yaml` (line 477, the always_run pin) and, through case (h)'s `--check` on this checkout, the `.agent/scripts` headers (EXTRA lies under it too) and `.agent/knowledge/script_reference.md` (the convention path there is only printed, not read). Every other generator run uses `--root` on a temp tree. LITERAL_FILE_PREFIXES is matched by exact string equality, so adding `.pre-commit-config.yaml` affects only a prefix that is exactly that file: the file is checked as-is instead of as a `<prefix>/coverage-probe.txt` directory, and no other suite's directory prefixes change. Checks: test_script_tests_hook_scope.sh 489 passed, 0 failed (including the new suite's entry, coverage and derived-map lines).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 15:50 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Dispatch**: resumed (agent a5fce231f94ac4c26, resume 2 of 3)
**Reviews-read**: none

**PR**: #715 at `7885f417`
**Sources**: 1 (Local Review @ `f4b29d55`, Light, approved, 0 findings; no GitHub reviews or comments on the PR)
**Cross-source confirmations**: 0
**CI**: pending

### Findings
No open findings. The CI failure of run 47911009183 on `95ed604b` (`test_script_tests_hook_scope.sh`) was answered in b398e4dc, which gives `test_generate_script_reference.sh` its ROOT_READERS entry; the suite reports 489 passed, 0 failed. Run 47914777753 on `f4b29d55` was still in progress when triaged, so CI stays pending.

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-07 16:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner answered "Merge (Recommended)" for PR #715. Full CI passed on f4b29d55: validate.yml run 47914777753 (Lint with all suites, Adapter Contract, Documentation). The only commits after it are records.
