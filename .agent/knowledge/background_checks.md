# Background checks

How to write a background check (issue #644). The runner is
`.agent/scripts/background_checks.sh`; how it fits the rest of the workspace is in
[`docs/design.md#background-checks`](../../docs/design.md#background-checks). The runner's header
holds its options, exit codes and the time-limit details.

A background check is one executable file. The runner runs every check switched on for each root,
unattended (nightly once the timer is installed: see "Running it nightly"), and writes the results
for the sit-rep to read. Adding a check is adding one file to `.agent/background_checks/`, and naming
it in a root's settings.

## Switching checks on

- The workspace: `background_checks=<name> <name>...` (or `none`) in `.agent/settings.local`. Its root
  is named `_workspace` in the result store. Absent is off.
- A registered project: the same key in its settings file,
  `.agent/projects.d/<name>`, set with
  `.agent/scripts/project_setting.sh set <name> "background_checks=<name> <name>"`. A parent root is
  never run; each of its instances is a root of its own.
- `background_results` in `.agent/settings.local` names the result store; the runner needs it to run at
  all. The other settings (`background_model`, `background_model_url`, `background_run_limit`,
  `background_card_command`) are in `.agent/settings.local.example`.

A check name is a lower-case letter followed by lower-case letters, digits or `_`, and not `none`. Any
language works; the file must be a regular executable file.

## The contract

`<check> describe` prints `key: value` lines, all optional. It must not write anything: `--dry-run`
runs it with no backstop around it (in a real run the backstop's first snapshot comes before it). It
gets `BG_ROOT_NAME`, `BG_ROOT_PATH` and `BG_WORKSPACE` (below), so its answer may be the root's (in a
run, a dry run and `mark-wrong` alike).

| Key | Value |
|---|---|
| `needs` | blank-separated words from `model`, `card`. A check that needs the model also needs the card. |
| `timeout` | seconds, default 3600. The runner may cut it shorter to keep within the whole run's limit. |
| `summary` | one line saying what the check looks for |
| `mark_wrong` | `yes` when the check takes `mark-wrong <id>` |
| `grace` | seconds the check's run gets after the runner's TERM before its KILL, in place of the runner's 30, for the check's own process group only (its timeout's kill-after, the wait after a stop, and the time kept back in its budget). 1 to 90 (`MAX_CHECK_GRACE`): a larger value is clamped with a warning, one that is not a whole number is ignored with a warning. What the check leaves behind, the snapshots and the probes keep the runner's 30, so a stop still ends inside the nightly unit's `TimeoutStopSec` (240: 90 + 30 + 60 + 30 = 210). |

`<check> run` runs in `$BG_OUT` with stdin from `/dev/null`, and gets:

| Variable | Meaning |
|---|---|
| `BG_ROOT_NAME` | the root's name (`_workspace`, or the project's registered name) |
| `BG_ROOT_PATH` | the root's directory |
| `BG_REPOS` | a file of `name:path` lines, one per repo of the root (the workspace: its main checkout; a project: the adapter's `repos` verb) |
| `BG_OUT` | an empty directory for this run's output |
| `BG_STATE` | a directory kept between runs, private to this root and check |
| `BG_WORKSPACE` | the workspace's main checkout (for its settings) |
| `BG_MODEL`, `BG_MODEL_URL` | the model name (may be empty) and the model server's URL |
| `BG_DEADLINE` | the epoch second at which the runner will cut the check: its effective limit, the smaller of its declared `timeout` and the time the run has left (less its kill grace, the runner's grace for sweeping what its group leaves, and the backstop's share). A check that wants to keep its findings stops starting work before it and exits 0 with what it has; a check cut by the runner is `failed` and its findings are dropped. |

Git's repository-selecting variables (`GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE` and the rest of
`git rev-parse --local-env-vars`) are removed before anything runs, for the runner's own git calls and
for every check: a check reaches its repos by the paths in `BG_REPOS`.

The exit code says what happened:

- `0` ran, also when it found nothing. An empty or absent `findings.jsonl` is "ran, nothing found",
  which is not the same as skipped.
- `75` skipped. The first line of `$BG_OUT/reason` says why (`no items`, `no issue list`, ...).
- anything else: failed, `exit <n>` with the last five lines of stderr as the reason (cut at 2000
  characters). A check cut at its timeout is `timeout after <n>s` instead; exit 124 or 137 from a
  check that had not reached its limit is an ordinary `exit <n>`.

What a check writes into `$BG_OUT`:

- `findings.jsonl`: one JSON object per line (a pretty-printed object fails; blank lines are skipped),
  for the findings to show now. Each has `id` (a string, the item's identity), `title`, `verdict` (a
  short word the check owns), `summary`, `evidence` (a list of `{repo, ref, note}`, each entry an
  object whose three fields are strings), optionally `url` (a string), and `first_seen` (a real date
  written `YYYY-MM-DD`: `2026-02-31`, `2026-2-3` and `yesterday` fail). A field of the check's own
  (`done_not_closed` adds `fingerprint`) is kept in the result file as written.
- `measure.json` (optional): `{shown, marked_wrong, closed_after}`, running totals of how the check is
  doing.
- `counts.json` (optional): any other numbers, as an object of numbers.

A file that does not parse, a finding whose fields break these rules, or a `measure.json` or
`counts.json` holding anything but one object of numbers, fails the check, the file or field named in
the reason.

`<check> mark-wrong <id>` (optional, when `describe` says `mark_wrong: yes`) records that the owner
judged a finding wrong. It gets the same environment as `run`, without `BG_OUT` and with
`BG_RESULTS`, the root's result file (the findings the owner reads), runs under the check's
`timeout`, and is called through `background_checks.sh mark-wrong <root> <check> <id> [<fingerprint>]`;
the fingerprint (64 hex digits, a finding's `fingerprint` in the result file as the owner read it) is
passed on as `<check> mark-wrong <id> <fingerprint>`, for a check that publishes one. It may run
while a nightly run is in progress, so a check that takes it keeps its state writes safe against a
concurrent run.

## Skip reasons

The runner decides some before the check starts, in this order: `run time limit reached` (less than 60
seconds of the run would be left for it, after the time kept back for the backstop's second snapshot
and the kill grace; also when describe or a probe had no time left to start), `no model set`, `model <name> not installed` (the model
server's `/api/tags` does not list it), `model server not answering at <url>`, `card busy (<n>%)`, and for a check that needs the model
`card not usable (exit <n>): <first line>` or `card not usable: no number in its output` (the card
probe failed: a GPU with no driver, no `nvidia-smi`, or a command that prints no number; a card-only
check still runs, the card taken as not busy). A probe that prints nothing gives `no output` as its
first line, or `no answer within <n>s` when its own limit cut it; one the run's deadline cut gives
`run time limit reached`. The first line is looked for in the first 4096 bytes of stdout, then of
stderr (NUL bytes count toward the 4096), and cut to 150 bytes (a character of more than one byte
can be split there). Exit 127 (the command is not there) puts `set
background_card_command=none to run without a probe; ` before the first line, so the sit-rep's
300-character cut of the reason keeps it. An unset `background_card_command` probes with
`nvidia-smi`, so a machine without it skips its model checks until it sets
`background_card_command=none`: no probe, the card taken as not busy, model checks run. A
check whose root has no repo list gets `no repo list (<message>)`, with `adapter repos cut at the run
time limit (<n>s)` as the message when the adapter was still listing at the deadline. The check
itself says the rest, such as `no items` (the root has no issues and no roadmap rows) and
`no issue list` (no issue reader fits the root).

## Read-only

A check reads; it never writes to a repo or a forge. It does not commit, check out, fetch, push, stage
or edit a file in a repo, and does not close, edit or comment on an issue or pull request. The
`done_not_closed` check enforces this inside itself, through one process wrapper that allows only read
commands (below).

Neither the checks nor the runner fetch (issue #700 removed the runner's nightly fetch): nothing
moves the main checkout's refs. `done_not_closed` reads each repo's default branch as fresh as the main
checkout's last fetch or pull, so a stale ref can miss a recent change; every change it cites was on
that branch when it was last fetched. `test_suite` clones the repository anonymously from its public
address into its own state directory (below), which reads the forge and writes no repo of the root.
No login is needed for either, so there is no longer an unattended way into a fetch for the owner to
set up.

The runner adds a backstop that does not rely on the check: before the check's `describe` and after
its `run` (or after a skip decided once `describe` ran) it records, for each repo (told apart by its
path), `HEAD`, the index, `git status --porcelain` (untracked files in normal mode, whatever the repo's
setting), the content of modified tracked files (`git diff`) and the checked-out branch's ref. A difference, a repo removed or its `.git` broken included, is recorded
`failed: changed during check <repo>; if another process (a pull, a merge) made the change, a re-run
clears it` (with the path when two repos share the name; several repos are listed comma-separated).
It names no cause: another process working in the repo at the same time can produce it too, such as a
pull or a merge in the main checkout during the nightly run. It is not retried (issue #706). Other refs (a new
branch, `refs/bugs`) are not compared, since a fetch or another session moves them, and neither is the
content of an untracked file that was already there. A forge write that goes around the wrapper cannot
be seen by the runner; the contract and code review cover it.

A check leaves nothing running. `describe`, `run` and `mark-wrong` each run as a process group of their
own, and when one exits the runner stops whatever is left of that group (TERM, then KILL after its
grace) before the second snapshot, so a worker started in the background cannot write after the
backstop has looked.

## Example

The test fixture `.agent/scripts/tests/fixtures/background_checks/example` is a whole check. It
reports each repo of the root as a finding, keeps a run count in its state, and takes `mark-wrong`
(shown here without its comments and its usage branch):

```bash
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
    describe)
        printf 'needs:\ntimeout: 60\nsummary: one finding per repo, naming its HEAD\nmark_wrong: yes\n' ;;
    run)
        runs=$(( $(cat "$BG_STATE/runs" 2>/dev/null || echo 0) + 1 ))
        echo "$runs" > "$BG_STATE/runs"
        while IFS=: read -r name path; do
            head="$(git -C "$path" rev-parse --short HEAD)"
            jq -nc --arg n "$name" --arg h "$head" --arg d "$(date +%F)" \
                '{id: ("repo:" + $n), title: $n, verdict: "seen", summary: ("HEAD is " + $h),
                  evidence: [{repo: $n, ref: $h, note: "HEAD"}], first_seen: $d}'
        done < "$BG_REPOS" > "$BG_OUT/findings.jsonl"
        jq -n --argjson r "$runs" '{runs: $r}' > "$BG_OUT/counts.json" ;;
    mark-wrong)
        echo "${2:?an id}" >> "$BG_STATE/marked_wrong" ;;
esac
```

A run can be stopped with Ctrl-C (INT) or TERM, which is how systemd stops the timer's job. The
runner stops the running check's whole process group at once (TERM, then KILL after its grace),
records it `failed: interrupted (<signal>)` and the root's later checks `skipped: run interrupted
(<signal>)`, writes that root's file and runs no later root. A check that had already exited when the
signal came keeps its own result, checked by the backstop as usual: the second snapshot is retaken
then, capped at 60 seconds (`STOP_SNAPSHOT_CAP`), and one the cap cuts is `failed: the backstop's
second snapshot did not finish (exit 124)` (or `exit 137` when it needed KILL), never "unchanged".
Once a signal has come the runner starts no probe and no check (each is `skipped: run interrupted`).
So a stop during a check takes at most 150 seconds (the grace for the check's group, the grace for its
leftovers, the cap and the grace for the retake's kill), and a stop during the model or card probe at
most the same (the card probe and its kill, 60 seconds, then the retake, since describe ran before the
probes). A check that holds a resource it must
release cleans up on TERM. The first snapshot and describe are cut at once; `adapter repos` (bounded at
600 seconds) is the one step a stop can wait on longer than the nightly unit allows (see "Running it
nightly").

Try a check by hand without the timer:

```bash
.agent/scripts/background_checks.sh run --dry-run             # what would run
.agent/scripts/background_checks.sh run --root _workspace --check <name>
jq . <background_results>/_workspace/results.json
```

## Running it nightly

`.agent/scripts/background_checks_timer.sh` writes a systemd user service and timer that run the main
checkout's `background_checks.sh run` once a night. The units are
`agent-workspace-background-checks.service` and `.timer`, one pair per machine (the main checkout's
runner covers the workspace and every registered project), in `~/.config/systemd/user/`
(`$XDG_CONFIG_HOME/systemd/user` when that is set): machine-local, never tracked. The script's header
has every option and line.

```bash
.agent/scripts/background_checks_timer.sh install --dry-run   # print the units, write nothing
.agent/scripts/background_checks_timer.sh install             # write the units and reload; not enabled
.agent/scripts/background_checks_timer.sh install --enable    # switch the nightly run on
.agent/scripts/background_checks_timer.sh status              # what is installed, and whether it is current
.agent/scripts/background_checks_timer.sh remove              # disable, delete the units, reload
journalctl --user -u agent-workspace-background-checks.service   # the runs' output
```

- `install` refuses when `background_results` is not set or the main checkout's runner is not an
  executable file, since every night's run would fail. It neither enables nor starts the timer: the job
  stays off until `install --enable`. It reloads the user manager on every run, so a reload that failed
  or was skipped (no `systemctl`) is made by running `install` again. Nothing here ever starts the
  service itself; to run once now, run `background_checks.sh run` by hand (the lock keeps it apart from
  a nightly run).
- `remove` refuses, keeping the files, when `systemctl --user` does not answer: deleting them would
  leave a loaded timer firing that `status` could not see.
- `--unit-dir <dir>` writes, compares or deletes the files in another directory, which the user manager
  does not read, and makes no `systemctl` call at all, so trying the script in a scratch directory
  never reloads, enables or disables the real timer.
- The timer fires at 02:30 plus up to 10 minutes; `install --time HH:MM` changes it, and a later
  `install` keeps the installed time. `Persistent=true` runs a missed night when the machine is next on.
- A user service does not get the login shell's `PATH`, so the service records the installer's, cleaned:
  only absolute directories that exist, none under `/tmp` or `$TMPDIR` (an agent session's scratch
  directories), none with a blank, `%`, `$` or a quote (a glob is never expanded), no duplicates. A
  later `install` keeps the recorded one, cleaned the same way, and `status` shows it and never calls it out of date. To record the current shell's
  `PATH` (after installing a tool somewhere new), run `install --force`, or `remove` and `install`.
- The service has no `After=` on the model server: that server is a system unit, and a user unit cannot
  order after one. When the model server is down, or not yet up after a boot catch-up run, that night's
  model checks are `skipped` with the reason, which the sit-rep shows; the next night runs them.
- The timer fires only while the user manager runs: while you are logged in, or always if lingering is
  on for your user. `status` shows the lingering setting; the script never changes it. Switching it on
  (`loginctl enable-linger`) is the owner's choice for the machine.
- `TimeoutStartSec` is `background_run_limit` plus 600 seconds, so the runner ends by its own deadline
  first. After changing `background_run_limit`, run `install` again; `status` says when the two differ.
- Stopping: systemd sends TERM to the runner alone (`KillMode=mixed`), which records the running check,
  writes the root's file and exits. That takes at most about 150 seconds, inside `TimeoutStopSec=240`
  (see the interrupt paragraph above). A stop while the runner waits on `adapter repos` (bounded at 600
  seconds) can outlast it: systemd's KILL then ends the runner, the previous `results.json` stays (the
  file is only renamed into place whole), and the next run clears the leftover work directory.
- `status` reads only: each unit present or not and whether it matches what `install` would write
  (naming the first line that differs), the recorded `PATH`, the time limits against the settings, the
  `ExecStart` against this main checkout's runner, the lingering setting, and the timer's enabled,
  active and next-run state from `systemctl --user`, or "could not be asked" when that does not answer
  (never "disabled").

## The done-and-never-closed check

`.agent/background_checks/done_not_closed` (issue #644 part (b)) looks for work that was done and
never closed. For each open issue and roadmap note of a root, a local model with read-only tools reads
the root's repos at their default branches and answers done, partly done or not done. Only "done" and
"partly done" become findings, and only with a citation the code has checked: a change made since the
item was written that the model was shown while judging it (the rule is under "Citations" below). `describe` says `needs: model card`, `timeout: 3000` and
`mark_wrong: yes`. Switch it on with `background_checks=done_not_closed`; `background_max_items`
(default 60) caps the items the model judges per night.

It is a bash shim and a Python library (`done_not_closed_lib/`, standard library only, run as
`python3 -I -B`, so no bytecode is written into the workspace repo). The shim prepares a work
directory with the tracked helpers, so each rule stays in one place: the default branch of each repo
(`_resolve_default_branch.sh`; a repo whose default branch does not resolve is not searched, never
read at HEAD), its GitHub slug (`extract_gh_slug`), the roadmap's rows at the default branch
(`sitrep_root.sh`'s `roadmap_default`, `_roadmap_issue_rows.sh`) and the stale rows and part-merged
issues (`sitrep_carried.sh`). The roadmap itself is read through the library's wrapper
(`readonly_exec.py read-file`, a regular file only), with the same environment and forced config as
the model's tools, so that read cannot fetch either. The roadmap repo's default branch is resolved
once, by the shim (`readonly_exec.py resolve`): the roadmap read, the stale rows and the library's
reads of that repo (blame and evidence) all use that sha, so a branch that moves during the run
changes none of them.

What it reads:

- Open issues through `gh issue list`, only from repos the signed-in account can push to (`gh repo
  view` answers ADMIN, MAINTAIN or WRITE), so a third-party repo of a manifest does not fill the
  night; a failed permission lookup leaves that repo out for the night (`slug_unchecked`). Each
  lookup (30 seconds at most) and the stale-row and part-merged helper are cut to the time left before
  `BG_DEADLINE` less 60 seconds kept for the rest of the run (the helper is also given its own deadline,
  `SITREP_CARRIED_DEADLINE`, under that time, so it stops itself first); one with no time left, or
  stopped or cut for lack of it, is not started or not used,
  and is counted (`slug_no_time`, `carried_no_time`), its repo left out or its hints unknown. A list as
  long as its limit (1000) is not complete: nothing in that repo is taken as closed. Each list may take
  180 seconds, less when `BG_DEADLINE` (less the time to write the files) is nearer; the roadmap's
  blame and the newest-change lookups are bounded the same way. Comments are shown to the model but
  are not part of an item's fingerprint.
- Roadmap status-table rows with no issue and a status that is not finished (the sit-rep's finished
  test), and bullets under a `To Consider` or `Unphased` heading. A row that names an issue is never an
  item: its issue is read when it is open and one of the root's, a closed one is a stale row the
  sit-rep shows, and another repository's issue is not the root's to judge. A roadmap item's id comes
  from its title (a `~` in it doubled, a repeated title numbered `~2`, `~3` in file order, an untitled
  row `~line <n>`), so no two share one. Editing a note's body keeps its id and has it judged again;
  editing its title makes a new item, and the old one counts as gone (closed, in the measure).
- An issue with merged "Part of" pull requests is judged like any other, with what the latest of them
  says is left given to the model as a hint.
- Evidence comes from git alone, from every repo of the root: a merged pull request's text is its
  merge or squash commit's message on the default branch.

The root's own repository: a `ros2_colcon` project's `repos` answer lists its package repos only. When
the root is the top of its own repository and the repo list does not hold it, the check adds it as
`_root`. `_root` is outside the runner's backstop, which compares the repos of `BG_REPOS` only (the
contract gives a check no way to add a repo to that list), so the check's wrapper is its only guard. A
manifest repository that is not the root stays a known gap.

The wrapper. Anyone can file an issue, so an item's text is untrusted; it steers the model, and every
pattern, ref and path the model gives reaches git on this machine. The model's tools never write,
reach the network, run a command or read outside the root's repos. Every process a tool call can
cause is started by `readonly_exec.run`: only `git -C <a repo of the root>` with `grep log show
rev-parse cat-file rev-list blame`, never a shell and never `gh`. A model value goes only after `-e`,
`--grep=`, `--end-of-options` or `--`, never starts with `-` (an abbreviation git would expand to a
refused option is refused too), and a path is
checked as text (relative, no `..`); files are read from git trees, which print a symlink's target and
never follow it. A ref is resolved once to a sha that must be reachable from the default branch (no
stash, reflog entry or other branch). Git runs as `git --no-pager` with no global or system config, no
replace objects, literal pathspecs, no lazy fetch (`GIT_NO_LAZY_FETCH=1`), no protocol allowed
(`GIT_ALLOW_PROTOCOL=none`, which a repo's `protocol.<name>.allow` cannot override and which holds
alone on git before 2.44, where `GIT_NO_LAZY_FETCH` does not exist), `--no-ext-diff
--no-textconv --no-show-signature --no-color`, and `core.fsmonitor=false`, `diff.external=`,
`core.pager=cat`, `log.showSignature=false`, `diff.submodule=short`, `submodule.recurse=false`,
`protocol.allow=never` and `core.quotePath=false` set through `GIT_CONFIG_COUNT`, which wins over the
repo's own config. A search reads `git grep -z`, so every path in it is literal and a work plan with
an unusual name is still left out. A repo's own config is untrusted too: git has no switch that
ignores it, so the module's header lists each key that could make an allowed command start a program,
write a file or reach the network, or change what a result looks like, and how each is neutralised.
A merge commit's text and diff are against its first parent (`--diff-merges=first-parent`), so a
merged pull request shows what it brought. The guarantees are tested on git 2.53 and written for 2.43
(Ubuntu 24.04) and later; the header says what changes on 2.43 and that none holds below 2.31.
Each call is capped at 60 seconds (less when the item has less) and 200 KB; a result cut at 200 KB
reaches the model as a partial answer that says so. The module's header lists how each command is
built. The model's answer is untrusted too: it is parsed against a schema, each citation is checked
in code, control characters and line breaks in its summary and notes are made spaces before they are
written, and a shape nobody foresaw in its output or the server's makes that item an item error (its
reason kept in the state) while the run goes on.

Citations. A finding's citation counts only when both hold:

- this item's own tool results showed it to the model: a commit that a search listed or whose text or
  diff it read, or a file that a search matched, a read returned at least one whole line of, or a
  change's stat or diff named in a file header (a diff's added line that looks like a header names
  nothing), in the part of the result the model was given (a cut result shows less), never another
  item's results;
- it is a change made since the item was written: a commit is named by its id (hex, 7 or more digits;
  `HEAD` or a branch name never verifies), is reachable from the default branch, and was committed
  after the item was written; a file exists at the default branch, is not under `.agent/work-plans/`
  (records the review loop writes itself), and was last changed on the default branch after the item
  was written.

With no date for the item nothing verifies. At most five citations are checked, within 30 seconds.
This proves that the model saw the cited change and that the change is newer than the item. It does
not prove that the change did what the item asks: that is the model's judgement, which the owner checks
and can mark wrong.

A repo git refuses (one another user owns: the check reads no global config, so a `safe.directory`
entry there is not seen, and the isolation is kept) or whose default branch does not resolve is not
searched: `counts.json` counts it in `repos_not_searched`, stderr names it with the reason, and when no
repo is left the skip reason is `no repo searchable (<repo>: <why>; ...)`.

A repo that is a partial clone (some objects never downloaded) is read without fetching, so a file
whose content is not on the machine cannot be read or searched. A search there that could not read
every file says "may be short" (on git before 2.44 such a search fails instead, and says so), a read or diff that fails names the partial clone, the prompt marks
the repo, and `counts.json` holds `partial_repos` and `short_answers`, so a short answer is not read
as "not there".

Time: each item has a 180-second wall for its tool rounds, tested before every request and every tool
call, and each git call is capped at the item's remaining time. The worst an item can take is 590
seconds (`judge.py` adds it up), so the check starts no item with less than 620 seconds left before
`BG_DEADLINE`, then writes its files and exits 0: the night's findings are kept. Items not reached go
first the next night.

State (`BG_STATE`): `items.json`, replaced after every judged item, and `marked_wrong.log`. An item is
judged again when it is new, its title or body changed, the check's version changed, or a repo's default
branch moved since it was judged, whatever its last answer: a not done or partly done item may have
shipped since, and a done one may have been reverted. A done or partly done is held while a repo it was
judged against is listed that night but cannot be read, so it does not drop out and come back; a repo
no longer listed (removed or renamed) holds nothing. A
finding already shown keeps its first date, and a mark wrong on the same text keeps hiding it (an item
so marked is not judged again for a move: only an edit or a new check version judges it again). `mark-wrong <id>` takes a finding
in the published result file and appends one line (safe while a run is going) naming the text it was
made on: the finding's `fingerprint`, read from the result file, never from the state, which a run
in progress may already have re-judged. A finding not in the result file, or published with no
`fingerprint`, is refused; so is a mark given the fingerprint the owner read
(`mark-wrong <id> <fingerprint>`) when the result file has since published the item on other text. The finding stays hidden until the item closes or its title or body
changes. A mark made while the run re-judges the edited item counts in the measure but does not hide
the new verdict, which the owner has not seen. The run keeps the byte offset it has read in the log, with a hash
of the bytes before it: a log truncated or replaced is read again from the start, skipping lines older
than the last one applied. The measure counts findings shown, marked wrong and closed
afterwards; `counts.json` says what each item came to (judged, reused, malformed, uncited,
item_errors, context_full, not_judged_time and the rest). An item is `context_full` when its prompt
is larger than the model's context holds, by a bound the check computes before sending (about three
characters a token) or by the server's own count.

## The nightly test-suite check

`.agent/background_checks/test_suite` (issues #693, #700, #694) runs a root's own tests on this
machine against a branch's tip, cloned from the repository's public address, so a failure on main
shows in the sit-rep the next morning without waiting on GitHub CI (which is left as it is).
`describe` says no `needs`, the root's timeout (the workspace's 720; a project's `test_suite_timeout`,
default 3600) and `grace: <g + 20>`, g being the command's time after TERM (10, or a project's
`test_suite_grace`). Switch it on with `background_checks=... test_suite`. The workspace's command is
its own suite runner (below); a project's is the one its settings name (A project's command, below). A
root with no test command is `skipped: no test command for this root`.

What it runs: `.agent/scripts/tests/run_script_tests.sh -j 4`, an explicit job count (the runner's
own default follows the CPU count), from the top of a fresh clone of the workspace repository at the
remote's default branch (its `HEAD`, as the clone's `refs/remotes/origin/HEAD` records it). Every night
runs the tests, an unchanged commit included (about 6 minutes; it also catches a failure that comes
from this machine changing rather than from main).

The address. The repo of the root's list that is the root's own directory gives it: its
first `remote.origin.url` in the repo's own config (read-only `git config --local --no-includes
--get-all`, the first value since git fetches from the first; no global, system, include or
`GIT_CONFIG_*` value, and without the user's `insteadOf` rewriting) through `extract_gh_slug` (`_issue_helpers.sh`, the grammar `done_not_closed` and the
sit-rep use) becomes `https://github.com/<owner>/<repo>.git`, whatever the origin's scheme or
credentials. An origin that gives no slug is `skipped: no public https address known for <repo>
(origin is not a github.com URL)`: no origin, another host, an ssh host alias, a plain local path or
`file://` URL. `extract_gh_slug` also takes a local path of the form
`.../fake_remotes/github.com/<owner>/<repo>` (the test fixtures' stand-in for GitHub), which therefore
gives an address. No URL is built from a directory name and no `gh` call is made. `extract_gh_slug`
takes off only a lowercase `.git` suffix (a rule shared with `done_not_closed` and the sit-rep), so an
origin written `.../r.GIT` gives `https://github.com/<owner>/r.GIT.git`, which fails as `could not
clone` like a private repository; write the origin with `.git` or none.

The clone. `git clone --quiet --no-checkout --template= -- <url>` into `$BG_STATE/work`, full, not
blobless (0.9 seconds and 19 MB of objects measured on 2026-12-04; a blobless clone would fetch blobs
over the network mid-suite, a new way to fail, and a full one leaves no question of which suite reads
history). It is anonymous by construction: it runs in the same clean environment as the command
(below: `env -i`, the work home as `HOME`), so no `~/.netrc`, askpass program (`GIT_ASKPASS`,
`SSH_ASKPASS`, `core.askPass` through `GIT_CONFIG_PARAMETERS`), credential helper, proxy setting or
user git config reaches it, with `GIT_TERMINAL_PROMPT=0` and `core.hooksPath=/dev/null`. The same
`env -i` drops `https_proxy`, `http_proxy`, `no_proxy` and CA-bundle variables (`GIT_SSL_CAINFO`,
`SSL_CERT_FILE`): a machine that reaches GitHub only through a proxy, or trusts it only through its
own CA bundle, fails every night with `could not clone`; the system's default CA store is still used. No template
is used, so no template hook lands in the copy for a suite's own git to run. The clone is bounded at
300 seconds (less when `BG_DEADLINE` less 60 seconds is nearer) and carries the run's mark (below). The
commit tested is the clone's `refs/remotes/origin/HEAD`, so one sha keys the log, the finding and the
state. The copy is checked out detached at it, its `origin` set to the public URL (never the main
checkout's path or a test source) and its push URL to `no-push://disabled`, read back, so nothing a
suite does can push and no token is there for a suite to read.

Two ways it fails, both `failed: exit 1` with the reason and no test run, never a "tests failed"
finding, and `$BG_STATE/failing` left as it was (a known failure keeps its first date). The sit-rep
shows no finding of a failed check, so when a failure is known every `exit 1` of the check (these two,
a copy that could not be made, and a run cut at the deadline) names it, ending `; <branch> was failing
at <short sha> since <first_seen>, last tested <date>`, and a failing main stays in view on such a
night. The sit-rep shows a reason's first 300 characters, so the rest of the line is cut to leave
room for the runner's `exit 1: ` and the whole notice:

- `could not clone <url>: <git's line>` (its first `fatal:` or `error:` line, so a `warning:` before
  it does not hide the cause; else its first line), or `could not clone <url>: timed out after <n>s`.
  A private or removed repository lands here at once (`fatal: could not read Username for
  'https://github.com': terminal prompts disabled`): switch the check off for that root. No privacy
  probe is made, since it would bring a token back.
- `the clone of <url> has no default branch`: the remote's `HEAD` names no branch; for a project with
  `test_suite_branch`, `the clone of <url> has no branch <b>`.

Any later step that fails (the checkout, the origin, the push URL) is `the copy of <repo> at <sha>
could not be made: <why>`, a checkout past its bound `... the checkout timed out after <n>s`. The
checkout, like the clone, runs as a bounded child that carries the
run's mark, so a stop reaches it at once; a stop anywhere before the tests (a signal to the check's
whole group ending a git read included) ends the check by that signal, never as a missing default
branch, and no test runs. The copy and the work home are removed before the check exits, and a leftover from a
killed run is removed at the start of the next, whichever way that run goes. A copy a suite left
read-only is emptied by making its directories writable, outside in (`find -exec ... ';'`, so a nested
directory that cannot be searched is opened before find descends), never its files. Nothing is read
from or written to the main checkout beyond its origin URL.

Isolation. The command runs with `env -i` and only: `PATH`, `LANG=C.UTF-8`, `HOME`, `TMPDIR`,
`XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_STATE_HOME` and `GIT_CONFIG_GLOBAL` inside
`$BG_STATE/work-home`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_TERMINAL_PROMPT=0`, and a git identity
(`Nightly tests`) in that config, and `GIT_SSH_COMMAND='ssh -o BatchMode=yes'`. No `GH_TOKEN`,
`GITHUB_TOKEN`, `SSH_AUTH_SOCK` or askpass reaches it (nor the clone), and a suite cannot find the real
`~/.claude/agent-workspace-root`, `~/.config/gh` or the main checkout through the home directory. The
isolation is by environment only: a suite that names an absolute path still reaches it, and ssh still
reads the real `~/.ssh` (it looks up the home directory itself). `LANG=C.UTF-8` is there because the measurement showed one suite
needing it: without a UTF-8 locale `test_sitrep_background.sh` fails its cut-at-a-word case, which
counts characters. The workspace's command also gets `REPOS_MANIFEST_TEST_PYTHON`, the main
checkout's `.venv/bin/python3` (issue 675): the manifest tool is no longer in the repository, the
copy has no venv, and `test_ros2_colcon.sh`, `test_register_project.sh` and
`test_register_session_root.sh` run the tool `make setup` installed there with that Python. When it
cannot import the tool (no `make setup` since the tool moved out, or a venv made from a Python that
is gone) those suites fail, naming the variable and `make install-repos-manifest`, rather than skip.

Time and leftovers. The command runs under `timeout --foreground -k <g> <t>`, `t` ending g + 50
seconds before `BG_DEADLINE` (60 for the workspace: the command's KILL g after its cut, the reap's 5
seconds and the copy's removal), so the check ends a run that is too long
itself, as `failed: exit 1` with "did not finish in the <t>s left", rather than the runner's cut. A
TERM, INT or HUP to the check is passed on to the clone or the command (`run_script_tests.sh` then
stops its suites' process groups), also one that came before either started (no test then starts).
The check waits at most g seconds for either, then KILLs it, so its whole stop (that wait, the
reap's 5 seconds and the removal) ends inside the g + 20 seconds its describe asks of the runner. Every process the clone, the checkout or the command starts carries
a mark in its environment (`TEST_SUITE_RUN_MARK`); after they exit, any process still carrying it, one
in a group or session of its own included, gets TERM, then KILL, before the copy is removed. A
process that clears its whole environment (`env -i`) loses the mark: such a leftover is the suite's
own to stop. From the clone on, the mark is also kept in `$BG_STATE/run.mark`: a check killed
outright (KILL, so no trap runs) leaves it, and the next run reaps what still carries it before it
removes the old copy.

Measured (2026-12-04, this machine, 20 CPUs, the 70 suites of main at d4531b21, a fresh clone, a
sandbox home, `-j 4`): 340 seconds by hand without a locale (one suite failed, above), and 358
seconds through the check itself (`LANG=C.UTF-8`; all 70 passed; its copy was at e0d7ff4b, main plus
this issue's plan files). That copy was made from the main checkout; since #700 it is a clone of the
public repository, about 40 MB with the working tree (19 MB of objects), on the result store's disk
for the length of the run. `run_script_tests.sh` puts each suite's temporary directory under
`/tmp/run-script-tests.*` whatever `TMPDIR` says (its leak guard), up to about 130 MB at a time,
and removes it; the work home stays near empty. No suite needed a git identity or a worktree layout
from outside. The timeout, 720 seconds, is about twice the measured run.

Order and the run limit. Checks run in the order the setting names them, each root in turn, all
inside `background_run_limit` (7200 seconds by default). With
`background_checks=done_not_closed test_suite`, `done_not_closed` takes at most 3000 seconds and
`test_suite` at most 720, about 3800 with the snapshots, which leaves some 3400 seconds of
the default limit for projects' checks. In the other order `test_suite` goes first and
`done_not_closed` still has its whole 3000 seconds; either order fits.

Findings and state (the workspace's; a project's differ as below). A failing run is one finding: `id`
the full commit sha, `verdict` `tests failed`,
title `Nightly tests on <branch> failed at <short sha>`, summary the failing suites, each with its
first line that says FAIL (else its first line), from the runner's `===== FAILED: <suite> =====`
banners (a failing command with no banner: its exit code and last lines), evidence the repo, the
sha and where that run's log is kept (`$BG_STATE/failing.log`, which a later cut or stopped run does
not overwrite; `$BG_STATE/last_tests.log` is every run's, and `$BG_OUT/tests.log` goes with the run's
work directory). The summary names at most ten suites and counts the rest (`(+N more)`); a suite whose
output ends without its end banner still counts. `$BG_STATE/failing` holds `<sha> <first_seen> <last
tested> <branch>`: the same sha failing again keeps its first date, a new failing sha starts today. A pass
writes no finding and removes `failing` and `failing.log`. (`last_pass` and `failing.json`, written
before #700, are no longer read; one left in a state directory is harmless.) A run cut at the
deadline, stopped by a signal, or whose clone or copy failed exits non-zero, so the runner records it failed with the reason; it is never a
"tests failed" finding. `counts.json`: `suites`, `failed`, `seconds`. The
sit-rep shows the finding with "no mark-wrong offer: no fingerprint": the check takes no `mark-wrong`,
since a failure clears when a later commit passes.

### A project's command

A project names its own nightly command in its settings (`.agent/projects.d/<name>`, set with
`project_setting.sh set`); the project's script owns everything specific to it (its toolchain,
containers, the repos it pulls in), and the workspace names no project. With the examples of an
`owner/example` repository and a script `tools/nightly.sh`:

| Setting | Value | Unset |
|---|---|---|
| `test_suite_command` | a command line, split on blanks, run without a shell from the copy's top; the first word a relative path inside the copy (no `..`, not absolute; `tools/nightly.sh all`) | the project is skipped |
| `test_suite_repo` | `owner/repo` on github.com, cloned anonymously from `https://github.com/<owner>/<repo>.git` (`owner/example`) | the root's own repo (the address rules above) |
| `test_suite_branch` | a branch name (`git check-ref-format --branch`) | the remote's `HEAD` |
| `test_suite_timeout` | seconds, 1 to 86400: the check's timeout for this root; set it well above 2g + 50 (the check keeps g + 50 back and the command's deadline is g before its cut), or every run is skipped | 3600 |
| `test_suite_grace` | seconds, 1 to 70, the command gets after TERM before KILL | 10 |

The runner needs the project's repo list (the adapter's `repos`) for any of its checks, this one
included: when `repos` fails or lists nothing, test_suite is skipped `no repo list (<message>)` like
every other check of the root, even with `test_suite_repo` set. The backstop watches the repos of
that list, and without it a run could change a member repo unseen.

The run. From the copy's top, at the branch's tip, detached: `<test_suite_command> --out <dir>
--deadline <epoch> --jobs 4`. `<dir>` is `$BG_OUT/run`, new and empty, outside the copy. `<epoch>` is
the command's cut less g, so the script stops itself first, then `timeout`'s TERM, then KILL g later,
all done 50 seconds before the runner's cut. With no more than 2g + 50 seconds left (the runner starts a
check with 60), the run is `skipped: run time limit reached (...)`, before the clone, never failed; one
whose clone took the time left is skipped the same way. No cache argument is passed: the script keeps its own
cache outside the work home, which is removed every run. The first word must be an executable file
inside the copy (a link out of it, or a missing file, fails the check, `the test command <path> is not
an executable file inside <repo> at <sha>`).

The environment. The clean one above, plus one variable from the runner's environment when it is set:
`XDG_RUNTIME_DIR` (a container tool needs it; the script derives the session bus from it, and exits 4
when it cannot use it). Nothing else, and the list is in code, not a setting. That directory holds the
user's session sockets (agents, keyring, session bus): a project's command runs with the trust of its
script run by hand. The same user could reach them by path anyway, so the environment is not a
security boundary; it keeps a suite from finding them by accident.

Exit codes. The check reads only the one code; a script whose distros end differently returns the
first of 124, 4, 2, 1, 3, 0 that applies.

- `0` pass: no finding; a known failure is cleared.
- `1` tests failed, `3` flaky only: a `tests failed` finding (3 says "Flaky only." in its summary).
- `2` the branch is at fault (its manifest does not resolve, a pin names a ref missing from a reachable
  remote, a dependency the branch declares does not resolve, the build fails): a `setup or build
  failed` finding, keyed like a test failure, so the same key keeps its first date.
- `4` the run failed for a reason outside the branch (its lock held, the container tool or image store
  broken, `XDG_RUNTIME_DIR` missing or unusable, the cache unwritable or the disk full, the network
  down, a mirror's error in an image build): `failed`, the reason summary.json's top-level `reason`
  (its first line) or else the log's last line, no finding, `failing` left as it was.
- `124` the script's own deadline: `failed: ... stopped at its deadline (<n>s)`, no finding. `timeout`'s
  own cut also exits 124 (or 137): the check tells them apart by the time the command took, and a cut
  is "did not finish in the <t>s left".
- `143` after the check's TERM: stopped, as for the workspace; without one, `the test command exited
  143`. Any other code: `the test command exited <n>`, no finding.

Every failed reason ends with the known failure (above) and lists each distro's result from
summary.json (`distros: <name> <result>, ...`, those that did not pass first, whole entries within 160 characters, or the room the known failure leaves, and the rest counted as `(+<n> more)`, and before an exit 4's
free-form cause, so the cut to the sit-rep's width takes the cause, not a failing distro), so a deadline
or an environment failure on one distro never hides another distro's test failure.

summary.json. `<dir>/summary.json`, of which the check reads only: `schema` (1); an optional top-level
`reason` (a string, set on exit 4); `distros[]`, each with `name`, `result` (`pass`, `fail`, `flaky`,
`error`, `deadline` or `skipped`), optional `failed[]` (test or package names), `repos[]` (`name`,
`commit`) and optional `tiers[]` (`name`, `gating` true or false, `result`). A non-gating tier never
changes the exit code; it is listed in the summary only. Anything else is ignored. A file that is
missing, not a regular file, over 1 MiB, not one JSON object, of another schema or without a distros
list is not used: the finding is then made from the exit code and says why.

Findings and state. The title is `Nightly tests on <branch> failed at <short sha>` (exit 2: `Nightly
tests on <branch>: setup or build failed at <short sha>`); the summary gives each distro's result, its
first five failed names (and how many more) and the non-gating tiers that failed. The `id`, and the
key in `failing`, is the commit's sha, or `<sha>-<12 hex>` when summary.json lists repos: the first 12
hex digits of the sha256 of the sorted lines, each the JSON array `[distro, repo, commit]` (so names
with spaces or newlines cannot collide), so a member repo's new commit
is a new failure with a new first date. `counts.json`: `distros`, `distros_failed` (those not `pass` or
`skipped`), `failed` (the failed names) and `seconds`, kept in the file and not printed.
`$BG_STATE/last_summary.json` is every run's summary.json (a stopped run's is not read), and `failing.summary.json` the failing
run's, beside `failing.log`; the finding's evidence names both. A pass shows `ran` and nothing more.

The stop. TERM goes to the command (the check's, or the runner's to the check's group), then KILL
after g. The script removes what it started (its containers) inside g and sweeps a killed run's
leftovers at its next start: the check's mark reaper cannot reach a process that does not carry the
mark, as a container's processes do not. On a stop the check waits g, KILLs, reaps for at most 5 seconds and removes the
copy inside the g + 20 seconds it asks of the runner, which leaves the removal about 15 seconds (g is
at most 70 and the runner allows at most 90). So the command builds and keeps its caches outside the
copy (in `--out` or its own cache): the copy is the clone alone. A copy that takes longer to remove is
cut by the runner's KILL, and the next run removes the leftover before it clones.

Test hooks: `BG_TEST_SUITE_CMD` replaces the test command (split on blanks, no shell), and
`BG_TEST_SUITE_URL` replaces only where the clone comes from (the copy's `origin` is still set to the
public URL; the suite passes `file://<upstream>`, so the clone goes through a transport as https
would). They are test-only: the runner unsets both at its start, so a stray export never reaches the
check, and the nightly timer never sets them; only the check's own suite,
`.agent/scripts/tests/test_test_suite_check.sh`, does.

## The result file

`<background_results>/<root>/results.json`, replaced whole after the root's last check:

```json
{"schema": 1, "root": "_workspace", "started": "2026-12-02T02:30:04-05:00", "finished": "...",
 "checks": {"<name>": {"status": "ran|skipped|failed", "reason": "...", "started": "...",
   "seconds": 12, "findings": [], "counts": {}, "measure": {}, "card": "5%"}}}
```

`measure` is there when the check wrote one; `card` when the card was probed (the reading, or why the
probe failed, in which case a model check was skipped and a card-only check ran with the card taken
as not busy), or `card probe off (background_card_command=none)` when the probe is switched off. A run killed partway through a root leaves
that root's previous file; its old date is the sign. A check removed from a root's settings drops out
of the file at the next run. A root with no check left switched on (`none`, the key removed, or the
project unregistered) loses its file at the next whole run, one without `--root` or `--check`, so a
reader never shows findings from checks that no longer run; its state directory is kept. A project
whose settings file is invalid keeps its file. Only a real directory directly under the store is
treated so: a symlink there is never followed.

How the sit-rep reads and shows the file is in the next section.

## How the sit-rep reads the results

The sit-rep (`/sitrep`, step 6) reads its own root's file through `.agent/scripts/sitrep_background.sh
--root <dir>`, which only reads: it runs no check, fetches nothing and writes nothing. The script's header
has every output line; in short:

- Nothing is shown for a root with no check switched on, or for a parent root (the runner never runs
  one), even when an old file is still there. A root with checks on and no file says "No nightly run
  recorded for this root". A file, store or settings file that cannot be read says so, and no finding
  is shown: an unreadable file is never read as "no findings". So does a store or root folder that
  cannot be searched (only a missing path is "no run"), a settings file that cannot be read (never read
  as "nothing switched on"), a file whose `root` is not this root, a symlink in the store (the runner
  never writes one), and a switched-on check's entry that is not an object, has a status other than
  ran, skipped or failed, or whose findings are not a list.
- Only the checks switched on now are read. A check in the file but no longer switched on is ignored,
  as the runner would drop it at the next run. A check switched on after the last run is "switched on,
  not run yet".
- A failed or skipped check is a line with its reason, never "nothing found". Its findings are not
  shown: a check that did not run tonight records none, and earlier nights' findings come back only when
  it runs again.
- The run is stale when the file's newest run ended more than 48 hours ago (`STALE_SECONDS`), so one
  missed night shows in the next morning's sit-rep; each check is also aged from its own start, since a
  `--check` run of another check refreshes the file: a check whose own run is more than 48 hours old is
  a line of its own, and its findings are never marked new. A stale file's findings are still shown,
  with their date.
- Each finding is shown with its title, verdict, summary, the first two pieces of evidence, the run date
  and the date first seen. A finding is new when it was first seen on or after the day its check's run
  started (a run that crosses midnight included), else it is marked as shown since that date. New
  findings come first and are never cut, so the first night on a root with many items lists every
  finding; older ones fill the list up to 20 (`MAX_FINDINGS`) and the rest is a count. The text comes
  from a model steered by issue text anyone can write: the script makes tabs and line breaks blanks,
  drops other control characters and invisible format and bidi characters (zero-width, embeddings,
  isolates, the byte-order mark), passes a finding's `url` only when it is one `https://` address, cuts each field at a word (300 characters, the summary 600), and the
  sit-rep quotes it and never follows it.
- The three counts of `done_not_closed`'s measure are one line per check: findings shown so far, marked
  wrong by the owner, and closed afterwards. Together they are the first measure of whether a check
  helps: many marked wrong says the check is noisy, many closed afterwards says it finds real work. A
  measure of another shape is "could not be read". The full `counts` (what each item came to) are not
  shown; they are in the file for whoever opens it.
- To mark a finding wrong, the sit-rep prints a ready command after it, never runs it:
  `<main checkout>/.agent/scripts/background_checks.sh mark-wrong <root> <check> <id> <fingerprint>`,
  each argument quoted for the shell from the file's exact `id` and `fingerprint`, and shown as a code
  span whose fence is longer than any run of backticks in it, since a roadmap id can hold backticks. A
  finding whose id is empty or holds a control or invisible character, or whose fingerprint is missing
  or not 64 hex digits, gets no command and a note saying why (`done_not_closed` refuses a mark without
  the fingerprint the owner read).
- On the next step of a Direction path, the sit-rep (step 5) also notes a finding on an issue the line
  names (`--finding <owner/repo#N>`): "nightly check, <date>: <verdict>: <summary>". The step stays not
  yet: whether the finding is right is the owner's call.
