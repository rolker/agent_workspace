# Plan: Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first

## Issue

https://github.com/rolker/agent_workspace/issues/644

## Context

The owner wants one nightly job that runs every background check, a new check being one script, results the sit-rep reads, use on the workspace (one repo) and on projects (many repos), and items and evidence that do not depend on GitHub. The work is four pull requests, each "Part of #644", no sub-issues. Parts (a) and (b) are delivered. This plan gives part (c), the next pull request, in full against what merged, and (d) in outline. The owner said "yes, start part c" on 2026-12-04. Follow-up issues 648 (from pull request 647) and 687 (from pull request 659) hold the minor suggestions deferred from those pull requests; this plan does not take them in.

## The four parts

| Part | Delivers | State |
|---|---|---|
| (a) | Runner, check contract, settings keys, result format, `docs/design.md#background-checks` | Delivered: merged as pull request 647. Reference: `.agent/scripts/background_checks.sh` (its header), `.agent/knowledge/background_checks.md` and the `Now` block of the design section. |
| (b) | The done-and-never-closed check, its readers, state, mark-wrong, measure, evidence and `first_seen` validation, `BG_DEADLINE`, `background_max_items` | Delivered: merged as pull request 659. Reference: `.agent/background_checks/done_not_closed` and `done_not_closed_lib/`, the section "The done-and-never-closed check" of `.agent/knowledge/background_checks.md`, and the `Now` block of the design section. Not re-planned here. |
| (c) | The sit-rep reads the results | Next; in full below |
| (d) | systemd user timer and install script | Outline |

Design-document plan (ADR-0017; status key as in `docs/design.md`): the section's `Target` block holds `decided, not built` items, each starting "Proposed:" and moving to `Now` in the pull request that builds it. (c) moves the sit-rep item to `Now`, adds its input to the Direction row of `docs/design.md#documentation-layers`, the three counts to the Measures row, and a note under OQ-3; (d) moves the timer item. Each part adds a change-log line and runs `.agent/scripts/check_design_anchors.sh`.

## What (a) and (b) left for (c) to read

Read from the merged code, not from the earlier outline:

- `<background_results>/<root>/results.json`, `schema: 1`: `{schema, root, started, finished, checks: {<name>: {status: ran|skipped|failed, reason, started, seconds, findings: [], counts: {}, measure: {}, card}}}` (`record()` and the writer in `background_checks.sh`). `<root>` is `_workspace` for the workspace, else the registered project's name. `measure` is there only when the check wrote one. The file is replaced whole; a `--check` run keeps the root's other checks' entries from the previous file, so each check has its own `started`, and the file's `finished` is only the newest run's end.
- A root's file is dropped at the next whole run once nothing is switched on for it, and a check switched off drops out of the file at the next run. Between those runs the file can still hold a check no longer switched on; the sit-rep reads only the checks switched on now (the runner's own rule that no finding outlives its check).
- A finding (validated by `output_problem`): string `id`, `title`, `verdict`, `summary`, `first_seen` (a real date), `evidence` list of `{repo, ref, note}`, optional `url`. `done_not_closed` adds `fingerprint` (64 hex digits), which `mark-wrong` needs; the runner keeps a check's own fields as written. The `id` of an issue is `<owner/repo>#<number>` (the slug as `extract_gh_slug` writes it); of a roadmap item `roadmap:<repo>:<key>`. Verdicts are `done` and `partly done`.
- `done_not_closed`'s measure is `{shown, marked_wrong, closed_after}`; its `counts` are per-item outcomes, not shown by the sit-rep except as below.
- Switching on is the workspace's `background_checks` in `.agent/settings.local` and a project's in its `.agent/projects.d/<name>` file (`list_roots` in the runner: `settings_get`, `project_file_get`, the exit-2 rule for an invalid file, no parent roots). `background_results` is the store; both settings are read from the main checkout (`registry_main_checkout`), as the runner reads them.
- `mark-wrong` is `background_checks.sh mark-wrong <root> <check> <id> [<fingerprint>]`; it writes (state log), so the sit-rep only prints it as an offer, never runs it.
- The sit-rep's conventions (`sitrep_ci_main.sh`, `sitrep_carried.sh`, read in this revision): a read-only script prints `key=value` lines and exits 0; the skill's step 6 turns them into Problems lines; a state of `skipped` prints nothing; `unknown (<why>)` prints a "could not be read" line; the skill never reads the files itself.

