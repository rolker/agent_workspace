# Plan: Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first

## Issue

https://github.com/rolker/agent_workspace/issues/644

## Context

Nothing exists yet: the trial scripts live in the git-ignored `.agent/scratchpad/issue-621/`. The owner wants one nightly job that runs every background check, a new check being one script, results the sit-rep reads, use on the workspace (one repo) and on projects (many repos), and items and evidence that do not depend on GitHub. The host split the work into four pull requests, each "Part of #644", no sub-issues. This plan fixes the interfaces between them and gives part (a) in full, since the first pull request is (a). No host decision is departed from; two things to verify in the code are marked "verify" below.

## The four parts, in order

| Part | Delivers | Needs |
|---|---|---|
| (a) | Runner, check contract, settings keys, result format, the design section | nothing |
| (b) | The done-and-never-closed check, its two readers, state, mark-wrong, the measure | (a) |
| (c) | The sit-rep reads the results | (a)'s format; real data only after (b) |
| (d) | systemd user timer and install script | (a); useful after (b) |

(c) and (d) may be done in either order once (b) has landed. Each pull request updates `docs/design.md` in the same change (ADR-0017): (a) adds the section `docs/design.md#background-checks` (Status `proposed` until (d), then `decided`) and one sentence plus the new keys under `#registry-and-adapters`; (c) adds the sit-rep's new input to the section and to wherever design.md describes the sit-rep's inputs (find it with grep at the time; if there is none, say so in the pull request); (d) adds the timer. Each also adds a change-log line and runs `.agent/scripts/check_design_anchors.sh`.

## Decisions shared by all parts (the interfaces)

