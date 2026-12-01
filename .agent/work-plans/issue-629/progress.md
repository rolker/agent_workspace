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

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 16:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-629 at `a986d62a`
**Base**: origin/main
**Depth**: Standard (reason: manifest work, adapter in use on the owner's machines; host asked for cross-model)
**Must-fix**: 1 | **Suggestions**: 10
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix (mechanical wording); under the host's manifest-work rule the one fix pass is not re-reviewed

Checked: `test_ros2_colcon.sh` on this branch, 1521 passed, 0 failed, 0 skipped (89 s); the new 1000-name test alone 1.1 s wall, 21 MB; shellcheck --severity=warning clean on both shell files; main's `| grep -qxF` pipeline with the test's 1000 names of 250 characters, standalone: match lost 20 of 20 runs, the branch's form found 20 of 20 (the adversarial reviewer's "test would pass on main" is not reproduced here and is dismissed).

The six item-1 sentences (header rule 2 at adapter.sh:96, header setup --distro at :132, the hint at :1104, design.md:185 rule-2 list, :200 the dispatcher sentence, :228 setup --distro) are true against `.agent/scripts/adapter:175-180`, `registry_require_root` (`_project_registry.sh:727`) and `_rc_tool_distro_select`; design.md:445 too.

Dismissed: Codex's race (a first resolve of `<y>` finishing during `setup --distro <x>` from `<root>/<y>/`): accepting a call from an unresolved `<y>` is item 2's intended change (Plan Review finding 5). Gemini's newline-in-a-directory-name, hand-edited `distro=worktrees`, `_rc_root` failing inside a message, custom in-root `worktrees=` name collision (pre-existing): not reachable by ordinary state or outside this diff.

