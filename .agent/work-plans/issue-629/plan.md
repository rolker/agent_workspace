# Plan: ros2_colcon setup --distro: suggestions deferred from pull request #627 (part 3b of #503)

## Issue

https://github.com/rolker/agent_workspace/issues/629

## Context

Nine small suggestions deferred from pull request 627, all in `.agent/project_types/ros2_colcon/adapter.sh`
(the adapter), its test file `.agent/scripts/tests/test_ros2_colcon.sh` and `docs/manifest/design.md`.
The Issue Review (progress.md) found all nine still real and the Checkpoint fixed the scope: the nine,
item 1 first, plus the related deferral of issue 503's part 3 on the same helper
(`_rc_tool_worktree_distro`: a missing `distro=` stays accepted, an empty one and a read error are
refused), and the reserved name `worktrees` refused in both of the adapter's distro-name checks. No
change under `tools/repos-manifest/`.

Rule for every item: a correct call does what it does and prints what it prints today. Only a call that
is refused today with the wrong words, or a damaged state read quietly today, changes.

Line numbers below are on this branch (HEAD `d578fd75`); they move as earlier commits land, so the
implementer finds each place by the quoted text.

## Approach

One pull request ("Closes #629"), one commit per item, in this order: 1, 5, 2, 7, 4, 3, 6, 8, 9.
Each commit holds its code, its test and the design/header wording it changes. A test is run against the
unfixed code first and seen to fail (the two wording-only items excepted); the fail is noted in the
commit message.

### Item 1 (size: small, words plus one test assertion) — the wrong "from outside the root"

What the dispatcher accepts, from the source. `.agent/scripts/adapter:175-180` takes
`_GUARD_DIR="${FROM_DIR:-$PWD}"` (`--from <dir>` when given, else the current directory; a `--from`
that is not a directory is refused first) and calls `registry_require_root "$WORKSPACE_ROOT"
"$_GUARD_DIR"` (`_project_registry.sh:727-741`). It passes the call when the physical path of that
directory is the workspace checkout (the one the script lives in) or anywhere below it, or is a
registered project root or anywhere below it (`registry_resolve_from_dir`, any registered project, any
depth); otherwise it prints "refusing to run: ... is neither inside the workspace (...) nor under a
registered project root (...)" and exits 1, for every verb, before the adapter loads. With `--from
<dir>`, only `<dir>` is judged and it is also what `ACTIVE_PROJECT_FROM` is (`adapter:277`), so the
directory the call is run from does not matter. Checked by running the dispatcher from `/tmp`: refused.

Places (each quoted present, then planned):

| Place | Present | Planned |
|---|---|---|
| `adapter.sh:89` (header, rule 2) | `#   2. otherwise (the root itself, <root>/worktrees/..., outside the root):` | `#   2. otherwise (the root itself, <root>/worktrees/..., the workspace checkout or another registered root; the dispatcher refuses any other directory):` |
| `adapter.sh:121` (header) | `# root, the workspace or outside the root, or from inside <x>'s own` | `# root, the workspace checkout or another registered root, or from inside <x>'s own` (the sentence on the next lines keeps its tail) |
| `adapter.sh:1054` (the hint) | `Run it from $root, from the workspace or from outside $root: cd ... && ... setup --distro $x` | `Run it from $root, from the workspace checkout or from another registered root: cd ... && ... setup --distro $x` (the command after the colon is unchanged) |
| `docs/manifest/design.md:182-183` | `A call from anywhere else (the root itself, `<root>/worktrees/...`, outside the root)` | `A call from anywhere else the dispatcher lets through (the root itself, `<root>/worktrees/...`, the workspace checkout, another registered root)` |
| `docs/manifest/design.md:216` | `it is taken from the root, the workspace or outside the root (where no directory chooses one)` | `it is taken from the root, the workspace checkout or another registered root (where no distro's directory chooses one)` |
| one added sentence in `design.md`, after "the dispatcher passes the calling directory, `--from` or the current directory, as `ACTIVE_PROJECT_FROM`" (lines 192-193) | (none) | `The dispatcher refuses, for every verb and before the adapter loads, a call whose directory (`--from <dir>` when given, else the current directory) is neither inside the workspace checkout nor inside a registered project root.` |

