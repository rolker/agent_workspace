# Plan: Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first

## Issue

https://github.com/rolker/agent_workspace/issues/644

## Context

The owner wants one nightly job that runs every background check, a new check being one script, results the sit-rep reads, use on the workspace (one repo) and on projects (many repos), and items and evidence that do not depend on GitHub. The work is four pull requests, each "Part of #644", no sub-issues. Part (a) is delivered; this plan gives part (b), the next pull request, in full, and (c) and (d) in outline with their interfaces fixed. Follow-up issue 648 holds the minor suggestions deferred from pull request 647; this plan does not take them in.

## The four parts

| Part | Delivers | State |
|---|---|---|
| (a) | Runner, check contract, settings keys, result format, `docs/design.md#background-checks` | Delivered: merged as pull request 647. The reference is `.agent/scripts/background_checks.sh` (its header), `.agent/knowledge/background_checks.md` and the `Now` block of the design section. |
| (b) | The done-and-never-closed check, its readers, state, mark-wrong, the measure, the evidence and `first_seen` validation | Next; in full below |
| (c) | The sit-rep reads the results | Outline |
| (d) | systemd user timer and install script | Outline |

Design-document plan (ADR-0017; status key as in `docs/design.md`): the section's `Target` block holds `decided, not built` items, each starting "Proposed:" and moving to `Now` in the pull request that builds it. (b) moves the first-check item to `Now` (readers, state, wrapper, measure) and adds the validated evidence fields to the contract text; (c) moves the sit-rep item, adds its input to the Direction row of `docs/design.md#documentation-layers`, the three counts to the Measures row, and a note under OQ-3; (d) moves the timer item. Each part adds a change-log line and runs `.agent/scripts/check_design_anchors.sh`.

## Part (b) in full: the done-and-never-closed check

What the check does: for each open issue and roadmap note of a root, a local model with read-only tools reads the root's repos and answers done, partly done or not done with evidence. Only "done" and "partly done" become findings, and only with a verified citation. From the trial (write-ups in the git-ignored `.agent/scratchpad/issue-621-*.md`): the model errs towards "not done", reads names literally and misses work delivered under another name, and gave one false "done" in 25 (it cited a pull request that does not exist).

### Shape and language

Python 3, standard library only (`urllib`, `http.server` in tests, `unittest`, `subprocess`, `json`, `hashlib`, `fcntl`); nothing to install, so ADR-0009 (no bare pip, `.venv` for dev tools) is not triggered. It runs under the system `python3` (24.04 ships 3.12; use nothing newer than 3.9). The hooks that lint Python are black and flake8 on every `.py` file (line length 100) and pylint only under `.agent/scripts` and `.agent/project_types`; the new files are under `.agent/background_checks/`, so black and flake8 apply, pylint does not. Run them with `pre-commit run --files <the new files>` from the `.venv`.

Files, all new:

| File | Content |
|---|---|
| `.agent/background_checks/done_not_closed` | Bash shim, `chmod +x`. `describe` prints `needs: model card`, `timeout: 3000`, a summary, `mark_wrong: yes`. `run` does the preparation that reuses tracked bash helpers (below), writes small files into a work directory under `$BG_OUT`, then `exec env PYTHONDONTWRITEBYTECODE=1 python3 -I "$LIB/main.py" run`. `mark-wrong` goes straight to `main.py mark-wrong <id>`. Bytecode is never written (the lib sits in the workspace repo, a root the backstop watches). |
| `.agent/background_checks/done_not_closed_lib/main.py` | Entry point; puts its own directory on `sys.path` (`-I` drops it), reads the environment, runs the steps below |
| `.../items.py` | `Item(id, repo, title, text, fingerprint, url, since)`, the `ItemsReader` interface (`list(repos) -> ItemList(items, complete_repos)`), `GitHubIssuesReader`, `RoadmapReader` |
| `.../evidence.py` | The `EvidenceReader` interface and `GitEvidence` |
| `.../readonly_exec.py` | `run(argv)`: the one place a process is started |
| `.../tools.py` | The model-facing tool table |
| `.../model.py` | The `/api/chat` client and the tool loop |
| `.../judge.py` | One item: loop, verdict schema, citation check |
| `.../state.py` | The state file, the "judge again" rule, mark-wrong, the measure |

### The shim's preparation (reuse, not copy)

