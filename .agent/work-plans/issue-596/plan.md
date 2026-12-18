# Plan: design-discussion stops for a multi-repository project: the root has no repository, its package repositories do

## Issue

https://github.com/rolker/agent_workspace/issues/596

The issue is worked in parts. Every part's pull request body says `Part of #596`; no commit message and no pull request body of a part carries a closing keyword for it (`Closes`, `Fixes`, `Resolves`). The issue stays open until the last part lands.

## Status of the parts

| Part | What | State |
|---|---|---|
| 1 | `design-discussion` Step 0: the anchor names its repository, the home repository comes from `home_repo`, the stop rule has two cases (was "Part A") | Delivered: pull request 768, merged 2026-12-16 |
| 2 | Fix the failing records-sandbox guard on main (below) | Next |
| 3 | Document lookup (goals, design, roadmap) for a root with no repository, following a setting's path to the repository that owns it (was "Part B") | Not started, unchanged |
| 4 | `sitrep` and `audit-project` reading such a root, with pull requests and CI across its package repositories; names its design section then (ADR-0017) (was "Part C") | Not started, unchanged |

Part 1's approach is in the history of this file (commit 6e40c17ff and the plan commits before it).

## Part 2: fix the guard that fails on main

### Context

Since pull request 768 merged, the Workspace Validation run on main fails (run 50148051476 on commit 0d4d059 and every run after the merge), and so does the nightly test run on this machine. One suite fails: `.agent/scripts/tests/test_records_sandbox.sh`, with "test_skill_paths.sh names a records script through the real scripts folder", pointing at `test_skill_paths.sh:950`. Commit 6e40c17ff (part 1) added that line: a `has "$WS_ROOT/.agent/scripts/project_integration_audit.sh" ...` call. `has` flattens the file with `tr` and greps it; it never runs the script. The workspace's CI does not run on pull requests, which is how the failure reached main.

The guard's rule (header of `test_records_sandbox.sh`, and its `TEXT_READS` block near line 480): a suite may not name a records script through the real scripts folder, except to copy it, or when `TEXT_READS` lists `<suite>:<script>` for a read of its words, never a run. A listed entry matches a hit that names that script and no other, on a line with no `bash`, `sh`, `source`, `exec` or `.` command; an entry that matches no hit fails as stale.

### Fix chosen: a second `TEXT_READS` entry

Add `"test_skill_paths.sh:project_integration_audit.sh"` to `TEXT_READS`, with a comment saying issue 596 part 1 pins the audit's evidence phrase through the real file.

Why this and not changing line 950:

- Line 950 is exactly what the entry exists for: a pin on the script's wording, read through the real file, with `dispatch_phase.sh` (issue 696) as the same case. The pin must read the real file, because its point is that a rewording of the audit breaks the test, as the comment above line 950 says. Pointing it at a sandbox copy would read a copy that `rs_make` made from the same file, adding a step and no protection.
- The entry stays honest: it holds line 950 whole, as the file has it, and the guard exempts only a line of `test_skill_paths.sh` equal to it, leading and trailing blanks aside. Any other line naming a records script through the real folder is flagged, a direct run of the audit and a second `has` line starting like the read included (trials on the branch). The entry fails as stale if no line equals it any more, and as doubled if more than one does. The first trial edit, before the review rounds changed the entry's form, gave `151 passed, 0 failed`; the run's own count is reported in the progress entries.

### Files to change

| File | Change |
|------|--------|
| `.agent/scripts/tests/test_records_sandbox.sh` | The new entry, and after the pre-push review the exact-line form for every `TEXT_READS` entry (`<suite>:<line>`), the check rewritten as small functions, a stale or doubled entry failing, the comment saying a `for` line's loop body is outside a line scan, and synthetic cases for the exemption |
| `.agent/work-plans/issue-596/plan.md`, `progress.md` | This plan and its entries |

Nothing else changes: not `test_skill_paths.sh`, not `project_integration_audit.sh`, not the skill, not CI configuration.

### Checks

1. `bash .agent/scripts/tests/test_records_sandbox.sh` on the branch: passes, 151 passed, 0 failed (the count the trial gave; report the run's own).
2. `bash .agent/scripts/tests/test_skill_paths.sh`: passes, 346 passed, 0 failed (the count at the head of part 1; report the run's own).
3. Evidence that this suite is the only failure: the nightly test check ran the whole suite (`run_script_tests.sh -j 4`, all 83 suites, no `--files`) on main at commit 0d4d059e1, the commit this branch starts from, and reported "1 of 83 suites failed: test_records_sandbox.sh". The host runs no full pass of its own (owner, 2026-12-04, issue 696), so suites beyond the two above run only after the merge.
4. After the merge, read the next Workspace Validation run on main and the next nightly test check, and report both results to the owner (name the runs).
5. Commit messages and the pull request body say `Part of #596` and carry no closing keyword for it.

### Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `TEXT_READS` in `test_records_sandbox.sh` | Nothing else reads the list; its comment says what an entry is and what a line scan cannot see | Yes |
| Any later part that adds a pin through the real scripts folder | Same guard trips again; use a `TEXT_READS` entry or a sandbox copy at that time | Noted for parts 3 and 4 |

Prior art: the `dispatch_phase.sh` entry, same file, now in the same exact-line form.

## Later parts (3 and 4)

Unchanged in substance, not planned in detail here. Part 3: the document lookup (goals, design, roadmap) for a root with no repository, following a setting's path to the repository that owns it. Part 4: `sitrep` and `audit-project` reading a root with no repository, with pull requests and CI across its package repositories. Each gets its own pull request, `Part of #596`.

## Serves

README goal "Light touch on projects" and "Modular" (both under `## Workspace goals` in `README.md`); design `docs/design.md#worktrees` and `docs/design.md#sessions-and-roots`. Part 2 serves the guard that keeps suites off the real records scripts (the test-isolation work of issue 393), nothing new.

## Design Picture

No change to the design picture (a test-list entry). ADR-0017 was checked: parts 3 and 4 decide their design sections when planned.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Enforcement over documentation | The guard stays on and does its job; the entry keeps checking that line 950 is a read. |
| Only what's needed | One list entry; no script, skill or CI change. |

## ADR Compliance

None triggered: ADR-0013 applies to the progress entries only.

## Open Questions

None for the owner.

## Estimated Scope

Part 2: single small pull request, one test file. Parts 3 and 4: later pull requests under #596.
