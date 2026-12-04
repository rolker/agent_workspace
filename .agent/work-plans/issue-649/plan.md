# Plan: Status line per terminal as an optional part of the user tier

## Issue

https://github.com/rolker/agent_workspace/issues/649

## Context

The owner runs several agents in several terminals and reads each terminal's
status line to tell which one needs him. Today the pieces exist by hand on
his machine only (a script that writes two lines per session, a script that
draws them, a `statusLine` entry in `~/.claude/settings.json`, and a section
of his own `~/.claude/CLAUDE.md`). Nothing ships, so another machine, or
another user, cannot have it.

His words (issue 649): "I'd like it to be part of the user tier, maybe
optional", and "open the issue preferring the option where user's
CLAUDE.md doesn't need updating".

**Owner decision, 2026-12-02** (asked "Should the opt-in status line work in
every folder, with ADR-0025 written as above?"): "No, registered folders
only". The option read: "No new record. The status line and its instruction
work in the workspace checkout and in registered projects; a terminal in any
other folder shows nothing until that folder is registered. Can be widened
later with the same record." So this plan has no new ADR, no pointer on
ADR-0016, no edit to any decision record, and one pull request. ADR-0016
decision 6 stands: every status line entry does nothing outside the
workspace checkout and the registered roots.

What the code does today (read, not assumed):

- `~/.claude/settings.json` holds a `SessionStart` entry that runs
  `~/.claude/hooks/agent-workspace-session-start.sh` (a symlink to
  `.claude/hooks/session_start_project_layer.sh`) in every session on the
  machine. The hook resolves the cwd with `registry_resolve_session_dir` and
  `exit 0`s with no output when it finds no registered root. **That function
  does not match the workspace checkout**, which is not registered:
  `test_session_start_layer.sh` line 145 asserts the hook is silent there
  ("its own layer already loads"). `registry_require_root` (in
  `_project_registry.sh`) is the guard the promoted scripts use: cwd under
  the workspace root, else `registry_resolve_from_dir`. It does not read a
  root's `worktrees=` directory; the hook's resolver does. The status line's
  scope test therefore needs both: "cwd under the workspace root, or
  `registry_resolve_session_dir` finds a root" (review F2).
- `user_tier_install.sh` (1757 lines) writes `agent-workspace-root`, the
  hook link, one `PreToolUse` and one `SessionStart` entry, allow-rules from
  `.agent/user_tier_scripts.txt` (recorded in `agent-workspace-rules.json`),
  and enables the plugin. It never touches `statusLine`. Reuse: 
  `require_parseable_settings`, `backup_settings`, `write_settings` (atomic,
  follows a symlinked settings file), `dir_class` (self, foreign, dead,
  named), the "classified, so only ours is removed" rule, `set_mode`
  (modes exclude each other), and `--check` that is quiet about absence.
- `--check`'s orphan-rule check (lines 1397-1408) reports as drift every
  allow-rule starting `Bash(<checkout>/` that the manifest does not
  generate. The opt-in's two rules for `agent_status.sh` are deliberately not
  in the manifest, so unchanged this would turn `--check` and `make validate`
  red right after the opt-in (review F1, confirmed in the file).
- ADR-0016 decision 7: hook stdout is context text for the model; it never
  reaches a tool call's environment. Decision 8: no `KEY=value` line.
- A plain install prunes only rules in the rules file or the manifest
  (lines 1604, 1663), so a recorded opt-in rule is not pruned by it.

### What the live check has shown so far, and what it has not

Earlier phase (sandbox config dir, no login): the `SessionStart` hook runs in
a folder registered nowhere (`hook_started` and `hook_response`,
`SessionStart:startup`, exit 0, stdout holding the sentinel; claude 2.1.334).

What is now less in doubt: the hook's stdout reaching the model is already
shown in live use under registered roots (the ADR-0016 acceptance run), and
the installed entry has no matcher so it fires on `startup`, `resume`,
`clear` and `compact`. Since the owner chose registered roots only, the
unregistered folder, the part first thought new, no longer matters.

What is still unknown, precisely: **whether the text is still in the model's
context after a compaction (the hook fires again on `compact`, which should
put it back), and after a resume.** Nothing has been run to show either.
That is implementation step 1.

## Approach

1. **The live check first, before any code** (review F4). With the existing
   login, no credentials copied, nothing written under the real `~/.claude`
   by this step's setup:
   - a scratch folder (`mktemp -d` under the scratchpad) holding
     `settings.json` with one `SessionStart` command that prints a sentinel
     line, and an empty working folder inside it;
   - `claude -p --no-session-persistence --settings <scratch>/settings.json
     --setting-sources "" --output-format stream-json --verbose
     --include-hook-events "<prompt: quote the line that starts with the
     sentinel>"` run from that folder with `CLAUDECODE` and
     `CLAUDE_CODE_CHILD_SESSION` unset. All of those flags are in
     `claude --help` (2.1.334); whether `--setting-sources ""` is accepted,
     and whether `--settings` adds the hook, is what the first run shows;
   - the folder need not be registered: the check is about what the hook's
     text does in a model's context, not about the registry.
   Outcome for each result:
   - **Hook event seen and the model quotes the sentinel**: the "reaches
     the model" half is shown again, on this route. Go on.
   - **No hook event** (the flag does not add the hook): the owner-run route
     stands (a throwaway terminal with a sentinel in a scratch
     `CLAUDE_CONFIG_DIR` he logs into). The host asks him; the plan does
     not change.
   - **Compaction.** It needs a session that can be resumed, which
     `--no-session-persistence` forbids. Run it as `claude -p ...`
     (persisting) then `claude -p --resume <id> "/compact"` then
     `claude -p --resume <id> "quote the sentinel"`. This writes one ordinary
     session transcript for the scratch folder under `~/.claude/projects/`,
     which Claude Code does for every session; it is the one write under the
     real `~/.claude` and the host says yes or no to it before the step runs.
     If `/compact` is not accepted in `-p`, the compaction half goes to the
     owner as a throwaway-terminal action.
   - **Sentinel quoted after compaction (or re-injected, seen as a second
     `SessionStart:compact` event)**: go on.
   - **Sentinel gone after compaction and not re-injected**: the instruction
     fades in a long session. The scripts, installer and key work are
     unchanged; the marked section in the user's own `~/.claude/CLAUDE.md`
     goes to the owner as a question and is never written by the installer
     on its own.
   Report what was seen, not what was expected. `~/.claude/rules/` is tried
   only if the hook fails (not expected to).

2. **Three scripts and one shared scope helper, in `.agent/scripts/`**, each
   draft-quality until tested. The owner's four existing pieces are the
   reference for behaviour only.
   - `_status_line_scope.sh` (sourced, `# user-tier: inert`; defines one
     function, `status_line_in_scope <ws_root> <dir>`): true when `<dir>`
     (physical path) is the workspace root or under it, else when
     `registry_resolve_session_dir` finds a root for it; any error is false.
     The hook, `status_line_lines.sh`, `status_line_command.sh` and
     `agent_status.sh` all use this one function, so the rule cannot drift
     between them.
   - `agent_status.sh "<work>" "<state>"`, `--show`, `--clear`: writes two
     lines to `~/.claude/agent-status/<session id>` (session id from
     `CLAUDE_CODE_SESSION_ID`, then `CLAUDE_SESSION_ID`; with none, refuses
     with a message rather than writing a file named `unknown`); each line
     cut to 100 characters; prunes files older than 7 days. It refuses (exit
     2, nothing written) a state line that does not start with one of
     `WAITING ON YOU:`, `BLOCKED:`, `WORKING:`, `DONE:`. It does nothing,
     exit 0, when the opt-in file (step 4) is absent, and, when the cwd is
     outside the workspace checkout and the registered roots, writes nothing
     and says on stderr "status line: not used outside the workspace
     checkout and registered roots", exit 0 (the message is there so a
     caller who `cd`'d out is not left guessing; the line is also not drawn
     there).
   - `status_line_lines.sh`: reads Claude Code's status line JSON on stdin,
     takes `.session_id` and the folder that decides the scope
     (`.workspace.project_dir`, the folder the session started in, else
     `.workspace.current_dir`, else `.cwd`); prints the two lines for that session if the opt-in file
     exists, the cwd is in scope and the session's file exists, nothing
     otherwise. Colour per state prefix: `WAITING ON YOU:` and `BLOCKED:`
     red, `WORKING:` cyan, `DONE:` green, the work line bright white; a
     state line with another prefix is printed uncoloured. A user's own
     status line script calls it: `printf '%s' "$input" | <path>/status_line_lines.sh`.
   - `status_line_command.sh`: the minimal status line for a user who has
     none: one line (directory name and model) and then the same two lines
     from `status_line_lines.sh`; prints nothing outside the scope. The
     owner's prompt line is NOT shipped (host decision Q2).
   The two draw scripts print nothing and exit 0 on any error: a status line
   that fails must never be worse than none.

