# Plan: ros2_colcon adapter and registration from a manifest: defects and untrue sentences kept from the triage of deferred suggestions

## Issue

https://github.com/rolker/agent_workspace/issues/652

## Context

Twelve kept items (the issue's boxes 1 to 12) in the `ros2_colcon` adapter (`A` = `.agent/project_types/ros2_colcon/adapter.sh`), registration (`R` = `.agent/scripts/register_project.sh`), onboarding and two untrue sentences. Delivered as two pull requests, planned here as two named parts. **Part 1 is delivered** (pull request 655, merged as fd83ef95); its text below stays as the record. **Part 2 is the one to implement now**, with two boxes of issue 656 (the distro name with a hyphen, the change-log row) folded in; its pull request body says "Closes #652" and "Part of #656". Mechanism text (scripts, skills, tests) names no project.

## Approach

### Part 1 (DELIVERED in pull request 655, merged as fd83ef95): boxes 1 to 3

**Step 0, the tool half of box 1: settled by the plan review's run with the real tool** (progress.md, `## Plan Review`, "What was run"; the checkpoint after it makes this binding). On a flat root built as `test_tool_real_flat_root_add_distro` builds it (real tool, `vcs`, a built layer with `build/` `install/` `log/`), `add-distro <other> --yes`:
(a) with `resolved/` removed (`layers.txt` gone, `state.yaml` kept): exits 0 with no question, moves the root into `<root>/<distro>/` and removes every `build/`, `install/` and `log/`;
(b) with `resolved/` and `state.yaml` both removed: exits 0 with no question and leaves a half-moved root: the reserved entries (`src`, `build`, ...) move, `config.yaml` becomes distro-dirs, and a named layer stays in the root, with its clone and build output, beside the distro directories (a tool defect, outside this plan: ADR-0022);
(c) with `config.yaml` removed: exits 1 ("config.yaml: not found") and changes nothing.
The issue's first box is corrected by a comment (not an edit), and `docs/manifest/design.md` says what (a) to (c) show. The real-tool test runs (a) and (b) through the adapter.

1. **Box 1, the adapter side.** In `_rc_tool_setup_distro` (A:1268-1308), when `_RC_TOOL_LAYOUT` reads `dirs` and `_rc_tool_distros` does not list `<x>`, the adapter is about to run `add-distro <x> --yes`. Before it does, it asks the tool for the layout (below). Only `distro-dirs` proceeds to `add-distro`. `flat` refuses, exit 1: the root is flat by the tool's own configuration and holds no resolved files; the message names the recorded distro (from the document's `recorded_distros`) and gives that distro's sync step through `_rc_tool_sync_step` (a bare sync when the system records no distro), after which `setup --distro <x>` meets the existing flat refusal with the `add-distro` command. It does not print `sync --distro <x>` (the tool refuses a distro it does not record) and does not reuse the existing flat text, which inserts `$_RC_TOOL_DISTRO`, empty on this path. No answer (an exit other than 0 and 1, no format-1 document, `layout` missing or unknown) refuses too, exit 1, saying the layout could not be read and that the tool's own message is above. The adapter never runs `add-distro` on a layout it could not confirm as a directory per distro.
2. **How the adapter tells the layouts apart when `resolved/` is missing: ask the tool, and only at that point.** `repos-manifest status --json` already prints the tool's own reading of `config.yaml` as `"layout"` (status.py:433); the adapter already runs `status --json` through the venv's `python3 -I`. Add a separate small reader, `_RC_LAYOUT_READER` (format 1, `layout` `flat` or `distro-dirs`, and `recorded_distros`; not `_RC_STATUS_READER`, which needs one entry for a named distro), and a function `_rc_tool_config_layout`, run in the root with no `--distro`; call it only on the path that is about to run `add-distro`, so ordinary calls pay nothing. Reasons: (a) it cannot disagree with the tool, since it is the tool's parsed value, validated by the tool's own `config.yaml` checks (system.py:236-275); (b) a hand-written `awk` of `layout:` in `config.yaml` would be a second parser of a YAML file whose format the tool owns (flow style, quotes, comments), and would contradict the header's stated rule that the adapter reads no `config.yaml` (A:53, A:65, and `docs/manifest/design.md`:173-179), which stays true; (c) keeping the adapter's own reading and refusing only in the unresolved case would refuse a legitimate `setup --distro <new>` on a distro-dirs root (nothing resolved for a new distro is the normal case) or need a heuristic. The document is read on exit 0 and on exit 1, as `_rc_tool_status` reads it: `status` exits 1 whenever a repo of a recorded distro is missing or a distro cannot be resolved (including a manifest in a git repo that cannot be reached: `_plan`, status.py:186-193, reports it per distro), and still prints the document with `layout`. Only another exit, or no usable `layout`, refuses. The states the guard never sees: `moving.yaml` is refused first by `_rc_tool_usable`; a cut-short `init` always has `config.yaml` and reads `flat`, so it is refused as flat. Cost: 0.07-0.11 s on the review's two-repo roots, growing with the git calls per repo, on a path that then clones. The `_rc_tool_layout` file-based reading stays as it is for every other use.
3. **Box 1 tests** in `.agent/scripts/tests/test_ros2_colcon.sh` (stub tool; `status_stub.py` gains `layout` and `recorded_distros` read from the stub root's `config.yaml`, and answers a call with no `--distro`): (i) flat root (`make_tool_root --flat`), `resolved/` removed, `setup --distro fakefox2`: exit 1, tool log has no `add-distro`, output names the recorded distro and its sync step (`sync --distro fakefox`), never `sync --distro fakefox2`; (ii) distro-dirs root, `fakefox2` not resolved: still runs `add-distro fakefox2 --yes` (guard for the legitimate case); (iii) `status` exits 1 with a distro-dirs document: `add-distro` still runs; (iv) `status` exits 2, or prints no document, or a document without `layout`: refused, no `add-distro`; (v) a cut-short init (`config.yaml` alone, flat): refused as flat; (vi) existing `TOOL_ADD_REFUSE` stray-directory test (A:3428) passes unchanged. Plus the real-tool case, beside `test_tool_real_flat_root_add_distro`: the adapter on a flat root in state (a) and in state (b) refuses, exit 1, and leaves the tree and its `build/` untouched.
4. **Box 2, the second look at `layers.txt`.** In `_rc_tool_layout` (A:870-896), test `-f resolved/layers.txt` once more after the set-aside loop and before `echo dirs` (a swap that lands between the first test and the aside check leaves a new `resolved/` holding `layers.txt`), and say so in the comment above it. Test: a seam, a no-op function `_rc_tool_layout_between` called between the first look and the aside check; the test sources the adapter's functions, overrides the seam to put `resolved/layers.txt` in place, and asserts `flat`; the converse (nothing lands) asserts `dirs`. No timing-based test.
5. **Box 3, the token in the removed-route refusal.** In the refusal at A:750-780, pass `ACTIVE_PROJECT_SOURCE` through `mask_url_userinfo` (as A:1950 does) first, then quote every value in the printed command (the masked URL, ref, path, distro, role, the tool's path); the placeholders (`<manifest>`, `<distro>`, `[--role <role>]`) stay unquoted, so `${init/"<manifest>"/...}` still matches. Test in the existing removed-route test: a settings `source` of `https://user:token@host/x.git` prints masked (whatever `mask_url_userinfo` prints) and the token string appears nowhere in stderr; a source with a space or `$` is printed quoted.
6. **Docs in the same change** (ADR-0017): the header comment A:176-181 (the adapter never runs the move, and now why that holds when `resolved/` is missing), A:53-65 (config.yaml is read only through the tool's `status`), and the matching sentences in `docs/manifest/design.md` (around :173-179, the tool route section).

### Part 2 (implement now): boxes 4 to 12 of issue 652, plus two boxes of issue 656

Pull request body: "Closes #652" and "Part of #656". Issue 656's other four boxes stay there. Line numbers are as of this branch at 084c0b52 (`A` = adapter.sh, `R` = register_project.sh); find by what the box describes. **Order of commits**: each box is its own commit with its own test, the design.md sentence it changes riding in the same commit; safest first, riskiest last. The change-log row and line count of `docs/design.md` are the last commit, because the count is the final file's.

Each box starts with a **confirm step**: a stub or small run that shows the fault before the fix (the test written first, seen to fail, then the fix). A box that does not hold is ticked on the issue with the reason, and nothing changes for it. None was found not to hold by reading; all nine were read against this branch.

| Commit | Issue box | Where now | Confirm first | Fix | Test |
|---|---|---|---|---|---|
| 1 | 656: hyphen in a recorded distro name | `_RC_LAYOUT_READER`, the `re.fullmatch("[a-z0-9_]+", d)` filter | (checkpoint direction 2) none | **no code change**: the adapter allows only `^[a-z0-9_]+$` for a distro name everywhere else (`_rc_tool_flat_select` refuses a `# distro:` line with a hyphen), so naming such a distro in the refusal would point at a root the next call refuses. The reason goes in the implementation entry for the host to carry to issue 656 | none |
| 2 | 11: unreadable `layers.txt` reported as no `# distro:` line | `_rc_tool_flat_distro` (A:~949, awk with `2>/dev/null \|\| true`) and its caller `_rc_tool_flat_select` (A:~1167) | `chmod 000 resolved/layers.txt` on a flat stub root; any verb | in `_rc_tool_flat_select`, test `-r` first and refuse with "cannot be read (permissions)", the file named, before the awk | the chmod case (skipped when `id -u` is 0, with a message saying skipped); the missing-line case keeps its existing message |
| 3 | 12: "cannot be read is refused" true for regular files only | `_rc_tool_worktree_distro` gate `[ -f "$dir/.worktree-repos" ] \|\| return 0`; header text; `docs/manifest/design.md` | a `.worktree-repos` that is a link to nothing, a directory, or a named pipe in a package worktree: all fall through silently today | (checkpoint direction 3) an existing entry (`-e \|\| -L`) that is not a regular file is refused by name **without being read** ("is not a regular file"): a named pipe never reaches `head`; a regular file is read as now and an unreadable one meets the existing "cannot read" refusal; header and design text say so | dangling link, directory and FIFO (under `timeout`) refused naming the file; the ordinary file and the absent file unchanged |
| 4 | 10: `.agent/projects.local.example`:55-59 | the sentence "`--manifest` takes a file on the local disk; for a manifest kept as a file in a git repo, run `init` by hand" | read against R usage (R:26, R:84) | rewrite: `--manifest-path <file>` and `--manifest-ref <ref>` with `--manifest <repo url>`, as register's usage says; no project named | the file is example text: a check that the example's `--manifest-path` mention is there is added to `test_register_project.sh` only if a test already reads this file; otherwise the verification is reading it against R's usage text, said in the commit |
| 5 | 8: a directory named `a:b` as `--manifest` | `R`: `manifest_is_remote` branch (R:~974) before the `-e` branch (R:~978) | `mkdir 'a:b'`, dry run `--manifest a:b`: gets the URL message | test `[ -e ]` before `manifest_is_remote` so an existing non-regular entry says "is not a regular file"; a name that does not exist keeps the URL message | register test: existing directory `a:b` (relative, from its parent) gives "not a regular file"; a missing `a:b` still gives the URL message |
| 6 | 7: `adapter setup --manifest <relative name that is not a file>` stays relative | `_rc_setup_from_manifest` (A:~2090, absolute "only when it is a file") | stub tool that logs its args and cwd: the log shows the relative name, run in the root | when no `--manifest-path` and not a file and the name is a path by the tool's own rule (no colon before a slash), pass `$PWD/<name>` (lexical, no `cd`: the directory may not exist). A URL form is passed as given. Registration is not affected | adapter test: tool log shows `$PWD/<name>`, and a `a:b` URL form unchanged |
| 7 | 4: stopped move reaches "set up already" with no stopped-move check; message names `<distro>` | the two `_rc_setup_already_refusal` calls in `_rc_setup_from_manifest` (A:~2035 and A:~2062) and the function (A:~1958) | stub root with `moving.yaml` (`adding: fakefox2`): `setup --manifest m --distro d` and `setup --distro d --role r` both print "set up already ... `<distro>`" | `_rc_tool_usable \|\| return 1` before each call: it refuses with its stopped-move text naming the distro in `adding:`, and the usual unusable-root texts. `_rc_setup_already_refusal` itself unchanged: the stopped move is never reached there now | both entry points with `moving.yaml`: exit 1, message names `fakefox2` and `add-distro fakefox2`, not "set up already"; both with no `moving.yaml`: unchanged |
| 8 | 6: dry run under a parent that holds `.repos-manifest` | `R`: the `-e .repos-manifest` test of the root only | dry run `--manifest m.yaml --distro d` on `<sandbox>/outer/new` where `outer/.repos-manifest` exists: "would run"; the real run registers, init refuses (the tool's `find_system` walks the physical cwd and every parent, system.py:334), roll back | (checkpoint direction 5) after the root's own test, resolve the nearest existing ancestor of the root physically (`pwd -P`) and walk from there to `/`, `-e` or `-L` on each `.repos-manifest`; refuse naming the directory that holds it and giving "a directory outside that tree"; the root's own refusal text unchanged | register test: dry run and real run both refuse with the same message and write nothing; a root reached through a symlink into the holder's tree refused; a sibling directory without a holder registers; the existing "set up already" test passes unchanged |
| 9 | 9: location patterns | `R`: `manifest_is_remote`, `manifest_is_url`, the `M_PATH` branch | `user@host:` gets `manifest_is_remote`=true and `manifest_is_url`=false: told to add `--manifest-path`, then to drop it | (checkpoint direction 1) part (a) only: one rule for "this is a remote form", so `user@host:` (nothing after the colon) is told one thing both ways. **No bash mirror** of the tool's URL rules and no oracle table. One sentence in `docs/manifest/design.md`: the dry run checks the form of the location only and leaves the rest of the URL to `init`, whose refusal rolls the registration back. The box's second half is ticked with that reason | register test: `user@host:` gets one consistent message in the dry run; `gh:x` / `https://h/x` unchanged |
| 10 | 5: onboarding passes `--distro-dirs` only when asked | `.claude/skills/onboard-project/SKILL.md` | read: the skill asks one distro; the adapter takes one `--distro`, so several named distros can never be passed in one command | for the case where the user names more than one distro only: set up the first with `--distro-dirs` (dry run and real run), then `setup --distro <next>` for each other; (checkpoint direction 4) the text says each later `setup --distro` fetches repos and has its own yes. A single distro stays flat | (checkpoint direction 4) real-tool adapter test: `setup --manifest ... --distro-dirs --distro <first>` then `setup --distro <next>`, both distro directories resolved; plus the text check |
| 11 | 656: no change-log row for the merge of main; stale count | `docs/design.md` change log (last row at :1412) | `wc -l docs/design.md` against the last row's count | add the row "Main merged into issue 652's branch (ccd6c96a, aca0bb16)" in the form of the earlier merge rows and set this change's own row count to the file's final line count; the count is written in the last commit | none (document); checked by `wc -l` equal to the last row's count at commit time |

**Riskiest boxes, in order**: box 7 (two call sites where a root in each odd state reaches new code, and `_rc_tool_usable` can refuse a root that reached the "set up already" text before); box 8 (a refusal for every registration under a directory holding `.repos-manifest`, including a sandbox or tmp tree the tests build); box 3 (a changed gate: confirm no existing test builds a `.worktree-repos` link). The rest are one-line or text changes.

**Settled by the plan review and the checkpoint after it** (progress.md, `## Checkpoint` After: plan): commit 1 changes no code; commit 9 keeps one URL rule, no bash mirror; commits 3, 8 and 10 as revised in the table. Making the dry run refuse everything `init` refuses needs a tool command that checks a location without fetching, a pull request of its own (ADR-0022).

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | Part 1 (delivered): `_rc_tool_setup_distro` guard, `_rc_tool_config_layout` and its reader, `_rc_tool_layout` second look and seam, removed-route refusal masking, header comments. Part 2: `-r` first in `_rc_tool_flat_select`, `.worktree-repos` gate and header sentence, absolute relative `--manifest`, `_rc_tool_usable` before the two "set up already" refusals |
| `.agent/scripts/tests/test_ros2_colcon.sh` | Part 2: tests for the adapter commits above (stub tool and status stub, `chmod` case, `.worktree-repos` links, `moving.yaml` at both entry points) |
| `.agent/scripts/register_project.sh` | Part 2: parent walk for `.repos-manifest`, `-e` before `manifest_is_remote`, one URL rule and the tool's refusals mirrored in the `M_PATH` branch |
| `.agent/scripts/tests/test_register_project.sh` | Part 2: tests for those three |
| `.claude/skills/onboard-project/SKILL.md` | Part 2: several named distros |
| `.agent/projects.local.example` | Part 2: the `--manifest` sentence |
| `docs/manifest/design.md` | Part 2: the `.worktree-repos` sentence, the stopped-move and unreadable-file refusals, the dry-run refusals, what the dry run leaves to `init` (box 9) |
| `docs/design.md` | Part 2: change-log rows (the merge of main, this part) with the final line count |

## Prior Art

The adapter already reads `status --json` through the tool's own interpreter for `validate`; the layout field is the tool's output, so step 2 reuses that reader style rather than parsing `config.yaml`. The existing flat-root refusal text (A:1286-1295) is reused. `mask_url_userinfo` (`_project_registry.sh`) and `printf %q` are the repo's existing masking and quoting. Nothing new is built beyond one reader and one seam.

## Serves

The goal section "Quality of the work" (`README.md#quality-of-the-work`, its "A safeguard has to earn its cost"; the section is in `README.md`, not `docs/principles.md` as the checkpoint names it), and the design section `docs/manifest/design.md#the-tool-route`, which step 6 edits. The part's own design `tools/repos-manifest/docs/design.md` is read only.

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

- Settled: step 0 (b) does not refuse; it half-moves the root (above). The guard covers both (a) and (b). Whether the tool's `plan_move` should refuse that state is the owner's question (the plan review's "Question for the owner"), outside this plan.
- The seam name for box 2 is an implementer choice; the `status` call for the layout passes no `--distro` (`<x>` is not recorded yet, and the tool refuses an unrecorded one).

## Estimated Scope

Two pull requests. Part 1 is delivered. Part 2 is ten commits (nine boxes of issue 652 and the change-log row of 656; 656's hyphen box closes with no code change), one plan review and one code review round under the lighter manifest-work level; full pre-commit suite pass is left to the host.
