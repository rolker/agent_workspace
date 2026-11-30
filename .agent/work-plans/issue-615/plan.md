# Plan: onboard-project sets an empty folder up from a manifest kept in a git repo

## Issue

https://github.com/rolker/agent_workspace/issues/615

## Context

`register_session_root.sh` and `register_project.sh` take `--manifest <file> --distro <d> [--role] [--with] [--fetch-from]` and set a new or empty root up through the adapter's `setup`, which runs the manifest tool's `init <file> --distro-dirs ... --yes`. A URL or git location is refused: `manifest_is_remote` (`register_project.sh`, the block after `root_is_empty`) prints the git-form `init` command to run by hand, and its comment calls the hand-through "a later change". The tool's `init` already reads a file in a git repo (`init <repo url> --manifest-path <file> [--manifest-ref <ref>]`, `cli.py`; it refuses `--manifest-ref` without `--manifest-path`). `/onboard-project` step 1 says "This skill does not offer it yet". The owner's test of his project on a 24.04 machine with Jazzy waits for this. Cut from the issue (host checkpoint): the skill does not read the manifest's distros and roles before `init`; the tool's `init` refuses a distro or role the manifest lacks (issue 473 keeps that).

## Approach

1. **Adapter** (`.agent/project_types/ros2_colcon/adapter.sh`, `_rc_setup_from_manifest`) — accept `--manifest-path <p>` and `--manifest-ref <r>` beside `--manifest` (each once, value required). `--manifest` is then the repo URL; they go to `init` straight after it (`init <url> --manifest-path <p> [--manifest-ref <r>] --distro-dirs ...`). Both are refused without `--manifest`. The existing masking of the URL in the `Running:` line and the `--fetch-from` position (last before `--yes`) stay right. The file-anchoring `[ -f "$manifest" ]` is untouched (a URL is no file). Update the header comment and the usage error text.
2. **`registration.conf` and its readers** — mechanism (listed below): `manifest=` holds `none`, or one or more words from `local-file` (a file on the local disk) and `git-repo` (a file in a git repo). `ros2_colcon` becomes `manifest=local-file git-repo`; `single_project` stays `none`. `_registration_value_error` (`_project_registry.sh`, the `manifest)` case) accepts `none` alone or those words, no repeats; the key list in the header comment at `_REGISTRATION_KEYS` says so. `validate_adapter.sh` needs no code of its own: it calls `registration_conf_problems` (checked in step 7's test). `test_adapter.sh` line 458 ("manifest must be 'none' or 'local-file'") follows the new message.
3. **`register_project.sh`** — new options `--manifest-path <p>` and `--manifest-ref <r>`, each once, kept in `M_PATH`/`M_REF`, counted in `REGISTER_ONLY_GIVEN`, added to `M_OPTS` (so every "re-run without ..." line names them). Rules, all before anything is written, a dry run too: they need `--manifest`; `--manifest-ref` needs `--manifest-path`. The form is `git-repo` when `--manifest-path` is given, else `local-file`. `manifest_type` and the `CONF_MANIFEST` check test the form as a word in the conf value instead of `= local-file`; the "distro or role without --manifest on a root the tool set up" test (`CONF_MANIFEST = local-file`) becomes "is not none". With `--manifest-path`, `--manifest` must be a URL or git location (`manifest_is_remote`) and is not tested as a file; one that is a local file or no location is refused naming the pairing. A location without `--manifest-path` stays refused as today (this keeps a plain http or https URL that is not a git repo refused), and the message now names `--manifest-path` as the way for a file in a git repo. `SETUP_ARGS` gets `--manifest <url as given> --manifest-path .. [--manifest-ref ..]`; `SETUP_SHOWN` and `INIT_LINE` (the dry run's full `init` command) show the URL through `mask_url_userinfo`, not `printf %q`, as `--fetch-from` already is. Refuse before anything is written when `$TOOL_BIN` is not an executable file, naming `make install-repos-manifest` in the workspace main checkout (issue 613's deferred suggestion; about five lines, and it is the same message the adapter gives after the registry line is written). Update the header block.
4. **`register_session_root.sh`** — the `case` at `MANIFEST_ARGS` also takes `--manifest-path|--manifest-ref`; usage lines, the "go with --manifest" error and the header list them. Nothing else changes: the script passes them as given, and `register_project.sh` checks them.
5. **Re-run after a first `sync` that fetched only part** — no new code. `init` then leaves `.repos-manifest/`, the gate fails, registration rolls its line back and keeps the root; `manifest_next` prints the tool's `sync --distro <d>` and "re-run the same command without `--manifest`, `--distro`, `--role`, `--with`, `--fetch-from`" (now also `--manifest-path`, `--manifest-ref`). A re-run of the same call is refused (the root holds `.repos-manifest/`), naming the tool's `sync`. Once `sync` finishes, `register_session_root.sh` with no manifest options registers the root (a root with `.repos-manifest/` passes the gate outside git). The skill relays `NEXT=` and says to run onboarding again in the same folder after `sync`. This is tested for the git form (step 7).
6. **Skill** (`.claude/skills/onboard-project/SKILL.md`, step 1, the exit 1 branch) — replace "This skill does not offer it yet" with the route. When the dry run (no options) says the folder is not registered and `ls -A` shows it empty or holding only `.claude/`, ask: which repo holds the manifest (a URL; no user name or password in it, since the permission prompt shows the full command: use ssh or a credential helper); the path of the manifest file in the repo; a branch or tag (default branch); the distro, in the manifest's words; the role, if the manifest has roles. Run the dry run again with `--manifest '<url>' --manifest-path '<path>' [--manifest-ref '<ref>'] --distro '<d>' [--role '<r>']` (single quotes as for `--set`), show it as printed (it shows the full `init` command, URL masked, and says what registration is), ask one yes in text, run the real call with the same arguments, then `session_root.sh` again as for the plain registration. Say: the folder was set up and registered, the clones were fetched, and a new session at the folder is needed (this session started before it was registered and lacks the workspace layer). Questions name no project type; what the distro means comes from the type the dry run's registry line shows and that type's own files. A refusal by `init` (distro or role the manifest lacks, repo unreachable) is shown as printed and nothing stays registered; `--with` and `--fetch-from` are not asked, but passed when the user names them. Then `.claude/`: after the run, `ls -A <root>/.claude`; when it exists, say that ADR-0023 refuses a session in `<root>/<distro>/` while the root holds `.claude`, that sessions there are where the work is done, and give the two ways (remove the directory after the user's yes, if it holds only this session's own files; or start work at the root); the skill removes nothing on its own. Update the Overview's "writes" bullet and the `test_skill_paths.sh` onboard-project checks.
7. **Tests** — `test_register_project.sh`: replace the refusal tests for a git location (they assert the old text) with the new ones; a local git repo (`git init` in the sandbox, `file://` URL) as the source, the stub tool as the suite's manifest tests use plus one real-tool run when the suite's real-tool setup is available (as the 1336-1450 block does). Cases: dry run prints `init <url masked> --manifest-path .. --manifest-ref ..` and writes nothing (a `https://user:secret@..` URL never appears unmasked); one-call set-up and registration; `--manifest-path` without `--manifest`, `--manifest-ref` without `--manifest-path`, `--manifest-path` with a local file; a URL without `--manifest-path` refused with the new text (`https://` kept refused); a folder that is not empty refused; a failed `init` leaving nothing registered and the empty directories removed; a partial first `sync` (stub `STUB_INIT=made-fail`) keeps the root, prints the `sync` next step, and `register_project.sh <root>` without the options then registers; the tool missing refused before the registry is touched. `test_register_session_root.sh`: the new options are passed, need `--manifest`, and a `.claude/`-only folder counts as empty. `test_adapter.sh`: `setup --manifest <url> --manifest-path` passes them to `init`, a value missing or a repeat is refused, and the conf value check. Each new `test_*.sh` that is a new file needs `chmod +x` (none planned: the cases go into the existing files).
8. **ADR-0021 note** — see below. **Docs, rebased over pull request 614** — see below. `script_reference.md` rows for the two scripts get the options.

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | `--manifest-path`, `--manifest-ref` in `setup`; header text |
| `.agent/project_types/ros2_colcon/registration.conf` | `manifest=local-file git-repo`, comment rewritten |
| `.agent/scripts/_project_registry.sh` | value check and the key-list comment for `manifest` |
| `.agent/scripts/register_project.sh` | options, form check, masked dry run, tool check, word-match readers, header |
| `.agent/scripts/register_session_root.sh` | pass the two options; usage and header |
| `.claude/skills/onboard-project/SKILL.md` | the manifest route in step 1, `.claude/` note, Overview |
| `.agent/scripts/tests/test_register_project.sh`, `test_register_session_root.sh`, `test_adapter.sh`, `test_skill_paths.sh` | cases in step 7 |
| `docs/decisions/0021-a-project-session-may-register-its-own-folder.md` | Status-line note and References line (ADR-0008) |
| `docs/design.md`, `docs/manifest/design.md`, `docs/manifest/roadmap.md`, `.agent/knowledge/script_reference.md` | as below |

Docs, written to rebase cleanly (pull request 614 changes `docs/design.md`, `docs/manifest/design.md`, `docs/manifest/roadmap.md`, `session_root.sh`, ADRs 0011, 0020, 0023, 0024 and the run-issue and start-task skills; it touches none of this plan's code files): edits are single sentences in place, in their own last commit, made after `git fetch` and a rebase onto `origin/main` (614's content if it has merged). `docs/design.md#registry-and-adapters`: the Registry bullet's "(`manifest=local-file` or `none`, issue 503 part 2)" and the "`--manifest` takes a file on the local disk: a URL or git location is refused" sentence (the sentences at the grep hits for `manifest=local-file` and "refusal names the way"), plus one change-log row (a row appended at the table's end; a conflict there is resolved by keeping both rows). `docs/manifest/design.md#the-tool-route`: the paragraph "Registration takes the manifest as a file on the local disk only" and its last sentence ("Handing the git form through ... is a later change"), the "type is the one whose `registration.conf` says `manifest=local-file`" sentence, the "A manifest read from a git repo" bullet's "does not hand the git form to `init` yet", the line in the records section "A manifest in a git repo is given to `init` in its git form by hand", and the Registry-bullet "which `--manifest` does not take yet". `docs/manifest/roadmap.md`: the line "Registration passes the manifest's location, role, distro and fetch settings to `init`" gets its text widened to say "a file on the local disk or in a git repo" and its check becomes `file-contains .agent/project_types/ros2_colcon/registration.conf manifest=local-file git-repo` (a fixed-string check, `sitrep_checks.sh` `file-contains`; the old check would stay true as a prefix but would not prove the git form). If 614 merges first, its edits to those files are read and the sentences re-fitted; if this merges first, 614 rebases over small hunks.