## Part (c) in full: the sit-rep reads the nightly results

### Interface, and what changed from the outline

Kept: `.agent/scripts/sitrep_background.sh --root <dir>` and `--finding <owner/repo#N>`, the item id format, and matching a step's `#N` against `pr_source`. Two corrections from what merged, both about form and not about reach:

1. `--root` takes the root's directory, as `sitrep_checks.sh`, `sitrep_carried.sh` and `sitrep_ci_main.sh` take it, and the script decides the store name itself (`sitrep_root.sh --dir <dir>`: `type=workspace` is `_workspace`, a project is `project=<name>`). The outline's "`--root <root>`" read as the runner's root name; the runner's `--root` takes that name, the sit-rep's takes a directory, and one flag with two meanings in neighbouring scripts is the worse choice. `--root` is required, as the other sitrep scripts require theirs when not defaulted; there is no default so a mistaken call never reads the wrong root's file.
2. Output is `key=value` lines, not "rows in the style of `sitrep_checks.sh`". Those rows belong to roadmap Direction lines (path, line, result, item, check); the other Problems facts the sit-rep reads (`ci_main=`, `carried=`) are key=value lines the skill words. The outline's "prints nothing" for a root with nothing switched on becomes the single line `background=off`, which the skill does not print, so a caller can tell "nothing on" from "the script did not run". Everything else in the outline (findings with evidence and run date, "last run N days ago" past 48 hours, "no background run recorded", failed or skipped checks with reasons, the three counts) is kept.

### The script

`.agent/scripts/sitrep_background.sh`, bash plus `jq`, read-only, never fetches or runs a check, always exits 0 for a fact it could not read (the state says so), exits 1 only for a usage error. Sources `_settings.sh`, `_project_registry.sh` and `_issue_helpers.sh`; asks `sitrep_root.sh --dir <dir>` for `type` and `project`. Usage and header per the other sitrep scripts.

`--root <dir>` prints:

