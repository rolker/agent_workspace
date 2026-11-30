# Plan: Registration from a manifest in a git repo: suggestions deferred from pull request #617 (onboard-project sets an empty folder up from a manifest)

## Issue

https://github.com/rolker/agent_workspace/issues/618  (also takes in items of #613: pull request says "Closes #618" and "Part of #613")

## Context

Eight suggestions deferred from pull request #617, plus the items of #613 that sit in the same lines of the same two scripts (`register_project.sh`, `register_session_root.sh`). These scripts are the route the owner is testing on a real machine now: every fix refuses or words something only for an input that is wrong today; no correct call changes what it does or prints. Line numbers are on this branch (`9419a393`).

Checked against source:

- #613 item 6 (on_exit's NEXT "without --manifest") is already resolved: `manifest_next` (`register_project.sh:1360-1364`) prints "... then $M_RERUN", and `M_RERUN` (`:362`) is "re-run the same register_project.sh command without --manifest, --manifest-path, ...". Tests assert it (`test_register_project.sh:948`, `:1035`, `:1046`; `test_register_session_root.sh:333`). Nothing to do; tick it on #613.
- A repo URL carrying a password stays warn-only (owner, 2026-11-30). Not touched.
- Left out (own pass): #613 items 4, 5, 9, 12.
- "Fails before" below was reasoned from the code; the implementer runs each new test against the unfixed script first. Items 2 and 7 add coverage only, so they pass before (no code changes); each says what regression it would catch.

## Approach

All in one pull request, one atomic commit per item (or per pair where the same line changes), each with its test. Tests go in `.agent/scripts/tests/test_register_project.sh` (the sandbox with the stub tool `$WSM/.venv/bin/repos-manifest`, helpers `mreg`, `has`, `check`, `MLOG`, `MG`/`MGURL`, `MRERUN`) and `test_register_session_root.sh`.