Test: `test_ros2_colcon.sh:3193` pins the wrong hint. It is changed to assert the new sentence
`Run it from $root, from the workspace checkout or from another registered root` and gains an
`assert_not_contains ... "from outside $root"`. It fails before the fix (the old text is printed).
Two more cases in the same test, which describe the dispatcher and pass before and after: `setup
--distro fakefox2` run from inside a second registered root is accepted (exit 0, add-distro run), and
from an unrelated directory it is refused with "neither inside the workspace" and the tool not run. No
other place carries the idea (searched in the review; "from outside every distro's directory" at
`adapter.sh:113`, `design.md:222`, `:423` is true and stays).

### Item 5 (size: small-medium) — a distro recorded but never resolved

Today (`adapter.sh:1062-1065`): `add-distro` runs in the root and its status is returned as is. The
tool's refusal for a recorded distro (`add_distro.py:80-82`, "distro X is already recorded in this
system", hint `repos-manifest sync --distro X`) names a bare sync that fails outside the root.

The adapter must not read the tool's `config.yaml` (ADR-0022), so it cannot tell that refusal from
another one (a manifest that does not list `<x>`, a stray `<root>/<x>`). Change: when `add-distro`
exits nonzero, after the tool's own output, print on stderr one conditional line built from
`_rc_tool_sync_step "$x"` (it prints `cd <root> && <tool> sync --distro <x>`):

`If the output above says distro <x> is already recorded, or that its first sync did not finish, it is recorded but not resolved yet; the step that works from any directory is: cd <root> && <tool> sync --distro <x>`