## Prior Art

Reused: the existing `--manifest` options end to end (scripts, adapter `setup`, `manifest_next`, rollback, masking via `mask_url_userinfo`); the tool's own option names `--manifest-path` and `--manifest-ref` so the pass-through reads the same everywhere; the skill's step 1 dry-run, one-yes and permission-prompt pattern for plain registration. Rejected: a separate git-form registration path or a second adapter verb (the adapter's `setup` arguments grow by two); reading the manifest before `init` (cut by the host; `init` refuses what the manifest lacks); a new `registration.conf` key (a word list in the existing key needs no new key in `_REGISTRATION_KEYS`).

## Serves

Onboarding: a project is set up and registered from the folder the owner is in (`README.md#workspace-goals`, Onboarding); `docs/design.md#registry-and-adapters`, and the part's own `docs/manifest/design.md#the-tool-route`.

## Design Picture

Yes: registration's inputs grow (a git location with the manifest file's path and an optional ref), and onboarding from an empty folder gains the manifest route. Changes `docs/design.md#registry-and-adapters` and `docs/manifest/design.md#the-tool-route` in this change (sentences listed above), and the roadmap line and its check. ADR-0021's decision 1 list of options gets a dated note (below).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design sentences and the roadmap line change with the code, in the last commit, after a rebase over 614 |
| Only what's needed | No pre-`init` manifest reading, no new conf key, no `--with`/`--fetch-from` questions, no automatic removal of `.claude/` |
| Ask about what matters | The yes in text before registration stays; the dry run shows the full `init` command; ADR-0021's change rests on the owner's quoted words (below) |
| Verify before claiming | URL masking asserted for the new options; failed `init` leaves nothing registered, asserted |
| Capture decisions | Mechanism choices listed below, with undo cost |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0021 project session may register its own folder | Yes | The session script's option list grows: dated note in the Status line and a References line, as ADR-0008 allows; the script's header stays the current list |
| 0011 adapter contract | Watch | `setup`'s arguments grow for `ros2_colcon` only; the contract's verbs are unchanged. 614 edits ADR-0011, so any wording there is checked after rebase |
| 0023 subdirectory sessions | Yes | The skill's `.claude/` note (step 6); no ADR text changes here |
| 0016 decision 6 (user tier) | Watch | `register_session_root.sh` stays unpromoted: no change to `.agent/user_tier_scripts.txt` |
| 0013 progress timeline | Yes | Entries as usual |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `registration.conf` value | `_project_registry.sh` check and header, roadmap check, `test_adapter.sh` line 458, `docs/design.md` Registry bullet | Yes |
| Script options | Script headers, `script_reference.md` rows, `register_project.sh` refusal text and its tests | Yes |
| The skill's text | `test_skill_paths.sh`; no skill name or path changes, so no `make generate-skills` | Yes |
| Refusal text for a location without `--manifest-path` | Tests asserting the old text (the asserts at the "takes a manifest file on the local disk" lines of `test_register_project.sh`) | Yes |