### Findings
- [x] (must-fix) The reserved-name wording says more than is true: `<root>/worktrees` "holds the root's package worktrees" / "is where they are made" is false when the registry's `worktrees=` names another directory (`registry_worktree_dir`), and the header's "a name the adapter refuses for a distro" is false on the tool route (rule 2 and 1a accept a `resolved/worktrees/` or `distro=worktrees`); say `<root>/worktrees` is the default worktrees directory and one rule 1 never takes for a distro's, and that the three named places refuse it — `.agent/project_types/ros2_colcon/adapter.sh:424-427`, `:68-70`, `docs/manifest/design.md:238`
- [x] (suggestion) The new test was inserted between the "Round 2 ... suggestion 1" comment and the test it describes; move the comment down to `test_tool_distros_counts_each_name_globbed` — `.agent/scripts/tests/test_ros2_colcon.sh:4101-4109` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Item 7's refusal (`setup --distro x --role r` on a set-up root) prints `sync --distro <x>` for a distro that is usually not added yet (or a bad or reserved name), a step that fails; give the bare sync step there, or check the name first — `.agent/project_types/ros2_colcon/adapter.sh:1559-1561` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) On a set-up root `setup --manifest m --distro worktrees` gets the reserved-name refusal (exit 2) before the more useful "set up already" (exit 1); put the reserved check after the route check — `.agent/project_types/ros2_colcon/adapter.sh:1566` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) "which `setup --manifest` and the bootstrap route's distro refuse too; exit 2" reads as if the bootstrap route exits 2; it exits 1 (`_rc_distro`) — `docs/manifest/design.md:238-240` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The another-registered-root case forces the tool to fail and discards the adapter's status; add the successful path (exit 0, add-distro logged) — `.agent/scripts/tests/test_ros2_colcon.sh:3242` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) One `mkdir` with ~1000 long paths (~350 KB of arguments; ARG_MAX here 2 MB) can hit E2BIG on a small stack; create in batches — `.agent/scripts/tests/test_ros2_colcon.sh:4124` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The second unreadable-file case guards on `id -u` rather than `[ -r ]`, prints no SKIPPED line, and asserts no message — `.agent/scripts/tests/test_ros2_colcon.sh:4513-4518` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The unreadable refusal runs before the `project=` check, so another project's unreadable worktree in a shared `worktrees=` directory now refuses this project's call; say so in the comment (the project is read from the file) — `.agent/project_types/ros2_colcon/adapter.sh:854` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) A comment line of ~130 characters left unwrapped — `.agent/project_types/ros2_colcon/adapter.sh:886` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) Outside the diff: `_rc_is_optional_layer` / `_rc_is_optional_repo` still end a pipeline in `grep -q` under pipefail, the hazard item 6 fixed (small files, unlikely) — `.agent/project_types/ros2_colcon/adapter.sh:331-343` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### Cross-model
- Gemini: ran, complete; one must-fix claimed (item 7 path, downgraded to suggestion: the set-up refusal is right, only its sync step is weak), six suggestions, two kept.
- Codex: ran, complete; one must-fix claimed (race, dismissed as item 2's intended behaviour), two test suggestions kept.

## Implementation
**Status**: complete
**When**: 2026-11-30 16:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-629 at `d799e6cc`
**Addressed**: Local Review (Pre-Push) at `a986d62a` (2026-11-30 16:37 -05:00)
**Commits**: d799e6cc

### Actions
- [x] (must-fix) Reserved-name wording said more than is true; words only, plus the two test assertions of the refusal message — `.agent/project_types/ros2_colcon/adapter.sh:68-73`, `:425-432`, `docs/manifest/design.md:238-243`, `.agent/scripts/tests/test_ros2_colcon.sh:3190,4719`. Final sentences:
  - adapter header: "worktrees (<root>/worktrees is the default worktrees directory, the one used when the registry line has no worktrees=; three places refuse the name for a distro: setup --distro, setup --manifest ... --distro and the bootstrap route's distro check, _rc_distro; rules 1a and 2 below still take a recorded distro=worktrees or a resolved/worktrees/)"
  - _rc_reserved_distro_refusal comment: "<root>/worktrees is the default worktrees directory (the one used when the registry line has no worktrees=), and rule 1 of the header never takes a directory of that name for a distro's. Called by the three places that check a name the user gives: setup --distro, setup --manifest ... --distro and _rc_distro (the bootstrap route)."
  - refusal message: "ERROR: $1: 'worktrees' is reserved: <root>/worktrees is the default worktrees directory, so a distro cannot have that name"
  - design.md: "not `worktrees`: `<root>/worktrees` is the default worktrees directory, the one used when the registry line has no `worktrees=`, and the distro-directory rule never takes a directory of that name for a distro; `setup --manifest ... --distro` and the bootstrap route's distro check refuse the name too, while the rules after the distro-directory rule still take a recorded `distro=worktrees` or a `resolved/worktrees/`"
  - Searched `git diff origin/main...HEAD` for other worktrees-directory or reserved-name sentences: the rest say "the registered worktrees directory", which is accurate; none changed.
- [x] (suggestion) test comment placement — `test_ros2_colcon.sh:4101-4109` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) item 7 refusal's sync step — `adapter.sh:1559-1561` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) reserved check before route check — `adapter.sh:1566` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) bootstrap route exit status wording — `docs/manifest/design.md:238-240` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) another-registered-root successful path — `test_ros2_colcon.sh:3242` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) mkdir batching — `test_ros2_colcon.sh:4124` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) unreadable-file case guard — `test_ros2_colcon.sh:4513-4518` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) unreadable refusal before project= check, comment — `adapter.sh:854` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) unwrapped comment line — `adapter.sh:886` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) grep -q under pipefail outside the diff — `adapter.sh:331-343` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: === Results: 1521 passed, 0 failed, 0 skipped ===
- `bash .agent/scripts/tests/test_adapter.sh`: === Results: 267 passed, 0 failed ===
- `.agent/scripts/check_design_anchors.sh`: exit 0, no output
- Full pre-commit pass left to the host; commits made with SKIP=validate-script-tests. Not pushed.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 16:46 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass, no second round)
**After**: publish
**Decision**: publish