3. **The instruction text**, `.agent/status_line_instructions.md`, written
   fresh (full text below), printed by the hook. It names no project and
   carries nothing personal. It no longer says "in every project", which is
   not true outside registered folders. The script path in it is not derived
   at print time: the hook prints the path the installer recorded, which is
   the string the allow-rule names. The installer refuses the opt-in when
   the checkout path holds a space, quote or shell character
   (`NOT_LITERAL_RE`, as the hook classification already needs a literal
   path), so the printed path needs no quoting (review F7's quoting point,
   met by refusal instead; quoting would also risk not matching the
   allow-rule, which is untested).

4. **Installer: one opt-in, one record.** `user_tier_install.sh` gains:
   - `--status-line`: a **modifier of install** (like `--force`), not a mode:
     installs or repairs the tier and records the opt-in, idempotent.
     `--status-line-no-text`: modifier that implies `--status-line` and
     records `text=off`. Given with `--check`, `--uninstall` or
     `--list-skills`, either refuses with exit 2, as `--require` does outside
     `--check`.
   - `--no-status-line`: a **mode** through `set_mode status-line-off`, so
     `--no-status-line --uninstall` or `--no-status-line --check` is the
     existing "mutually exclusive" exit 2, and `--no-status-line
     --status-line` is refused the same way. It removes only what the opt-in
     added and leaves the rest of the tier. `jq` is required for it (added
     to the case list at the top).
   - A plain install on an opted-in machine repairs the opt-in (re-applies
     the record) and never drops it.
   - `--check` reports one line when the opt-in is recorded or its parts are
     found: `status line: installed`, `status line: not installed`, or
     `status line: your own status line left alone`. Drift (exit 1) only when
     the opt-in is recorded and a part is missing or wrong. "Not installed"
     is never a failure.
   - **`--check` and the orphan rule (F1).** `orphan_rules` (lines
     1397-1408) gains the opt-in's recorded rules in `$w`: it reads the
     `allow=` lines of the opt-in file, so they are neither orphans nor
     "missing" while the record is intact, and "missing" gains a check of
     them that is drift only when the opt-in is recorded. A test runs
     `--check` right after `--status-line` and asserts exit 0 (and that the
     rules the opt-in added are still present).
   - **`--uninstall` and `--no-status-line` (F1).** Both read the opt-in's
     `allow=` lines and `statusLine` state, remove those rules and, when
     ours, the `statusLine` key in the **same settings rewrite** (one jq
     pass, one backup, `write_settings`), and only afterwards delete the
     opt-in file, as the rules file is removed only after the rewrite
     today (line 1225). A failed rewrite leaves the opt-in file, so the next
     run still knows the rules.

   What the opt-in writes (all in `$HOME/.claude`):
   - `agent-workspace-status-line`, the record and the opt-in at once, flat
     `key=value` lines like the project settings files. **Full key list:**
     `checkout=<path>` (the checkout that owns it; the hook and the scripts
     use their own, `--check` and the installer compare it),
     `agent_status=<absolute path of agent_status.sh>`,
     `text=on|off|held`, `statusline=ours|yours|other` (what `statusLine` was
     when the opt-in was made; `other` is another or a dead checkout's left
     in place; `held` is the text asked for but held off while one that
     draws nothing is left, below), `statusline_command=<the
     status_line_command.sh it names>` (not for the user's own), and one `allow=<rule>` line per allow-rule the opt-in
     added (two). No `scope=` key: the scope is the workspace checkout and
     registered roots, fixed.
   - `statusLine` in `settings.json` (jq merge, backup first,
     `write_settings`). **Who owns it (F5):** read `.statusLine.type` and
     `.statusLine.command` only (an extra key such as `padding` does not
     make it someone else's). If it is absent, set `{"type":"command",
     "command":"<checkout>/.agent/scripts/status_line_command.sh"}`. If the
     command is a literal absolute path ending
     `/.agent/scripts/status_line_command.sh`, classify its `<dir>` through
     `dir_class`: `self` is ours (nothing to do, extra keys kept); `foreign`
     (another checkout's) and `dead` (a moved or deleted checkout's) are
     named by install and left in place (exit 0, recorded
     `statusline=other`), reported by `--check` as drift, and `--force`
     takes them over (the installer's existing rule for hook commands); one
     whose `status_line_command.sh` is not an executable file (a dead
     checkout's, or another checkout's without the script or its x bit)
     draws nothing, so while it is left the text asked for is recorded
     `text=held` (the hook prints nothing) and comes back on at
     the next run that finds a `statusLine` that draws; `named` and anything else is the user's: left untouched, a
     note says how to call `status_line_lines.sh` from it, exit 0 (a user
     with their own status line is a normal case, not drift). Removal
     deletes the key only when ours, so a settings file that had no
     `statusLine` ends as it began (test: `jq -S` equal before and after).
   - two allow-rules for `agent_status.sh` (`Bash(<path>:*)`, `Bash(<path>)`),
     added with the opt-in and recorded in the `allow=` lines. They are not
     put in `user_tier_scripts.txt` (see Design Picture). A machine that has
     not opted in gains no rule.
   - A machine with hand-written status line text (see "A machine that
     already has these pieces") is detected and refused without
     `--status-line-no-text`.

5. **The hook gains a status line branch, with the workspace checkout in
   scope.** After the stdin, cwd and registry source and before the project
   layer:
   - the opt-in file exists, says `text=on`, its `agent_status=` path is
     an executable file, and its `statusline_command=` path, when recorded,
     is an executable file now (one file test; `settings.json` is not read,
     so a `statusLine` changed by hand is followed only that far until the
     installer runs again): the status line block is printed (the text file
     with `{{AGENT_STATUS}}` replaced by the recorded path);
   - cwd in a registered root: the existing layer is printed as today and
     the status block follows it, once, after the layer's end line;
   - cwd in the workspace checkout (under `WS_ROOT`) with no registered root
     around it: only the status block is printed, no layer (the checkout's
     own layer already loads);
   - cwd in neither: no output, exit 0, as today.
   Without the opt-in file, or with `text=off`, the hook prints exactly what
   it prints today, byte for byte, in all three places. It still always exits
   0 and the status block is skipped on any read error. The hook's header
   comment ("Silence is the contract ...") is updated to name the one
   branch, and `test_user_tier_guard.sh`'s header with it.

6. **Tests** (list below), then **docs and records** (below).

## Sub-agents and dispatched phases

Sub-agents do not receive `SessionStart` text, so a dispatched phase will not
update the line; the terminal's main session does, and its line is not
overwritten by them (they share the host's session id but never call the
script). The line therefore says where the main session stands, not what a
phase inside it is doing.

## The shipped instruction text

Unchanged from the draft except that "in every project" is gone, because it
is not true outside registered folders. The hook prints it between a header
and a footer line; `{{AGENT_STATUS}}` becomes the recorded absolute path.

```text
=== agent_workspace status line (opt-in on this machine) ===
The person at this terminal runs several agents in several terminals and
reads each terminal's status line to see where each one stands. Keep this
terminal's status line current.

    {{AGENT_STATUS}} "<the work, in plain words>" "<the state>"

Line 1 is the work, in plain words a person can read cold, who was thinking
about something else a minute ago: "why the nightly build fails on the second
machine". Never an issue or pull request number as the identifier; a number
may trail as a detail.

Line 2 is the state. It starts with one of these four prefixes (the script
refuses any other):
  WAITING ON YOU: ...   stopped until the person answers or reviews something
  BLOCKED: ...          stopped on something only the person can supply
  WORKING: ...          running; nothing needed from the person
  DONE: ...             finished; nothing pending
Use WAITING ON YOU and BLOCKED only when the work really is stopped on the
person; they show red, and the person triages by them. Say what is needed,
concretely: "WAITING ON YOU: review the code before I merge", not "input".

Call it at every phase change, and always immediately before ending a turn
that hands control back to the person. A stale line is worse than none.
`{{AGENT_STATUS}} --show` reads back what is displayed; `--clear` is only for
when this terminal's work is over (a finished job says DONE).
=== end status line ===
```

About 22 lines, roughly 400 tokens, in every session of an opted-in machine
that is in the workspace checkout or a registered root (not elsewhere). A
test caps it at 30 lines so the cost cannot grow unnoticed.

## A machine that already has these pieces by hand (the owner's)

This plan changes nothing on this machine. What the install would do there:

- His `statusLine` is `bash ~/.claude/statusline-command.sh`: not ours, so
  it is left alone, `--check` says `your own status line left alone`, and
  the output tells him how to call `status_line_lines.sh` from his script if
  he wants the shipped colour rule (his own script already draws the two
  lines from the same file format, so nothing breaks either way).
- His `~/.claude/CLAUDE.md` already holds the status line section, so the
  opt-in's text would be a second copy. The installer detects a mention of
  `agent-status` there and refuses `--status-line` with a message naming the
  finding; `--status-line --status-line-no-text` records the opt-in with
  `text=off` (hook prints nothing, the scripts and allow-rules still
  install). The installer never edits that file.
- His `~/.claude/bin/agent-status` and our `agent_status.sh` write the same
  file in the same folder in the same two-line form, so either draws
  correctly with either drawing script.

## A second machine from a clean clone

1. Clone the workspace and run
   `.agent/scripts/user_tier_install.sh --status-line` from the clone
   (this installs the user tier if it is not there yet, then records the
   opt-in; a user with their own `statusLine` gets a note, nothing is
   overwritten).
2. Register each project folder that should have it
   (`register_project.sh` from the workspace, or `register_session_root.sh`
   from a session in the folder); the workspace checkout needs nothing. A
   terminal in any other folder shows nothing until that folder is
   registered.
3. Start Claude Code afresh in one of those folders (settings and the hook
   are read at session start) and check with
   `.agent/scripts/user_tier_install.sh --check`: it prints `status line:
   installed`.

## Files to Change

Files on the AGENTS.md "Ask First" list (instruction and configuration
files) are marked **ASK**; the plan checkpoint covers them. None of
`AGENTS.md`, `CLAUDE.md` or any CI or branch-protection file is touched.

| File | Change |
|------|--------|
| `.agent/scripts/_status_line_scope.sh` | New: the one scope function (workspace checkout or registered root) |
| `.agent/scripts/agent_status.sh` | New: set, show, clear the two lines; no-op without the opt-in or outside the scope; refuses a wrong prefix |
| `.agent/scripts/status_line_lines.sh` | New: draws the two lines with the colour rule; callable from a user's own script |
| `.agent/scripts/status_line_command.sh` | New: minimal status line (directory, model, then the two lines) |
| `.agent/status_line_instructions.md` **ASK** | New: the instruction text the hook prints (instruction text delivered to sessions) |
| `.claude/hooks/session_start_project_layer.sh` **ASK** | Status block branch, workspace checkout in scope; header comment; unchanged without the opt-in |
| `.agent/scripts/user_tier_install.sh` **ASK** (writes `~/.claude/settings.json`) | `--status-line`, `--status-line-no-text`, `--no-status-line`, `--check` line and orphan-rule exclusion, `--uninstall`, header and usage text |
| `.agent/scripts/tests/test_user_tier_install.sh` | New section in the existing sandbox-home suite (cases below) |
| `.agent/scripts/tests/test_session_start_layer.sh` | Hook cases; line 145's assertion keeps its meaning only without the opt-in (below) |
| `.agent/scripts/tests/test_user_tier_guard.sh` | Header; hook and the new scripts silent outside roots even with the opt-in file present |
| `.agent/scripts/tests/test_status_line.sh` | New: the scripts in a sandbox home (cases below) |
| `.agent/knowledge/script_reference.md` | List the scripts and the new installer flags |
| `docs/design.md` (Sessions and roots) | The bullet below, a change-log row, the "SessionStart hook" mention if it says the hook is silent in the workspace checkout |

Not changed: `AGENTS.md`, `CLAUDE.md`, the user's `~/.claude/CLAUDE.md`,
`.agent/user_tier_scripts.txt`, any ADR, the Decision register, CI, branch
protection.

## Tests (sandbox home; never the real `~/.claude`)

Existing suites: `test_user_tier_install.sh` (sandbox `HOME`, a `claude`
stub), `test_user_tier_guard.sh`, `test_session_start_layer.sh`. Cases:

- Installer: `--status-line` on a settings file with no `statusLine` sets
  ours, adds the two allow-rules, writes the opt-in file with the full key
  list, takes one backup; **`--check` exits 0 straight after it, and the
  rules are still there (F1)**; a second run changes nothing and takes no
  backup; a recorded rule deleted from settings is drift; a `statusLine`
  that is the user's is never overwritten (exit 0, `--check` says left
  alone); one with only `padding` added to ours is still ours; one naming
  another checkout's or a moved checkout's script is named and left (with
  `text=held` when its script is not an executable file), drift for `--check`, and `--force` takes
  it over; `--no-status-line` and `--uninstall` remove
  the rules and the key in one rewrite (one backup) and leave `jq -S` of the
  settings equal to before the opt-in, with a user's `statusLine` still
  there, **and delete the opt-in file only after the rewrite** (a stub that
  makes the rewrite fail leaves the file); a settings file that is not
  valid JSON is refused; a settings symlink is written through; a plain
  install after an opt-in keeps it; modes: `--no-status-line --uninstall`,
  `--no-status-line --check`, `--no-status-line --status-line` and
  `--status-line --check` all exit 2; a checkout path with a space refuses
  the opt-in; the `claude plugin` rewrite stub (#394) keeps `statusLine`
  (**a regression guard only: the stub drops one key and reorders others, so
  the case passes by construction; it does not show the real CLI keeps the
  key**, which is a documented Claude Code setting and should; the plan and
  the pull request say so, F8); hand-written text in a sandbox `CLAUDE.md`
  refuses `--status-line`, `--status-line-no-text` succeeds, and the file is
  byte-identical afterwards; another checkout owning the tier refuses as the
  rest of the installer does.
- Hook (`test_session_start_layer.sh`): **line 145 stays exactly as it is for
  a machine with no opt-in file** (the fake home has none): silent in the
  workspace checkout, silent in the unrelated repo. New cases with an
  opt-in file in the fake home: workspace checkout prints the status block
  and no "session layer" header or project layer; a worktree path under the
  checkout the same; a registered root prints the layer and the block
  exactly once; a root reached through its `worktrees=` directory prints
  both; an unrelated repo is silent; `text=off` prints exactly today's
  output in all three places; the block has no `KEY=value` line (ADR-0016
  decision 8) and at most 30 lines; the recorded path is substituted; a
  recorded path that is not executable prints no block; exit 0 with the
  opt-in file unreadable.
- Scripts (`test_status_line.sh`): no-op without the opt-in file; no write
  and a stderr message outside the scope, a write in the workspace checkout
  and in a registered root; refuses a wrong prefix; per-session
  files; 100-character cut; prune of old files only; `--show`, `--clear`; no
  session id refuses; the draw script's colour per prefix; absent file prints
  nothing; garbage on stdin prints nothing, exit 0; the command script and
  the draw script print nothing outside the scope even with a session file
  present.
- Guard (`test_user_tier_guard.sh`): with the opt-in file present in the
  fake home, the hook and the four scripts, run from an unregistered repo,
  print and write nothing.
- Live (step 1, not hermetic): the sentinel check, with and without
  `/compact`.

## Prior Art

- The owner's four pieces (read for behaviour; the agent-status script, the
  drawing script, the `statusLine` entry, the instruction section): taken
  the file format, the prefixes and the colour mapping; rejected the prompt
  line (host decision Q2) and copying any text.
- Claude Code documents the `statusLine` setting as a command that receives
  session JSON on stdin; used as is.
- The installer's own hook classification (`dir_class`, self, foreign, dead)
  and settings-merge code: reused, not rebuilt. `registry_require_root`'s
  rule (workspace root, else a registered root): reused through one helper,
  extended by the `worktrees=` match the hook already uses.
- The plugin delivery (ADR-0018, 0020) carries skills only, not always-on
  text, so it is not a route.
- Rejected route: a marked section in the user's `~/.claude/CLAUDE.md` (the
  owner asked for the route that does not touch it); it stays the stated
  fallback only if the live check shows the text does not survive
  compaction.
- Rejected route: a second `SessionStart` entry: it would need a second
  hook name in `INSTALLER_HOOK_NAMES` and a second settings entry for no
  gain.

## Serves

Goals "Trust, control and information" and "Easy to use"
(`README.md#workspace-goals`); design section
`docs/design.md#sessions-and-roots` (the user tier), with
`docs/design.md#instruction-layers` for the text.

## Design Picture

It alters it, in `docs/design.md#sessions-and-roots` only. No decision
record changes. The bullet, in full, goes after the user-tier install
bullet:

```markdown
- An optional status line, by owner opt-in (#649): `user_tier_install.sh
  --status-line` records one file, `~/.claude/agent-workspace-status-line`,
  sets `statusLine` in `~/.claude/settings.json` only when the user has none,
  and adds two permission rules for `agent_status.sh`. In the workspace
  checkout and under registered roots, the `SessionStart` hook then prints a
  short instruction text (keep this terminal's two status lines current),
  `agent_status.sh` writes one small file per session under
  `~/.claude/agent-status/`, and the status line draws them with a colour per
  state. Everywhere else all of it does nothing, as ADR-0016 decision 6
  asks, so a folder gets the status line once it is registered; widening that
  would need its own decision record. Without the opt-in nothing is
  installed and the hook prints what it did before. `--no-status-line` and
  `--uninstall` remove what the opt-in added; a `statusLine` or a
  `CLAUDE.md` that is the user's is never changed. Sub-agents do not receive
  the hook's text, so only a terminal's main session updates its line.
```

Plus a change-log row, and the "SessionStart hook" wording in the design if it
says the hook is silent in the workspace checkout (checked at implementation).
The manifest `.agent/user_tier_scripts.txt` stays as it is: its guard test
asserts every entry is inert outside roots, and the new scripts are inert
there because of the scope test, asserted by the explicit guard cases above.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to | A per-user, per-machine feature lives in the user tier; nothing in any project root. |
| Light touch on projects | Nothing is written into any project; a user's own `statusLine` and `CLAUDE.md` are never overwritten or edited. |
| A safeguard has to earn its cost | About 400 tokens, only in sessions in the workspace checkout or a registered root, capped by a test; nothing for anyone who has not opted in. |
| Keep one current design | The design bullet and change-log row go in the same pull request. |
| Only what's needed | Two lines and a colour rule; no prompt line; no new hook entry; no dormant "everywhere" switch. |
| Test what is built, mechanism names no project | Every copied behaviour is re-tested in a sandbox home; shipped text and scripts name no project and nothing personal. |
| Verify before claiming | Both review must-fixes were checked against the files; the live check's unknown part is named and is step 1; the #394 stub case is called a regression guard. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0016 decision 6 (inert outside roots) | Yes | Kept as is: every entry does nothing outside the workspace checkout and registered roots; guard cases assert it with the opt-in present. |
| 0016 decisions 7 and 8 (hook output is text; no `KEY=value`) | Yes | The text is prose; a test asserts no `KEY=value` line; the path is printed in the text, never exported. |
| 0018, 0020 (plugin at user scope) | Watch | Plugin carries skills only; unchanged. |
| 0013 (progress timeline) | Yes | Plan, review and checkpoints recorded there. |
| 0008 (addendums) | No | No record is written or edited. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `user_tier_install.sh` flags | its header and usage line, `script_reference.md` | Yes |
| `--check`'s orphan-rule check | exclusion of the opt-in's recorded rules, `--uninstall` ordering | Yes (F1) |
| The hook | its header comment, `test_session_start_layer.sh`, `test_user_tier_guard.sh` header, design.md hook wording | Yes |
| Design picture | `docs/design.md` Sessions and roots, change log | Yes |
| Hook issue 351 (hooks into the plugin) | the branch moves with the hook if that lands | Noted, not in this plan |
| The owner's own copy | his `CLAUDE.md` section and personal scripts: his to drop | No (not ours) |

## Decisions made (listed for the owner's veto)

Host decisions:

- **Q1** Registered folders only (the owner's answer): no ADR, one pull
  request. Undo: widening later is its own record.
- **Q2** Ship only the two lines with the colour rule, callable from a
  user's own script, plus a minimal status line command. Undo: add the
  prompt line later.

Mechanism decisions in this plan, with what undoing each costs:

- **D1** Text delivered by a branch of the existing `SessionStart` hook, not
  a second hook entry, not `CLAUDE.md`, not `rules/`. Undo: one file's print
  moved.
- **D2** One flat `key=value` opt-in file beside `agent-workspace-root`,
  both the record `--check` reads and the switch the hook and scripts test.
  Undo: a one-path change plus migrating one file.
- **D3** `--status-line` and `--status-line-no-text` are install modifiers;
  `--no-status-line` is a mode; `--uninstall` removes the opt-in. Undo:
  rename flags.
- **D4** The two allow-rules are added with the opt-in and recorded in the
  `allow=` lines, outside the manifest; `--check` and the removals read the
  record. Undo: `--no-status-line` removes exactly them.
- **D5** `agent_status.sh` is a no-op without the opt-in, writes nothing
  outside the scope (with a stderr note), refuses another prefix, and refuses
  with no session id.
- **D6** A hand-written section in the user's `CLAUDE.md` makes
  `--status-line` refuse, with `--status-line-no-text` the way through;
  never written by the installer.
- **D7** One shared scope function, `status_line_in_scope`, in four callers.
- **D8** Text capped at 30 lines by a test.
- **D9** A `statusLine` of another or a dead checkout is named and left in
  place (install exits 0; this replaced "refused" during implementation, a
  host decision listed for the owner's veto), `--check` reports it as drift,
  and `--force` takes it over. One whose `status_line_command.sh` is not an
  executable file (dead, or another checkout's without it) draws nothing, so
  while it is left the text is recorded `text=held` and not printed. A path with
  shell characters refuses the opt-in rather than quoting.

## Open Questions

None for the owner. The live check may produce one (the `CLAUDE.md` fallback
as a question if the text does not survive compaction), asked then.

## Estimated Scope

One pull request: four small scripts, one text file, an installer extension
(the largest part, in a 1757-line script whose settings handling is reused),
one hook branch, test sections in three existing suites plus one new suite,
and the design bullet.
