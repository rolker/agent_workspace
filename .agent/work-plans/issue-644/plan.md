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

Python 3, standard library only (`urllib`, `http.server` in tests, `unittest`, `subprocess`, `json`, `hashlib`, `fcntl`); nothing to install, so ADR-0009 (no bare pip, `.venv` for dev tools) is not triggered. It runs under the system `python3` (24.04 ships 3.12; use nothing newer than 3.9). The hooks that lint Python are black and flake8 on every `.py` file (line length 100) and pylint only under `.agent/scripts` and `.agent/project_types` (its `files:` is `^\.agent/(scripts|project_types)/.*\.py$`); the library under `.agent/background_checks/` gets black and flake8, and `test_done_not_closed.py` and `fake_chat_server.py` under `.agent/scripts/tests/` get pylint as well. Run them with `pre-commit run --files <the new files>` from the `.venv`.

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
- A repo named `_root` is added only when the root is the top of its own repository (`sitrep_root.sh --dir`'s `own_repo=yes`, not merely inside one) and `BG_REPOS` does not list it (the known gap: a `ros2_colcon` project's `repos` answer lists the `<layer>/src/*` repos only, checked in its `adapter_repos`). A manifest repo that is not the root stays a named gap in the design text and the knowledge note; no adapter verb is added in #644. The runner's before-and-after comparison covers `BG_REPOS` only, and the contract gives a check no way to add a repo to it (the runner writes the list; `BG_REPOS` is its to set), so `_root` is outside the comparison: only the wrapper protects it. The knowledge note says so. Changing the runner to take extra repos from a check is not part of #644.
- `slugs.tsv`: the slug of each repo whose issues are read, kept only when the signed-in account can push to it (`gh repo view <slug> --json viewerPermission` answers ADMIN, MAINTAIN or WRITE). Other repos (third-party upstream repos in a manifest) are searched for evidence but their issues are not read, so they do not fill the night's cap. A permission lookup that fails drops that slug for the night and is counted `slug_unchecked`. The owner can veto this; undoing it is one filter.
- The work directory is inside `$BG_OUT`, which the runner gives empty and does not keep.

### Readers and the decision on `_issue_helpers.sh`

`ItemsReader` is the one interface the state, loop and output code see. Implementations:
- `GitHubIssuesReader`: one `gh issue list -R github.com/<slug> --state open --limit 1000 --json number,title,body,url,createdAt,comments` per distinct slug in `slugs.tsv` (the repos the account can push to). A list that returns the limit is not complete (its items are judged, but nothing in that repo is marked gone). A failed list is counted (`issue_lists_failed`) and its repo is not complete; if every list failed and there are no roadmap items, the check fails with the `gh` message instead of reporting "nothing found".
- `RoadmapReader`: items are (1) table rows from `roadmap.tsv` with no issue number and a status not finished (the finished test is the sit-rep's `FINISHED` line, `sitrep_carried.sh:282`, copied whole with its `(?![^\W_])`, so `doneness` is not finished; `items.py` repeats it once, with a test that runs the same status table through it and through `sitrep_carried.sh`). A row whose Issue cell holds only `owner/repo#N` (no bare #N) is an item only when that repository's slug is in `slugs.tsv`, and then its issue is the item, not the row; otherwise it is not sent to the model (a row naming another repository's issue is not the root's to judge). Rows with an empty Issue cell or a dash are items; (2) bullets under a `To Consider` or `Unphased` heading (any level, case-insensitive), the bullet's bold lead as its title and its continuation lines as text. A row whose issue is open is not an item (its issue is). Other roadmaps give rows only. Assumption: only this workspace's roadmap uses those two headings; a project's bullets are not read unless it uses them.
- Not read by the model, because a script settles them without it and the sit-rep (part (c)) shows them: a row listed as `stale_row` in `carried.txt` (a roadmap row whose issues are all closed). An issue listed as `part_merged_issue` is not excluded: the script knows only that something merged for it, not whether it is done, and an issue delivered by "Part of" pull requests and left open is the main case. Such an issue is judged like any other open issue; its `part_merged_issue` line (the pull requests and what the latest says is left) goes into its prompt as a hint. `carried=unknown` or `skipped` settles nothing and is counted `carried_unknown`; `carried=incomplete` is treated as `ok` for what was listed (the stale rows and part-merged lines it printed are used, and nothing is taken from what is missing), and is counted `carried_incomplete`.
- A test-only `FileItemsReader` over a JSON fixture (in the test files, not shipped) is the second reader. The same state, loop and output tests run against it, showing that issues moving to a local file are one more reader and not a rewrite.

Decision on the git-bug-first helper (ADR-0010, `_issue_helpers.sh`): the check does not read issues through `issue_list_open`. Reasons, from reading it: it answers only for the repo whose checkout holds the git-bug store, so it cannot serve a root of many repos; it returns a git-bug short id, not the issue number the identity needs; it returns titles only, while the fingerprint needs the body and comments; and its git-bug path may be stale, with no way to refresh that a read-only check may use (a bridge pull writes `refs/bugs`). It does reuse `extract_gh_slug` (through the shim). Offline reading is not lost by design: a `GitBugIssuesReader` is the next reader, using `git bug bug` list and show output (ADR-0010 keeps git-bug optional, hence not first), and needs no change outside `items.py` and the shim's slug file. The owner can veto this choice; it is stated in the pull request.

`EvidenceReader` (the model's tools never write, never reach the network, never run a command of its choosing and never read outside the root's repos; evidence is git only): `recent_changes(repo, since)`, `search_changes(pattern, since)`, `change_text(repo, ref)`, `change_diff(repo, ref, path)`, `search_files(pattern)` (all repos), `read_file(repo, path, start)`, `exists(repo, kind, ref)`. `GitEvidence` answers all of them from git alone at each repo's default ref from `repos.tsv`: `git log <ref> --first-parent` for changes (a squash or merge commit's subject and body stand for the pull request), `git show`, `git grep` and `git show <ref>:<path>`, `git blame` for a roadmap line's date. Pull request text comes from the commit message, so the evidence needs no forge. The model may search every repo of the root (owner, 2026-12-02): tools take a repo name from `repos.tsv`, and `search_files` and `search_changes` cover all of them.