Written by the host where `next` would start a second pre-push review round (`action=review-code` after the one fix pass's `## Implementation` at `60a9fa2e`), under the manifest-work rule in `.agent/knowledge/host_standing_rules.md`. The fix pass (commit `d799e6cc`, words only) fixed the review's one must-fix: the new text about the reserved name `worktrees` claimed more than is true (it said `<root>/worktrees` "holds the root's package worktrees" and that the adapter "refuses" the name for a distro; now: it is the default worktrees directory, rule 1 never takes a directory of that name, and three named places refuse the name). After it, on the host's direction, one more words-only commit (`65ae664b`) made the design sentence say which of those refusals exit 2 and which exits 1; that was the review's suggestion 4, fixed here rather than deferred because this pull request exists to remove a false statement. The branch is current with main. The host's full pre-commit pass ran on `65ae664b` with no SKIP: every hook passed, the script suites included (exit 0).

The review found all six reworded sentences of the issue's first item true against the dispatcher and the adapter's selection rules.

The review's ten suggestions, deferred by the fix pass, for the findings question and the one follow-up issue (the fourth is resolved by `65ae664b` and is carried only as resolved):

- The new test sits between a "Round 2... suggestion 1" comment and the test that comment describes; move the comment — `.agent/scripts/tests/test_ros2_colcon.sh:4101-4109`
- On a root that is already set up, the "set up already" refusal for `setup --distro <x> --role/--with` prints `sync --distro <x>`, a distro that is usually not added yet or may be a bad or reserved name; give the bare sync step, or check the name first — `.agent/project_types/ros2_colcon/adapter.sh:1559-1561`
- On a set-up root, `setup --manifest m --distro worktrees` hits the reserved-name refusal (exit 2) before the more useful "set up already" refusal (exit 1) — `.agent/project_types/ros2_colcon/adapter.sh:1566`
- (resolved by `65ae664b`) The design sentence read as if the bootstrap route exits 2; it exits 1 — `docs/manifest/design.md:238-240`
- The another-registered-root test covers only the failing path; the success path (exit 0) is not asserted — `.agent/scripts/tests/test_ros2_colcon.sh:3242`
- One `mkdir` gets about 350 KB of arguments; create the directories in batches — `.agent/scripts/tests/test_ros2_colcon.sh:4124`
- The unreadable-file case checks `id -u` instead of `[ -r ]`, prints no SKIPPED line and asserts no message — `.agent/scripts/tests/test_ros2_colcon.sh:4513-4518`
- The unreadable-file refusal runs before the `project=` check, so another project's unreadable worktree in a shared `worktrees=` directory now refuses this project's call; say so in the comment — `.agent/project_types/ros2_colcon/adapter.sh:854`
- A comment line of about 130 characters was left unwrapped — `.agent/project_types/ros2_colcon/adapter.sh:886`
- Outside the diff: `_rc_is_optional_layer` and `_rc_is_optional_repo` still end a pipeline in `grep -q` under pipefail, the hazard item 6 fixed elsewhere; the files are small — `.agent/project_types/ros2_colcon/adapter.sh:331-343`

Also for that issue or their own, from the plan review and the implement pass, none fixed here: the dispatcher's guard refuses a `worktrees=` directory outside both the root and the workspace, while the adapter's header and the design say "wherever it is"; the manifest tool could itself refuse a distro named `worktrees`; the tool's "already recorded" hint could name a sync step that works from outside the root.

Outside reviewers: Gemini ran (one must-fix rating downgraded to a suggestion; two suggestions kept). Codex ran (its must-fix, a race, dismissed as the change's intended behaviour; two test suggestions kept). Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Local Review
**Status**: complete
**When**: 2026-11-30 16:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #630 at `591a5238`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 2

Codex ran alone (about 37 s, EXIT=0) on the pull request's title, URL and final diff; no earlier entry or finding was read or passed. Copilot: not requested (owner, 2026-11-30). Lead check of every changed sentence in docs/manifest/design.md, the adapter header and the adapter's messages against the code: all true except the must-fix below; no verb that worked on main from an ordinary state refuses or prints differently beyond the changes the description lists. Codex's must-fix on the `--dir` listing downgraded (a `sort` failure only; `_rc_tool_usable` has already checked resolved/ is readable, and the outcome is a missed refusal, not a change to another distro); its note on issue 503's progress.md checkbox dismissed (outside this diff).

### Findings
- [x] (must-fix) The set-up refusal, now also printed for `setup --distro <x> --role/--with` with no --manifest, says "Setup with no arguments runs the tool's sync there: cd <root> && <tool> sync --distro <x>"; setup with no arguments syncs the calling directory's distro (`_rc_tool_sync` with no argument), not <x>, and for an <x> not yet recorded that command fails. Name the sync step without the given distro, or say it is the step for <x> once recorded — `.agent/project_types/ros2_colcon/adapter.sh:1500` (reached from :1566)
- [x] (suggestion) In `--dir` mode `known="$(_rc_tool_distros)"` ignores the listing's status (errexit is off under `|| return 1`); a failed listing would let a call from a resolved distro's directory pass as from no distro. Refuse when the listing fails — `.agent/project_types/ros2_colcon/adapter.sh:919` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The new sentence "A .worktree-repos there that cannot be read ... is refused" holds for a regular file only: the `-f` gate passes a dangling link or a directory of that name as no record (the workspace's worktree scripts use the same `-f` test). Say "an unreadable file", or refuse a non-file entry — `.agent/project_types/ros2_colcon/adapter.sh:859` (sentence at :97, and docs/manifest/design.md:216) (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

## Implementation
**Status**: complete
**When**: 2026-11-30 16:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a8a0b965c77da254c, resume 2 of 3)

**PR**: #630 at `75430168`
**Addressed**: Local Review at `591a5238` (2026-11-30 16:49 -05:00)
**Commits**: 75430168

### Actions
- [x] (must-fix) The set-up refusal printed `sync --distro <x>` for the --distro given, while setup with no arguments syncs the calling directory's distro — `.agent/project_types/ros2_colcon/adapter.sh:1498-1504` (callers :1568, :1595 no longer pass the distro). Final message: "ERROR: <root> is set up already (it holds .repos-manifest/): the manifest tool's init is for a directory that is not set up yet. Setup with no arguments runs the tool's sync there, for the distro the directory it is run from chooses: .agent/scripts/adapter --project <name> setup; to add a distro it does not have yet, run setup with --distro <distro> alone: .agent/scripts/adapter --project <name> setup --distro <distro>". The `--manifest` caller printed the same false step on main; the rewording fixes both. New assertions (`test_ros2_colcon.sh:3333-3335`, `:4751-4753`): the new text, and no `sync --distro <x>` in either refusal; they failed before the fix (8 FAIL), pass after. `docs/manifest/design.md` does not repeat the claim; unchanged.
- [x] (suggestion) `--dir` mode ignores a failed listing — `adapter.sh:919` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) "cannot be read" holds for a regular file only — `adapter.sh:859`, `:97`, `docs/manifest/design.md:216` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: === Results: 1528 passed, 0 failed, 0 skipped ===
- `bash .agent/scripts/tests/test_adapter.sh`: === Results: 267 passed, 0 failed ===
- `bash .agent/scripts/tests/test_register_project.sh` (it checks set-up refusals too): test_register_project: 419 passed, 0 failed
- `.agent/scripts/check_design_anchors.sh`: exit 0
- Full pre-commit pass left to the host; commits with SKIP=validate-script-tests. Not pushed.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 16:56 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass after the cold read, no PR-mode re-review)
**After**: publish
**Decision**: publish