## Decisions made (owner may veto)

- **ADR-0021 note.** Plan a Status-line note and a References line (ADR-0008's form), dated 2026-11-30, drafted from what the owner agreed: issue 473 "Rules agreed with the owner" ("The user names a source (a URL, or a repository found with `gh` and confirmed), not a type", "The source is confirmed before anything is fetched") and his words of 2026-11-30 ("creating a ~/project11 dir and cd'ing into it and onboarding it for working of jazzy"; "yes, open the issue for step 3 and run it"). Draft: "Note (2026-11-30, #615): decision 1's list of options the session script takes grows by `--manifest <repo url> --manifest-path <file> [--manifest-ref <ref>]`, with `--distro`, `--role`, `--with` and `--fetch-from` (the last four since #503 part 2, pull request 610, which left no note here); the folder is set up from the manifest by the manifest tool's `init` and registered in one call, after the same dry run, yes in text and permission prompt. The owner asked for this on 2026-11-30." Part 2 of 503 added no note on decision 1 (checked: ADR-0021's only manifest text is the 2026-11-18 note on the git-repository gap in Consequences), so this one covers both. Undo cost: delete two lines of an ADR.
- **`registration.conf`.** `manifest=` becomes a word list, `local-file git-repo` for `ros2_colcon`, `none` for `single_project`; no new key. Undo cost: change one line per type and the check's word list (3 places in code, 1 test line); the roadmap check string follows.
- **Option names.** `--manifest-path` and `--manifest-ref` on both scripts, the manifest tool's own names; `--manifest` then takes the repo URL. Undo cost: rename in two scripts, the adapter, their tests and the skill (a mechanical search and replace).
- **A location without `--manifest-path` stays refused** (so a plain http or https URL that is not a git repo is refused as today); a location with `--manifest-path` is handed to `init`, which refuses what is not a git repo, and registration rolls back. Undo cost: one condition.
- **A re-run after a partial first `sync`** is the tool's `sync`, then registration without the manifest options; no new code, tested.
- **The skill and `.claude/`**: it says what ADR-0023 does and offers the choices, and removes nothing without a yes. Undo cost: one paragraph.
- **The tool is checked before anything is written** (`$TOOL_BIN` = `.venv/bin/repos-manifest`), dry run too. Undo cost: delete five lines.
- The skill does not ask about `--with` or `--fetch-from`; it passes them when the user names them.

## Open Questions

None for the owner. For the merge hand-back, what his machine needs for the test: the workspace's `.venv/bin/repos-manifest` (`make install-repos-manifest`), the user tier installed, and a Jazzy distro in the manifest in his repo (`init` refuses one it lacks); the start-of-session `.claude/` note above.

## Estimated Scope

Single PR: about 6 files of code (about 120 changed lines in scripts and adapter), the skill (about 40 lines), tests (about 150 lines), design text (about 10 sentences).