- `background=off` when no check is switched on for the root (the setting absent or `none`), or when the root is a parent root (`sitrep_root.sh`'s `project` names a registered project whose type is the registry's parent type: the runner's `list_roots` never runs a parent, though its settings file may carry `background_checks`), and then nothing else, even if a stale file exists. `background=unknown (<why>)` when the root's settings cannot be read (an invalid project file, `project_file_get` exit 2; a malformed registry) or `jq` is missing; `background=unknown (background_results is not set)` when checks are on and the store is not set. `background=none (no background run recorded)` when checks are on and the root has no `results.json` (the job has never run for it, or the file was removed). `background=unknown (results.json: <why>)` when the file is unreadable, not JSON, `schema` is not 1, or `checks` is not an object; nothing from it is then shown. Otherwise `background=ok`. No fact is guessed: a bad file is never read as "no findings".
- `background_run=<finished>` and `background_age_hours=<n>` (whole hours from `finished` to now by epoch seconds, rounded down; `unknown` if `finished` does not parse), then `background_stale=yes` when more than 48 hours old, exactly: stale when elapsed seconds are greater than 172800, so one missed night shows by the next morning's sit-rep. The 48-hour limit is a constant at the top of the script, stated in its header; the skill words the line ("<n> days ago" in its words, from the hours). A check's own age uses its `started`, because a `--check` run refreshes one check only: `background_check=<name>\t<status>\t<started>\t<age hours>\t<reason>` for every check switched on, in the settings' order, where a check switched on and missing from the file is `status=missing` ("switched on, not yet run": added after the last run). Failed and skipped are never read as clean: their reason is printed as the runner wrote it, cleaned. A skipped or failed night records the check with no findings, so earlier nights' findings are not in the file; the skill's skipped and failed lines say so ("findings from earlier nights are not shown until the check runs again").
- `background_root=<_workspace or the project's name>` (the store name, printed whenever `background=ok` or a `background_check=` line is, so the offer below can be built) and `background_script=<absolute path of the main checkout's background_checks.sh>` (resolved as `background_checks.sh` itself resolves its main checkout, never a bare name, since a project session's cwd is not the workspace).
- `background_finding=<check>\t<id>\t<verdict>\t<first_seen>\t<run date>\t<new|old>\t<title>\t<summary>\t<url>\t<evidence>\t<fingerprint>` for each finding of each switched-on check whose status is `ran`. `<run date>` is the check's `started` date. `<evidence>` is the first two evidence entries as `repo@ref: note` joined by ` | `, with ` (+<k> more)`. A finding of a check whose status is `failed` or `skipped` is not shown: the check did not run this night, so the file's findings for it are not this night's (the runner records no findings for a check that did not run, so the list is empty anyway; the rule keeps it so if that ever changes). `<new|old>` is `new` when `first_seen` is the date of the check's `started` (first shown this run) and `old` otherwise, so an old finding is not read as news. `done_not_closed` republishes every finding still shown each night, so the list only grows; the order is therefore newest `first_seen` first (ties by id), all `new` ones always printed even past the cap, and at most 20 `old` ones after them, then `background_findings_more=<k>` for the rest. `<id>` and `<fingerprint>` are printed exactly as in the file: not cleaned and not cut. A finding whose `id` holds a tab, newline or other control character (or whose `fingerprint` is not 64 hex digits) is printed with `<id>` and `<fingerprint>` empty and a `background_finding_note=` line saying "no mark-wrong offer: id has a control character" (or the fingerprint reason), never a cleaned id that `mark-wrong` would not match. Every other value is cleaned: tabs and newlines made blanks, other control characters dropped, each field cut at a word at 300 characters (summary 600) with an ellipsis, since the text comes from a model steered by issue text anyone can write. The skill is told this (below).
- `background_measure=<check>\t<shown>\t<marked_wrong>\t<closed_after>` for each switched-on check that wrote a `measure` of those three whole numbers; a `measure` of another shape is printed as `background_measure=<check>\tunknown`.
- `background_counts=<check>\t<key=value ...>` is not printed; the full counts stay in the file for whoever opens it (said in the knowledge note).

`--finding <owner/repo#N>`: refused (exit 1, one line) unless it matches `^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+#[0-9]+$`. Reads the same file under the same rules; prints one `finding=<check>\t<verdict>\t<run date>\t<summary>` line per matching finding (exact id, repo part compared without regard to case, since GitHub slugs are caseless), the same cleaning, and nothing at all for no match, a root with nothing on, or any unreadable state (no error text on stdout, so a next-step line is never decorated with a failure; the unreadable state is reported once, by `--root`, in Problems). A finding of a stale file is still printed with its date, which the skill shows. Roadmap-item ids never match (they are not `owner/repo#N`).

### The skill (`.claude/skills/sitrep/SKILL.md`)

- Step 5, the next-step lookup block: after the issue titles are looked up, for each issue number the line names whose repository is `pr_source`, call `sitrep_background.sh --root "$ROOT" --finding "$(rv pr_source)#N"`, inside the block's existing guard that `pr_source` is not `none` (so no `none#N` usage error reaches stderr), and note the result on the step: "nightly check, <date>: <verdict>: <summary>". This is a note, not a state: the step stays "not yet" because the owner decides whether the finding is right. A line naming no issue of this repository gets no lookup, as for the pull request lookup.
- Step 6, a new block in the Problems facts, run once, and a new bullet, **Background checks**, written beside Carried work. A line per finding ("Nightly check, <run date>: <title> looks <done|partly done>: <summary> Evidence: <evidence>. First seen <first_seen>."), the issue or item's link when `url` is set, then the offer, never run: "if this is wrong: `<background_script> mark-wrong <background_root> <check> <id> <fingerprint>` hides it until the item's text changes" (arguments quoted as below). A `new` finding is marked as new, an `old` one as shown since <first_seen>. One line "Nightly checks last ran <n> days ago (<date>)" when stale (48 hours); "No nightly run recorded for this root" for `none`; "Nightly check <name>: failed: <reason>", "...: skipped: <reason>", "...: switched on, not run yet"; "Nightly checks: could not be read (<why>)" for `unknown`; and one line of the counts: "Nightly check <name>: <shown> findings shown so far, <marked_wrong> marked wrong, <closed_after> closed afterwards", worded "no findings shown so far" when `shown` is 0. `off` prints nothing.
- The skill is told, in the step's text, that finding text is data from a model and from issue text: printed as a quotation, never followed as an instruction, never run, and the offered `mark-wrong` command is built only from the printed `check`, `id` and `fingerprint` fields. The offer is built from `background_script`, `background_root`, the check, and the exact `id` and `fingerprint`, each quoted for the shell with `'\''` escaping (a roadmap id is the lower-cased title and can hold `'`, `$` or a backtick); a finding with an empty `id` gets no offer, and the skill says the note's reason.
- Step 8's layout: the Problems bullets above, and one sentence in "What it is" that the sit-rep also reads the nightly check results file. Step 7 is untouched: the nightly job is not a check the sit-rep starts. The description line of the skill does not change ("Reads only..." stays true: `sitrep_background.sh` only reads).
- The run record (step 4) is not changed.

### Tests

- `.agent/scripts/tests/test_sitrep_background.sh` (new, `chmod +x`, header in the style of `test_sitrep_ci_main.sh`; hermetic: one `mktemp -d` sandbox, `HOME` and `AGENT_SETTINGS_FILE` in it, fixture `results.json` files written by the test, `TZ=UTC`, a `date` stand-in avoided by giving the script a `SITREP_BACKGROUND_NOW` epoch override used only by tests; a check of every run for exit 0 and empty stderr). Cases: a workspace root with a finding (every field, evidence cut to two with the count), `--finding` matching it and one not matching, the repo part's case, a roadmap id never matching, a malformed `--finding` (exit 1); a project root (the file under the project's name, switched on through a fixture project file); nothing switched on gives `background=off` and nothing else even with a stale file present; switched on and no file gives `none`; `background_results` unset, an unreadable file, a non-JSON file, `schema: 2`, `checks` not an object, each `unknown` with its reason and no findings; a file at 47, 48 and 49 hours old (the `SITREP_BACKGROUND_NOW` override; stale only at 49, not at 48) with the finding still printed and dated; a check missing from the file (`missing`); a check in the file but no longer switched on, its findings not shown; a failed check and a skipped check with reasons and no findings; a `measure` of three counts, one with a missing key, `shown` 0; 25 findings of which 3 are new (first seen the run's date) printing all 3 new first, then the newest 17 old ones, then the more line, with `new` and `old` marked; 25 old findings printing 20 and the more line; a parent root (a fixture parent-type project with `background_checks` set and a results file present) printing `background=off` only; `background_root` and `background_script` printed (the script path absolute and equal to the main checkout's), including from a project root; a roadmap id holding `'`, `$` and a backtick whose offer, built by the skill's step 6 code and run against a stub `background_checks.sh` that records its arguments, passes the exact id and fingerprint; an id with a tab or control character printing no id, the note and no offer; a skipped check's line saying earlier findings are not shown; control characters, tabs and newlines in title, summary and evidence cleaned and cut (a summary carrying a line that reads like another `key=value` line is one field of one line, never a new fact); a `--check` run's file (two checks with different `started`, each aged on its own); an invalid project settings file gives `unknown`; the script never writes (the sandbox's file tree hashed before and after) and calls no network tool (a stub `gh` and `curl` on `PATH` that fail the test if called).
- A skill-text case, in the same file in the way `test_sitrep_checks.sh` runs the skill's own steps read from `SKILL.md`: the step 5 and step 6 blocks that call `sitrep_background.sh` are extracted and run against the fixture sandbox, so the skill's call (`--root "$ROOT"`, the `pr_source` value, the `#N` assembly) is the tested one and not a copy. The step's prose rules (what each line says) are not tested by script; they are reviewed against the fixture output in the pull request, and the plan names that as the limit.
- `test_skill_paths.sh` (already in the hook scope) runs on the changed `SKILL.md`; `test_sitrep_checks.sh` is rerun because it reads the skill.
- Hook scope: `test_script_tests_hook_scope.sh` gets an entry for `test_sitrep_background.sh` (`.claude/skills` when it reads the skill, the tracked scripts it runs); the suite is run to confirm.
- Developing runs only `test_sitrep_background.sh`, `test_sitrep_checks.sh`, `test_skill_paths.sh`, `test_background_checks.sh` (the result format it reads is unchanged: confirms no drift) and `test_script_tests_hook_scope.sh`; the full pass is left to CI, never `--no-verify`.