Written by the host where `next` would start a PR-mode re-review (`action=review-code` after the fix pass's `## Implementation` at `caf92136`), under the manifest-work rule in `.agent/knowledge/host_standing_rules.md`: the cold read (Local Review at `091ffd41`, Codex) was not approved, with one must-fix; that fix pass ran; triage follows and brings the result to the owner with the merge question. The must-fix: the set-up refusal (`_rc_setup_already_refusal`, `.agent/project_types/ros2_colcon/adapter.sh:1500`) said "Setup with no arguments runs the tool's sync there" and printed `sync --distro <x>` for the distro the refused call gave, which is false (setup with no arguments syncs the calling directory's distro) and, for a distro not yet added, a command that fails. Main printed the same false step for `setup --manifest ... --distro`; the rewording (commit `75430168`) fixes both callers: the message now names `setup` with no arguments and `setup --distro <distro>`, and prints no sync command. Its new assertions failed before the fix (8) and pass after; `test_ros2_colcon.sh`: 1528 passed, 0 failed. The first code review had raised this message as its suggestion 2; the cold read's lead raised it to a must-fix as a false statement in changed text.

The cold read's two suggestions, deferred by the fix pass, for the findings question and the one follow-up issue, with the nine still open from the pre-push review (listed in the earlier publish checkpoint; its second, on this same message, is now resolved):

- In `--dir` mode, `known="$(_rc_tool_distros)"` ignores whether the listing failed (errexit is off there); only a failing `sort` triggers it and the result would be a missed refusal — `.agent/project_types/ros2_colcon/adapter.sh:919`
- The sentence "A .worktree-repos ... that cannot be read ... is refused" is true only for a regular file: the `-f` test treats a broken symbolic link, or a directory of that name, as no record — `.agent/project_types/ros2_colcon/adapter.sh:859`, `:97`, `docs/manifest/design.md:216`

Outside reviewers: Gemini and Codex ran in the one pre-push round; the cold read's agent was Codex, with substance (the must-fix); Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Integrated Review
**Status**: complete
**When**: 2026-11-30 17:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #630 at `7c65029e`
**Sources**: 3 (Local Review (Pre-Push) @ `a986d62a` via the host's first publish Checkpoint; Local Review @ `591a5238` (Codex cold read) via the second publish Checkpoint; this triage's own read of commit `75430168`, which no reviewer read), CI rollup
**Cross-source confirmations**: 0
**CI**: pending

No pull-request reviews or conversation comments (Copilot not requested: owner, 2026-11-30). CI at the time of writing: Lint (pre-commit), Validate Adapter Contract and Validate Documentation pass on both runs; the two repos-manifest test jobs (Python 3.10, 3.14) still pending on both runs; the caller re-checks before the merge checkpoint.

The fix at `75430168`, read here: the new refusal, for both callers (`_rc_setup_from_manifest`'s no-`--manifest` branch at adapter.sh:1567 and its set-up check at :1594; `adapter_setup` sends every call with arguments other than `--distro <x>` alone there), reads "Setup with no arguments runs the tool's sync there, for the distro the directory it is run from chooses: .agent/scripts/adapter --project <name> setup; to add a distro it does not have yet, run setup with --distro <distro> alone: .agent/scripts/adapter --project <name> setup --distro <distro>". The old false `sync --distro <x>` is gone, and the second command works as printed from the workspace checkout. The first does not: reproduced in a sandbox with the suite's helpers (two-distro root fakefox+fakefox2, the refusal from `setup --distro fakefox2 --role dev`, then the printed `.agent/scripts/adapter --project toolsys setup` run from the workspace checkout): exit 1, "holds several distros (fakefox, fakefox2), and the call comes from <workspace>, which is in none of them", tool not run. The relative path resolves only in the workspace checkout, which is no distro's directory, so on a root with several distros the printed step never runs as printed (from the root: exit 127, no such file). It works on a one-distro root (rule 2). With nothing resolved, `_rc_tool_sync` syncs every recorded distro, which "the distro the directory chooses" does not say either.

### Findings
- [x] (must-fix, triage read of `75430168`) The set-up refusal's first step fails as printed on a root with several distros: `.agent/scripts/adapter --project <name> setup` resolves only from the workspace checkout, which chooses no distro, so `_rc_tool_distro_select --sync` refuses (exit 1, reproduced). Print a form that works, e.g. `cd <root>/<distro> && <WORKSPACE_ROOT>/.agent/scripts/adapter --project <name> setup` or with `--from <root>/<distro>` (as :1110 prints the absolute dispatcher path), say that with one distro, or none resolved, the call's directory does not matter, and add a test that runs the printed step on a two-distro root — `.agent/project_types/ros2_colcon/adapter.sh:1503`, tests `.agent/scripts/tests/test_ros2_colcon.sh:3333-3335`, `:4751-4753`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Move the "Round 2 ... suggestion 1" comment down to the test it describes — `.agent/scripts/tests/test_ros2_colcon.sh:4106` (test at :4141)
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) On a set-up root `setup --manifest m --distro worktrees` gets the reserved-name refusal (exit 2) before "set up already" (exit 1); put the reserved check after the route check — `.agent/project_types/ros2_colcon/adapter.sh:1574`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The another-registered-root case asserts only the failing add-distro; add the success path (exit 0) — `.agent/scripts/tests/test_ros2_colcon.sh:3242`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) One `mkdir` with ~1000 long paths (~350 KB of arguments); create in batches — `.agent/scripts/tests/test_ros2_colcon.sh:4127`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The second unreadable-file case guards on `id -u` rather than `[ -r ]`, prints no SKIPPED line, asserts no message — `.agent/scripts/tests/test_ros2_colcon.sh:4516-4521`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The unreadable refusal runs before the `project=` check, so another project's unreadable worktree in a shared `worktrees=` directory refuses this project's call; say so in the comment — `.agent/project_types/ros2_colcon/adapter.sh:859-861`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Comment line of 130 characters left unwrapped — `.agent/project_types/ros2_colcon/adapter.sh:892`
- [ ] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Outside the diff: `_rc_is_optional_layer` / `_rc_is_optional_repo` still end a pipeline in `grep -q` under pipefail — `.agent/project_types/ros2_colcon/adapter.sh:331-343`
- [ ] (suggestion, Local Review @ `591a5238`, Codex) In `--dir` mode `known="$(_rc_tool_distros)"` ignores a failed listing; refuse when it fails — `.agent/project_types/ros2_colcon/adapter.sh:919`
- [ ] (suggestion, Local Review @ `591a5238`, Codex) "A .worktree-repos ... that cannot be read ... is refused" holds for a regular file only (the `-f` gate passes a dangling link or a directory as no record) — `.agent/project_types/ros2_colcon/adapter.sh:859`, `:97`, `docs/manifest/design.md:216`

