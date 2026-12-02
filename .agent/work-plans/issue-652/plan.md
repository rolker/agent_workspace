# Plan: ros2_colcon adapter and registration from a manifest: defects and untrue sentences kept from the triage of deferred suggestions

## Issue

https://github.com/rolker/agent_workspace/issues/652

## Context

Twelve kept items (the issue's boxes 1 to 12) in the `ros2_colcon` adapter (`A` = `.agent/project_types/ros2_colcon/adapter.sh`), registration (`R` = `.agent/scripts/register_project.sh`), onboarding and two untrue sentences. Delivered as two pull requests, planned here as two named parts. **Part 1 is the one to implement now.** Part 1's pull request body says "Part of #652"; part 2's says "Closes #652". Mechanism text (scripts, skills, tests) names no project.

## Approach

### Part 1 (implement now): boxes 1 to 3

**Step 0, confirm the tool half of box 1 with the real tool** (before any fix). In a temporary root made as `test_tool_real_flat_root_add_distro` does (real tool, `vcs`, a flat `init`, a built layer with `build/` `install/` `log/`), run `add-distro <other> --yes` in these states, record what each did, and keep the result as the test's expectation or, if refuted, tick the box with the reason:
(a) `resolved/` removed, `layers.txt` and `state.yaml` present: does it move the root and remove build output with no question;
(b) `resolved/` removed and `state.yaml` removed too: what `plan_move` takes to move (add_distro.py `recorded_layers` reads `layers.txt` and `state.yaml` only, so likely nothing, or a refusal);
(c) `resolved/` and `state.yaml` present but `config.yaml` gone: expected refusal, not a move.
The sentence in the issue and in `docs/manifest/design.md` is corrected to what (a) to (c) show.

1. **Box 1, the adapter side.** In `_rc_tool_setup_distro` (A:1268-1308), when `_RC_TOOL_LAYOUT` reads `dirs` and `_rc_tool_distros` does not list `<x>`, the adapter is about to run `add-distro <x> --yes`. Before it does, it asks the tool for the layout (below). Only `distro-dirs` proceeds to `add-distro`; `flat`, or no answer (tool failed, no document, layout field missing or unknown), refuses: exit 1, print `cd <root> && <tool> sync --distro <x>`-style next step for the flat case (the existing flat refusal text, A:1286-1295, reused through one helper so the two paths say the same) and say, for the no-answer case, that the layout could not be read and name the tool's own message. The adapter never runs `add-distro` on a layout it could not confirm as a directory per distro.
2. **How the adapter tells the layouts apart when `resolved/` is missing: ask the tool, and only at that point.** `repos-manifest status --json` already prints the tool's own reading of `config.yaml` as `"layout"` (status.py:433); the adapter already runs `status --json` through the venv's `python3 -I` reader (`_RC_STATUS_READER`, A:1319). Add a small reader (a `layout` line from the same document, `bad` otherwise) and a function `_rc_tool_config_layout`; call it only on the path that is about to run `add-distro`, so ordinary calls pay nothing. Reasons: (a) it cannot disagree with the tool, since it is the tool's parsed value, validated by the tool's own `config.yaml` checks (system.py:236-275); (b) a hand-written `awk` of `layout:` in `config.yaml` would be a second parser of a YAML file whose format the tool owns (flow style, quotes, comments), and would contradict the header's stated rule that the adapter reads no `config.yaml` (A:53, A:65, and `docs/manifest/design.md`:173-179), which stays true; (c) keeping the adapter's own reading and refusing only in the unresolved case would refuse a legitimate `setup --distro <new>` on a distro-dirs root (nothing resolved for a new distro is the normal case) or need a heuristic. Failure of `status` (for example a manifest in a git repo that cannot be fetched offline) refuses rather than guesses; that is the safe direction and the message says what to run. Cost: one extra tool call on a path that already runs a tool call. The `_rc_tool_layout` file-based reading stays as it is for every other use.
3. **Box 1 tests** in `.agent/scripts/tests/test_ros2_colcon.sh` (stub tool; `status_stub.py` gains a `layout` field read from the stub root's `config.yaml`): (i) flat root (`make_tool_root --flat`), `resolved/` removed, `setup --distro fakefox2`: exit 1, tool log has no `add-distro`, output prints the sync/add-distro next step; (ii) distro-dirs root, `fakefox2` not resolved: still runs `add-distro fakefox2 --yes` (guard for the legitimate case); (iii) `status` fails (`TOOL_EXIT=2`) on that path: refused, no `add-distro`; (iv) existing `TOOL_ADD_REFUSE` stray-directory test (A:3428) passes unchanged. Plus the real-tool case from step 0, added to `test_tool_real_flat_root_add_distro` (or beside it): the adapter on a flat root with `resolved/` removed leaves the tree and its `build/` untouched.
4. **Box 2, the second look at `layers.txt`.** In `_rc_tool_layout` (A:870-896), test `-f resolved/layers.txt` once more after the set-aside loop and before `echo dirs` (a swap that lands between the first test and the aside check leaves a new `resolved/` holding `layers.txt`), and say so in the comment above it. Test: a seam, a no-op function `_rc_tool_layout_between` called between the first look and the aside check; the test sources the adapter's functions, overrides the seam to put `resolved/layers.txt` in place, and asserts `flat`; the converse (nothing lands) asserts `dirs`. No timing-based test.
5. **Box 3, the token in the removed-route refusal.** In the refusal at A:750-780, build the printed `init` command with `printf %q` for every value and pass `ACTIVE_PROJECT_SOURCE` and `--fetch-from`-like values through `mask_url_userinfo` (as A:1950 does). Test in the existing removed-route test: a settings `source` of `https://user:token@host/x.git` prints `user:***@`-masked (whatever `mask_url_userinfo` prints) and the token string appears nowhere in stderr; a source with a space or `$` is printed quoted.
6. **Docs in the same change** (ADR-0017): the header comment A:176-181 (the adapter never runs the move, and now why that holds when `resolved/` is missing), A:53-65 (config.yaml is read only through the tool's `status`), and the matching sentences in `docs/manifest/design.md` (around :173-179, the tool route section).

### Part 2 (after part 1 merges): boxes 4 to 12, each confirmed first by a stub or small run, ticked with the reason when it does not hold

- Box 4 (stopped move reaches "set up already" refusal; message names `<distro>`): A:1870-1871, A:1897-1898, A:1798-1800; call `_rc_tool_usable || return 1` first in both; test with a stub root in the stopped-move state, both `setup --manifest` entry points, and the message names the distro in progress.
- Box 5 (`--distro-dirs` when several distros are named): onboard-project SKILL.md:300-302; wording plus the test that checks that skill's command text, if one exists.
- Box 6 (dry run under a root with `.repos-manifest/` in a parent): R:925 walk up as the tool's `find_system` does; test in the register test file: dry run and real run both refuse, same message.
- Box 7 (relative `--manifest` not a file stays relative): A:1924 make it absolute (or refuse) in the not-a-file case; test the tool's error names the caller's path.
- Box 8 (directory named `a:b`): R:974 and R:978, test `-e` before `manifest_is_remote`; register test with a real directory `a:b`.
- Box 9 (`user@host:` and `https:///x`, `ssh://host`, control character after `gh:`): R:901, R:909; run each through the tool's `init` first to see whether it refuses; make the two patterns agree; one table-driven test.
- Box 10 (`.agent/projects.local.example`:55-59): wording to match R:26 and R:84; check by reading the register usage text.
- Box 11 (unreadable `layers.txt` reported as lacking a `# distro:` line): A:897-898, A:1116; test `-r` first; test with `chmod 000` (skipped when running as root).
- Box 12 ("cannot be read is refused", A:116-117, design.md:242): decide `-e || -L` at the A:958 gate or reword to what is true; test for a link to nothing and a directory.

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | Part 1: `_rc_tool_setup_distro` guard, `_rc_tool_config_layout` and its reader, `_rc_tool_layout` second look and seam, removed-route refusal quoting and masking, header comments. Part 2: boxes 4, 7, 11, 12 |
| `.agent/scripts/tests/test_ros2_colcon.sh` | Part 1: tests of steps 3, 4, 5; the stub's `status` gains `layout` (`status_stub.py`); real-tool case. Part 2: tests for boxes 4, 7, 11, 12 |
| `docs/manifest/design.md` | Part 1: tool-route text (layout reading through `status`, what `add-distro` does on a flat root as confirmed). Part 2: box 12 sentence |
| `.agent/scripts/register_project.sh` and its test | Part 2: boxes 6, 8, 9 |
| `.claude/skills/onboard-project/SKILL.md`, `.agent/projects.local.example` | Part 2: boxes 5, 10 |

## Prior Art

The adapter already reads `status --json` through the tool's own interpreter for `validate`; the layout field is the tool's output, so step 2 reuses that reader style rather than parsing `config.yaml`. The existing flat-root refusal text (A:1286-1295) is reused. `mask_url_userinfo` (`_project_registry.sh`) and `printf %q` are the repo's existing masking and quoting. Nothing new is built beyond one reader and one seam.

## Serves

Goal "A safeguard has to earn its cost" and manifest-based project setup, under `docs/design.md#the-design` (manifest section); the part's own design `tools/repos-manifest/docs/design.md` is read only.

## Design Picture

No change to how the parts fit. The adapter still reads no `config.yaml` itself; it gains one more use of the tool's `status` document. `docs/manifest/design.md` is updated in the same change to say so (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Verify before claiming | Step 0 runs the tool half of box 1 against the real tool before the fix and before the docs sentence is written; part 2 confirms each box first |
| A safeguard has to earn its cost | The tool is asked only on the path that would run `add-distro`; box 6 and box 12 get the smallest check that closes the stated failure |
| Keep one current design | Header comments and `docs/manifest/design.md` change with the code |
| Only what's needed | Real defects and untrue sentences only; no tool change |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | design.md updated in each part |
| ADR-0013 | Yes | progress entries per phase |
| ADR-0022 | Watch | Tool read only; a needed tool change goes to its own design and pull request |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The adapter's refusal text for a flat root | Messages naming `setup --distro` (A:1798-1800) and tests that match them | Yes (part 1 reuses one helper; part 2 box 4 edits A:1798-1800) |
| `status_stub.py` | Every test that uses the stub status | Yes: `layout` is an added field read from `config.yaml`; existing outputs unchanged |

## Open Questions

- If step 0 (b) shows `add-distro` on a root that lost both `layers.txt` and `state.yaml` moves nothing and refuses, the data-loss sentence narrows to (a) only; the guard stays because (a) is real.
- The seam name for box 2 and whether the `status` call for the layout also passes `--distro <x>` (it should not: `<x>` is not recorded yet) are implementer choices.

## Estimated Scope

Two pull requests. Part 1 is one review round (about 150 lines of adapter code, tests and docs). Part 2 is nine small items in one pass.