1. **618-1 / 613-7: `host:path` and ssh alias without `--manifest-path`** (`register_project.sh:879-887`, branch at `:927`). Widen `manifest_is_remote` to also accept what the tool reads as a URL: `[[ "$1" == *://* ]] || [[ "$1" =~ ^[^/:@]+@[^/:]+: ]] || manifest_is_url "$1"` (`manifest_is_url` is defined right below it; bash resolves it at call time). The `-f` branch (`:922`) still comes first, so an existing file named `a:b` is a file. Update the comment above it ("user@host:path" becomes "[user@]host:path, an ssh alias"). Effect: `example.invalid:org/sys.git` and `gh:org/sys.git` without `--manifest-path` get the `--manifest-path` guidance (`:928`) instead of "no such file" (`:935`). Test (fails before: output has "no such file"): in the block near `test_register_project.sh:922`, for `example.invalid:org/sys.git` and `gh:org/sys.git`, real run and `--dry-run`: exit 1, output has "a URL or git location is read as a git repo" and NEXT "add --manifest-path", no root, `MLOG` empty. Also check `org/sys.git` (no colon) still says "no such file". Size: small.
2. **618-4: `manifest_is_url` accepts `:`, `:x`, `gh:`** (`:885-887`). Change the body to `[[ "$1" =~ ^[^/:]+:. ]]`: a non-empty host before the first ':' with no '/' in it (the tool's `_colon_before_slash` rule) and something after it. `gh:org/x`, `git@host:p`, `https://h/p`, `file:///p` still match; `./a:b` still does not (the `/` comes first). Test (fails before: the dry run succeeds for `gh:`): with `--manifest-path m.yaml`, for `:`, `:x` and `gh:` real and dry run: exit 1, the pairing refusal at `:919` ("is then the git repo that holds the manifest file"), nothing written, `MLOG` empty. Add to the existing loop at `test_register_project.sh:922` (the `for loc in "$MD/m.yaml" "$MD/none.git" org/sys.git` list). Size: small.
3. **618-3 / 613-7 tail: the dry run accepts what `init` refuses** (`:912-921`, inside the `M_PATH` branch). After `manifest_is_url` passes, refuse before anything is written, dry run too: (a) `--manifest-path` starting with `/` or with a `..` part (`init`'s `_check_path`, `location.py:95-101`); (b) a `--manifest` with `://` whose scheme is not one of `https`, `http`, `ssh`, `file` (the tool's `_URL_SCHEMES`, `manifest.py:52`; case-insensitive as `mask_url_userinfo` lowercases it). Two `ERROR:` lines in the style of `:919` with a `final refused` NEXT ("give --manifest-path a path relative to the top of the repo"; "give the repo's https, http, ssh or file URL, or an [user@]host:path location"). Not validated here (stay with `init`, which says so in its own message): control characters, ssh bracket hosts, `<transport>::<address>`. `--manifest-path` starting with `-` is already refused at parse (`need_plain_value`, `:254`). Test (fails before: dry run exits 0): `--manifest-path /etc/m.yaml`, `../m.yaml`, `a/../m.yaml`, and `--manifest ftp://example.invalid/sys.git`, real and dry run: exit 1, message and NEXT as above, nothing written, `MLOG` empty; `--manifest-path sys/m.yaml` and `a/..b/m.yaml` still pass (correct calls unchanged; the existing tests at `:907` and `:900-905` stay green). Size: small to medium.
4. **618-3: refusal lines print the shown value unquoted** (`:919`, `:928`, `:932`, `:935`, and the new lines of item 3). Print `${_m_shown@Q}` instead of `$_m_shown`: for an ordinary value that is `'x'`, for a value with a control character `$'..\n..'`, so a control character cannot garble the preview. Masked values print as `'https://***@example.invalid/sys.git'`. This changes the text of a refusal for a correct-looking value only by adding single quotes; no accepted call changes. Existing assertions on these lines (`test_register_project.sh:908-911` pattern: `*"with --manifest-path: --manifest is then the git repo..."*`) do not include the value, so they hold; grep the two test files for `--manifest $` + value in refusals and adjust. Test (fails before): `--manifest $'bad\nname'` with `--manifest-path`, and a masked `https://u:secret@h/x` without `--manifest-path` and not a file: the output contains the `$'bad\nname'` form (no raw newline inside the ERROR line) and `'https://***@h/x'`, never `secret`. Size: small.
5. **618-5 / 613-1: the `--manifest` presence check reads the flattened list** (`register_session_root.sh:106-114`, `:134`). Set `HAVE_MANIFEST=1` in the parser when the option is `--manifest` (in the combined `case` arm at `:110`: `[[ "$1" == --manifest ]] && HAVE_MANIFEST=1`), and test `[[ ${#MANIFEST_ARGS[@]} -gt 0 && $HAVE_MANIFEST -eq 0 ]]` at `:134`. A value equal to `--manifest` (`--distro --manifest`) or containing ` --manifest ` no longer satisfies it. Test (fails before: check passes, the call goes on to `register_project.sh`): `rsr "$OTHER" --fetch-from "x --manifest y"` and `rsr "$OTHER" --distro --manifest fakefox` (add to the usage-error list at `test_register_session_root.sh:342`, and one with the message check at `:350`): exit 2, the "go with --manifest" message, snapshot unchanged. Size: small.
6. **618-6 / 613-3: tool-installed check sits between setting `_bu` and testing it** (`register_project.sh:939-957`). Move the `if [ ! -x "$TOOL_BIN" ] ...` block (`:946-950`) after the `if [ -n "$_bu" ]` block (`:951-957`). The local-file dry run still refuses a missing tool (pull request #617 says so). Effect: a call with a `bootstrap_url` and a missing tool names `bootstrap_url` (the fix that needs no install) first; with no `bootstrap_url` nothing changes. Test (fails before: message names the tool): in the "manifest tool not installed" block (`test_register_project.sh:957-967`, workspace `$WSN` has no tool), add `--set bootstrap_url=https://example.invalid/b.yaml`: refused naming `bootstrap_url`, NEXT "drop --set bootstrap_url", not the tool message; the existing no-`--set` case keeps passing. Size: small.
7. **613-8: unquoted `$TOOL_BIN`, `$M_DISTRO`, `$PROJECT_ROOT` in the sync step** (`:898` and `:1363`). One helper `manifest_sync_cmd()` printing `cd %q && %q sync --distro %q` and use it at both lines. `%q` is the identity for an ordinary path or distro, so every existing assertion (`:829`, `:948`, `:953`, `:1035`, `:1046`, `:1056`, `:1519`, session `:333`) holds unchanged. `SETUP_SHOWN[*]` in the dry run (`:1204`, `:1548`) is left as it is (see Decisions). Test (fails before): a root path with a space (`$SANDBOX/mroots/sp ace`), `STUB_INIT=made-fail`: NEXT contains `cd $SANDBOX/mroots/sp\ ace && ...`, and `bash -c "$step"` for that step exits 0 (the stub). Size: small.
8. **613-2: values starting with `-`** (`:276-281`). `--with` and `--fetch-from` use `need_plain_value` instead of `need_value`; `--distro` and `--role` too (split `--parent|--worktrees|--default-instance` from `--distro|--role` in the arm at `:280`). `need_plain_value` exists (`:254`) and masks the value. Test (fails before: `--distro -x` reaches `init`/the registry): for each of the four, `--with -x`, `--fetch-from -x`, `--distro -x`, `--role -x` with `--manifest`: exit 2 usage error, "does not start with '-'", nothing written. Size: small.
9. **613-10: repeated `--distro` / `--role`** (`:280-281`, manifest block `:320-333`). The parser sets `DUP_FIELD="--<k>"` when the F_ variable is already non-empty; inside the `--manifest` branch of the usage check (`:325`) add `[ -z "$DUP_FIELD" ] || die_usage "$DUP_FIELD given twice"`. Without `--manifest` a repeat keeps last-wins, as today. Test (fails before: last wins): `--manifest m.yaml --distro a --distro fakefox` and `--role x --role y`: exit 2, "given twice", nothing written; one call without `--manifest` with two `--distro` still takes the last (unchanged). Size: small.
10. **618-2: partial-sync test never runs the sync or the registration** (`test_register_project.sh:940-955`, block "init makes the system and fails"). Extend the stub (`:728-746`) with `sync)` handled before the `STUB_INIT` case: logs as it already does, then `mkdir -p .repos-manifest/resolved/fakefox` with a `layers.txt` of what validate needs for the empty `repositories: {}` manifest (the implementer reads `adapter.sh` `_rc_tool_*` for the exact file; if the stub cannot be made to pass the gate without real clones, the fallback is to assert the sync step runs and exits 0 and leave the final registration to the real-tool block, saying so in a comment). Then after the refused repeat: run the NEXT's step literally (`bash -c "cd $MGK && $WSM/.venv/bin/repos-manifest sync --distro fakefox"`), and `mreg "$MGK"` (no manifest options): exit 0, STATUS=registered, line present. Coverage only; passes before. Catches: the NEXT text drifting from a command that finishes the registration. Size: small.
11. **618-7: no test for the git form into a folder holding only `.claude/` with `init` failing** (`test_register_project.sh:922` area uses a missing root). New test: `mkdir -p "$SANDBOX/mroots/gitclaude/.claude"`, `STUB_INIT=early mreg ... --manifest gh:org/sys.git --manifest-path m.yaml --distro fakefox`: init ran once in it (`MLOG`), exit 1, no registry line, the directory and `.claude/` still there and nothing else, no `KEPT=`; and the same with `STUB_INIT=made-fail`: the folder existed, so the run does not print `KEPT=` for it (the condition at `:1395` is `ROOT_EXISTED -eq 0`); the implementer asserts what the code prints today and states it. Coverage only; passes before. Catches: the `.claude/`-only exception or the rollback breaking for the git form. Size: small.
12. **618-8: ADR-0021 Status note** (`docs/decisions/0021-...md:10`). ADR-0008 permits a Status-line note pointing to a related ADR, a References entry, and fixes of links, typos and formatting; ADR-0002, -0011 and -0018 each carry a one-line "Note (date): X is retired / no longer exists (issue)" in the Status area. The 0021 note is longer than those and holds a description of options plus the owner's words. Smallest edit: the Status note becomes the same kind as those: `Note (2026-11-30): the session script also sets an empty folder up from a manifest (issues #503 part 2 and #615); its options are in the script's header and docs/manifest/design.md.` The two quotations move verbatim into a new bullet of the References section (an addendum to a list ADR-0008 permits), "Issue #473, the owner's rules: ... ; on 2026-11-30: ...", with the exact quoted strings of the present note unchanged. Nothing in Context, Decision or Consequences is touched. No design-document change (no row of the decision register changes). Check: a grep that the three quoted strings appear byte for byte once in the file after the edit (the quote check is a command in the commit, not a test file). Size: small doc edit.
13. **613-11: `docs/manifest/design.md:515`** says the path is always passed "because the tool takes a URL with no path as the file itself". `init` refuses it (`init.py:148-156`: "is a URL, and this version reads a manifest given as a path on the local disk or as a file in a git repo"). Reword to "because `init` refuses a URL given without `--manifest-path`" (`manifest.yaml` default is real: `adapter.sh:681`). Doc only; no test. Size: trivial.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/register_project.sh` | items 1-4, 6-9 |
| `.agent/scripts/register_session_root.sh` | item 5 |
| `.agent/scripts/tests/test_register_project.sh` | tests for items 1-4, 6-11, stub `sync` case |
| `.agent/scripts/tests/test_register_session_root.sh` | test for item 5 |
| `docs/decisions/0021-a-project-session-may-register-its-own-folder.md` | item 12 |
| `docs/manifest/design.md` | item 13 |

## Prior Art

Nothing new is being built. `need_plain_value` (`:254`), the `"given twice"` guards of `--manifest`, `--manifest-path`, `--manifest-ref`, `--fetch-from`, and `printf '%q'` in `INIT_LINE` (`:1127-1134`) are reused. The tool's own rules (`_colon_before_slash`, `_URL_SCHEMES`, `_check_path`) are the reference for items 2 and 3. ADR-0002/-0011/-0018 are the form precedent for item 12.

## Serves

The registration goal under "A safeguard has to earn its cost": `docs/design.md#registry-and-adapters` (registration from a manifest) and `docs/manifest/design.md` ("The tool route").

## Design Picture

No change to the design picture. Item 13 corrects a sentence of `docs/manifest/design.md`'s settings table; no section of `docs/design.md` changes, and no changelog row (the section's text is not altered in meaning).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Each new refusal is for an input that fails later anyway (init refuses it, or it gives a wrong message); no refusal of a correct call; checks the tool owns (control characters, brackets, `::`) are left to it |
| Verify before claiming | Every claim above names a file and line read on this branch; 613-6 confirmed in source |
| Test with the fix | Each item has a test, or, for 2, 7, 12, 13, says why it is coverage or doc only |
| Don't grow scope | Only the listed items; 613-4, 613-5, 613-9, 613-12 left; password URL stays warn-only |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0008 | Yes | Item 12 edits ADR-0021 only in the forms it lists (Status-line note, References entry) |
| ADR-0021 | Yes | Item 12; the registration scripts' guards unchanged |
| ADR-0013 | Yes | Plan Authored entry cites the plan commit |
| ADR-0017 | No | No change to the design picture |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Refusal text of `register_project.sh` | Tests asserting it; `register_session_root.sh` passes the output through | Yes (item 4 greps both test files) |
| NEXT sync line | Tests at `:829`, `:948`, `:1035`, `:1046`, `:1056`, `:1519`, session `:333` | Yes (identity for plain values) |
| Script header usage text | Neither script's usage changes (no new option) | N/A |
| `.agent/knowledge/script_reference.md` | No new script or option | No change needed |
| #613 / #618 text | Tick 613-1, 2, 3, 6, 7, 8, 10, 11 and 618's eight in the pull request description; the host writes nothing on #613 | Pull request says "Closes #618" and "Part of #613" |

## Decisions made (owner may veto)

| Decision | Chosen | Undo cost |
|---|---|---|
| Dry run and `--manifest-path` / scheme (item 3) | Validate in the script only what the tool's rules make certain (absolute or `..` path, scheme not https/http/ssh/file); control characters, bracket hosts and `<transport>::` stay with `init` | Drop two `if` blocks and their tests |
| How a refused value is quoted (item 4) | `${_m_shown@Q}` (bash 4.4+; the workspace runs bash 5.3 here) on the refusal lines only; `INIT_LINE` and `SETUP_SHOWN` keep their present text | Revert the substitution; no other change |
| `manifest_is_remote` widened by `manifest_is_url` (item 1) | Reuse the existing function rather than a second regex | One line |
| Duplicate `--distro` / `--role` (item 9) | Refused only with `--manifest`, as #613 words it; registration without it keeps last-wins | One flag and one line |
| `--distro`/`--role` rejecting a leading `-` (item 8) | In every mode, not only with `--manifest` (a value starting with `-` is no valid distro or role either way) | Split the arm back |
| `SETUP_SHOWN[*]` in the dry run (#613-8 tail) | Left as printed: it is a display line, the quoted run line is printed beneath it (`which runs:`), and quoting a masked URL would change a correct call's output | Add `%q` per element later |
| `$PROJECT_ROOT` quoted with `$TOOL_BIN` and `$M_DISTRO` (item 7) | Yes, same line; identity for ordinary paths | One helper |
| ADR note (item 12) | Status note shortened to a one-line pointer; quotations moved verbatim to References | Revert one commit |
| #613-12 (adapter prints `source` unmasked) | Left out, as directed | None |

## Open Questions

None for the owner.

## Estimated Scope

Single pull request: about 13 small commits, two scripts, two test files, two docs.