Noted, not this pull request (from the first publish Checkpoint): the dispatcher's guard refuses a `worktrees=` directory outside both the root and the workspace while the adapter header and design say "wherever it is"; the manifest tool could itself refuse a distro named `worktrees`; the tool's "already recorded" hint could name a sync step that works from outside the root.

### False positives
- None this round. (Resolved, not carried: pre-push suggestion 2, the `sync --distro <x>` step, by `75430168`; pre-push suggestion 4, the exit-status wording, by `65ae664b`.)

## Checkpoint
**Status**: complete
**When**: 2026-11-30 17:08 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (a must-fix is open; a must-fix is fixed before the merge question)
**After**: findings
**Decision**: address

The Integrated Review at `93d9f14c` (CI pending when written: three checks passed, the two tool-test jobs still running) has one open must-fix, from triage's own read of the unreviewed fix `75430168`: the reworded set-up refusal prints `.agent/scripts/adapter --project <name> setup` as what to run, and that command fails as printed on a root with several distros (from the workspace checkout the adapter refuses, the call being in none of the distros; from the root the relative path does not exist). Triage reproduced it on a two-distro root. The sentence "for the distro the directory it is run from chooses" also leaves out the case where nothing is resolved.

This is the third statement in this pull request found to claim more than is true, each in text written to correct the one before. The host's direction for the fix, to end that: the refusal makes fewer claims. It keeps the fact (the root is set up already; the tool's `init` is for a directory that is not set up yet) and gives one way forward that the code already prints correctly elsewhere: how to add a distro, in the same form as the hint of `_rc_tool_setup_distro` (run from the root, with the workspace's adapter by its absolute path and `--project`). The sentence about what `setup` with no arguments does, and its command, are removed, not reworded. A test runs the printed command on a two-distro root.

## Implementation
**Status**: complete
**When**: 2026-11-30 17:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a8a0b965c77da254c, resume 3 of 3)

