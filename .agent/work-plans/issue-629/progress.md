---
issue: 629
---

# Issue #629 — ros2_colcon setup --distro: suggestions deferred from pull request #627 (part 3b of #503)

## Issue Review
**Status**: complete
**When**: 2026-11-30 15:55 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #629

### Scope Assessment

**Well-scoped?** Yes. Nine small, file-and-line-named items from one merged PR (627), all in `ros2_colcon/adapter.sh`, its test file and two lines of `docs/manifest/design.md`; one PR fits. The diff is perhaps 60 lines of adapter code, 15 of design wording and 40 of tests.
**Right repo?** Yes. Workspace repo; every file named is workspace infrastructure.
**Serves**: Registry and adapters (a project's own build tool behind one dispatcher) and "A safeguard has to earn its cost" (a refusal must tell the truth about where to run) — `docs/design.md#registry-and-adapters`; the part's own rule lives in `docs/manifest/design.md` (the tool route).
**Design picture?** No change in how the parts fit. Item 1 and item 9 correct wording in `docs/manifest/design.md` (lines 182-183, 216, 225, 424), which is the same-change design update the issue already names; no owner question.
**Dependencies**: none open. Issue 503 (open, parent) deferred the same helper's quiet read (`adapter.sh:805`, its part 3); item 4 here is the same helper. Fixing both together is the smaller change (see Recommendations).

Each item checked against this branch (equals main with 627 merged):

| # | Still there? | Real? | Size |
|---|---|---|---|
| 1 | Yes: `design.md:216`, `adapter.sh:1054` unchanged. | Real. `adapter:180` calls `registry_require_root` on `--from` or `$PWD`; it refuses a directory that is neither inside the workspace checkout nor under a registered root (`_project_registry.sh:727-741`), before any adapter loads. | Words only: 2 lines plus the test assertion at `test_ros2_colcon.sh:3193` that pins the wrong hint text. |
| 2 | Yes: `adapter.sh:~872-880` (the `for x in "$real"/*/` loop). | Real. In `--dir` mode any real subdirectory except `worktrees` is taken as a distro, so `<root>/docs` gives "which is distro docs's". Only refuses; nothing runs. | Small: in `--dir` mode keep the match only if `_rc_tool_distros` lists it (set-aside copies count). The other verbs keep the design's deliberate "taken as one and refused" rule (`design.md:179-182`), so the check must be `--dir` only. One test. |
| 3 | Yes: `adapter.sh:1041` regex is `^[a-z0-9_]+$`, `worktrees` passes. | Real, but needs a manifest listing a distro named `worktrees`. Line 394 (init) has the same regex, the same collision. | Tiny: one `[ "$x" = worktrees ]` refusal before the regex, one test. Optionally the same for line 394 (host's call; it is init, not this issue). |
| 4 | Yes: `adapter.sh:821-826`. `head ... 2>/dev/null \|\| header=""` makes an unreadable file an empty header; an empty `d` (missing or empty `distro=`) takes the same `_RC_WT_NODISTRO` path. | Real; unusual state. Pre-existing helper, as triage said. | Small. See Recommendations on combining with 503's part-3 deferral. |
| 5 | Yes: `adapter.sh:1062` returns the tool's status as is. | Real. The tool's refusal at `add_distro.py:80-81` names a bare `repos-manifest sync --distro <x>`, which fails outside the root; the adapter has `_rc_tool_sync_step` (line 750) that prints the `cd <root> && ... sync --distro <x>` form. `design.md:228` documents "recorded with no resolved files" as passed through. | Small-medium: on a nonzero add-distro, print the adapter's sync step for `<x>` (worded for that case; must not claim it for a refusal like "manifest does not list x"), plus a stub test that records without resolving. The existing `TOOL_ADD_FAIL` stub resolves first, so a new stub mode is needed. |
| 6 | Yes: `adapter.sh:1058` (and 786). | Real: `grep -q` exiting early can SIGPIPE the producer under `set -o pipefail`, so a listed distro reads as absent. With a handful of distros the producer finishes first, so it rarely shows. | Tiny: `grep -xF "$x" >/dev/null` at 1058 and 786. |
| 7 | Yes: `adapter_setup` (about 1582-1590) only routes the exact two-argument `--distro <x>`; `setup --distro x --role r` falls to `_rc_setup_from_manifest`, whose "needs --manifest" check (about 1489-1491) comes before the set-up-already check at about 1509. | Real: the message points the user at the wrong fix. | Small: in `_rc_setup_from_manifest` check the route first (the 1509 refusal text already names `setup --distro <distro> alone`), one test. Mind that `setup --manifest ... --distro ...` on a set-up root keeps its present refusal. |
| 8 | Yes: `test_ros2_colcon.sh:3152-3250` (test starts at 3152, not 3159). | Real gaps: the `-x` loop asserts exit 2 only; no test for a worktree with no `distro=`, one recorded for `<x>` itself, or the tool not installed (`adapter.sh:1047-1050`). | Small-medium: four short cases; the worktree ones are the same fixtures as the nearby ones. Item 4's tests overlap the first two. |
| 9 | Yes: `design.md:424` says only "from outside every distro's directory"; `:225` omits that a set-aside copy counts as resolved (`adapter.sh` header line 91 says it does). | Real. | Words only. |

### Other places with the same wrong phrase or idea

The idea: "a call from outside the root is allowed". The dispatcher refuses any directory outside the workspace checkout and every registered root, for every verb, so the true places are the root, a distro or `<root>/worktrees/...` below it, the workspace checkout, or another registered root. Found by searching `docs`, `.agent`, `.claude`, `tools`, `README.md`, `AGENTS.md` for "outside the root", "from outside", "from anywhere", "anywhere":

- `docs/manifest/design.md:216` and `.agent/project_types/ros2_colcon/adapter.sh:1054` (item 1).
- `.agent/project_types/ros2_colcon/adapter.sh:121` (header, same sentence as 216: "the root, the workspace or outside the root").
- `.agent/project_types/ros2_colcon/adapter.sh:89` (header, distro rule 2: "the root itself, <root>/worktrees/..., outside the root"), and `docs/manifest/design.md:182-183` (the same rule 2 list, "A call from anywhere else (the root itself, `<root>/worktrees/...`, outside the root)"). Same wrong idea for every verb, not only `setup --distro`.
- `.agent/scripts/tests/test_ros2_colcon.sh:3193` asserts the wrong hint text and must change with line 1054.
- Not wrong: "from outside every distro's directory" (`adapter.sh:113`, `design.md:222`, `:423-424`, `docs/design.md:524` and its 2026-11-30 change-log row at 1282) means a directory in no distro, which includes the root and the workspace; `adapter.sh:748` ("anywhere" about the tool's sync, run in the root); ADR-0024 line 17 ("anywhere else on a root"). Skills (`.claude/skills`) and `.agent/knowledge` carry none. `tools/repos-manifest/docs/design.md:58` ("anywhere inside it") is about the tool, true.
- One nuance for the rewording: the guard judges `--from <dir>` when given, so `adapter --from <root> ...` run from an unrelated directory passes; "the call comes from" means the effective directory.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Verify before claiming / Document from source, not assumptions | Action needed | Item 1's wrong statement is on main in the design, the adapter header (lines 89, 121), the hint (1054) and the test that pins it (3193); fix all of them in the same change, not only the two named lines. |
| A safeguard has to earn its cost | OK | Items 2, 3, 4, 7 are refusals that say the wrong thing or miss a case; each fix is a few lines, and none adds a new check beyond the one named. |
| Keep one current design | OK | Items 1 and 9 are the design update; no section is restructured. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0016 (session roots and the user tier) | Yes | `registry_require_root` is the rule item 1 must describe truthfully. |
| ADR-0023 / ADR-0024 (session in a distro's directory; `session_distro`) | Yes | Items 2 and 4 touch the rule that the calling directory chooses the distro; ADR-0024 line 17 stays true. |
| ADR-0013 (progress timeline) | Yes | This entry; the follow-up deferrals of 627 are recorded there already. |

### Consequences

- Item 1 touches four non-code places beyond the two named lines (adapter header lines 89 and 121, design lines 182-183) and one test (3193).
- Item 4 plus 503's part 3 touches the header text of `_rc_tool_worktree_distro` (lines 802-811) and the 2135-2146 timeline claims ("no distro= falls through") that describe the current quiet behavior.
- Any user-visible change to a hint or refusal changes a `assert_contains` in `test_ros2_colcon.sh`; the issue's test list (item 8) should be done with them, not after.

### Order by what a user adding a second distro to a registered root hits

1. Item 1: the refusal's hint the first time `setup --distro` runs from the wrong place names a place that is refused too.
2. Item 5: a first sync cut short (network) is the likeliest real failure, and the re-run then hands out a command that fails.
3. Item 2: running from a non-distro directory under the root (`docs`, a stray directory) gets told it is a distro.
4. Item 7: adding `--role` by habit from `setup --manifest` muscle memory.
5. Item 4: an unreadable or empty `distro=` in a worktree; needs a hand-damaged file.
6. Item 3: needs a manifest with a distro called `worktrees`.
7. Item 6: only with many distros under pipefail.
8. Items 8 and 9: tests and wording, no user hit.

### Recommendations

- Fix item 1 first, in one commit, across every place listed above (design 182-183, 216; adapter header 89, 121; hint 1054; test 3193), naming the root, a distro below it, the workspace checkout and another registered root.
- Combine item 4 with the part-3 deferral of issue 503 (`adapter.sh:805`, "an unreadable `.worktree-repos` or an empty `distro=` is read quietly"): both are the first six lines of the same helper (`head ... || header=""`, the `[ -z "$d" ]` branch); the combined fix is one read-error refusal (exit 1, naming the file) and one distinction between a missing `distro=` (kept: older worktrees) and an empty one (refused as not a distro name), with the item 8 test cases beside it. Doing them apart means editing the helper twice and writing its tests twice. Close the 503 deferral line when it lands.
- One small pull request holds all nine plus the 503 deferral; order the commits as above (1, then 5, 2, 7, 4+503, 3, 6, then 8 and 9 with their code), each atomic.
- Host to decide (not widened here): whether item 3's `worktrees` refusal also goes to `init`'s name rule at `adapter.sh:394`; whether the manifest tool itself should refuse a distro named `worktrees` (the root cause; a tool change, so a separate issue); and whether `add-distro` refusals should print the tool's own sync step in the root form (tool-side fix for item 5).
- No owner question: every item is mechanism; wording choices follow the existing messages.

### Actions
- [ ] Item 1's wrong statement is on main in the design, the adapter header (lines 89, 121), the hint (1054) and the test that pins it (3193); fix all of them in the same change, not only the two named lines.
- [ ] Fix item 1 first, in one commit, across every place listed above (design 182-183, 216; adapter header 89, 121; hint 1054; test 3193), naming the root, a distro below it, the workspace checkout and another registered root.
- [ ] Combine item 4 with the part-3 deferral of issue 503 (`adapter.sh:805`, "an unreadable `.worktree-repos` or an empty `distro=` is read quietly"): both are the first six lines of the same helper; the combined fix is one read-error refusal (exit 1, naming the file) and one distinction between a missing `distro=` (kept: older worktrees) and an empty one (refused as not a distro name), with the item 8 test cases beside it. Close the 503 deferral line when it lands.
- [ ] One small pull request holds all nine plus the 503 deferral; order the commits as above (1, then 5, 2, 7, 4+503, 3, 6, then 8 and 9 with their code), each atomic.
- [ ] Host to decide (not widened here): whether item 3's `worktrees` refusal also goes to `init`'s name rule at `adapter.sh:394`; whether the manifest tool itself should refuse a distro named `worktrees` (a tool change, so a separate issue); and whether `add-distro` refusals should print the tool's own sync step in the root form (tool-side fix for item 5).
- [ ] No owner question: every item is mechanism; wording choices follow the existing messages.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 15:56 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; none changes what the work is for)
**After**: issue-actions
**Decision**: proceed

The Issue Review at `1604975b` finds all nine suggestions still real, no owner question, and one small pull request. The drive runs on the owner's go-ahead of 2026-11-30 ("While I'm testing the new code, I want you to keep orchestrating progress on the rest of the manifest work"); at pull request 627's merge question he chose to merge with the issue's first item deferred and marked "fix first".

Scope: the nine items, the first one first: the wrong "from outside the root" statement, in every place the review found it (`docs/manifest/design.md:216` and `:182-183`; `.agent/project_types/ros2_colcon/adapter.sh:1054`, `:89` and `:121`; the test asserting the wrong hint at `.agent/scripts/tests/test_ros2_colcon.sh:3193`), reworded to name what the dispatcher accepts (the root, the workspace checkout, another registered root; the guard judges `--from <dir>` when given). Taken in with item 4 because it is the same six lines of `_rc_tool_worktree_distro`: the suggestion issue 503's part 3 deferred on its own timeline (an unreadable `.worktree-repos`, or a hand-written empty `distro=`, read quietly as no distro recorded); a missing `distro=` stays accepted for older worktrees, an empty one and a read error are refused. Item 3's refusal of the reserved name `worktrees` also goes into the adapter's other name check for `setup --manifest` (the same rule a few hundred lines up), since it is the same rule in the same file.

Not in this pull request, noted for the hand-back: whether the manifest tool itself should refuse a distro named `worktrees`, and whether the tool's "already recorded" refusal should name a sync step that works from outside the root; both are the tool's and would be a separate issue.

Manifest work, lighter review level.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 16:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-629/plan.md` at `cc00885b`

One pull request, one commit per item in the order 1, 5, 2, 7, 4 (with 503's part-3 deferral), 3, 6, 8, 9, each fix with a test seen to fail first (items 1, 8 and 9 excepted as wording or coverage). Item 1 states the dispatcher's rule from `adapter:175-180` and `registry_require_root` and rewords six places; nine decisions are listed for veto; no owner question; nothing under `tools/repos-manifest/` changes.

## Plan Review
**Status**: complete
**When**: 2026-11-30 16:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #629 — ros2_colcon setup --distro: suggestions deferred from pull request #627 (part 3b of #503)
**Plan**: `.agent/work-plans/issue-629/plan.md` at `cc00885b`
**Branch**: `feature/issue-629`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Nine items plus 503's part-3 deferral, one PR, one commit each, in the Checkpoint's order. |
| Issue alignment | Needs work | All nine items and the Issue Review's actions are covered. Serves as written: "Registry and adapters ... `docs/design.md#registry-and-adapters`" (anchor checked, `docs/design.md:426`); it names a principle but no goal under `README.md#workspace-goals` (finding 10). |
| File targeting | Good | adapter.sh, test_ros2_colcon.sh, docs/manifest/design.md. The fourth file (503's progress.md) should go (finding 9). |
| Consequences | Good | Callers of the changed refusals checked below; none branches on the statuses that change. |
| Principle alignment | Needs work | "Verify before claiming": item 1's planned sentences are still not exactly true read as a user reads them (findings 1-3). Item 5's condition misses two of the tool's own wordings (finding 4). |
| ADR compliance | Good | ADR-0022 kept (no `config.yaml` read, nothing under `tools/`); ADR-0013: decision 7 conflicts with the records gate (finding 9). |
| ROS conventions | N/A | Workspace plan. |

What was checked against source: `.agent/scripts/adapter:175-180` (guard on `--from` or `$PWD`), `:81` (`WORKSPACE_ROOT` is the checkout whose `adapter` runs), `_project_registry.sh:727-741` (`registry_require_root`: physical path inside that checkout, or `registry_resolve_from_dir`, any registered root, any depth; a registry parse error returns 2, refused), `:637-659`; `adapter.sh` rule header 62-100, selector 849-930, `_rc_tool_worktree_distro` 813-835, `_rc_tool_setup_distro` 1039-1063, `_rc_setup_from_manifest` 1457-1500, `adapter_setup` 1582-1595, `_rc_distro` 362-398; `tools/repos-manifest/src/repos_manifest/add_distro.py` (every refusal and stop line); `_worktree_helpers.sh:479` (`${distro:+ distro=$distro}`); `worktree_create.sh:588-600`, `worktree_enter.sh:320-345`; `_resolve_work_plans_dir.sh:336-349`.

### Findings

1. **[Principle alignment / item 1, major]** "another registered root" in the hint (`adapter.sh:1054`), the header (`:89`, `:121`) and `design.md:182-183`, `:216` reads as "run the same call there". From inside another registered root a call without `--project` resolves THAT root's project (`registry_resolve_from_dir`, longest match), so it is true only with `--project <name>`, and only for a directory inside the root, not the root alone. Direction: write "the workspace checkout or a directory inside another registered root, with `--project <name>`" in all five places; the hint becomes `Run it from $root, or from the workspace checkout or another registered root with --project $(_rc_name): cd ... && ...` (the command after the colon unchanged).
2. **[Principle alignment / item 1, major]** The planned rule-2 list "the root itself, `<root>/worktrees/...`, the workspace checkout or another registered root; the dispatcher refuses any other directory" (`adapter.sh:89`, and the same list at `design.md:182-183`) is read as exhaustive and is not: a dot directory or a link directory under the root, and a worktree in the registered worktrees directory that records no `distro=`, also reach rule 2 and are accepted; and the worktrees directory is `worktrees=` wherever it is, not only `<root>/worktrees`. Direction: "otherwise (the root itself or a directory in it that rule 1 does not take, the registered worktrees directory outside a worktree that records a distro, or, with `--project`, the workspace checkout or another registered root; the dispatcher refuses a call from a directory inside neither the workspace checkout nor a registered root)".
3. **[Principle alignment / item 1, minor]** The added `design.md` sentence is true; make two words exact: "taken as physical paths (a symbolic link counts where it points)" and "the workspace checkout whose `.agent/scripts/adapter` is run (its own `worktrees/workspace/...` included)". Answers to the host's cases, from the source: a subdirectory of the workspace checkout, yes; a workspace worktree, yes (physically under the main checkout, `wt_workspace_base`); a registered project's worktree under its root, yes; a symlinked path, judged by its target. Not for this PR, for the hand-back: the guard uses `registry_resolve_from_dir`, not `registry_resolve_session_dir`, so a `worktrees=` directory outside both the root and the workspace is refused, while `adapter.sh:70` and `design.md:205` say "wherever it is"; a separate issue.
4. **[Principle alignment / item 5, major]** The planned condition "says distro <x> is already recorded, or that its first sync did not finish" misses two of the tool's own lines that name the bare sync (`add_distro.py:57`, `:178`, `:183`, `:103`): "distro <x> is recorded: run `repos-manifest sync --distro <x>` to finish" (mkdir or resolve error after recording) and "stopped by SIG...; run `repos-manifest sync --distro <x>` to finish" (exit 128+n). Direction: condition on what the tool prints, not on the case: "If the output above names `repos-manifest sync --distro <x>`, that step works from any directory as: cd <root> && <tool> sync --distro <x>". The stub's `TOOL_ADD_RECORDED` mode stays; assert the line in it, and not in the success case.
5. **[Consequences / item 2, minor]** Only the `--dir` branch changes (the loop is shared, so the filter must sit behind `[ "$mode" = --dir ]` and `_rc_tool_distros` be read once, outside the loop). The stay-case test covers `validate` only; add `session_distro` and `env` from `<root>/docs` (refused as on main), since `/start-task` and `worktree_create.sh` ask `session_distro`. Decision 2 is right: from `<root>/<y>/` with `<y>` recorded but not resolved, `setup --distro x` then runs `add-distro x` (or `sync x`) in the root, which is exactly what the argument names; no distro is chosen without a word, and `setup --distro y` from there behaves as today. Say that consequence in the header text, not only in the decision.
6. **[Consequences / item 4, good]** No ordinary state turns a working call into a refusal: no tool writes an empty `distro=` (`_worktree_helpers.sh:479` writes the field only when set); a worktree made before the field has none and stays as today; a workspace worktree has no `.worktree-repos` (single "." entry, `worktree_create.sh:1053-1058`) and is outside the project's worktrees directory anyway; another project's header is reached only inside this project's worktrees directory. Callers: `worktree_create.sh:592` exits 1 before anything is made (right); `worktree_enter.sh:330` enters with its note on any nonzero status (right); `/start-task` and `/run-issue` report the refusal; `dispatch_phase.sh`, `merge_pr.sh`, `worktree_remove.sh` do not call the adapter. Exit 1 matches the invalid-name `distro=` refusal beside it. Direction: in the `[[ "$header" == *" distro="* ]]` test, keep the project check first (as planned) so another project's empty field stays quiet.
7. **[Consequences / item 7, good]** No caller branches on the 2: `register_project.sh:1588-1590` runs `setup` bare or with `--manifest` on a root not set up. Exit 1 matches the existing `setup --manifest ... --distro ...` set-up-already refusal it shares text with.
8. **[File targeting / item 3, minor]** Nothing can be stranded: rule 1 already skips `<root>/worktrees`, so a tool distro named `worktrees` is unreachable by directory today, and on the bootstrap route `/opt/ros/worktrees` does not exist. The third place (`_rc_setup_from_manifest`) should return 2, like every other argument refusal in that function, and sit after the "needs --manifest" check; test it too (`setup --manifest <f> --distro worktrees` on a fresh root: exit 2, tool not run).
9. **[ADR compliance / decision 7, major]** Do not edit `.agent/work-plans/issue-503/progress.md` from this branch. The records gate refuses it: `records_path --write` needs `feature/issue-503` or a folder `issue-*-503` (`_resolve_work_plans_dir.sh:336-349`), so `progress_append.sh` exits 4 here; a hand edit is outside the contract and rewrites a dated review entry, and it can conflict with 503's own later entries. Direction: drop the fourth row of Files to Change and the ADR-0013 row's "deferral line closed"; say in the PR body that it closes the suggestion recorded at 503's Code Review (`adapter.sh:805`), and the host records it on 503's timeline from 503's worktree.
10. **[Issue alignment, minor]** `## Serves` names no README goal; add the goal (for example "Easy to use", `README.md#easy-to-use`: a refusal names a place that works) beside the design section.
11. **[Principle alignment / item 6, minor]** Several thousand directories is more than needed. The failure needs sort's output to pass the 64 KiB pipe buffer with the match in grep's first read: about 1000 `resolved/` directories with names of about 250 characters (the adapter's rule has no length limit; NAME_MAX is 255), the target sorting first, gives about 250 KB, fails on every run on the unfixed code and makes 1000 directories, not 10000. Keep the 20-run check local, not in the test. If the adapter's other checks reject such names, fall back to the plan's count.

None of these is an owner question: each is wording, a test, or a mechanism the host decides.

### Summary

The plan is sound in scope, order and method, and items 2, 3, 4, 7 change only refused or damaged calls as claimed. Item 1, the reason for the PR, still plans sentences a user would read wrongly (another root without `--project`, an exhaustive-looking list), item 5's condition misses two of the tool's lines, and decision 7 would hand-edit another issue's timeline that the records tools gate. Fix those directions and it is ready.

### Recommended Actions

- [ ] Item 1: "a directory inside another registered root, with `--project <name>`" in the hint, header 89/121 and design 182-183/216; the hint names `--project`.
- [ ] Item 1: rule 2's list rewritten so it is not read as exhaustive (dot/link directories in the root, the registered worktrees directory wherever it is); the design sentence says "physical" and which workspace checkout.
- [ ] Item 1: note for the hand-back that the guard refuses a `worktrees=` directory outside both the root and the workspace (separate issue).
- [ ] Item 5: condition the added line on the tool naming `repos-manifest sync --distro <x>`; assert it for the recorded, refuse and fail stubs, not for success.
- [ ] Item 2: filter only under `--dir`, `_rc_tool_distros` read once; stay-case tests for `session_distro` and `env` from `<root>/docs`; header states the recorded-not-resolved consequence.
- [ ] Item 3: third place returns 2, after the "needs --manifest" check, with its own test.
- [ ] Decision 7: drop the edit to `issue-503/progress.md`; record the closure in the PR body; the host marks 503's timeline from 503's worktree.
- [ ] Serves: add the README goal.
- [ ] Item 6: about 1000 directories with ~250-character names instead of several thousand.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 16:05 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: one plan review; its findings are concrete directions for the implementer, none an owner question)
**After**: plan
**Decision**: proceed

The Plan Review at `17022059` says needs-work, with eleven findings (four major) that each give the change to make and no owner question. The host answers `proceed` rather than `revise`: the scope stands, every finding is a direction the implementer can follow as written (the entry gives replacement wording for the item-1 sentences), and a revised plan would not be reviewed again under the manifest-work rule. Where the plan and a finding differ, the finding wins; the implement handoff quotes all eleven.

Host's choices: finding 9, the plan's decision 7 is dropped: nothing in `.agent/work-plans/issue-503/` is edited from this branch (the records gate would refuse it, and a hand edit rewrites a dated review entry); the pull request's body says it resolves that deferred suggestion. Finding 3's note that a `worktrees=` directory outside both the root and the workspace is refused by the dispatcher's guard, although the adapter's header and the design say "wherever it is", is not fixed here; it goes to the hand-back as a candidate for its own issue.

## Implementation
**Status**: complete
**When**: 2026-11-30 16:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-629 at `fcc8fabd`

Serves the README goal "Easy to use" (`README.md#easy-to-use`: a refusal names a place that works), beside `docs/design.md#registry-and-adapters`. Nine commits, one per item, in the order 1, 5, 2, 7, 4, 3, 6, 8, 9; the Plan Review's eleven findings applied as the host directed.

- Item 1 (`fa81c854`): the hint, header rule 2, the header's setup --distro text and `docs/manifest/design.md` (rule 2 list, setup --distro sentence) no longer say "from outside the root"; each says the workspace checkout or a directory inside another registered root, with `--project <name>`; rule 2's list is not exhaustive-looking; one design sentence states the dispatcher's guard (physical paths, the checkout whose `.agent/scripts/adapter` runs). The hint's assertion changed (failed on the unfixed adapter); two cases pin the dispatcher (another registered root with --project accepted, a directory in no root refused).
- Item 5 (`3fd099a7`): after any failed add-distro, one stderr line: "If the output above names `repos-manifest sync --distro <x>`, that step works from any directory as: cd <root> && <tool> sync --distro <x>". Stub mode `TOOL_ADD_RECORDED`; asserted for recorded, refuse and fail modes (failed before), not for success.
- Item 2 (`9312c34c`): in `--dir` mode only, rule 1 keeps a directory only when `_rc_tool_distros` lists it (read once); header and design say that from an unresolved `<root>/<y>/` setup --distro <x> adds or syncs exactly `<x>`. New `test_tool_setup_distro_from_a_plain_directory` (setup --distro cases failed before); stay-cases `validate`, `session_distro`, `env` from `<root>/docs` refuse as on main.
- Item 7 (`3202e6b7`): `setup --distro x --role/--with` on a set-up root gets the set-up refusal (exit 1) via `_rc_setup_already_refusal`; failed before (12 assertions). `setup --role` alone and the bootstrap route unchanged.
- Item 4 (`0fe6366b`): an unreadable `.worktree-repos` and an empty `distro=` are refused (exit 1) for every verb; no `distro=` field, another project's header, a zero-byte file behave as before. 25 assertions failed before. This resolves the suggestion issue 503's part 3 deferred on its timeline; nothing under `.agent/work-plans/issue-503/` was edited (for the PR body; the host records it on 503's timeline).
- Item 3 (`7d8c6baa`): `worktrees` refused in `_rc_tool_setup_distro` (exit 2), `_rc_setup_from_manifest` (exit 2, after "needs --manifest") and `_rc_distro` (exit 1); each has a test that failed before.
- Item 6 (`2036e1f3`): both `_rc_tool_distros | grep -qxF` become `grep -xF -- ... >/dev/null`. Test with 1000 resolved names of 250 characters, target first: failed 3 of 3 runs before, passed 20 of 20 after (loop run locally, not in the test).
- Item 8 (`ca0d284b`): four coverage additions; each checked by breaking its line once (name rule, `!=` compare, `-x` check, rule 1a fall-through), seen to fail, restored.
- Item 9 (`fcc8fabd`): design wording (its own distro; set-aside copies count); `docs/design.md#registry-and-adapters` read, no stale copy.

Departures from the plan, per the findings and the source: no edit to issue 503's progress.md (finding 9); item 5's line is printed on any failed add-distro and worded conditionally (finding 4); the TOOL_ADD_FAIL stub line now prints on stdout naming the sync, as the real tool's does.

Suites run (each on its own): `test_ros2_colcon.sh` "=== Results: 1521 passed, 0 failed, 0 skipped ==="; `test_adapter.sh` "=== Results: 267 passed, 0 failed ==="; `test_project_registry.sh` "=== Results: 423 passed, 0 failed ==="; `test_project_file.sh` "=== Results: 701 passed, 0 failed ==="; `test_register_project.sh` "419 passed, 0 failed"; `test_worktree_create.sh` "PASS: 113 FAIL: 0"; `test_script_tests_hook_scope.sh` "383 passed, 0 failed"; `check_design_anchors.sh` exit 0. The full pre-commit pass was left to the host.
