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