### The wrapper

Threat, in one sentence: anyone can file an issue, so the item text is untrusted and steers the model, and every pattern, ref and path the model supplies is attacker-chosen input to a process on this machine. What the model's tools can never do: write (to a repo, the index, a file outside `$BG_OUT`, or the forge), use the network, run a command, or read outside the root's repos.

Every process the model's tools start goes through `readonly_exec.run(argv)`: an argument list, never a shell. (The shim's own helper calls before the model runs, `sitrep_root.sh`, `sitrep_carried.sh`, `resolve_default_branch`, and the reader's `gh issue list` and `gh repo view`, are fixed argument lists with no model input; the claim covers the model's tools only.) Allowed: `git -C <a path from repos.tsv>` with `grep log show diff rev-parse cat-file ls-tree rev-list for-each-ref blame`. No `gh` command is allowed in the wrapper: evidence is git only.

Rules, enforced in `run` and again in each tool before it builds argv:
- Model values go in fixed positions: a search pattern only after `-e`, a ref only after `--end-of-options` (and only after it has passed `git rev-parse --verify --end-of-options <value>^{commit}` run through the same wrapper), a path only after `--`. No model value is ever placed where git could read it as an option.
- A model value that starts with `-` is refused with an error text to the model, whatever its position.
- A path is relative, has no `..` component and no leading `/`, is joined to the repo root and resolved, and the resolved path must stay inside the repo (a symlink pointing out is refused); `--no-index` is never passed.
- Refused whatever their source: any argument `-c`, `--output*`, `--ext-diff`, `--textconv`, `--exec-path`, `-O*`, `--open-files-in-pager*`, `--no-index`, `--contents`, `--git-dir`, `--work-tree`; every other command or subcommand.
- Git runs with `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_OPTIONAL_LOCKS=0`, `GIT_PAGER=cat`, `GIT_EXTERNAL_DIFF` and `GIT_ASKPASS` unset, and an otherwise cleared environment (the allowed names only).
- Each call has a 60-second timeout and its output is cut at 200 KB.

This is the check's own enforcement; the runner's backstop (part (a)) checks the `BG_REPOS` repos from outside, and does not cover `_root` (see above), where the wrapper is the only guard.

### The model loop