**PR**: #630 at `89dfef67`
**Addressed**: Integrated Review at `7c65029e` (2026-11-30 17:08 -05:00)
**Commits**: 89dfef67

### Actions
- [x] (must-fix) The set-up refusal's first step failed as printed (relative path; from the workspace refused on a root with several distros) — `.agent/project_types/ros2_colcon/adapter.sh` `_rc_setup_already_refusal`, new helper `_rc_setup_distro_cmd` shared with `_rc_tool_setup_distro`'s hint (hint text unchanged). The sentence on setup with no arguments is removed. Final message: "ERROR: <root> is set up already (it holds .repos-manifest/): the manifest tool's init is for a directory that is not set up yet. To add a distro it does not have yet: cd <root> && <workspace>/.agent/scripts/adapter --project <name> setup --distro <distro>" (both paths through `printf '%q'`; `<distro>` is a literal placeholder).
  Clause by clause, for both callers (`_rc_setup_from_manifest`'s `--distro`-without-`--manifest` branch and its set-up-root check):
  - "<root> is set up already (it holds .repos-manifest/)": both callers print it only when `_rc_route` is `tool`, which it is exactly when `<root>/.repos-manifest` exists or is a link.
  - "the manifest tool's init is for a directory that is not set up yet": the adapter runs init only past that check, on a root without `.repos-manifest/`; on a set-up root both callers refuse before init.
  - "To add a distro it does not have yet: cd <root> && <workspace>/.agent/scripts/adapter --project <name> setup --distro <distro>": after the `cd`, the dispatcher's guard passes (the call is from a registered root); `adapter_setup` with exactly `--distro <x>` on the tool route goes to `_rc_tool_setup_distro`; from the root itself, rules 1 and 1a choose no distro, so there is no conflict with `<x>`; an `<x>` not under `resolved/` gets the tool's `add-distro <x> --yes`. `<workspace>` is the `WORKSPACE_ROOT` of the adapter that printed it, an absolute path. Tested by running the printed command.
  Tests (`.agent/scripts/tests/test_ros2_colcon.sh`): the new text asserted for both callers; "Setup with no arguments" and " .agent/scripts/adapter" (bare relative path) asserted absent; new: the printed command taken from the refusal's output, `<distro>` replaced, run from the root: two-distro root, fakefox2 → exit 0, `sync --distro fakefox2`; one-distro root, fakefox2 → exit 0, `add-distro fakefox2 --yes`. Before the fix (adapter at HEAD~ with the new tests): 18 FAIL, both run-as-printed tests among them.
- Suggestion boxes 1-10 of the Integrated Review: left open, not ticked, as the host directed (they go to the follow-up issue at the merge).

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: === Results: 1538 passed, 0 failed, 0 skipped ===
- `bash .agent/scripts/tests/test_adapter.sh`: === Results: 267 passed, 0 failed ===
- `bash .agent/scripts/tests/test_register_project.sh`: test_register_project: 419 passed, 0 failed
- `.agent/scripts/check_design_anchors.sh`: exit 0
- shellcheck ran through the commit hook (passed); full pre-commit pass left to the host. Not pushed.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 17:16 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass, no PR-mode re-review)
**After**: publish
**Decision**: publish