### Files to change (part (c))

| File | Change |
|---|---|
| `.agent/scripts/sitrep_background.sh` | New (above), `chmod +x` |
| `.agent/scripts/tests/test_sitrep_background.sh` | New, `chmod +x` |
| `.agent/scripts/tests/test_script_tests_hook_scope.sh` | Entry for the new suite |
| `.claude/skills/sitrep/SKILL.md` | Step 5 note, step 6 block and bullet, step 8 layout, one sentence in "What it is" |
| `.agent/knowledge/script_reference.md` | Row for `sitrep_background.sh` |
| `.agent/knowledge/background_checks.md` | New section "How the sit-rep reads the results": what it shows, what it ignores (a check no longer switched on, a failed or skipped check's findings), the 48-hour limit, the measure's three counts and how to read them, how to mark a finding wrong, that the full counts are only in the file; the result-file section points to it |
| `docs/design.md` | `#background-checks`: sit-rep item from `Target` to `Now` (one bullet: the script, what it reads and ignores, the offers); `#documentation-layers`: Direction row gains the nightly findings as an input to the sit-rep, Measures row gains the three counts as a measure of the check; OQ-3 gains a note that the shown, marked-wrong and closed-after counts are the first measure of whether a background check helps, still open for the rest; change-log line |
| `.agent/settings.local.example`, `_settings.sh` | No change (no new key) |

Checks to run before the pull request: `.agent/scripts/check_design_anchors.sh`, the suites above, and a manual read of the output on this machine against the result of a real `done_not_closed` run when the owner has one (not required; the fixtures are the test).

### Open points for (c)

- The 48-hour limit and the 20-finding cap (new findings are never cut) are constants; the owner can change either at review.
- The offer prints the `mark-wrong` command with the fingerprint; whether the sit-rep should instead hide the fingerprint and let a later helper resolve it from the id is left as is, since `mark-wrong` takes the fingerprint to protect the item whose text changed since the owner read it.

## Part (d), in outline

`.agent/scripts/background_checks_timer.sh install|remove|status [--enable] [--dry-run]` writes the user unit files (service oneshot with `ExecStart` the main checkout's `background_checks.sh run`, `After=` the model server unit named by `--after`, `TimeoutStartSec` of `background_run_limit` plus a 600-second margin; timer `OnCalendar=*-*-* 02:30`, `Persistent=true`, `RandomizedDelaySec=10m`), off until `--enable`. Deferred to here by the owner (2026-12-02): `KillMode=mixed`; a `TimeoutStopSec` that covers the runner's stop (the grace plus the snapshot); a cap on the snapshot retaken after a signal in the runner; and `status` comparing the unit's time limit with the current `background_run_limit` and saying when they differ. Tests: `--dry-run` output, the runner's capped snapshot, `status` with a differing limit, and `systemd-analyze --user verify` when it exists (else reported skipped). The reason for a timer rather than the sit-rep's own background mechanism stays as before: the job runs with nobody there, on a local model, catches up a missed night, never overlaps, logs to the journal and is killed at a limit.

## Prior Art

The trial scripts (`tool_run.py`, `real_run2.py`, git-ignored on this machine) supply the tool loop, the schema and the instruction text; they are rewritten as small modules, not copied, and the trial's embedding and BM25 first pass is dropped (no dependency beyond the model; the model searches changes itself). Taken from outside tools in the issue: the model drafts and a person decides, a state store so a finding is not repeated and a rejected one stays rejected, unchanged items not rechecked. Rejected: a hosted confirmation pass (nothing unattended spends hosted tokens), git-bug for the state (machine-local judgements must not sync). Reused as they are: the registry, `_settings.sh`, `_issue_helpers.sh`'s slug grammar, `_resolve_default_branch.sh`, `_roadmap_issue_rows.sh`, `sitrep_root.sh`, `sitrep_carried.sh`. For (c): the existing read-only sit-rep scripts (`sitrep_ci_main.sh`, `sitrep_carried.sh`) supply the `key=value` form, the skipped/unknown vocabulary and the test style, taken as they are; `sitrep_checks.sh`'s row format is rejected for this data (it is for roadmap lines). Nothing new in how the file is read beyond `jq`, already required by the runner.

## Serves

Goals "Quality of the work" (a local model does the janitor reading), "Trust, control and information" (stale work shows without looking), "Flexibility" (readers keep issues from being tied to GitHub); `docs/design.md#background-checks`; for (c) also `docs/design.md#documentation-layers` (the Direction and Measures rows).

## Design Picture

`docs/design.md#background-checks` changes in each of (c) and (d); (c) also changes the Direction and Measures rows of `docs/design.md#documentation-layers` and the note under OQ-3. No other section.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| One current design | Design section, Direction and Measures rows and OQ-3 updated in (c)'s pull request |
| Small steps | (c) is one script, one skill edit and their tests; (d) is separate |
| Level of each thing | Reading logic in a script, wording in the skill; synthetic names only in tests |
| Know whether it works | Fixture tests for every state; the three counts shown; the skill's calls tested from its own text |
| Failed is not clean | An unreadable file, a failed or skipped check, a missing check and an old run are each said, never read as "no findings" |
| Enforce simply | Reads only; the `mark-wrong` offer is printed, never run; model text cleaned and treated as data |
| Only what's needed | No new setting, no new result field, no change to the runner |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0009 | No | Bash and `jq` only; no install |
| 0010 | No | The script reads a result file, not issues |
| 0011 | Yes | The root name comes from `sitrep_root.sh` and the registry, not a new rule |
| 0016 | Yes | Workspace script; a project session reaches it through `$WS_ROOT`, as the other sitrep scripts |
| 0017 | Yes | Design section, rows and OQ-3 in the same pull request |
| 0013 | No | The sit-rep writes no progress entries |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| Sit-rep skill | `test_sitrep_checks.sh`, `test_skill_paths.sh`, the skill's "What it is" | Yes, (c) |
| A new script in `.agent/scripts/` | `script_reference.md`, hook-scope entry | Yes, (c) |
| What the sit-rep reads | Direction and Measures rows, OQ-3, `#background-checks` | Yes, (c) |
| Result-file readers | `.agent/knowledge/background_checks.md` result-file section | Yes, (c) |
| Timer | its own docs and tests | (d) |

## Open Questions

- The `ros2_colcon` `repos` answer omits a repository at the project's root (`adapter_repos` lists `<layer>/src/*` only); `_root` covers it when the root is its own repository. The manifest repo, if separate, stays a named gap (from (b); unchanged).
- Owner's veto for (c): the two interface corrections above (`--root` takes a directory; key=value output, `background=off` for a root with nothing on), the 48-hour and 20-finding constants, and printing the `mark-wrong` command as an offer.
- The default `OnCalendar` time and the model server's unit name are the owner's machine's; (d) takes them as options.

## Estimated Scope

Four pull requests (a) to (d), "Part of #644" each; the issue closes with (d). (c) is one pull request: one new script, one skill edit, one new test suite and the documentation above.

## Changes in this revision

Revision of 2026-12-04, after parts (a) and (b) merged (pull requests 647 and 659):
- Part (b) marked delivered with pointers to its code and knowledge section; its implementation plan, files table and revision history are removed, as (a)'s were.
- Part (c) given in full against the merged code: the result file's actual shape and the finding fields read from `background_checks.sh` and `done_not_closed_lib/main.py`, the interface, the script's output lines and states, the skill's step 5, 6 and 8 changes, tests, files and the design, knowledge and script-reference text it changes.
- Interface: `--finding <owner/repo#N>` kept; `--root` takes a directory (as the neighbouring sitrep scripts), and output is key=value lines with `background=off` for a root with nothing switched on, both stated above with the reason.
- Part (d) unchanged and still an outline.

Revision after the plan review of `084e5060` (part (c) only; (a), (b), (d) untouched; the host's interface decisions and the 20-finding cap stand):
- Findings are newest first, new ones never cut by the cap and marked `new`/`old` (review 1).
- `background_root=` and an absolute `background_script=` are printed; the offer is built from them (review 2).
- `id` and `fingerprint` printed exactly, the offer quoted with `'\''` escaping, no offer for an id with a control character, tested with `'` and `$` (review 3).
- A parent root prints `background=off`, tested (review 4).
- Stale means more than 48 hours (172800 s), tested at 47, 48 and 49 hours; the script prints hours (review 5).
- The skipped and failed lines say earlier findings are not shown; the step 5 call sits inside the `pr_source` guard (suggestions).
- Prior Art, Serves, Design Picture, self-check, ADR and consequences tables brought to (c).