`model.chat(url, model, messages, tools=None, schema=None)` posts to `<BG_MODEL_URL>/api/chat` with a 120-second request timeout (`urllib` `timeout=`; a timeout is a transport error) (`stream: false`, `options: {num_ctx: 32768, temperature: 0, num_predict: 3000}`, `think: false`, `keep_alive: 5m`) and returns the message. The model name and URL are `BG_MODEL` and `BG_MODEL_URL` from the runner, never constants; an empty `BG_MODEL` exits 75 `no model set` (the runner already skips first, this is the second guard). Per item:
1. The prompt is the trial's instruction text (a record of an idea is not the work; "part of" is partly done; look for the work under another name before answering "not done"; the item's written date; the repos' names and counts of changes merged since), the item text, and the tool specs: `search_changes`, `change_text`, `change_diff`, `search_files`, `read_file` (the trial's four plus change search, since there is no first pass to pick candidates now).
2. Rounds until the model answers without a tool call. Bounds per item: 10 rounds, 30 tool calls, 5000 characters per tool result, 60000 characters of tool results in total (about 15k to 20k tokens, which with the prompt and the 3000-token answer fits `num_ctx` 32768; 30 results of 5000 would not), 180 seconds wall (tested between requests). A bound reached goes straight to step 3 with tools withheld (the character total is counted `budget_spent`). A response whose `prompt_eval_count` reaches `num_ctx` means the server cut the prompt: the item is unjudged (counted `context_full`, tried again next night), never judged from a cut prompt.
3. The verdict request, with `format` the JSON schema `{verdict: done|partly done|not done, evidence: string, cited: [{repo, kind: commit|file, ref, note}]}`. Tool-call arguments that arrive as a string are parsed; an unknown tool or bad arguments return an error text to the model, not an exception.
4. A malformed verdict (not JSON, a missing field, a verdict outside the enum): one retry with the error quoted to the model; a second failure leaves the item unjudged (counted `malformed`, tried again next night). A transport error or timeout leaves it unjudged too (`item_errors`); three transport errors in a row stop the run starting items, write what it has and exit 1 with the last message, state kept.
5. Citation check, in code, not by the model: each `cited` entry is verified through `EvidenceReader.exists` (a commit that is on the repo's default ref; a file path that exists at it). Invalid entries are dropped. A "done" or "partly done" left with no valid citation is not shown, recorded `uncited` in state (counted). This answers the open question of whether "done" needs a merged change in its evidence: it needs a verified citation, which a made-up pull request number cannot give.
6. A script-settled shortcut kept from the trial: an item written after the newest change on every default ref has nothing merged since, so it is "not done" with no model call (counted `no_change_since`).

### State between runs

Lives in `$BG_STATE` (the runner's `<store>/state` directory for this root and check, kept between runs): `items.json` and an append-only `marked_wrong.log`. `items.json` is written to a temporary name in the same directory and `os.replace`d after every judged item, so a run cut by its timeout loses nothing, and its parse failure at load is a failed run, never an empty state.
- Per item id: `fingerprint`, `verdict`, `evidence`, `cited`, `judged_at` (repo name to default-ref sha at judging), `check_version`, `shown_first` (date, the finding's `first_seen`), `gone` (date it left the open list), `wrong_fingerprint`.
- Identity: `<owner/repo>#<number>` for an issue; `roadmap:<repo>:<key>` for a roadmap item, the key the normalised title (lower case, blanks collapsed, 80 characters; a duplicate gets `~2`), so a moved line keeps its id. Two repos' `#12` differ by the slug.
- Fingerprint: sha256 of title and body (a roadmap item: its row or bullet text). Labels and comments are not in it. Comments are read and shown to the model (the issue text carries them), but a bot's or the review loop's comment must not bring a finding the owner rejected back.
- Judged again when: new; fingerprint differs; `check_version` (a constant in `judge.py`, bumped by hand when the prompt, tools or schema change) differs; or some repo's default-ref sha has moved since `judged_at`, whatever the last verdict (a repo added counts as moved once; a removed repo is ignored): a "not done" or "partly done" item may have shipped since, and a "done" one may have been reverted (the issue's part 5: an item is checked again only when it or the repo changed). A "done" or "partly done" is held while a repo of its `judged_at` is listed that night but dropped (cannot be read); a repo no longer listed holds nothing. An item marked wrong on its current text is not judged again for a move. A finding already shown keeps its `shown_first`, and a mark wrong on the same text keeps hiding it. At most `BG_MAX_ITEMS` per night (new setting `background_max_items`, default 60, passed by the shim from `.agent/settings.local`), the oldest-judged first; the rest are counted `not_judged_cap`. Time: the runner exports the check's effective limit as `BG_DEADLINE`, an epoch second (runner change 2 below); the check never uses the declared `timeout: 3000`, which the runner may cut. The worst item takes 180 s of loop, one request begun just before that bound (120 s) and two verdict requests (2 x 120 s): 540 s. The run stops starting items when less than 600 s remain before `BG_DEADLINE`, then writes `findings.jsonl`, `measure.json` and `counts.json` from state and exits 0, so the night's findings are kept (a check cut by the runner is `failed` and its findings are dropped). Items not reached are not marked judged and their stored verdicts stay; they are counted `not_judged_time` and, being the oldest-judged, go first next night. Run by hand without `BG_DEADLINE`, the check uses the declared 3000 seconds from its start.
- Findings shown each night: every current item with a standing "done" or "partly done" that is not marked wrong, with its `first_seen` kept, so the result file keeps them while the item stays open. An item no longer in the open list of a complete repo gets `gone` and drops out; an item of an incomplete list is left as it was.
- `mark-wrong <id>`: refused (exit 1, one line) for an id that is not a shown finding in state. Otherwise it appends `<epoch> <id>` to `marked_wrong.log` with one `O_APPEND` write (atomic, so it is safe while a nightly run holds the state). `run` applies new log lines at load and again just before its last save, keeping the byte offset it has read in `items.json`; a mark records the item's fingerprint at that time (`wrong_fingerprint`). A finding marked wrong stays wrong until the item is closed (it gets `gone`, which clears the mark) or its title or body changes (the item is judged again and may show again). A new comment changes neither.
- Measure: `shown` is the count of items with a `shown_first`; `marked_wrong` the count of marks applied (cumulative, kept in `items.json` as a total, since an edit clears the hiding); `closed_after` the count of items with a `shown_first` and a `gone`. Written to `measure.json` each run. `counts.json`: `items_read`, `judged`, `reused`, `settled_by_script`, `not_judged_cap`, `malformed`, `uncited`, `item_errors`, `no_change_since`, `issue_lists_failed`, `carried_unknown`, `carried_incomplete`, `slug_unchecked`, `not_judged_time`, `context_full`, `budget_spent`.

### Exit codes and output

0 ran (nothing found is an empty `findings.jsonl`); 75 with `reason`: `no model set`, `no repo list`, `no items` (no issues and no roadmap items), `no issue list` (no repo has a slug, no `gh`, and no roadmap items); 1 with a stderr line for the cases above that fail (after writing what it has). Finding: `id` the item id, `title`, `verdict` "done" or "partly done", `summary` the model's evidence text (cut at 600 characters), `evidence` the verified citations as `{repo, ref, note}` (commit: the short sha; file: the path), `url` for an issue, `first_seen` `YYYY-MM-DD`.

### Runner changes

1. Validating `evidence` and `first_seen` (deferred to this part). In `output_problem` of `.agent/scripts/background_checks.sh`, the finding filter also requires each `evidence` entry to be an object whose `repo`, `ref` and `note` are strings, and `first_seen` to be a real date. jq `strptime("%Y-%m-%d")` alone accepts `2026-02-31` and `2026-2-3`, so the test is the round trip `strptime("%Y-%m-%d") | mktime | strftime("%Y-%m-%d") == .`. The problem text names the field. The runner's header, the contract table in `.agent/knowledge/background_checks.md` and the design `Now` text change to say so; `test_background_checks.sh` gets a bad-entry case for each (entry not an object, a missing `note`, a number as `ref`, `first_seen` of `yesterday`, `2026-13-40`, `2026-02-31` and `2026-2-3`) and the fixture check `example` stays valid.
2. Exporting the effective limit. `check_body` computes `eff` (the smaller of the check's timeout and the time left less the grace and what is kept back) and starts the check with `BG_ROOT_NAME` through `BG_MODEL_URL`. It also sets `BG_DEADLINE=$(( $(date +%s) + eff ))`, the epoch second the runner will cut the check. The runner's header (the environment list), the knowledge note's contract table and the design `Now` text name it; `test_background_checks.sh` gets a fixture check that prints `$BG_DEADLINE`, a test that the value lies within the check's timeout from now, and one with a short run limit showing the value is the cut and not the declared timeout.

### Tests (no model, GPU or network)

- Fake chat server, `.agent/scripts/tests/fixtures/background_checks/fake_chat_server.py` (stdlib `http.server` on an ephemeral port, started by the test): replays a scripted list of responses (tool calls, then a verdict), records the requests, answers `/api/tags` with the model name. Tests point `BG_MODEL_URL` at it.
- Fixture repos created by the test with `git init` and synthetic names (`alpha`, `beta`), a roadmap file committed on a default branch while the working branch is something else (shows the ref, not HEAD, is read); a stub `gh` first on `PATH` printing JSON fixtures.
- `.agent/scripts/tests/test_done_not_closed.py` (unittest): `GitHubIssuesReader` against the stub (incomplete list, failed list); `RoadmapReader` (rows, bullets, finished status table against `sitrep_carried.sh`, script-settled items left out); `FileItemsReader` through the same suite as the second reader; `GitEvidence` on the fixture repos (changes since, search across both repos, read at the default ref while HEAD differs, a citation that does not exist); every wrapper refusal (`git push`, `commit`, `checkout`, `fetch`, `-c`, `--output=x`, any `gh` command, `-O<cmd>` and `--open-files-in-pager=<cmd>` as a pattern or ref, `--no-index`, `--contents <file>`, a ref, path or pattern starting with `-`, a ref that fails `rev-parse --verify`, a `..` path, an absolute path, a symlink out of the repo), each checked to have written no file and run no command, and no write tool in the table; the pattern always follows `-e`, the ref `--end-of-options`, the path `--`; the loop (a tool round then a verdict; the round, call, size, total-characters and time bounds; a response whose `prompt_eval_count` reaches `num_ctx` is unjudged; a request that hangs past its timeout, the fake server sleeping; an unknown tool; a malformed verdict then a good one; two malformed; three transport errors); citation dropping and the `uncited` outcome; the time rule (`BG_DEADLINE` near: no new item starts, files are written, exit 0, `not_judged_time` counted, the rest first next night); a part-merged issue goes to the model with its hint; the slug filter (a repo without push permission is not read, a failed lookup counted); a row naming another repository's issue is not sent; `_root` only with `own_repo=yes`; the state table (new, unchanged, a new comment does not change the fingerprint, fingerprint change, version change, repo moved for a not-done item and not for a done one, a repo added, cap and order); mark-wrong (unknown id refused, hidden while unchanged, still hidden after a new comment, back after an edit of title or body, cleared when the item closes, a mark appended during a save is not lost); the measure counts across three simulated nights, one item closing.
- `.agent/scripts/tests/test_done_not_closed_unit.sh` (`chmod +x`, header and `# covers:` line as `test_review_viewer.sh` has them): `cd`s to the tests directory and `exec python3 -m unittest test_done_not_closed -v`, because `run_script_tests.sh` runs only `test_*.sh`, so the Python tests would otherwise never run in the hook or CI.
- `.agent/scripts/tests/test_done_not_closed.sh` (`chmod +x`): the whole chain through the real runner and the real shim in a sandbox workspace (as `test_background_checks.sh` does) with the fake server: a run that shows a finding in `results.json` and passes `output_problem`; a second run with an unchanged item makes no model request; skip reasons; a project of two repos and a root repo (the `ros2_colcon` gap handling) using the `ros2_colcon` fixture style of `test_ros2_colcon.sh`.
- Hook scope: the chain suite copies real scripts, so it gets an entry in `ROOT_READERS` of `test_script_tests_hook_scope.sh` beside `test_background_checks.sh` (`".agent/scripts .agent/project_types"`) plus `.agent/background_checks`; the unit wrapper is listed as a suite; run that suite to confirm.
- Developing runs only these suites, `test_background_checks.sh` and `test_script_tests_hook_scope.sh`; the full pass is left to CI, never `--no-verify`.

### Manual run on this machine (the owner's to switch on)

The implementing session does not edit `.agent/settings.local`. The owner sets `background_results`, `background_model` (the model of the trial, a Qwen 3.6 35B build with a 32768 context) and `background_checks=done_not_closed` for the workspace, then runs `.agent/scripts/background_checks.sh run --root _workspace --check done_not_closed` and reads `<background_results>/_workspace/results.json`. The comparison is with the trial's 25 items and its hosted reader's answers (write-ups above, machine-local). Switching on a many-repo project is his as well; this session builds or changes no project root, so its many-repo proof is the synthetic fixtures.

### Files to change (part (b))

| File | Change |
|---|---|
| `.agent/background_checks/done_not_closed`, `done_not_closed_lib/*.py` | New (above) |
| `.agent/scripts/background_checks.sh` | `output_problem` validates `evidence` entries and `first_seen` (round-trip date test); `check_body` exports `BG_DEADLINE`; header |
| `.agent/scripts/_settings.sh`, `.agent/settings.local.example` | `background_max_items` |
| `.agent/scripts/tests/test_background_checks.sh` | Validation cases; `BG_DEADLINE` cases |
| `.agent/scripts/tests/test_done_not_closed.py`, `test_done_not_closed_unit.sh`, `test_done_not_closed.sh`, `fixtures/background_checks/fake_chat_server.py` | New |
| `.agent/scripts/tests/test_script_tests_hook_scope.sh` | Entries for the new suites |
| `.agent/knowledge/background_checks.md` | Contract table (field rules, `BG_DEADLINE`), a section on this check, the `_root` handling and that `_root` is outside the backstop's comparison |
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
| A new variable given to checks (`BG_DEADLINE`) | Runner header, knowledge note, design text, `test_background_checks.sh` | Yes, (b) |
| Finding field rules in `output_problem` | Runner header, knowledge note, design text, `test_background_checks.sh` | Yes, (b) |
| New suites that copy real scripts | `test_script_tests_hook_scope.sh` | Yes, (b) |
| Sit-rep skill | its tests, the skill's step | (c) |

## Open Questions

- The `ros2_colcon` `repos` answer omits a repository at the project's root (checked: `adapter_repos` lists `<layer>/src/*` only); `_root` covers it when the root is its own repository. The manifest repo, if separate, stays a named gap.
- Owner's veto: the reader decision (gh now, git-bug as the next reader), the rule that a finding needs a verified citation, and the checkpoint's four choices (part-merged issues judged; issues read only from repos the account can push to; comments outside the fingerprint; another repository's roadmap rows not sent).
- The default `OnCalendar` time and the model server's unit name are the owner's machine's; (d) takes them as options.

## Estimated Scope

Four pull requests (a) to (d), "Part of #644" each; the issue closes with (d). (b) is large but one unit; if it grows past review size, the natural split is the runner validation and readers first, the model loop second.

## Changes in this revision

- Part (a) marked delivered (pull request 647); its implementation steps, the shared-interface text it had (settings, time limits, result format, backstop) and its files table are removed, with pointers to the code and `.agent/knowledge/background_checks.md`.
- Part (b) given in full against the merged runner: shim plus Python library, readers with the `_issue_helpers.sh` decision, the roadmap reader on the tracked helpers and `sitrep_carried.sh`, git-only evidence at the default ref, the wrapper, the model loop and its bounds, the malformed-answer rule, verified citations, state and mark-wrong safe writes, `background_max_items`, the `_root` handling, `evidence` and `first_seen` validation, tests, and the manual run.
- The open question on requiring a merged change in the evidence is settled: a verified citation is required.
- Part (c) gains the next-step note for findings, with its interface fixed; part (d) gains `KillMode=mixed`, `TimeoutStopSec`, the capped second snapshot and the `status` limit comparison.
- Follow-up issue 648 holds the minor suggestions deferred from pull request 647; they are not taken in here.

Revision after the plan review of `9f1c3e9d` (part (b) only; parts (c) and (d) unchanged):
- Wrapper: model values after `-e`, `--end-of-options` or `--`; a leading `-` refused; refs verified; paths kept inside the repo; `-O`, `--open-files-in-pager`, `--no-index`, `--contents` refused and tested; the threat and what the tools can never do stated (review 1).
- Part-merged issues are judged by the model with a hint; only `stale_row` rows stay excluded (review 2, checkpoint).
- Runner exports `BG_DEADLINE`; 120 s request timeout; no item starts within 600 s of it; the check exits 0 with what it has; unreached items counted `not_judged_time` and first next night (review 3).
- The Python tests run through `test_done_not_closed_unit.sh` (review 4).
- Finished test copied whole from `sitrep_carried.sh:282` (review 5).
- `first_seen` checked by the strptime, mktime, strftime round trip, with `2026-02-31` and `2026-2-3` tested (review 6).
- Pylint applies to the two test files (review 7).
- A 60000-character total of tool results per item; `prompt_eval_count` at `num_ctx` is unjudged (review 8).
- Issues are read only from repos the account can push to; evidence is searched across all the root's repos (review 9, checkpoint).
- Comments are shown to the model but are not in the fingerprint; a mark holds until close or a title or body change (review 10, checkpoint).
- `_root` only with `own_repo=yes`; the knowledge note says it is outside the backstop's comparison, as the contract gives a check no way to add a repo to it (review 11, checkpoint).
- A row naming only `owner/repo#N` is an item only for a root repo's slug, and then as that issue; another repository's rows are not sent (review 12, checkpoint).
- `gh` dropped from the wrapper; the shim's helper calls named as outside it; `carried=incomplete` treated as ok for what was listed (review 13).