Written by the host where `next` would start a PR-mode re-review after the fix pass's `## Implementation` at `90b9b68c`, under the manifest-work rule; triage follows and reads the fix. The fix (commit `89dfef67`) follows the host's direction of the previous checkpoint: the set-up refusal makes fewer claims. It now reads: "ERROR: <root> is set up already (it holds .repos-manifest/): the manifest tool's init is for a directory that is not set up yet. To add a distro it does not have yet: cd <root> && <workspace>/.agent/scripts/adapter --project <name> setup --distro <distro>". The sentence about `setup` with no arguments is removed. The command comes from one helper shared with the hint of `_rc_tool_setup_distro`, whose printed text is unchanged. New tests take the command from the refusal's output and run it: on a two-distro root it exits 0 through the stub tool's `sync --distro`, on a one-distro root through `add-distro <x> --yes`; with the earlier code the new tests failed (18 failures). `test_ros2_colcon.sh`: 1538 passed, 0 failed, 0 skipped.

The ten suggestion boxes of the Integrated Review at `93d9f14c` stay open for the findings question and the one follow-up issue.

## Integrated Review
**Status**: complete
**When**: 2026-11-30 17:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a25055dcf70f8987f, resume 1 of 3)
**Reviews-read**: none

**PR**: #630 at `9adcd465`
**Sources**: 2 (this triage's read and runs of commit `89dfef67`, which no reviewer read; the carried suggestions of Local Review (Pre-Push) @ `a986d62a` and Local Review @ `591a5238` via the previous Integrated Review), CI rollup
**Cross-source confirmations**: 0
**CI**: pending

CI on `9adcd465` when this entry was written (the run was ended by the caller before the checks settled): Lint (pre-commit): pending; repos-manifest tests (#267 prototype) (Python 3.10): pending; repos-manifest tests (#267 prototype) (Python 3.14): pending; Validate Adapter Contract: pending; Validate Documentation: pass. The previous head `7c65029e` settled all-pass (Lint, Validate Adapter Contract, Validate Documentation, repos-manifest tests 3.10 and 3.14, both runs). The caller re-checks before the merge checkpoint.

The fix at `89dfef67`, read and run here. The set-up refusal now reads "ERROR: <root> is set up already (it holds .repos-manifest/): the manifest tool's init is for a directory that is not set up yet. To add a distro it does not have yet: cd <root> && <workspace>/.agent/scripts/adapter --project <name> setup --distro <distro>". On sandbox roots from the suite's helpers, the refusal was taken from both callers (`setup --distro fakefox3 --role dev`, the no-`--manifest` branch; `setup --manifest <m> --distro fakefox2`, the set-up check), and the printed command, with `<distro>` replaced, was run in a fresh `env -i` bash from a new directory that is not the root. One-distro root (fakefox): with fakefox2 or fakefox3 (absent), exit 0, the tool's `add-distro <d> --yes` in the root. Two-distro root (fakefox, fakefox2): with fakefox3 (absent), exit 0, add-distro; with fakefox2 (present), exit 0, its `sync --distro fakefox2`, which the message does not deny. Every clause is true: the refusal fires only on the tool route (`_rc_route`: the root holds `.repos-manifest`), init is for a directory not set up, and the command adds a distro from any directory. `_rc_tool_setup_distro`'s hint, from `<root>/fakefox` with `--distro fakefox2`, printed byte-for-byte the old form (`cd %q && %q/.agent/scripts/adapter --project <name> setup --distro <x>`), the helper's printf matching the old `printf '%q'` pieces. Nothing else changed: `git diff 7c65029e..HEAD` touches the adapter (the helper, the two messages, the comment), the test file and progress.md only. No must-fix found.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Move the "Round 2 ... suggestion 1" comment down to the test it describes — `.agent/scripts/tests/test_ros2_colcon.sh:4106` (test at :4141) (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) On a set-up root `setup --manifest m --distro worktrees` gets the reserved-name refusal (exit 2) before "set up already" (exit 1); put the reserved check after the route check — `.agent/project_types/ros2_colcon/adapter.sh:1574` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The another-registered-root case asserts only the failing add-distro; add the success path (exit 0) — `.agent/scripts/tests/test_ros2_colcon.sh:3242` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) One `mkdir` with ~1000 long paths (~350 KB of arguments); create in batches — `.agent/scripts/tests/test_ros2_colcon.sh:4127` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The second unreadable-file case guards on `id -u` rather than `[ -r ]`, prints no SKIPPED line, asserts no message — `.agent/scripts/tests/test_ros2_colcon.sh:4516-4521` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) The unreadable refusal runs before the `project=` check, so another project's unreadable worktree in a shared `worktrees=` directory refuses this project's call; say so in the comment — `.agent/project_types/ros2_colcon/adapter.sh:859-861` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Comment line of 130 characters left unwrapped — `.agent/project_types/ros2_colcon/adapter.sh:892` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review (Pre-Push) @ `a986d62a`) Outside the diff: `_rc_is_optional_layer` / `_rc_is_optional_repo` still end a pipeline in `grep -q` under pipefail — `.agent/project_types/ros2_colcon/adapter.sh:331-343` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review @ `591a5238`, Codex) In `--dir` mode `known="$(_rc_tool_distros)"` ignores a failed listing; refuse when it fails — `.agent/project_types/ros2_colcon/adapter.sh:919` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)
- [x] (suggestion, Local Review @ `591a5238`, Codex) "A .worktree-repos ... that cannot be read ... is refused" holds for a regular file only (the `-f` gate passes a dangling link or a directory as no record) — `.agent/project_types/ros2_colcon/adapter.sh:859`, `:97`, `docs/manifest/design.md:216` (deferred: owner, 2026-11-30: Merge; follow-up issue 631)