**Settings (per machine, nothing in a project repo).**
- `.agent/settings.local` keys (read by `_settings.sh`, which accepts any key; document them in `settings.local.example`): `background_results` (the result store directory, absolute or `~/`), `background_model` (model name; unset means model checks are skipped), `background_model_url` (default `http://127.0.0.1:11434`), `background_run_limit` (seconds, default 7200), `background_card_command` (a command printing the card's busy percentage; default a `nvidia-smi` query; the card is busy above 20).
- `background_checks=<name> <name>...` (or `none`) in `.agent/projects.d/<name>` says which checks run for a registered project. Add the key to `_PROJECT_FILE_KEYS` in `_project_registry.sh` and its header, validate each word as a check name (`^[a-z][a-z0-9_]*$`), and leave it out of both `unused_settings` lists (every type reads it, through the runner).
- The workspace root is not a registered project, so it is switched on by the same key name, `background_checks`, in `.agent/settings.local`. It is off when the key is absent. Its root name in the store is `_workspace` (not a valid project name, so no collision).
- A parent root (pseudo-type `project`) has no adapter and is never run; its instances are, each as its own root.

**Roots and repos.** The runner reads the registry, keeps entries whose settings file names checks, and gets each root's repos from the existing `repos` adapter verb (`adapter repos --project <name>`: `name:path` lines, `single_project` one line, `ros2_colcon` every package repo over all layers). No new verb, so no ADR-0011 change and no `validate_adapter.sh` change. The workspace's one repo is its main checkout, written by the runner as a single `name:path` line (the adapter header says the workspace has no adapter until #295; Table 2 in design.md lists its `repos` as "real, trivial"). Verify: that `ros2_colcon`'s answer covers the repos an item could be done in (it lists package repos under layers; the manifest repo itself may be absent). If it does not, say so in the part (a) pull request and leave the gap named; do not add a verb inside this issue. If `adapter repos` fails for a root, the root's every check is recorded `skipped: no repo list (<message>)`.

**Check contract.** A check is an executable file `.agent/background_checks/<name>` (any language; the directory is overridable by `BG_CHECKS_DIR` for tests).
- `<name> describe` prints `key: value` lines: `needs:` (words from `model`, `card`; a check that needs a model also needs the card), `timeout:` (seconds, default 3600), `summary:`.
- `<name> run` is given environment: `BG_ROOT_NAME`, `BG_ROOT_PATH`, `BG_REPOS` (a file of `name:path` lines), `BG_OUT` (an empty directory the check writes into), `BG_STATE` (a directory kept between runs, private to this root and check), `BG_WORKSPACE` (main checkout, for settings), `BG_MODEL`, `BG_MODEL_URL`.
- Exit code: 0 ran (also with nothing found), 75 skipped (first line of `$BG_OUT/reason` is the reason), anything else, or a timeout, failed (reason is the last five lines of stderr). "Skipped" is first-class and distinct from "ran, nothing found" and from "failed". The skip reasons, in the order they are decided: the runner says `skipped: model <name> not installed` (probe `GET <url>/api/tags`) or `skipped: no model set`; the runner says `skipped: card busy (<n>%)`; the check says `skipped: no items` (a root with no issues and no roadmap rows) or `skipped: no issue list` (no reader fits the root's origin).
- Findings go to `$BG_OUT/findings.jsonl`, one JSON object per line: `id` (the item's identity string), `title`, `verdict` (a short word the check owns), `summary`, `evidence` (a list of `{repo, ref, note}`), `url` (optional), `first_seen` (date). It lists only findings to show now. The check may also write `$BG_OUT/measure.json`, `{shown, marked_wrong, closed_after}` (running totals) and `$BG_OUT/counts.json` (anything else, numbers only).
- Optional third subcommand `<name> mark-wrong <id>` (same environment minus `BG_OUT`) records that the owner judged a finding wrong. Part (a) reserves it and the runner's `mark-wrong <root> <check> <id>` that calls it; part (b) implements it for the first check.

**Result format (the file between runner and sit-rep).** One file per root, `<background_results>/<root>/results.json`, written whole to a temporary name and renamed, so a reader never sees half a file:

```
{"schema": 1, "root": "...", "started": "<ISO local+offset>", "finished": "...",
 "checks": {"<name>": {"status": "ran|skipped|failed", "reason": "...", "started": "...",
   "seconds": 0, "findings": [...], "measure": {...}, "counts": {...}}}}
```

A check recorded as `skipped: run time limit reached` when the whole-run limit ends the night. A check named in the settings that has no script is `failed: no such check`. A check removed from the settings drops out of the file at the next run. The root's file is replaced after its last check, so a run killed mid-root leaves the previous night's file (its old date is the stale signal).

**Item identity and "changed" (for the state, part (b)).**
- Item id: `<repo-slug>#<number>` for an issue, `roadmap:<repo>:<row key>` for a roadmap row, where the repo is the one the item lives in (an item's repo is part of its identity, so two repos' `#12` differ).
- Item fingerprint: sha256 of title, body and the text of its comments (`updated_at` is not enough: a label change moves it).
- State per item: last verdict, fingerprint, `judged_at` = the head commit of each repo of the root at judging time, `check_version` (prompt, tools and schema version, bumped by hand), shown/wrong flags.
- An item is judged again when: it is new, its fingerprint differs, `check_version` differs, or its last verdict was not "done" and some repo's head has moved since `judged_at` (new work may have finished it). A repo added to the root has no `judged_at` entry, so counts as moved once, for the not-done items only. A removed repo is ignored. A "done" verdict is not judged again until the item changes; the owner closes the item or marks the finding wrong. A cap (`background_max_items`, default 60) bounds a night; the oldest-judged items go first.
- Marked wrong: the finding stays hidden while the item's fingerprint is unchanged; an edit to the item judges it again and it may show again.
- Measure: `shown` counts findings shown for the first time; `marked_wrong` counts mark-wrong calls; `closed_after` counts items with a shown finding that later are no longer in the open list (closed or removed). The sit-rep shows the three; the owner looks at them after the first week of nightly runs (date recorded in the part (c) pull request).

**Readers (part (b), interfaces fixed now).** Two small interfaces in the check's library. `ItemsReader.list(root) -> [Item(id, repo, title, text, fingerprint, url)]` and `EvidenceReader` with `recent_changes(repo, since)`, `change_text(repo, ref)`, `change_diff(repo, ref, path)`, `search(pattern)` (across all the root's repos, read-only) and `read_file(repo, path)`. `GitEvidence` answers all of them from git alone (`git log --first-parent`, `git show`, `git grep` on each repo's default-branch head); pull request text comes from the merge commit message. A `GitHubIssuesReader` lists open issues with `gh issue list --json` (selected when a repo's origin is on github.com; with no reader fitting, the check says `skipped: no issue list`) and a `RoadmapRowsReader` lists roadmap rows from the file `project_setting.sh doc <name> roadmap` names. A test-only `FileItemsReader` over a small JSON fixture is the second reader that shows a local-file reader is a second reader and not a rewrite: the same state, loop and output tests run against it. git-bug is not wired in the first version (ADR-0010 makes it optional; `gh` is the only forge read); it is the natural next reader and needs no change outside the reader.

**Read-only, enforced in one place.** The model reaches the world only through the tool table in `tools.py`, and every process the check starts goes through one function, `readonly_exec.run(argv)`, which allows `git` (`grep log show diff rev-parse cat-file ls-tree rev-list for-each-ref`) and `gh` (`issue list|view`, `pr view|list|diff`) and refuses everything else, including `git push|commit|checkout|fetch`, `gh issue close|edit|comment`, `gh pr merge` and `gh api` with a method other than GET. The runner adds a backstop that does not rely on the check: it records every repo's `git for-each-ref` and `git status --porcelain` hash before and after each check and records the check `failed: modified <repo>` if either changed. Forge writes by a check that bypasses the wrapper are not detectable by the runner; contract and review cover them, and the knowledge note says so. Test: each refused command above fails, the model-facing tools have no write tool, and a fixture check that commits is marked failed.

**Why a systemd user timer and not the sit-rep's background-check mechanism.** The sit-rep's mechanism (SKILL.md step 7) starts a hosted-model agent in an open session, only when someone asks "what's next", only in a workspace session, with no schedule and no time limit, and it spends hosted tokens. The nightly job runs with nobody there, on a local model, and must: run a missed night later (`Persistent=true`), never overlap (the runner's lock and systemd's one-shot service), log to the journal, order after the model server (`After=`), and be killed at a limit (`TimeoutStartSec=`). The sit-rep stays the reader of the results, which is part (c). State is a custom machine-local file, not git-bug: the state is the model's judgements, not issue state, and must not sync between machines.

**How the model is stubbed.** The model client is one function, `model.chat(url, model, messages, tools, schema)`, an HTTP call to Ollama's `/api/chat`. Tests start a fake server (Python `http.server` on an ephemeral port, started by the test) that replays a scripted list of responses (tool calls, then a verdict) and records requests, and point `BG_MODEL_URL` at it. The same fake answers `/api/tags` for the runner's installed-model probe. No test needs a GPU or the real model. The one end-to-end run on the real model is manual, on the machine that has it, in part (b)'s acceptance.

## Part (a) in full: runner, contract, settings, result format

1. **`.agent/scripts/background_checks.sh`** (bash, `jq`, `flock`, `timeout`; `chmod +x`). Subcommands: `run [--root <name>] [--check <name>] [--dry-run]` and `mark-wrong <root> <check> <id>`. `run`: take `flock -n` on `<background_results>/.lock` (exit 0 with "already running" when held); read `background_results` (absent: exit 2 with the key's name); list roots (steps below); for each root, for each check, apply the pre-skips, then `timeout --kill-after=30 <check timeout> <check> run`, then record the result; honour the whole-run deadline; write the root's `results.json`. One failing check never stops the rest. Exit 0 unless the runner itself could not work (no store, unreadable registry: 2).
2. **Root listing.** `_workspace` when `settings_get <main checkout> background_checks` gives names other than `none`; then each `registry_entries` row that is not a parent and whose `project_setting.sh get <name> background_checks` gives names. A malformed settings file for one project: that root is skipped with a line on stderr and the run goes on (the runner is unattended).
3. **Repos.** `adapter repos --project <name>` into a temp file for `BG_REPOS` (workspace: the one line, written by the runner).
4. **Pre-skips.** Model and card as in the contract, only for checks whose `describe` has `needs: model`. Card probe from `background_card_command`; a command that fails to run is not busy (it says so in the result's `counts`, never silently).
5. **Backstop** (the before/after repo hash) and the unknown-check, missing-script and non-executable cases as in the result format.
6. **`_project_registry.sh`**: add `background_checks` to `_PROJECT_FILE_KEYS`, the header, the `project_setting.sh` header; `.agent/projects.local.example` is not changed (the key is in the settings file).
7. **Docs**: `settings.local.example` (the five keys and `background_checks`), `docs/design.md#background-checks` (new section: purpose, the settings, roots and repos, contract, result file, read-only rule, who reads it) and the registry paragraph, change-log line; `.agent/knowledge/background_checks.md` (how to write a check: the contract, a 15-line example, the read-only rule, the skip reasons); `script_reference.md` row. Consequence checks: `check_design_anchors.sh`, `validate_workspace.py`, and the user-tier guard (`user-tier: inert` comment is not needed, the script is not in the user tier).
8. **Tests**, `.agent/scripts/tests/test_background_checks.sh` (`chmod +x`), in the style of `test_project_registry.sh` (a temp workspace root with its own `projects.local`, `projects.d` and `settings.local`; synthetic names only such as `alpha`, `beta`; fixture checks written by the test in a temp `BG_CHECKS_DIR`):
   - nothing switched on; absent `background_results`; a root with a `none` value.
   - one root, two checks: ran with findings, ran with none (status `ran`, empty findings, distinct from `skipped`), skipped via `reason`, failed (exit 1, stderr tail kept), a missing check script, a non-executable one; the sequence continues after a failure.
   - model: `background_model` unset, model absent from the fake `/api/tags`, present; card busy via a stub card command; card command broken.
   - per-check timeout and whole-run limit (the later checks recorded `skipped: run time limit reached`), with short limits.
   - lock held: second run exits 0 and writes nothing.
   - result file: valid against the documented shape with `jq`; atomic (a stub that kills the runner mid-write leaves the old file); a removed check drops out.
   - many repos: a fixture root of three synthetic git repos reaching `BG_REPOS` through a real `adapter repos` (use the `test_ros2_colcon.sh` fixture style for the `ros2_colcon` case; a `single_project` case for one repo); an adapter failure gives `skipped: no repo list`.
   - backstop: a check that makes a commit is `failed: modified <repo>`.
   - `mark-wrong` passes the id through to the check; a check without it gives a clear error.
   - the project setting key: `project_setting.sh set`/`get` accept `background_checks`, refuse a bad name; `make validate` stays green (extend `test_project_file.sh` for the key).
9. Run only this suite and `test_project_file.sh`/`test_project_registry.sh` while developing; the full pass is left to CI (standing rule), never `--no-verify`.

## Parts (b), (c), (d), briefly

**(b)** `.agent/background_checks/done_not_closed` (thin shim) and its Python library `.agent/background_checks/done_not_closed_lib/` (stdlib only): `items.py`, `evidence.py`, `readonly_exec.py`, `tools.py` (`pull_request_text` as `change_text`, `pull_request_diff` as `change_diff`, `search_repository` across all repos, `read_file`), `model.py` (Ollama `/api/chat` with tools then a JSON-schema verdict, as `tool_run.py` does; max steps and per-result cut from the trial: 10 steps, 5000 characters; context 32768 as `num_ctx`), `state.py`, `verdict.py`. Port from the trial: the tool loop and the item list building; the script-settled cases already live in `.agent/scripts/sitrep_carried.sh` and are called, not copied. Tests (`test_done_not_closed.sh` plus a Python test file): the item list from the GitHub reader against stubbed `gh` output; the roadmap reader; fingerprint and "changed" for the state table above (including a repo added); tools against a temp git repo; the verdict schema; the whole loop against the fake model for both readers; mark-wrong; the measure counts; every skip reason; the read-only wrapper cases. Manual acceptance on the machine with the model: run on the workspace and compare with the trial's 25 items, then ask the owner to switch it on for a many-repo project on his machine. This session does not build or change a project root, so the many-repo proof here is the synthetic fixture. Design: `#background-checks` gets the readers and the state.
**(c)** `.agent/scripts/sitrep_background.sh --root <root>` reads `results.json` for the session's root and prints rows in the style of `sitrep_checks.sh`; SKILL.md prints, under Problems, findings with their evidence and the run date, a "last run N days ago" line when older than two days, "no background run recorded" when checks are switched on and no file exists, each failed or skipped check with its reason, and the measure's three counts. A root with nothing switched on prints nothing. Tests: `test_sitrep_background.sh` against fixture result files. Design: the sit-rep input in `#background-checks`.
**(d)** `.agent/scripts/background_checks_timer.sh install|remove|status [--enable] [--dry-run]` writes `~/.config/systemd/user/agent-background-checks.service` (oneshot, `ExecStart` the main checkout's `background_checks.sh run`, `After=` the model server unit named by `--after`, `TimeoutStartSec` from `background_run_limit`, low `Nice`/`IOSchedulingClass`) and `.timer` (`OnCalendar=*-*-* 02:30`, `Persistent=true`, `RandomizedDelaySec=10m`). Off until `--enable`. Tests: `--dry-run` output, and `systemd-analyze --user verify` on the written units when `systemd-analyze` exists (else reported skipped).

## Files to change (part (a))

| File | Change |
|---|---|
| `.agent/scripts/background_checks.sh` | New: the runner |
| `.agent/scripts/_project_registry.sh`, `project_setting.sh` | `background_checks` key and headers |
| `.agent/scripts/tests/test_background_checks.sh`, `test_project_file.sh` | New suite; key cases |
| `.agent/settings.local.example` | The keys |
| `docs/design.md` | New `#background-checks`, registry paragraph, change log |
| `.agent/knowledge/background_checks.md`, `script_reference.md` | Contract note, script row |

## Prior Art

The trial scripts (loop, tools, verdict schema) are taken in (b) and rewritten, not copied. Taken from the outside tools in the issue: the model drafts and a person decides; a state store so a finding is not repeated and a rejected one stays rejected; unchanged items not re-checked; a failed headless job is visible. Rejected: a hosted confirmation pass (nothing unattended spends hosted tokens). The sit-rep's background mechanism and git-bug for state are rejected as above. The registry, `_settings.sh`, `project_setting.sh` and the adapter `repos` verb are reused as they are.

## Serves

Goals "Quality of the work" (a local model does the janitor reading), "Trust, control and information" (stale work shows without looking), "Flexibility" (readers keep issues from being tied to GitHub); `docs/design.md#registry-and-adapters` and the new `docs/design.md#background-checks`.

## Design Picture

Changes: a new unattended runner, per-root check settings, a machine-local result store the sit-rep reads. `docs/design.md#background-checks` (new) and `#registry-and-adapters` change in part (a); `#background-checks` again in (b), (c) and (d).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| One current design | Design section updated in each part's pull request |
| Small steps | Four pull requests; (a) needs no model |
| Level of each thing | Runner and contract in the workspace; repos through the adapter; no project names in scripts or tests (synthetic `alpha`, `beta`) |
| Know whether it works | The measure counts, shown by the sit-rep, looked at after a week |
| Enforce simply | One exec wrapper plus the runner's before/after backstop, both tested |
| Only what's needed | No local-file reader shipped (fixture only); no hosted pass; no check for one project |
| Leave a trail, strict start | Ran, skipped, failed per check; job off until enabled; writes nothing to any repo or forge |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011 | Yes | Existing `repos` verb only; no verb added |
| 0012 | No | `worktree_repos` is a different question; not used |
| 0010 | Yes | git-bug optional; `gh` reader first, git-bug a later reader |
| 0016 | Yes | The runner is workspace-only, not in the user tier, and runs only for roots whose settings switch it on |
| 0017 | Yes | Design sections per part |
| 0013 | No | The job writes no progress entries |

An ADR for the result format is not needed: the format is written once in the design section and `schema: 1` leaves room to change it.

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| A new key in the project settings file | `_project_registry.sh` header, `project_setting.sh` header, `test_project_file.sh`, design registry paragraph | Yes, (a) |
| New scripts | `script_reference.md`, `validate_workspace.py` expectations if it lists scripts | Yes |
| New settings keys | `settings.local.example` | Yes |
| Sit-rep skill | its tests | (c) |

## Open Questions

- Does the `ros2_colcon` `repos` answer cover every repo an item could be done in (verify in part (a))?
- The default `OnCalendar` time and the model server's unit name are the owner's machine's; (d) takes them as options.
- Whether `done` should also require a merged change in the evidence list before it is shown: decided in (b) from the trial's one false "done".

## Estimated Scope

Four pull requests (a) to (d), "Part of #644" each; the issue closes with (d).
