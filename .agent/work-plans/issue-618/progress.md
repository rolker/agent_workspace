---
issue: 618
---

# Issue #618 — Registration from a manifest in a git repo: suggestions deferred from pull request #617

## Issue Review
**Status**: complete
**When**: 2026-11-30 13:25 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #618

### Scope Assessment

**Well-scoped?** Yes — eight small fixes in two scripts and their tests, plus one ADR note; one pull request. All eight are still present at the named lines on this branch (line numbers checked against main with #617 merged).
**Right repo?** Yes — workspace scripts and ADR.
**Serves**: "A safeguard has to earn its cost" and the registration goal — `docs/design.md` (registration section).
**Design picture?** No change.
**Dependencies**: issue #613 overlaps (see Recommendations); issue #612 for the adapter's unmasked source line.

### Per-item check (file:line verified on this branch)

1. `host:path` / ssh alias without `--manifest-path` — real. `manifest_is_remote` (`register_project.sh:879`) needs `user@host:`; the `-f` branch falls through to "no such file" (`:938`) before any URL test. Small: test `manifest_is_url` (`:885`) in the `elif` at `:927` (or widen `manifest_is_remote`) plus one test.
2. Partial-sync test stops at NEXT and the refused repeat — real (`test_register_project.sh:947` region ends at `rm -rf "$MGK"`). Small: add the sync run and the no-options registration to that block.
3. Dry run succeeds for inputs `init` refuses; refusal lines print the shown URL unquoted — real. No check of `--manifest-path` (absolute, `..`) or scheme anywhere in `register_project.sh`; lines `:919`, `:928` print `$_m_shown` unquoted. Small to medium: validate path and scheme next to the `M_PATH` branch (`:912`), `printf %q` the shown value; one test per case.
4. `manifest_is_url` accepts `:`, `:x`, `gh:` — real (`:885`). Small: require non-empty host and path.
5. `--manifest` presence check on the flattened list — real (`register_session_root.sh:134`). Small: a flag set at parse time (`:113` region). Same defect as #613 item 1.
6. Tool-installed check between setting `_bu` and testing it — real (`:946`, ahead of `:951`). Small: move it after the bootstrap_url block; the local-file dry run refusal when the tool is missing stays, as #617 states.
7. No test: git form into a folder holding only `.claude/` with `init` failing — real gap (`test_register_project.sh:922` uses a missing root). Small: one stub test.
8. ADR-0021 Status note holds new options and the owner's words — real (`0021-...md:10`). Small doc edit; mechanism, not an owner question (a watch, not a violation).

### Issue #613 against #618

Same defect as a #618 item: 613-1 (`register_session_root.sh:128`) = 618-5; 613-7 (`manifest_is_remote` misses `host:path`) = 618-1; 613-3 (tool not installed not refused or shown by the dry run) = 618-6 (the dry-run refusal exists now; the ordering is what is left). 613-6 (`on_exit` NEXT "without --manifest") is already resolved: `manifest_next` (`:1359`) ends "then $M_RERUN", "re-run the same register_project.sh command without ..." (`:362`); tick it.
Small and in the same lines: 613-8 (unquoted `$TOOL_BIN`/`$M_DISTRO` in NEXT lines `:898`, `:1363`, `${SETUP_ARGS[*]}`), 613-2 (values starting with `-` for `--distro --role --with --fetch-from`, `:243`-`:288` option parser, `need_plain_value` already exists), 613-10 (duplicate `--distro`/`--role`, same parser). Trivial doc: 613-11 (`docs/manifest/design.md` URL-without-path wording). Optional, other file: 613-12 (adapter prints `source` unmasked, `adapter.sh:675`-`:695`; also issue #612: fix once, tick in both).
Not worth folding in: 613-4 (NEXT for a non-empty root, needs a wording decision with the check at `:1349`), 613-5 (rollback of parent directories, rollback logic and its tests), 613-9 (adapter relative-path handling, adapter file, local-file route).

### What the owner hits on a git-repo manifest route, most likely first

1. 618-6 and the missing-tool case: a fresh machine without the tool refuses the dry run too, with the install command in the message (works, but the ordering is wrong when bootstrap_url is also set).
2. 618-1: an ssh alias or `host:path` URL gives "no such file", not the `--manifest-path` guidance.
3. 618-3: a mistyped absolute or `..` `--manifest-path` passes the dry run and fails in `init` (rolled back).
4. 618-4 and 618-5 and 618-7 and 618-2 and 618-8: not reachable by a normal call (empty host, an option value containing ` --manifest `, test and ADR gaps).

### Recommendations

- Fix all eight in one pull request, each with its test; tick 613-6 as resolved.
- Add to the same pull request the 613 items that share lines: 613-1 (is 618-5), 613-7 (is 618-1), 613-3 (is 618-6), 613-8, 613-2, 613-10 and 613-11; do 613-12 only if the adapter is touched for issue #612.
- Leave 613-4, 613-5 and 613-9 for their own pass.
- No owner question: the decision on a password URL stands (warn-only); the ADR note edit is mechanism.

### Actions
- [ ] Fix all eight in one pull request, each with its test; tick 613-6 as resolved.
- [ ] Add to the same pull request the 613 items that share lines: 613-1 (is 618-5), 613-7 (is 618-1), 613-3 (is 618-6), 613-8, 613-2, 613-10 and 613-11; do 613-12 only if the adapter is touched for issue #612.
- [ ] Leave 613-4, 613-5 and 613-9 for their own pass.
- [ ] No owner question: the decision on a password URL stands (warn-only); the ADR note edit is mechanism.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:23 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; none changes what the work is for)
**After**: issue-actions
**Decision**: proceed

The Issue Review at `76461845` finds all eight suggestions still real and small, and no owner question. The drive was started on the owner's go-ahead of 2026-11-30: "While I'm testing the new code, I want you to keep orchestrating progress on the rest of the manifest work."

Taken into this pull request from issue 613 (suggestions deferred from pull request 610, registration from a local manifest file), because they are in the same lines of the same scripts: 613's item 1 (the same defect as this issue's `--manifest` presence check), item 7 (`manifest_is_remote` misses `host:path`, the same defect as this issue's first item), item 3 (the tool-installed check, the same as this issue's sixth), item 8 (unquoted `$TOOL_BIN` and `$M_DISTRO` in NEXT lines, `${SETUP_ARGS[*]}` in the dry run), item 2 (values starting with `-` for `--distro`, `--role`, `--with`, `--fetch-from`), item 10 (a repeated `--distro` or `--role`) and item 11 (the settings table's wording in `docs/manifest/design.md`). 613's item 6 is reported already resolved; the plan confirms it against the source. Left for issue 613's own pass: its items 4, 5, 9 and 12. The pull request says "Closes #618" and "Part of #613"; nothing is written on issue 613 by the host.

Not reopened: a repo URL carrying a password stays warn-only (owner, 2026-11-30).

Manifest work, lighter review level.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 13:55 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-618/plan.md` at `ac5574f6`

Thirteen small items in one pull request, each with its test: the eight suggestions of #618 plus #613 items 1, 7, 3, 8, 2, 10 and 11 (613-6 confirmed already resolved in `manifest_next`; 613-4, 5, 9, 12 left out; password URL stays warn-only). Items 2 and 7 of #618 are coverage only (they pass before); the choices left open are listed in the plan under "Decisions made (owner may veto)"; no owner question.

## Plan Review
**Status**: complete
**When**: 2026-11-30 13:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #618 — Registration from a manifest in a git repo: suggestions deferred from pull request #617
**Plan**: `.agent/work-plans/issue-618/plan.md` at `ac5574f6`
**Branch**: `feature/issue-618`

Ready on the condition that the implement phase follows findings 1-6 below as directions. None of them changes the plan's scope; each corrects a test or a mechanism detail that, as written, would fail, pass vacuously or change a correct call's output. Every code claim and line number of items 1-13 was checked against this branch (`register_project.sh`, `register_session_root.sh`, the tool's `location.py`/`manifest.py`/`init.py`/`cli.py`, `adapter.sh`). Test anchors have drifted slightly: the loop "at :922" is at `test_register_project.sh:915`, "940-955" is 942-954, "957-967" is 956-963.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | 13 small items, 2 scripts, 2 test files, 2 docs; one PR |
| Issue alignment | Good | All eight #618 items and #613-1, 2, 3, 7, 8, 10, 11 covered; 613-6 confirmed resolved (`manifest_next` :1360-1364, `M_RERUN` :362). Serves: "The registration goal under 'A safeguard has to earn its cost': docs/design.md#registry-and-adapters" — anchor exists (`docs/design.md:424`), but the goal is a bullet under README "### Quality of the work", so cite that section (finding 9) |
| File targeting | Good | Right files; no other caller parses the refusal lines (grep of `.claude/skills`, `.agent/scripts`) |
| Consequences | Needs work | Item 4's claim that existing assertions omit the value is wrong (finding 1) |
| Principle alignment | Needs work | "Test what breaks": the tests of items 5, 7 and 10 do not test what they claim (findings 3, 4, 5) |
| ADR compliance | Good | ADR-0008 forms: see finding 8; ADR-0013/0017 fine |
| ROS conventions | N/A | Workspace plan |

### Regression check per changed rule (inputs that work today)

- Item 2, `manifest_is_url` → `^[^/:]+:.`: `file:///path`, `ssh://user@host/repo.git`, `git@host:org/repo.git`, `host:repo.git`, `example.invalid:org/sys.git`, `gh:org/sys.git` (the four at test :902) all still match. `C:\x` still matches (the tool also reads it as scp `host:path`, so unchanged and consistent). An existing local file whose name has a colon: with `--manifest-path` it was and stays a URL (the tool reads it so too); without `--manifest-path` the `-f` branch (:922) still comes first (test :848-851 stays green). Newly refused: `:`, `:x`, `gh:`, which the tool's scp branch refuses (`sep <= 0 or sep == len(url) - 1`, `manifest.py`). Matches the tool exactly for these forms.
- Item 1: only reached for an argument that is not a regular file, so every working call is unchanged; an existing directory named `a:b` now gets the URL guidance instead of "is not a regular file" (both refusals).
- Item 3(a): the tool's `_check_path` (`location.py:87-101`) refuses exactly a leading `/` and a `..` component (plus `-` and empty, already refused at parse). `a/..b/m.yaml`, `./m.yaml`, `sys/m.yaml` pass both. Matches.
- Item 3(b): the tool refuses every `://` URL that does not start with `https://`, `http://`, `ssh://` or `file://` (`url_path`: not those, `"://"` in it so not scp, not a leading `/` → refused). So `git://`, `git+ssh://`, `ssh+git://` and `ftp://` are all refused by `init` today; refusing them in the dry run is correct, not narrower. But see finding 2 on case.
- Item 6: with no `bootstrap_url` the order of checks is unchanged; with one, both orders refuse.
- Item 8: `--with`, `--distro`, `--role` values are the tool's names (`_NAME = [A-Za-z][A-Za-z0-9_-]*`, starts with a letter); a `--fetch-from` prefix starting with `-` is refused by the tool's `not_an_option`. No legitimate value starts with `-`.
- Item 9: `init` takes several `--distro` (`cli.py:279-281`, "more than one with --distro-dirs"), but `register_project.sh` passes exactly one (`M_DISTRO`, :343, :1130) and says so (:330, "sets the root up for one distro"); onboard-project passes one (`SKILL.md:292`). A repeat today silently keeps the last; the refusal breaks no working call. Not an owner question.
- Item 7: `%q` is the identity for the paths and distros the tests use; it changes the printed step only for a root holding a shell-special character, where today's line would not run.

### Findings

1. **[Consequences] medium — `.agent/scripts/register_project.sh` item 4, `.agent/scripts/tests/test_register_project.sh`**: the plan says no existing assertion includes the value; three do: `:817` (`*"--manifest https://***@example.invalid"*": a URL..."`), `:839` (`"--manifest $6: a URL..."`) and `:847` (`"$3: no such file"`). `${_m_shown@Q}` breaks all three and adds quotes to every refusal of an ordinary value (the owner's route today). It is also bash-4.4-only in a script that sources `_project_registry.sh`, whose `mask_url_userinfo` (:2972) deliberately avoids bash-4 syntax for macOS bash 3.2. Direction: quote only a value holding a control character, `[[ "$_m_shown" == *[[:cntrl:]]* ]] && _m_shown="$(printf '%q' "$_m_shown")"`, once after :911 (and for the new item-3 lines). Ordinary values then print exactly as today, `:817/:839/:847` stay green, and the new test asserts the `$'bad\nname'` form and no raw newline inside the ERROR line.
2. **[Approach] low — `register_project.sh` item 3(b)**: the plan makes the scheme test case-insensitive; the tool's is case-sensitive (`url.startswith(s)` over `_URL_SCHEMES`), so `HTTPS://h/x` passes a case-insensitive dry run and `init` refuses it — the bug item 3 exists to remove. Direction: `case "$MANIFEST" in https://*|http://*|ssh://*|file://*) ;; *://*) refuse ;; esac`, case-sensitive, and add `HTTPS://example.invalid/sys.git` to the refused list in the test.
3. **[Test what breaks] medium — `.agent/scripts/tests/test_register_session_root.sh` item 5**: `rsr --distro --manifest fakefox` is a usage error today and after the fix (`fakefox` is a stray argument, `*) usage` at the parse loop, before the presence check), and it prints the usage text, not the "go with --manifest" message, so the planned message check would fail after the fix. Use `--distro --manifest` (no trailing word). `--fetch-from "x --manifest y"` must be its own quoted call, not an entry of the word-split loop at :342 (split, it becomes a real `--manifest y`). Before the fix both cases also end in exit 2 (register_project.sh's own usage error), so assert the exact message "register_session_root: --manifest-path, --manifest-ref, --distro, --role, --with and --fetch-from go with --manifest" for both: that is the assertion that fails before.
4. **[Test what breaks] medium — `test_register_project.sh` item 7**: a root at `$SANDBOX/mroots/sp ace` is refused at `register_project.sh:720` (a root path with blanks, `=` or `#`) and its basename is no valid project name (:711), so the test never reaches the sync step. Use a parent directory with a character `%q` escapes that the root check allows, e.g. `$SANDBOX/mroots/a&b/mk` (or `o'k`), assert NEXT contains `cd $(printf %q "$root") && ...`, extract the step from the output (as :1505 does) and run it with `bash -c`: it fails before (unquoted `&`) and exits 0 after.
5. **[Test what breaks] medium — `test_register_project.sh` item 10**: as written the step is hand-typed (`bash -c "cd $MGK && ... sync --distro fakefox"`), so it cannot catch the NEXT text drifting, the regression it is meant to catch; and the stub already exits 0 for any subcommand under the default `STUB_INIT=made`. Direction: extract the step from `$out` with the `grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?'` of :1505, run it literally, and assert `MLOG` reads `INIT_IN:$MGK ARGS:sync --distro fakefox`. Passing the gate with a stub would need `layers.txt`, a repos file per layer and the tool's `status` output (`adapter.sh` `_rc_tool_validate` :1236, `_rc_tool_status` :1102); take the plan's fallback (no stub registration) and point the comment at the real-tool test at :1485-1523, which already runs the printed step and registers.
6. **[Test what breaks] low — `test_register_project.sh` items 10 and 11**: to show they are not vacuous, break the script once each (item 10: change the `manifest_next` text at :1363, e.g. drop `--distro`; item 11: make the rollback remove an existing root, or drop the `.claude/` exception in `root_is_empty`), confirm the new test fails, revert, and say so in the progress entry. For item 11 assert `init` ran (MLOG non-empty), `.claude/` and a file inside it are unchanged, nothing else is in the folder after `early`, and for `made-fail` the "existed before; it holds what init left" line and no `KEPT=` (condition at :1395).
7. **[Approach] low — `register_project.sh` item 9**: the arm at :280 also covers `--parent`, `--worktrees`, `--default-instance`; set `DUP_FIELD` only in the split `--distro|--role` arm (item 8's split), so the refusal is exactly what #613-10 asks. The message should say why: "--distro given twice: registration sets the root up for one distro".
8. **[ADR compliance] low — `docs/decisions/0021-...md` item 12**: ADR-0008 literally lists a Status note pointing to a related ADR, References "listing related ADRs" and link/typo fixes; a Status note pointing to issues and docs, and owner quotations in References, follow the precedent of ADR-0002/-0011/-0018 (one-line notes about retirements) rather than ADR-0008's text. The edit still reduces what the Status holds, so it is the right direction; the plan's ADR table should say "the Status-note form of ADR-0002/-0011/-0018 and a References entry", not "only in the forms ADR-0008 lists". Word the References bullet like the existing "Issue #466 (this change)" bullet ("Issue #473, the owner's rules on the source: \"...\"; \"...\""), keep the 2026-11-30 quotation attributed to the issue it was said on, and run the byte-for-byte check of the three quoted strings before and after.
9. **[Issue alignment] low — `.agent/work-plans/issue-618/plan.md`**: the Context says "Items 2 and 7 add coverage only" and the Principles table "for 2, 7, 12, 13"; in the plan's own numbering those are items 10 and 11 (618-2 and 618-7); items 2 and 7 change code. The Serves line names a goal bullet; the goal section is README "Quality of the work" (`README.md:33`, bullet at :37). The principle is "Test what breaks", not "Test with the fix". Correct the wording in the PR description; no plan re-commit needed.

No finding is an owner question. The password-URL warn-only decision is not reopened.

### Summary

The plan is sound and each change refuses only inputs the tool itself refuses (checked against `location.py`, `manifest.py`, `init.py`, `cli.py`); no working call is refused. Two mechanism choices need correcting before code (finding 1: quote only control-character values, not `@Q`, since `@Q` changes every refusal and breaks three existing tests; finding 2: case-sensitive schemes). Three tests as written would fail or pass vacuously (findings 3-5).

### Recommended Actions

- [ ] Item 4: quote `_m_shown` with `printf '%q'` only when it holds a control character; keep :817, :839, :847 unchanged and green (finding 1)
- [ ] Item 3(b): case-sensitive prefix test on the four schemes; add `HTTPS://...` to the refused cases (finding 2)
- [ ] Item 5: test `--distro --manifest` and a quoted `--fetch-from "x --manifest y"` call, each asserting the register_session_root message (finding 3)
- [ ] Item 7: test root under a parent with `&` (or `'`), step extracted from the output and run (finding 4)
- [ ] Item 10: extract the step from the output, assert MLOG's sync line, fallback without stub registration, comment naming :1485-1523 (finding 5)
- [ ] Items 10, 11: break the script once each, record that the test fails, revert (finding 6)
- [ ] Item 9: `DUP_FIELD` only in the `--distro|--role` arm, message saying one distro (finding 7)
- [ ] Item 12: ADR table wording and References bullet form; quote check before and after (finding 8)
- [ ] PR description: plan's item-number slips, Serves section, principle name (finding 9)

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:31 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is ready on condition that its findings are followed; none is an owner question)
**After**: plan
**Decision**: proceed

The Plan Review at `f8d00675` found the plan ready provided the implementer follows findings 1 to 6; all nine go into the implement handoff as directions. It checked each changed check against inputs that work today and found none newly refused except what the manifest tool itself refuses. Finding 1 changes the plan's item 4: a refused value is quoted with `printf '%q'` only when it holds a control character, not with `${var@Q}` (which would change every refusal line on the route the owner is testing, break three existing tests and need bash 4.4).

## Implementation
**Status**: complete
**When**: 2026-11-30 13:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-618 at `6f3f58bc`

Thirteen commits, one per plan item, each with its test (items 12 and 13 are doc-only), following the Plan Review's nine findings at `f8d00675` where they differ from the plan.

- `34cae808` item 1 (618-1, 613-7): `manifest_is_remote` also accepts `manifest_is_url`, so `host:path` and an ssh alias without `--manifest-path` get the `--manifest-path` guidance, not "no such file"; `org/sys.git` still "no such file".
- `881bb64d` item 2 (618-4): `manifest_is_url` is `^[^/:]+:.`; `:`, `:x`, `gh:` with `--manifest-path` get the pairing refusal (added to the existing loop).
- `219f1cab` item 3 (618-3, 613-7 tail): with `--manifest-path`, a path starting with `/` or holding a `..` part, and a `://` URL whose scheme is not `https://`, `http://`, `ssh://`, `file://` as written (case-sensitive, finding 2; `HTTPS://`, `git://`, `ftp://` tested), are refused before anything is written, dry run too. `sys/m.yaml`, `a/..b/m.yaml`, `./m.yaml` still pass.
- `0fae5328` item 4 (618-3): per finding 1, no `${var@Q}`: the shown `--manifest` and `--manifest-path` values go through `printf '%q'` only when they hold a control character; ordinary values print exactly as before (the existing value assertions, now near `test_register_project.sh:817`, `:839`, `:847`, pass unchanged).
- `4f54538c` item 5 (618-5, 613-1): `register_session_root.sh` sets `HAVE_MANIFEST` in the parser. Tests per finding 3: `--distro --manifest` with nothing after it, and `--fetch-from "x --manifest y"` as its own quoted call, each asserting the register_session_root message.
- `41c87caf` item 6 (618-6, 613-3): the tool-installed check moved after the bootstrap_url refusal.
- `734f2c8e` item 7 (613-8): helper `manifest_sync_cmd` (`cd %q && %q sync --distro %q`) at the "set up already" line and in `manifest_next`. Test per finding 4: root `$SANDBOX/mroots/a&b/mk`, the step taken from the output and run (stub's sync log checked).
- `a8a8d6f3` item 8 (613-2): `--with`, `--fetch-from`, `--distro`, `--role` use `need_plain_value`; `--distro|--role` get their own parser arm.
- `b66c9074` item 9 (613-10): per finding 7, `DUP_FIELD` only for `--distro`/`--role`; with `--manifest` the refusal is "--distro given twice: registration sets the root up for one distro, with one role"; without `--manifest` last-wins (tested).
- `680be0d3` item 10 (618-2, coverage): the step is taken from the made-fail output, run, and the stub's log checked for `sync --distro fakefox`; no stub registration; a comment names the real-tool test that runs the printed step and registers. Broken once: `manifest_next` changed to drop `--distro` (and the quoting); the new check and the NEXT check failed (3 passed, 2 failed); reverted.
- `8965e561` item 11 (618-7, coverage): `--manifest gh:org/sys.git --manifest-path m.yaml` into a folder holding only `.claude/` (with a file in it): `early`: init ran once there, no line, no settings file, no `KEPT=`, the folder holds only `.claude/` with its content unchanged; `made-fail`: what the code prints today is "<root> existed before; it holds what init left" and no `KEPT=`, `.claude/` unchanged beside `.repos-manifest/`. Broken once: the `.claude` exception in `root_is_empty` removed; 4 of the 6 checks failed (init never ran); reverted.
- `c75782b2` item 12 (618-8): ADR-0021's Status note is now a one-line dated pointer (the form of ADR-0002, -0011, -0018); the three quotations moved word for word into two References bullets (issue #473; issue #615, the owner on 2026-11-30). Each quotation was compared with `grep -F` before and after: once in the file each time.
- `6f3f58bc` item 13 (613-11): `docs/manifest/design.md`'s settings table now says `init` refuses a URL given without `--manifest-path`.

Failing before the fix, each run against the unfixed script: items 1 (4 of 6 checks failed), 2 (6 of 6), 3 (all 20), 4 (6 of 8), 5 (2 of 2, in the full session-root suite), 6 (2 of 2), 7 (3 of 3), 8 (4 of 4), 9 (4 of 5; the last-wins check passes before by design).

Where the plan and the source or review differ: the plan's item 4 (`${var@Q}`), item 3(b)'s case-insensitive scheme, and the tests of items 5, 7 and 10 follow findings 1-5 instead. The plan's wording slips (finding 9): its "Items 2 and 7 add coverage only" and "for 2, 7, 12, 13" mean items 10 and 11 (618-2 and 618-7); the Serves line is README "Quality of the work" (the bullet "A safeguard has to earn its cost"); the principle is "Test what breaks". Not re-committed in the plan.

613 item 6 is already resolved, confirmed in source: `manifest_next` (`register_project.sh:1399`) ends "then $M_RERUN", and `M_RERUN` (`:371`) is "re-run the same register_project.sh command without --manifest, ...". Nothing written on issue 613. A repo URL with a password stays warn-only (not touched).

Suites run, each on its own: `test_register_project.sh` "test_register_project: 419 passed, 0 failed"; `test_register_session_root.sh` "test_register_session_root: 97 passed, 0 failed"; `test_adapter.sh` "Results: 267 passed, 0 failed"; `test_fresh_clone_no_project.sh` "Results: 26 passed, 0 failed"; `test_project_file.sh` "Results: 701 passed, 0 failed"; `test_project_integration_audit.sh` "286 passed, 0 failed"; `test_project_registry.sh` "Results: 423 passed, 0 failed"; `test_script_tests_hook_scope.sh` "374 passed, 0 failed"; `test_skill_paths.sh` "263 passed, 0 failed"; `test_validate_workspace_stale.sh` "126 passed, 0 failed"; `test_worktree_create.sh` "PASS: 113, FAIL: 0". Commits made with `SKIP=validate-script-tests`; every other hook ran. The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 13:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-618 at `d74e57bb`
**Base**: origin/main
**Depth**: Standard (reason: touches docs/decisions/ ADR-0021 and two registration scripts)
**Must-fix**: 0 | **Suggestions**: 6
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

A call that worked before prints and does the same, except where the branch means to change it (the sync step quoted with printf %q; refusals of values the tool refuses too). Checked against the tool: `manifest_is_url` (`^[^/:]+:.`) newly refuses only `:`, `:x`, `gh:`, which `url_path` refuses (manifest.py:333-337); bracketed hosts still match. The `--manifest-path` check matches `_check_path` (location.py:87). The scheme check is case-sensitive, as the tool's `startswith` is (manifest.py:307); a value with `://` and another scheme falls to the tool's local-path branch and is refused, so the dry run refuses nothing the tool accepts. Values without a control character print as before; `printf %q` reaches only error lines and the sync step. No caller (onboard-project SKILL.md:292, the ros2_colcon adapter, docs examples) repeats `--distro`/`--role` or passes a value starting with `-`. The bootstrap_url move changes only which message comes first when both apply; without `--manifest` the block is not entered. The two coverage tests check the stub's log (exact `INIT_IN:... ARGS:...`), not only printed text; the implementer broke each once and saw them fail. ADR-0021: the three quotations are byte-identical before and after (sorted quote lists diffed); the note is a dated one-line pointer, the form of ADR-0002's. Run: test_register_project.sh 419 passed 0 failed; test_register_session_root.sh 97 passed 0 failed. shellcheck not installed on this machine (not run). Cross-model: Gemini completed (3 must-fix claimed, each judged a suggestion or pre-existing: none is a regression, the tool refuses each input; its case-insensitive scheme claim is a false positive); Codex completed (2 must-fix claimed, judged suggestions: control characters in the new parser refusals, and URLs the dry run passes but init refuses, which the dry run never claimed to check). Space-path test suggestion (both) dropped: roots with blanks are refused at register_project.sh:729.

### Findings
- [ ] (suggestion) `need_plain_value` on `--distro`/`--role` also applies without `--manifest` (before: `--distro -x` wrote `distro=-x`); the comment says the value "would reach the tool's init", wrong for that case: say it is deliberate for the registry line too, or check only with `--manifest` — `.agent/scripts/register_project.sh:253`
- [ ] (suggestion) `manifest_is_remote` now runs before the `-e` branch, so an existing non-regular entry such as a directory `a:b` gets the URL / add `--manifest-path` message instead of "is not a regular file"; move the `elif [ -e ]` branch above it — `.agent/scripts/register_project.sh:962`
- [ ] (suggestion) `$(mask_url_userinfo ...)` strips trailing newlines before the control-character check, so a refused `--manifest` ending in a newline prints as a different value; check `$MANIFEST` itself for `[[:cntrl:]]` — `.agent/scripts/register_project.sh:930`
- [ ] (suggestion) `need_plain_value`'s refusal prints a value holding control characters raw (now reached by `--with`, `--fetch-from`, `--distro`, `--role`); quote it as the manifest refusals do — `.agent/scripts/register_project.sh:260`
- [ ] (suggestion) The dry run still passes git locations init refuses: `https:///x`, `ssh://host` (no path), `gh:` followed by a control character (`.` in the ERE matches it), and `user@host:` without `--manifest-path` gets "add --manifest-path" then, with it, "drop --manifest-path"; tighten `manifest_is_url`'s tail to a non-control character and align `manifest_is_remote`'s two older clauses — `.agent/scripts/register_project.sh:890`
- [ ] (suggestion) The git-form cut-short test runs the printed sync with the stub but does not register afterwards; the real-tool test that does starts from a local file — `.agent/scripts/tests/test_register_project.sh:1037`

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:58 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the one pre-push review approved the branch and the full pre-commit pass passed)
**After**: publish
**Decision**: publish

The Local Review (Pre-Push) at `f80f2fba` approved the branch (round 1, Ship: recommended; no must-fix, six suggestions). After it the host merged origin/main (`7f5cdc06`), because pull request 609 (the four worktree scripts take the workspace's main checkout as their root) had merged; the merge was clean and touches none of this branch's files. The host's full pre-commit pass then ran on `7f5cdc06` with no SKIP and every hook passed, the script suites included (exit 0).

The review's six suggestions, for the findings question and the one follow-up issue:

- `--distro` and `--role` are now refused when they start with `-` even without `--manifest` (before, `--distro -x` wrote `distro=-x` to the registry line); the comment's reason is wrong for that case: say it is deliberate or check only with `--manifest` — `.agent/scripts/register_project.sh:253`
- An existing directory named like `a:b` now gets the "URL or git location, add --manifest-path" message instead of "is not a regular file"; move the `elif [ -e ]` branch above `manifest_is_remote` — `.agent/scripts/register_project.sh:962`
- `$(...)` strips trailing newlines before the control-character check, so a refused value ending in a newline prints as a different value; test `$MANIFEST` itself — `.agent/scripts/register_project.sh:930`
- The `need_plain_value` refusal prints control characters raw, and four more options now reach it; quote the value as the manifest refusals do — `.agent/scripts/register_project.sh:260`
- The dry run still passes some locations `init` refuses (`https:///x`, `ssh://host` with no path, `gh:` followed by a control character), and `user@host:` without `--manifest-path` is told to add it, then to drop it once added; tighten the pattern and align the two older clauses of `manifest_is_remote` — `.agent/scripts/register_project.sh:890`
- The cut-short git-form test runs the printed sync step against the stub but never registers afterwards; the real-tool test that does register starts from a local manifest file — `.agent/scripts/tests/test_register_project.sh:1037`

Outside reviewers: Gemini ran (three must-fix ratings, downgraded by the lead reviewer: none a regression, the tool refuses each input; one of its claims, that the tool reads schemes case-insensitively, was wrong). Codex ran (two must-fix ratings, downgraded for the same reason). Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Local Review
**Status**: complete
**When**: 2026-11-30 14:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #620 at `4514dc71`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 4

Codex ran alone (55 s, EXIT=0) on the pull request's title, URL and final diff; 5a-5d skipped per the cold-read rule. Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot"). Codex's two must-fix claims are downgraded by the lead: (1) an unescaped control character in a refused '-'-leading value is the message for an input the tool itself refuses, not a defect in a call that worked on main; (2) the `echo` of a `printf %q` step is changed only under `xpg_echo`, which bash does not set in a script unless BASHOPTS carries it in, and the step printed on main was not quoted at all, so this is a hardening, not a regression.

### Findings
- [ ] (suggestion) need_plain_value prints a refused value that starts with '-' without the control-character quoting the --manifest refusals got; quote it the same way — `.agent/scripts/register_project.sh:260`
- [ ] (suggestion) the sync step quoted with printf %q is printed through echo (refusal and manifest_next); printf '%s\n' keeps it copyable under xpg_echo — `.agent/scripts/register_project.sh:1399`
- [ ] (suggestion) $(mask_url_userinfo ...) drops a trailing newline before the [[:cntrl:]] check, so such a value prints as if it had none — `.agent/scripts/register_project.sh:930`
- [ ] (suggestion) the comment cites the real-tool "printed next step, run literally" test as covering the failed-init NEXT, but that test (line 1617) registers without --manifest; correct the comment or drive the failed-init step through to STATUS=registered — `.agent/scripts/tests/test_register_project.sh:1034`

## Integrated Review
**Status**: complete
**When**: 2026-11-30 14:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #620 at `4514dc71`
**Sources**: 3 (Local Review (Pre-Push) @ `d74e57bb` (recorded at `f80f2fba`; the `sources` helper marks it stale only because the merge of origin/main at `7f5cdc06` touched `.agent/WORKTREE_GUIDE.md`; every cited line was re-read at the head and still applies), Local Review @ `4514dc71` (Codex cold read), CI rollup)
**Cross-source confirmations**: 0 (three findings are raised by both local reviews, but only the cold read covers the head by the helper's rule; each is listed once, naming both)
**CI**: all-pass

No pull-request reviews and no conversation comments on #620; Copilot not requested (owner, 2026-11-30: "Stop asking and waiting for copilot"). CI at `4514dc71`, both workflow runs: Lint (pre-commit), Validate Adapter Contract, Validate Documentation, repos-manifest tests (Python 3.10 and 3.14) all pass.

The cold read's two downgrades from Codex's must-fix hold. (1) `need_plain_value` (:260) prints a refused '-'-leading value without the `printf %q` quoting; the value is still refused before anything is written, so only the message for an input nobody passes on purpose can be garbled. (2) The `printf %q` sync step printed through `echo` (:915, :1399) changes only under `xpg_echo`: the shebang is `#!/usr/bin/env bash` with no `-O`, the skills (onboard-project, audit-project) and the ros2_colcon registration.conf run it by path, nothing in the repo sets `xpg_echo` or `BASHOPTS`, and `BASHOPTS` is not exported in this environment (`printenv BASHOPTS` empty; `shopt xpg_echo` off in bash 5.3.9). Even with it on, `%q` output for a root (blanks, '=' and '#' refused at :729) holds a backslash escape `echo -e` reads only when the path or distro holds a backslash or a control character. On main the step was printed unquoted (`cd $PROJECT_ROOT && $TOOL_BIN sync --distro $M_DISTRO`, main :898 and :1363), so a value needing quoting was already not runnable as printed: a hardening, not a regression.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb` + Local Review @ `4514dc71`) `need_plain_value`'s refusal prints the value raw; it now reaches `--manifest-path`, `--manifest-ref`, `--with`, `--fetch-from`, `--distro`, `--role`: quote a value holding a control character with `printf %q`, as the `--manifest` refusals do — `.agent/scripts/register_project.sh:260` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb` + Local Review @ `4514dc71`) `$(mask_url_userinfo ...)` drops trailing newlines before the `[[:cntrl:]]` check, so a refused `--manifest` ending in a newline prints as a different value; test `$MANIFEST` itself for a control character — `.agent/scripts/register_project.sh:930` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb` + Local Review @ `4514dc71`) The git-form cut-short test's comment says the real-tool test "runs the printed step and then registers", but that test (:1617) starts from a root init set up directly and registers without `--manifest`, so the failed-init NEXT is never followed through to STATUS=registered; correct the comment, or drive this step through to a registration — `.agent/scripts/tests/test_register_project.sh:1034` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review @ `4514dc71`) The `printf %q` sync step is printed through `echo` (:915 and `manifest_next` :1399), and `final` prints NEXT through `echo` again (:480); use `printf '%s\n'` at all three if the step is to stay copyable under `xpg_echo` (changing :1399 alone is not enough) — `.agent/scripts/register_project.sh:1399` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb`) `need_plain_value` on `--distro`/`--role` also applies without `--manifest` (on main `--distro -x` wrote `distro=-x`); the comment's reason ("would reach the tool's init") is wrong for that case: say it is deliberate for the registry line too, or check only with `--manifest` — `.agent/scripts/register_project.sh:253` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb`) `manifest_is_remote` runs before the `-e` branch, so an existing non-regular entry named like `a:b` gets the URL / add `--manifest-path` message instead of "is not a regular file"; move the `elif [ -e ]` branch above it — `.agent/scripts/register_project.sh:962` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)
- [x] (suggestion, Local Review (Pre-Push) @ `d74e57bb`) The dry run still passes git locations init refuses (`https:///x`, `ssh://host` without a path, `gh:` followed by a control character), and `user@host:` without `--manifest-path` is told to add it, then to drop it; tighten `manifest_is_url`'s tail to a non-control character and align `manifest_is_remote`'s two older clauses — `.agent/scripts/register_project.sh:890` (deferred: owner, 2026-11-30: Merge; follow-up issue 622)

### False positives
- (Codex, via Local Review @ `4514dc71`) the two must-fix ratings (control characters in the '-'-leading refusal; `echo` of the `%q` step) as regressions — both are suggestions: the first only formats the message for a value that is refused before anything is written, and the second needs `xpg_echo`, which no ordinary invocation sets, and improves on main's unquoted step either way.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:20 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

"Merge (Recommended)"

Asked at the findings checkpoint for pull request 620, together with the merge question as the manifest-work rule says, after the Integrated Review at `9c5e4cc8` (CI all-pass on `4514dc71`, no must-fix, seven suggestions from the pre-push review and the Codex cold read, three of them found by both). The dialog listed all seven with their `file:line`, the two Codex must-fix ratings that two reviewers downgraded with the reasons, and what the pull request does. The option he chose read: "I open one follow-up issue holding F1 to F7, tick them as deferred, and merge through the merge script. Issue 618 closes. Your machine under test gets the fixes at its next pull of main." The other options offered were to hold the merge until his test is done, or to fix some first.

The follow-up issue for this pull request's deferred suggestions is #622 (one issue, its body naming pull request 620), opened on this answer under the standing authorization of the manifest-work rule.

Outside reviewers for this pull request: Gemini and Codex ran in the one pre-push round; the cold read's agent was Codex; Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot"). The cold read ran straight after the push, before triage, so the merge question was asked once.