(Line numbers as carried; after `89dfef67` the test-file lines past 3317 sit about 32 lower and adapter.sh:1574 is now :1581.)

Noted, not this pull request (from the first publish Checkpoint): the dispatcher's guard refuses a `worktrees=` directory outside both the root and the workspace while the adapter header and design say "wherever it is"; the manifest tool could itself refuse a distro named `worktrees`; the tool's "already recorded" hint could name a sync step that works from outside the root.

### False positives
- None this round. (Closed by `89dfef67`: the previous entry's must-fix, the set-up refusal's step that failed as printed on a root with several distros.)

## Checkpoint
**Status**: complete
**When**: 2026-11-30 19:07 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

"Merge (Recommended)"

Asked at the findings checkpoint for pull request 630, together with the merge question as the manifest-work rule says, after the Integrated Review at `2fb3b61e` (no must-fix, ten suggestions; its CI field says pending) and after the host confirmed CI itself: all ten checks passed on the final head `9adcd465` (`gh pr checks 630`, polled once a minute until settled, about 16 minutes after the push). The dialog said that three times in this pull request a correction was itself found to overstate (caught by the code review, the Codex cold read, and triage's run of a printed command), that the host then changed the direction from rewording to making fewer claims, and that triage ran the final message's command as printed for both callers on a one-distro and a two-distro root; it listed the ten suggestions and offered fixing the one remaining not-exactly-true sentence first. The option he chose read: "I open one follow-up issue holding F1 to F10, tick them as deferred, and merge through the merge script. Issue 629 closes; the false \"outside the root\" statement is off main."

In the same dialog, asked which of three things noticed during the drive should get an issue (the dispatcher against the documents on a worktrees directory outside the root; the manifest tool accepting a distro named `worktrees`; the tool's "already recorded" message naming a root-only command), he answered: "None". They are recorded in the follow-up issue's body, not as work.

The follow-up issue for this pull request's deferred suggestions is #631 (one issue, its body naming pull request 630), opened on this answer under the standing authorization of the manifest-work rule.

Outside reviewers for this pull request: Gemini and Codex ran in the one pre-push round; the cold read's agent was Codex, with substance (a must-fix); Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").