It claims the step only for the case it names, and the exit status is still the tool's. A successful
add-distro prints nothing new. Design: `design.md:228-230` ("the tool's own refusals ... are passed through
as it words them") gains "; after a failed add-distro the adapter adds one line with its own sync step,
for the case that the distro is recorded but not resolved".

Stub: `make_toolchain_stubs` add-distro branch (`test_ros2_colcon.sh:2665-2686`) gets a third mode
`TOOL_ADD_RECORDED=1`: prints the tool's two-line refusal (`ERROR: distro $2 is already recorded in this
system` and `Run repos-manifest sync --distro $2`) on stderr, makes nothing under `resolved/`, exits 1,
logs `TOOL_RAN_IN ... EXIT:1` (it records without resolving: `<root>/<x>` and `resolved/<x>` stay absent,
as after a stop between recording and resolving).

Test (in `test_tool_setup_distro_adds_a_distro`): with `TOOL_ADD_RECORDED=1`, `setup --distro fakefox2`
from the root: exit 1; the tool's line passed through; output contains `cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox2`; the log shows add-distro only (no sync run); nothing resolved for
it. Fails before the fix (no such line). Also: the existing TOOL_ADD_REFUSE and TOOL_ADD_FAIL cases get
the conditional line asserted (wording starts "If the output above says"), and the success case
(`add:`) gets `assert_not_contains "If the output above says"`.

### Item 2 (size: small) — `<root>/docs` taken as a distro by `setup --distro`

Today (`_rc_tool_distro_select`, the `for x in "$real"/*/` loop, `adapter.sh:~872-880`): any real,
non-link, non-`worktrees`, non-dot directory under the root that contains the calling directory is the
distro, so `setup --distro y` from `<root>/docs` is refused with "which is distro docs's".

Change: in `--dir` mode only (the mode `_rc_tool_setup_distro` uses, `adapter.sh:1051`), keep the match
only when `_rc_tool_distros` lists `<x>` (set-aside `.d.new-*`/`.d.old-*` copies count, as that helper
does). From `<root>/docs`, `_RC_TOOL_DISTRO` stays empty and `setup --distro y` goes on to add or sync
`y`. Rule 1a (a worktree recorded for a distro) is unchanged.

What stays (on purpose, `design.md:179-182`): every other verb and mode (`validate`, `build`, `test`,
`env`, `session_distro`, `repo_pin`, `setup` and `sync` without `--distro`) still take any real
subdirectory of the root as a distro and refuse it as "not a distro the tool resolved", since a wrong
distro chosen without a word is worse than a refusal. A call from inside `<root>/fakefox/...` for a
resolved `fakefox` is refused for another `--distro` exactly as before.

Words: header lines 66-70 (the rule 1 text) and `design.md:179-182` gain "except `setup --distro
<x>`, which takes only a directory the tool resolved". Test: from `<root>/docs` (made in the test),
`setup --distro fakefox2` exits 0 and the log shows `add-distro fakefox2 --yes`; the same call
`validate` from `<root>/docs` still refuses (the stay-case). The first fails before the fix.

### Item 7 (size: small) — "needs --manifest" before "set up already"

Today (`adapter_setup` `adapter.sh:~1582-1590` routes only the exact two-argument `--distro <x>` to
`_rc_tool_setup_distro`; `setup --distro x --role r` falls to `_rc_setup_from_manifest`, whose check
`if [ -z "$manifest" ] || [ -z "$distro" ]` (`:~1489`) prints "setup from a manifest needs --manifest
<file> and --distro <distro>" (exit 2) before the set-up-already refusal at `:~1509` (exit 1)).

Change: the set-up-already refusal text moves to a small function (`_rc_setup_already_refusal
<distro>`, called by both); in the `-z manifest` check, when `$distro` is set and `_rc_route` is
`tool`, print that refusal (exit 1) instead of "needs --manifest". Unchanged: the bootstrap route
(still "needs --manifest", exit 2, existing test), `setup --manifest ... --distro ...` on a set-up root
(same text, exit 1), `setup --role r` alone (still "needs --manifest and --distro"), and every correct
call. Test: on the tool root, `setup --distro fakefox2 --role dev` (and with `--with g`): exit 1,
output contains "is set up already" and "setup with --distro <distro> alone", not "needs --manifest".
Fails before the fix.

### Item 4 with 503's part-3 deferral (size: small-medium) — `_rc_tool_worktree_distro`

Helper at `adapter.sh:813-835`, called from `_rc_tool_distro_select` (rule 1a) only for a call from inside
a package worktree. Every verb on the tool route goes through that selector: `validate` (`--every`,
`:1314`), `build`, `test`, `env`, `session_distro` (`adapter_session_distro`, `:2086`), `setup`/`sync`
(`--sync`, `:1014`), `setup --distro` (`--dir`, `:1051`). What each does today, from a worktree of this
project:

| State | Today (all verbs go through the same selector) | After |
|---|---|---|
| `.worktree-repos` unreadable (`head` fails; `header=""`, so no `project=`, so "not a package worktree", `return 0`) | falls to rule 2: one distro on the root is taken silently (the wrong one if the worktree was of another); several: `validate` checks every distro, other verbs refuse with the several-distros message (without the "made before the field" line); `setup --distro <x>` proceeds with no distro chosen, so it is not refused from a worktree recorded for another distro | every verb refused, exit 1: `ERROR: cannot read <worktree>/.worktree-repos (...); fix its permissions or recreate the worktree from inside <root>/<distro>/` |
| `distro=` present but empty (`d` empty, `_RC_WT_NODISTRO` set) | as a missing field: one distro taken; several: refused for non-validate verbs with "records no distro=" (wrong: it does); validate checks every one; `setup --distro` proceeds | every verb refused, exit 1: `ERROR: the distro= field of <worktree>/.worktree-repos is empty; recreate the worktree from inside <root>/<distro>/` |
| no `distro=` in the header (a worktree from before the field) | as above, the "records no distro=" message with several | exactly as today |
| another project's header, a zero-byte file, no file | falls through | exactly as today |

Change: read with `if ! header="$(head -n1 "$dir/.worktree-repos" 2>/dev/null)"; then <refuse> return 1;
fi`; tell "missing" from "empty" by `[[ "$header" == *" distro="* ]]` (the field name with its leading
space, as the existing `sed` matches it) before the existing name check. Helper comment (`:795-812`) and
header lines 80-87 updated. Docs: `design.md:~207-210` ("a worktree made before the field has none and
is refused on a root with several distros") gains "a `.worktree-repos` that cannot be read, or whose
`distro=` is empty, is refused, never read as no distro". The 503 timeline line
`.agent/work-plans/issue-503/progress.md:2371` is marked `[x]` (see Decisions).

Tests (`test_tool_worktree_header_distro`, `:4232`, fixtures there): empty `distro=` with two distros:
`env`, `validate`, `session_distro` exit 1 naming the file and "empty"; with one distro too (today it
takes the one: the fail-first case); `setup --distro fakefox2` from a worktree with empty `distro=`
refused (today proceeds). Unreadable (`chmod 000`; skipped, and reported as skipped, when the test runs
as root, as `-r` is true for root; CI runs it as non-root): same four verbs refused. Kept: the existing
no-`distro=` cases pass unchanged (they already assert "records no distro=" and one-distro takes the
one).

### Item 3 (size: tiny) — the reserved name `worktrees`

Two checks, both host-named. `adapter.sh:1041` (`_rc_tool_setup_distro`): before the regex, `[ "$x" =
worktrees ]` prints `ERROR: setup --distro: 'worktrees' is reserved: <root>/worktrees holds the root's
package worktrees, so a distro cannot have that name` and returns 2 (tool not run). `adapter.sh:394`
(`_rc_distro`, "invalid ROS distro name", which reads the registry's `distro=`/bootstrap.yaml on the
bootstrap route): the same refusal, return 1. Header text at the rule-1 line (`worktrees` is already
named there) says the name is refused. Test: `setup --distro worktrees` exit 2, tool not run (fails
before: add-distro runs); a registry line `distro=worktrees` refused by `_rc_distro` (extend
`test_distro_from_registry`'s pattern). See Decisions for a third place.

### Item 6 (size: tiny) — `| grep -qxF` under pipefail

Both places: `adapter.sh:786` (`_rc_tool_read_layers`) and `:1058` (`_rc_tool_setup_distro`) become
`... | grep -xF "$x" >/dev/null` (the producer then always runs to the end). The other two `| grep -q`
(`:315`, `:325`) are fed by `awk`/`sed` over one small file; checked, not changed (see Decisions).
Test: a root with several thousand `resolved/a00000..` directories (more than a pipe buffer, 64 KiB, of
names) so `grep -q` can leave `sort` writing into a closed pipe; `setup --distro a00000` must run sync
(not add-distro), and an empty `layers.txt` for `a00000` must give "cannot be used" not "is not a
distro the manifest tool has resolved". Run against the unfixed code several times to see it fail; the
fixed code must pass 20 runs in a row.

### Item 8 (size: small-medium, tests only) — gaps in `test_tool_setup_distro_adds_a_distro` (`:3152`)

Four additions: the `-x` iteration also asserts "is not a distro name the adapter reads"; a worktree
with no `distro=` runs `setup --distro fakefox2` fine (rule 1a falls through, add-distro runs); a
worktree recorded for `fakefox2` itself is accepted (its sync, not refused); the tool not installed (the
`-x` bin removed) gives exit 1 with "make install-repos-manifest" for `setup --distro`. These pass on
the unfixed code, so each is checked once by breaking the line it covers (name rule, the `!=` compare,
the `-x` check) and seeing the new assertion fail, then restoring it. Item 4's tests overlap the first
two; these stay beside the nearby fixtures.

### Item 9 (size: words only) — design wording

`design.md:~424` ("`setup --distro <x>` from outside every distro's directory names the distro it
adds") gains ", and from inside `<x>`'s own directory or a worktree recorded for `<x>` it is that same
distro". `design.md:225` ("then, with `resolved/<x>/` there, runs `repos-manifest sync --distro <x>`")
gains "(a copy the tool set aside while replacing it, `.<x>.old-*` or `.<x>.new-*`, counts as there, as
in the adapter's header)". `docs/design.md#registry-and-adapters` is read for a stale copy of either.

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | items 1 (89, 121, 1054), 5 (add-distro failure), 2 (`--dir` loop), 7, 4 (helper), 3 (394, 1041), 6 (786, 1058); header and helper comments |
| `.agent/scripts/tests/test_ros2_colcon.sh` | item 1 assertion 3193; stub mode `TOOL_ADD_RECORDED`; tests for 5, 2, 7, 4, 3, 6, 8 |
| `docs/manifest/design.md` | items 1, 2, 4, 5, 9 wording |
| `.agent/work-plans/issue-503/progress.md` | line 2371 marked closed (item 4) |

## Prior Art

The existing messages and helpers: `_rc_tool_sync_step` (the sync step in root form), the invalid-name
refusal at `adapter.sh:829-832` (the model for the empty-field refusal), the `TOOL_ADD_FAIL` and
`TOOL_ADD_REFUSE` stub modes, the chmod-000 test pattern already in CI for `adapter test`. Nothing new
is being built.

## Serves

Registry and adapters (a project's own build tool behind one dispatcher), and "A safeguard has to earn
its cost" (a refusal tells the truth about where to run): `docs/design.md#registry-and-adapters`; the
part's rule is `docs/manifest/design.md` (the tool route).

## Design Picture

No change to how the parts fit. `docs/manifest/design.md` is corrected in the same changes (items 1, 2,
4, 5, 9: the distro rule's wording, the dispatcher's guard sentence, the add-distro passthrough).
`docs/design.md` is read for a stale copy; none is expected.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Verify before claiming | Item 1's statement is taken from `adapter:175-180`, `_project_registry.sh:727-741` and a run from `/tmp`; every changed place is listed. |
| A safeguard has to earn its cost | Items 4 and 3 add refusals only for damaged or impossible input; item 2 removes a wrong refusal; item 5 adds one conditional line only on failure. |
| Keep one current design | Design wording changes in the commit that changes the behaviour. |
| Test before trust | Each code item's test is seen to fail on the unfixed code. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0016 (user tier, session roots) | Yes | Item 1 describes `registry_require_root` as it is. |
| ADR-0022 (a part owns its inside) | Yes | Item 5 does not read the tool's `config.yaml`; item 3 changes nothing under `tools/repos-manifest/`. |
| ADR-0023, ADR-0024 (session in a distro's directory, `session_distro`) | Yes | Items 2 and 4 keep "the calling directory chooses the distro". |
| ADR-0013 (progress timeline) | Yes | This entry; the 503 deferral line closed. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The hint at `adapter.sh:1054` | assertion `test_ros2_colcon.sh:3193` | Yes, item 1 |
| `_rc_tool_worktree_distro` behaviour | header lines 80-87, helper comment, `design.md:~207`, 503 line 2371 | Yes, item 4 |
| `--dir` selection | header 66-70, `design.md:179-182` | Yes, item 2 |
| add-distro failure output | `design.md:228-230`, stub, three existing assertions | Yes, item 5 |
| Any manifest-tool refusal wording | `tools/repos-manifest/` | No: out of scope, separate issue (tool should refuse `worktrees`; tool's "already recorded" hint should be root-form) |

## Decisions made (owner may veto)

Each is a mechanism choice; the undo cost is one commit's hunk unless stated.

1. Item 5 prints a conditional line on any nonzero add-distro, not only on the "already recorded" refusal, because the adapter cannot tell the refusals apart without reading the tool's output or its `config.yaml` (ADR-0022). Undo: delete the line and its assertions; cheap.
2. Item 2 in `--dir` mode: a call from inside `<root>/<y>/` where `<y>` is recorded but not resolved (no `resolved/<y>/`) is no longer "distro y's", so `setup --distro x` from there proceeds. Today it is refused. The tool's `resolved/` is the adapter's only truth, and every other verb from there still refuses. Undo: restore the loop's old condition for `--dir`.
3. Item 7 exits 1 (as the set-up-already refusal does), where the wrong message exited 2. Only a refused call changes. Undo: pass 2 from the helper.
4. Item 4 refuses an unreadable `.worktree-repos` without knowing whose header it holds (the project cannot be read from it), so a damaged file of another project's worktree is refused too, for a call from inside that worktree only. A zero-byte file stays quiet (not a read error, no header). Undo: restore `|| header=""`.
5. Item 3: the helper-named two checks (`_rc_tool_setup_distro` and `_rc_distro`) get the refusal. `_rc_distro` serves the bootstrap route and the registry's `distro=`, and is not on the `setup --manifest ... --distro worktrees` path (that value reaches the tool unchecked by the adapter; `_rc_setup_from_manifest` has no name check). I add the same one-line refusal there too (a third place) because that is the path where the name would create `<root>/worktrees` as a distro directory. Undo: drop the third hunk; the other two stand.
6. Item 6 leaves `adapter.sh:315` and `:325` alone: they are fed by a small file read, not a producer that can fill a pipe. Undo: none needed.
7. Item 4's closing of 503's deferral edits `.agent/work-plans/issue-503/progress.md:2371` from `[ ]` to `[x]` with "(closed by #629)". Undo: revert that line.
8. Item 8's four additions pass on the unfixed code (they cover gaps); each is checked once by breaking the line it covers, not by a fail-first.
9. Item 6's test makes several thousand directories in the sandbox (a second or two) to fill a pipe; if it proves flaky in CI it is replaced by a stub of `_rc_tool_distros`. Undo: drop the test.

## Open Questions

None for the owner.

## Estimated Scope

Single PR, about 90 lines of adapter code and header text, 25 of design wording, 150 of tests.