The shim sources `_issue_helpers.sh` (`extract_gh_slug`), `_resolve_default_branch.sh` (`resolve_default_branch`), `_roadmap_issue_rows.sh` (`roadmap_issue_rows`), and calls `sitrep_root.sh --dir "$BG_ROOT_PATH"` (for `roadmap_default=` and `pr_source=`) and `sitrep_carried.sh`, so the slug grammar, the default branch, the roadmap table grammar and the stale-row rules each stay in one place. It writes into `$BG_OUT/work/`:
- `repos.tsv`: `name<TAB>path<TAB>default-ref<TAB>slug-or-empty` for each repo of `BG_REPOS`. A repo whose default ref cannot be resolved is dropped with a line on stderr and is not searched (never HEAD).
- `roadmap.tsv`: the table rows (`roadmap_issue_rows` over the roadmap blob at the default ref of its repo) and `carried.txt` (the `sitrep_carried.sh --repo <pr_source> --roadmap <roadmap_default> --root <root> --ref <ref>` output).
- A root with the root path itself a git repository that `BG_REPOS` does not list is added as a repo named `_root` (the known gap: a `ros2_colcon` project's `repos` answer lists package repos only). A manifest repo that is not the root stays a named gap in the design text and the knowledge note; no adapter verb is added in #644. Assumption, to verify while implementing against `.agent/project_types/ros2_colcon/`: that the root path of such a project is where a repo at the root would be.
- The work directory is inside `$BG_OUT`, which the runner gives empty and does not keep.

### Readers and the decision on `_issue_helpers.sh`

`ItemsReader` is the one interface the state, loop and output code see. Implementations:
- `GitHubIssuesReader`: one `gh issue list -R github.com/<slug> --state open --limit 1000 --json number,title,body,url,createdAt,comments` per distinct slug in `repos.tsv`. A list that returns the limit is not complete (its items are judged, but nothing in that repo is marked gone). A failed list is counted (`issue_lists_failed`) and its repo is not complete; if every list failed and there are no roadmap items, the check fails with the `gh` message instead of reporting "nothing found".
- `RoadmapReader`: items are (1) table rows from `roadmap.tsv` with no issue number and a status not finished (the finished test is the sit-rep's, `^[\W_]*(done|declined|subsumed)`, repeated once in `items.py` with a test that runs the same status table through it and through `sitrep_carried.sh`); (2) bullets under a `To Consider` or `Unphased` heading (any level, case-insensitive), the bullet's bold lead as its title and its continuation lines as text. A row whose issue is open is not an item (its issue is). Other roadmaps give rows only. Assumption: only this workspace's roadmap uses those two headings; a project's bullets are not read unless it uses them.
- Not read by the model, because a script settles them without it and the sit-rep (part (c)) shows them: a row listed as `stale_row` and an issue listed as `part_merged_issue` in `carried.txt`. A `carried=unknown` answer settles nothing, is counted `carried_unknown`, and everything goes to the model.
- A test-only `FileItemsReader` over a JSON fixture (in the test files, not shipped) is the second reader. The same state, loop and output tests run against it, showing that issues moving to a local file are one more reader and not a rewrite.

Decision on the git-bug-first helper (ADR-0010, `_issue_helpers.sh`): the check does not read issues through `issue_list_open`. Reasons, from reading it: it answers only for the repo whose checkout holds the git-bug store, so it cannot serve a root of many repos; it returns a git-bug short id, not the issue number the identity needs; it returns titles only, while the fingerprint needs the body and comments; and its git-bug path may be stale, with no way to refresh that a read-only check may use (a bridge pull writes `refs/bugs`). It does reuse `extract_gh_slug` (through the shim). Offline reading is not lost by design: a `GitBugIssuesReader` is the next reader, using `git bug bug` list and show output (ADR-0010 keeps git-bug optional, hence not first), and needs no change outside `items.py` and the shim's slug file. The owner can veto this choice; it is stated in the pull request.

`EvidenceReader`: `recent_changes(repo, since)`, `search_changes(pattern, since)`, `change_text(repo, ref)`, `change_diff(repo, ref, path)`, `search_files(pattern)` (all repos), `read_file(repo, path, start)`, `exists(repo, kind, ref)`. `GitEvidence` answers all of them from git alone at each repo's default ref from `repos.tsv`: `git log <ref> --first-parent` for changes (a squash or merge commit's subject and body stand for the pull request), `git show`, `git grep` and `git show <ref>:<path>`, `git blame` for a roadmap line's date. Pull request text comes from the commit message, so the evidence needs no forge. The model may search every repo of the root (owner, 2026-12-02): tools take a repo name from `repos.tsv`, and `search_files` and `search_changes` cover all of them.

### The wrapper

Every process the check starts goes through `readonly_exec.run(argv)`: an argument list, never a shell. Allowed: `git -C <a path from repos.tsv>` with `grep log show diff rev-parse cat-file ls-tree rev-list for-each-ref blame`, and `gh issue list|view`, `gh pr list|view|diff`. Refused: every other command, subcommand or `gh api`; for git, any argument `-c`, `--output*`, `--ext-diff`, `--textconv`, `--exec-path`; paths with `..` or absolute paths in model tool arguments. Git runs with `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_OPTIONAL_LOCKS=0`. Each call has a 60-second timeout and its output is cut at 200 KB. This is the check's own enforcement; the runner's backstop (part (a)) checks the repos from outside.

### The model loop

`model.chat(url, model, messages, tools=None, schema=None)` posts to `<BG_MODEL_URL>/api/chat` (`stream: false`, `options: {num_ctx: 32768, temperature: 0, num_predict: 3000}`, `think: false`, `keep_alive: 5m`) and returns the message. The model name and URL are `BG_MODEL` and `BG_MODEL_URL` from the runner, never constants; an empty `BG_MODEL` exits 75 `no model set` (the runner already skips first, this is the second guard). Per item:
1. The prompt is the trial's instruction text (a record of an idea is not the work; "part of" is partly done; look for the work under another name before answering "not done"; the item's written date; the repos' names and counts of changes merged since), the item text, and the tool specs: `search_changes`, `change_text`, `change_diff`, `search_files`, `read_file` (the trial's four plus change search, since there is no first pass to pick candidates now).
2. Rounds until the model answers without a tool call. Bounds per item: 10 rounds, 30 tool calls, 5000 characters per tool result, 180 seconds wall. A bound reached goes straight to step 3 with tools withheld.
3. The verdict request, with `format` the JSON schema `{verdict: done|partly done|not done, evidence: string, cited: [{repo, kind: commit|file, ref, note}]}`. Tool-call arguments that arrive as a string are parsed; an unknown tool or bad arguments return an error text to the model, not an exception.
4. A malformed verdict (not JSON, a missing field, a verdict outside the enum): one retry with the error quoted to the model; a second failure leaves the item unjudged (counted `malformed`, tried again next night). A transport error or timeout leaves it unjudged too (`item_errors`); three transport errors in a row end the run with exit 1 and the last message, state kept.
5. Citation check, in code, not by the model: each `cited` entry is verified through `EvidenceReader.exists` (a commit that is on the repo's default ref; a file path that exists at it). Invalid entries are dropped. A "done" or "partly done" left with no valid citation is not shown, recorded `uncited` in state (counted). This answers the open question of whether "done" needs a merged change in its evidence: it needs a verified citation, which a made-up pull request number cannot give.
6. A script-settled shortcut kept from the trial: an item written after the newest change on every default ref has nothing merged since, so it is "not done" with no model call (counted `no_change_since`).

### State between runs

Lives in `$BG_STATE` (the runner's `<store>/state` directory for this root and check, kept between runs): `items.json` and an append-only `marked_wrong.log`. `items.json` is written to a temporary name in the same directory and `os.replace`d after every judged item, so a run cut by its timeout loses nothing, and its parse failure at load is a failed run, never an empty state.
- Per item id: `fingerprint`, `verdict`, `evidence`, `cited`, `judged_at` (repo name to default-ref sha at judging), `check_version`, `shown_first` (date, the finding's `first_seen`), `gone` (date it left the open list), `wrong_fingerprint`.
- Identity: `<owner/repo>#<number>` for an issue; `roadmap:<repo>:<key>` for a roadmap item, the key the normalised title (lower case, blanks collapsed, 80 characters; a duplicate gets `~2`), so a moved line keeps its id. Two repos' `#12` differ by the slug.
- Fingerprint: sha256 of title, body and the text of the comments (a roadmap item: its row or bullet text), so a label change does not move it.
- Judged again when: new; fingerprint differs; `check_version` (a constant in `judge.py`, bumped by hand when the prompt, tools or schema change) differs; or its last verdict was "not done", "uncited" or unjudged and some repo's default-ref sha has moved since `judged_at` (a repo added counts as moved once; a removed repo is ignored). A "done" or "partly done" is not judged again until the item changes. At most `BG_MAX_ITEMS` per night (new setting `background_max_items`, default 60, passed by the shim from `.agent/settings.local`), the oldest-judged first; the rest are counted `not_judged_cap`. The run stops starting items 300 seconds before its own timeout.
- Findings shown each night: every current item with a standing "done" or "partly done" that is not marked wrong, with its `first_seen` kept, so the result file keeps them while the item stays open. An item no longer in the open list of a complete repo gets `gone` and drops out; an item of an incomplete list is left as it was.
- `mark-wrong <id>`: refused (exit 1, one line) for an id that is not a shown finding in state. Otherwise it appends `<epoch> <id>` to `marked_wrong.log` with one `O_APPEND` write (atomic, so it is safe while a nightly run holds the state). `run` applies new log lines at load and again just before its last save, keeping the byte offset it has read in `items.json`; a mark records the item's fingerprint at that time (`wrong_fingerprint`). The finding is hidden while the fingerprint is unchanged; an edit to the item judges it again and it may show again.
- Measure: `shown` is the count of items with a `shown_first`; `marked_wrong` the count of marks applied (cumulative, kept in `items.json` as a total, since an edit clears the hiding); `closed_after` the count of items with a `shown_first` and a `gone`. Written to `measure.json` each run. `counts.json`: `items_read`, `judged`, `reused`, `settled_by_script`, `not_judged_cap`, `malformed`, `uncited`, `item_errors`, `no_change_since`, `issue_lists_failed`, `carried_unknown`.

### Exit codes and output

0 ran (nothing found is an empty `findings.jsonl`); 75 with `reason`: `no model set`, `no repo list`, `no items` (no issues and no roadmap items), `no issue list` (no repo has a slug, no `gh`, and no roadmap items); 1 with a stderr line for the cases above that fail. Finding: `id` the item id, `title`, `verdict` "done" or "partly done", `summary` the model's evidence text (cut at 600 characters), `evidence` the verified citations as `{repo, ref, note}` (commit: the short sha; file: the path), `url` for an issue, `first_seen` `YYYY-MM-DD`.

### Runner change: validating `evidence` and `first_seen` (deferred to this part)

In `output_problem` of `.agent/scripts/background_checks.sh`, the finding filter also requires each `evidence` entry to be an object whose `repo`, `ref` and `note` are strings, and `first_seen` to be a date `YYYY-MM-DD` that is a real date (`strptime` in jq). The problem text names the field. The runner's header, the contract table in `.agent/knowledge/background_checks.md` and the design `Now` text change to say so; `test_background_checks.sh` gets a bad-entry case for each (entry not an object, a missing `note`, a number as `ref`, `first_seen` of `yesterday` and of `2026-13-40`) and the fixture check `example` stays valid.

### Tests (no model, GPU or network)

- Fake chat server, `.agent/scripts/tests/fixtures/background_checks/fake_chat_server.py` (stdlib `http.server` on an ephemeral port, started by the test): replays a scripted list of responses (tool calls, then a verdict), records the requests, answers `/api/tags` with the model name. Tests point `BG_MODEL_URL` at it.
- Fixture repos created by the test with `git init` and synthetic names (`alpha`, `beta`), a roadmap file committed on a default branch while the working branch is something else (shows the ref, not HEAD, is read); a stub `gh` first on `PATH` printing JSON fixtures.
- `.agent/scripts/tests/test_done_not_closed.py` (unittest): `GitHubIssuesReader` against the stub (incomplete list, failed list); `RoadmapReader` (rows, bullets, finished status table against `sitrep_carried.sh`, script-settled items left out); `FileItemsReader` through the same suite as the second reader; `GitEvidence` on the fixture repos (changes since, search across both repos, read at the default ref while HEAD differs, a citation that does not exist); every wrapper refusal (`git push`, `commit`, `checkout`, `fetch`, `-c`, `--output=x`, `gh issue close|edit|comment`, `gh pr merge`, `gh api`, a `..` path) and no write tool in the table; the loop (a tool round then a verdict; the round, call, size and time bounds; an unknown tool; a malformed verdict then a good one; two malformed; three transport errors); citation dropping and the `uncited` outcome; the state table (new, unchanged, fingerprint change, version change, repo moved for a not-done item and not for a done one, a repo added, cap and order); mark-wrong (unknown id refused, hidden while unchanged, back after an edit, a mark appended during a save is not lost); the measure counts across three simulated nights, one item closing.
- `.agent/scripts/tests/test_done_not_closed.sh` (`chmod +x`): the whole chain through the real runner and the real shim in a sandbox workspace (as `test_background_checks.sh` does) with the fake server: a run that shows a finding in `results.json` and passes `output_problem`; a second run with an unchanged item makes no model request; skip reasons; a project of two repos and a root repo (the `ros2_colcon` gap handling) using the `ros2_colcon` fixture style of `test_ros2_colcon.sh`.
- Hook scope: both suites copy real scripts, so each gets an entry in `ROOT_READERS` of `test_script_tests_hook_scope.sh` beside `test_background_checks.sh` (`".agent/scripts .agent/project_types"`) plus `.agent/background_checks` for the new ones; run that suite to confirm.
- Developing runs only these suites, `test_background_checks.sh` and `test_script_tests_hook_scope.sh`; the full pass is left to CI, never `--no-verify`.

### Manual run on this machine (the owner's to switch on)

The implementing session does not edit `.agent/settings.local`. The owner sets `background_results`, `background_model` (the model of the trial, a Qwen 3.6 35B build with a 32768 context) and `background_checks=done_not_closed` for the workspace, then runs `.agent/scripts/background_checks.sh run --root _workspace --check done_not_closed` and reads `<background_results>/_workspace/results.json`. The comparison is with the trial's 25 items and its hosted reader's answers (write-ups above, machine-local). Switching on a many-repo project is his as well; this session builds or changes no project root, so its many-repo proof is the synthetic fixtures.

### Files to change (part (b))

| File | Change |
|---|---|
| `.agent/background_checks/done_not_closed`, `done_not_closed_lib/*.py` | New (above) |
| `.agent/scripts/background_checks.sh` | `output_problem` validates `evidence` entries and `first_seen`; header |
| `.agent/scripts/_settings.sh`, `.agent/settings.local.example` | `background_max_items` |
| `.agent/scripts/tests/test_background_checks.sh` | Validation cases |
| `.agent/scripts/tests/test_done_not_closed.py`, `test_done_not_closed.sh`, `fixtures/background_checks/fake_chat_server.py` | New |
| `.agent/scripts/tests/test_script_tests_hook_scope.sh` | Entries for the two suites |
| `.agent/knowledge/background_checks.md` | Contract table (field rules), a section on this check, the `_root` handling |
| `docs/design.md` | `#background-checks`: first-check item to `Now`; change-log line |

## Part (c), in outline

`.agent/scripts/sitrep_background.sh --root <root>` reads `results.json` for the session's root and prints rows in the style of `sitrep_checks.sh`. Under Problems the sit-rep lists findings with their evidence and the run date, a "last run N days ago" line when older than two days, "no background run recorded" when checks are switched on and no file exists, each failed or skipped check with its reason, and the measure's three counts; a root with nothing switched on prints nothing. New in this revision: when the nightly check judged "done" or "partly done" the issue a path's next step names, the sit-rep notes it on that step ("nightly check, <date>: <verdict>: <summary>"). The interface is fixed now: `sitrep_background.sh --root <root> --finding <owner/repo#N>` prints the finding's verdict, summary and run date, or nothing; the item id format (`<owner/repo>#<number>`) is part (b)'s identity, and the skill matches a step's `#N` against `pr_source`. Tests: `test_sitrep_background.sh` against fixture result files, including a finding matching a step and one not. Design: sit-rep input in `#background-checks`, the Direction and Measures rows of `#documentation-layers`, OQ-3.

## Part (d), in outline

`.agent/scripts/background_checks_timer.sh install|remove|status [--enable] [--dry-run]` writes the user unit files (service oneshot with `ExecStart` the main checkout's `background_checks.sh run`, `After=` the model server unit named by `--after`, `TimeoutStartSec` of `background_run_limit` plus a 600-second margin; timer `OnCalendar=*-*-* 02:30`, `Persistent=true`, `RandomizedDelaySec=10m`), off until `--enable`. Deferred to here by the owner (2026-12-02): `KillMode=mixed`; a `TimeoutStopSec` that covers the runner's stop (the grace plus the snapshot); a cap on the snapshot retaken after a signal in the runner; and `status` comparing the unit's time limit with the current `background_run_limit` and saying when they differ. Tests: `--dry-run` output, the runner's capped snapshot, `status` with a differing limit, and `systemd-analyze --user verify` when it exists (else reported skipped). The reason for a timer rather than the sit-rep's own background mechanism stays as before: the job runs with nobody there, on a local model, catches up a missed night, never overlaps, logs to the journal and is killed at a limit.

## Prior Art

The trial scripts (`tool_run.py`, `real_run2.py`, git-ignored on this machine) supply the tool loop, the schema and the instruction text; they are rewritten as small modules, not copied, and the trial's embedding and BM25 first pass is dropped (no dependency beyond the model; the model searches changes itself). Taken from outside tools in the issue: the model drafts and a person decides, a state store so a finding is not repeated and a rejected one stays rejected, unchanged items not rechecked. Rejected: a hosted confirmation pass (nothing unattended spends hosted tokens), git-bug for the state (machine-local judgements must not sync). Reused as they are: the registry, `_settings.sh`, `_issue_helpers.sh`'s slug grammar, `_resolve_default_branch.sh`, `_roadmap_issue_rows.sh`, `sitrep_root.sh`, `sitrep_carried.sh`.

## Serves

Goals "Quality of the work" (a local model does the janitor reading), "Trust, control and information" (stale work shows without looking), "Flexibility" (readers keep issues from being tied to GitHub); `docs/design.md#background-checks`.

## Design Picture

`docs/design.md#background-checks` changes in each of (b), (c) and (d) as listed above; no other section.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| One current design | Design section updated in each part's pull request |
| Small steps | (b) is one check and its readers; (c) and (d) are separate |
| Level of each thing | Check and helpers in the workspace; repos through the adapter; synthetic names only in tests and in this plan |
| Know whether it works | The measure counts; the verified-citation rule; a manual comparison with the trial |
| Enforce simply | One exec wrapper plus the runner's backstop |
| Only what's needed | No git-bug reader or local-file reader shipped (fixture only); no hosted pass; no embeddings |
| Leave a trail, strict start | Per-item counts for every outcome; the job stays off until the owner enables it |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0009 | Yes | Standard library only, no install; hooks black and flake8 run through pre-commit in `.venv` |
| 0010 | Yes | git-bug stays optional; the reason `issue_list_open` is not used is stated; `GitBugIssuesReader` is the named next reader |
| 0011 | Yes | Existing `repos` verb only; the root repo is added by the check |
| 0016 | Yes | Workspace-only, not in the user tier, runs only for roots that switch it on |
| 0017 | Yes | Design section per part |
| 0013 | No | The job writes no progress entries |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| A new setting key | `settings.local.example`, `_settings.sh` header | Yes, (b) |
| A new check | `.agent/knowledge/background_checks.md`, the design section | Yes, (b) |
| Finding field rules in `output_problem` | Runner header, knowledge note, design text, `test_background_checks.sh` | Yes, (b) |
| New suites that copy real scripts | `test_script_tests_hook_scope.sh` | Yes, (b) |
| Sit-rep skill | its tests, the skill's step | (c) |

## Open Questions

- Does the root path of a `ros2_colcon` project hold a repo that `repos` omits (verify in (b) against `.agent/project_types/ros2_colcon/`)? The manifest repo, if separate, stays a named gap.
- Owner's veto: the reader decision (gh now, git-bug as the next reader) and the rule that a finding needs a verified citation.
- The default `OnCalendar` time and the model server's unit name are the owner's machine's; (d) takes them as options.

## Estimated Scope

Four pull requests (a) to (d), "Part of #644" each; the issue closes with (d). (b) is large but one unit; if it grows past review size, the natural split is the runner validation and readers first, the model loop second.

## Changes in this revision

- Part (a) marked delivered (pull request 647); its implementation steps, the shared-interface text it had (settings, time limits, result format, backstop) and its files table are removed, with pointers to the code and `.agent/knowledge/background_checks.md`.
- Part (b) given in full against the merged runner: shim plus Python library, readers with the `_issue_helpers.sh` decision, the roadmap reader on the tracked helpers and `sitrep_carried.sh`, git-only evidence at the default ref, the wrapper, the model loop and its bounds, the malformed-answer rule, verified citations, state and mark-wrong safe writes, `background_max_items`, the `_root` handling, `evidence` and `first_seen` validation, tests, and the manual run.
- The open question on requiring a merged change in the evidence is settled: a verified citation is required.
- Part (c) gains the next-step note for findings, with its interface fixed; part (d) gains `KillMode=mixed`, `TimeoutStopSec`, the capped second snapshot and the `status` limit comparison.
- Follow-up issue 648 holds the minor suggestions deferred from pull request 647; they are not taken in here.
