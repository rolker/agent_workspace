# Background checks

How to write a background check (issue #644). The runner is
`.agent/scripts/background_checks.sh`; how it fits the rest of the workspace is in
[`docs/design.md#background-checks`](../../docs/design.md#background-checks). The runner's header
holds its options, exit codes and the time-limit details.

A background check is one executable file. The runner runs every check switched on for each root,
unattended (nightly, once the timer of part (d) is installed), and writes the results for the sit-rep
to read. Adding a check is adding one file to `.agent/background_checks/`, and naming it in a root's
settings.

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
runs it with no backstop around it (in a real run the backstop's first snapshot comes before it).

| Key | Value |
|---|---|
| `needs` | blank-separated words from `model`, `card`. A check that needs the model also needs the card. |
| `timeout` | seconds, default 3600. The runner may cut it shorter to keep within the whole run's limit. |
| `summary` | one line saying what the check looks for |
| `mark_wrong` | `yes` when the check takes `mark-wrong <id>` |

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
| `BG_DEADLINE` | the epoch second at which the runner will cut the check: its effective limit, the smaller of its declared `timeout` and the time the run has left (less the grace and the backstop's share). A check that wants to keep its findings stops starting work before it and exits 0 with what it has; a check cut by the runner is `failed` and its findings are dropped. |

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
  written `YYYY-MM-DD`: `2026-02-31`, `2026-2-3` and `yesterday` fail).
- `measure.json` (optional): `{shown, marked_wrong, closed_after}`, running totals of how the check is
  doing.
- `counts.json` (optional): any other numbers, as an object of numbers.

A file that does not parse, a finding whose fields break these rules, or a `measure.json` or
`counts.json` holding anything but one object of numbers, fails the check, the file or field named in
the reason.

`<check> mark-wrong <id>` (optional, when `describe` says `mark_wrong: yes`) records that the owner
judged a finding wrong. It gets the same environment as `run`, without `BG_OUT`, runs under the
check's `timeout`, and is called through `background_checks.sh mark-wrong <root> <check> <id>`. It may
run while a nightly run is in progress, so a check that takes it keeps its state writes safe against a
concurrent run.

## Skip reasons

The runner decides some before the check starts, in this order: `run time limit reached` (less than 60
seconds of the run would be left for it, after the time kept back for the backstop's second snapshot
and the kill grace; also when describe or a probe had no time left to start), `no model set`, `model <name> not installed` (the model
server's `/api/tags` does not list it), `model server not answering at <url>`, `card busy (<n>%)`. A
check whose root has no repo list gets `no repo list (<message>)`, with `adapter repos cut at the run
time limit (<n>s)` as the message when the adapter was still listing at the deadline. The check
itself says the rest, such as `no items` (the root has no issues and no roadmap rows) and
`no issue list` (no issue reader fits the root).

## Read-only

A check reads; it never writes to a repo or a forge. It does not commit, check out, fetch, push, stage
or edit a file in a repo, and does not close, edit or comment on an issue or pull request. Part (b)
enforces this inside the check, through one process wrapper that allows only read commands.

The runner adds a backstop that does not rely on the check: before the check's `describe` and after
its `run` (or after a skip decided once `describe` ran) it records, for each repo (told apart by its
path), `HEAD`, the index, `git status --porcelain` (untracked files in normal mode, whatever the repo's
setting), the content of modified tracked files (`git diff`) and the checked-out branch's ref. A difference, a repo removed or its `.git` broken included, is recorded
`failed: changed during check <repo>` (with the path when two repos share the name). It names no
cause: another process working in the repo at the same time can produce it too. Other refs (a new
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
signal came keeps its own result, checked by the backstop as usual. A check that holds a resource it
must release cleans up on TERM.

Try a check by hand without the timer:

```bash
.agent/scripts/background_checks.sh run --dry-run             # what would run
.agent/scripts/background_checks.sh run --root _workspace --check <name>
jq . <background_results>/_workspace/results.json
```

## The result file

`<background_results>/<root>/results.json`, replaced whole after the root's last check:

```json
{"schema": 1, "root": "_workspace", "started": "2026-12-02T02:30:04-05:00", "finished": "...",
 "checks": {"<name>": {"status": "ran|skipped|failed", "reason": "...", "started": "...",
   "seconds": 12, "findings": [], "counts": {}, "measure": {}, "card": "5%"}}}
```

`measure` is there when the check wrote one; `card` when the card was probed (the reading, or why the
probe failed, in which case the card was taken as not busy). A run killed partway through a root leaves
that root's previous file; its old date is the sign. A check removed from a root's settings drops out
of the file at the next run. A root with no check left switched on (`none`, the key removed, or the
project unregistered) loses its file at the next whole run, one without `--root` or `--check`, so a
reader never shows findings from checks that no longer run; its state directory is kept. A project
whose settings file is invalid keeps its file. Only a real directory directly under the store is
treated so: a symlink there is never followed.
