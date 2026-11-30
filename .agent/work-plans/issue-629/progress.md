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
