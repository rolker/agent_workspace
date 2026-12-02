# Plan: Status line per terminal as an optional part of the user tier

## Issue

https://github.com/rolker/agent_workspace/issues/649

## Context

The owner runs several agents in several terminals and reads each terminal's
status line to tell which one needs him. Today the pieces exist by hand on
his machine only (a script that writes two lines per session, a script that
draws them, a `statusLine` entry in `~/.claude/settings.json`, and a section
of his own `~/.claude/CLAUDE.md`). Nothing ships, so another machine, or
another user, cannot have it, and a session in a folder registered nowhere
gets nothing from the workspace at all.

His words (issue 649): "I'd like it to be part of the user tier, maybe
optional", and "open the issue preferring the option where user's
CLAUDE.md doesn't need updating". His own instruction text says what it is
for: "Keep the status line current -- every terminal, every project".

What the code does today (read, not assumed):

- `~/.claude/settings.json` holds a `SessionStart` entry that runs
  `~/.claude/hooks/agent-workspace-session-start.sh` (a symlink to
  `.claude/hooks/session_start_project_layer.sh`) in EVERY session on the
  machine. The hook resolves the cwd through the registry and `exit 0`s with
  no output outside the workspace checkout and every registered root
  (`registry_resolve_session_dir ... || exit 0`). That gate line is where
  the new branch goes.
- `user_tier_install.sh` (1757 lines) writes `agent-workspace-root`, the
  hook link, one `PreToolUse` and one `SessionStart` entry, allow-rules from
  `.agent/user_tier_scripts.txt` (recorded in `agent-workspace-rules.json`),
  and enables the plugin. It never touches `statusLine`. Its settings
  handling is the thing to reuse: `require_parseable_settings`,
  `backup_settings`, `write_settings` (atomic, follows a symlinked
  settings file), the "classified, so only ours is removed" rule, and
  `--check` that is quiet about absence.
- ADR-0016 decision 6: an entry is promoted only if inert outside the
  workspace checkout and every registered root; `test_user_tier_guard.sh`
  enforces it for the manifest's scripts and for the hook.
- Hook stdout is context text for the model (ADR-0016 decision 7); it never
  reaches a tool call's environment.

### Live check (made in this phase, sandbox config dir, never the real `~/.claude`)

Setup: a scratch folder holding a config directory (`CLAUDE_CONFIG_DIR`)
with a `settings.json` whose only content is one `SessionStart` command that
prints a sentinel line, an empty working folder registered nowhere, and
`claude -p ... --output-format stream-json --verbose --include-hook-events`
(claude 2.1.334), with `CLAUDECODE` and `CLAUDE_CODE_CHILD_SESSION` unset.

Seen:

- The hook ran in the unregistered folder: a `hook_started` and a
  `hook_response` event named `SessionStart:startup`, `exit_code` 0,
  `outcome` success, `stdout` holding the sentinel line.
- Not reached: whether the model has the sentinel in its context, and
  whether it is still there after compaction. A model turn needs a login,
  and the sandbox config dir has none (`Not logged in`). Making one would
  mean copying the owner's `.credentials.json` into a scratch folder, which
  this phase does not do on its own. So "the model sees it" and "it
  survives compaction" are NOT verified.
- `~/.claude/rules/` was not tested: it needs the same model turn.

Consequence: step 1 of the implementation repeats this check with a login
(a throwaway session in a folder registered nowhere, started by the owner or
with his go-ahead): the sentinel must be quoted back by the model, and again
after `/compact`. Stated fallback if the text does not arrive or does not
survive compaction: the marked, opt-in section in the user's own
`~/.claude/CLAUDE.md` goes back to the owner as a question, and is never
written by the installer on its own. The rest of the plan (scripts,
installer, settings key) does not change under that fallback.

## Approach

1. **Repeat the live check with a login** (above), before any code. Report
   what was seen. Also try `~/.claude/rules/status-line.md` in the same
   throwaway home; it is a candidate only if the hook fails.

2. **Three scripts, in `.agent/scripts/`, each draft-quality until tested.**
   The owner's four existing pieces are the reference for behaviour only.
   - `agent_status.sh "<work>" "<state>"`, `--show`, `--clear`: writes two
     lines to `~/.claude/agent-status/<session id>` (session id from
     `CLAUDE_CODE_SESSION_ID`, then `CLAUDE_SESSION_ID`; with none, refuses
     with a message rather than writing a file named `unknown`); each line
     cut to 100 characters; prunes files older than 7 days. It refuses (exit
     2, nothing written) a state line that does not start with one of
     `WAITING ON YOU:`, `BLOCKED:`, `WORKING:`, `DONE:`, so a wrong prefix is
     loud, not a silent cyan line. It does nothing, exit 0, when the opt-in
     file (step 4) is absent: that is what keeps it inert on a machine that
     has not opted in.
   - `status_line_lines.sh`: reads Claude Code's status line JSON on stdin,
     takes `.session_id`, prints the two lines for that session if its file
     exists, nothing otherwise. Colour rule per state prefix: `WAITING ON
     YOU:` and `BLOCKED:` red, `WORKING:` cyan, `DONE:` green, the work line
     bright white; a state line with another prefix is printed uncoloured.
     A user's own status line script calls it:
     `printf '%s' "$input" | <path>/status_line_lines.sh`.
   - `status_line_command.sh`: the minimal status line for a user who has
     none: one line (directory name and model) and then the same two lines,
     by calling `status_line_lines.sh`. The owner's prompt line (user, host,
     directory, branch, model, context use) is NOT shipped (host decision
     Q2).
   Both read scripts print nothing and exit 0 on any error: a status line
   that fails must never be worse than none.

3. **The instruction text**, `.agent/status_line_instructions.md`, written
   fresh (full draft below), printed by the hook. It names no project and
   carries nothing personal. The script path in it is not derived at print
   time: the hook prints the path the installer recorded (step 4), so it is
   exactly the string the allow-rule names.

4. **Installer: one opt-in, one record.** `user_tier_install.sh` gains:
   - `--status-line`: with the normal install (or alone on an installed
     tier), records the opt-in and does the work below. Repeat runs are
     idempotent. A plain install on a machine that has opted in repairs the
     opt-in (re-applies the record) and never drops it.
   - `--no-status-line`: removes only what the opt-in added and leaves the
     rest of the tier installed.
   - `--check` reports one more line when the opt-in is recorded or its
     parts are found: `status line: installed`, `status line: not
     installed`, or `status line: your own status line left alone`. Drift
     (exit 1) only when the opt-in is recorded and a part is missing or
     wrong. "Not installed" is never a failure.
   - `--uninstall` also removes the opt-in.

   What the opt-in writes (all in `$HOME/.claude`):
   - `agent-workspace-status-line`, the record and the opt-in at once, flat
     `key=value` lines like the project settings files: `checkout=<path>`,
     `agent_status=<absolute path of agent_status.sh>`,
     `text=on|off`, `statusline=ours|yours|none`, `scope=roots|everywhere`.
   - `statusLine` in `settings.json` (jq merge, backup first, the existing
     `write_settings`): set to `{"type":"command","command":"<absolute
     path>/status_line_command.sh"}` only when the key is absent. When it
     equals that command, nothing to do. When it is anything else it is the
     user's: left untouched, a note says how to call `status_line_lines.sh`
     from it, exit 0 (a user with their own status line is a normal case,
     not drift). Removal deletes the key only when it equals our command, so
     a settings file that had no `statusLine` ends as it began (test:
     `jq -S` equal before and after).
   - two allow-rules for `agent_status.sh` (`Bash(<path>:*)`, `Bash(<path>)`),
     added with the opt-in and recorded in the opt-in file's `allow=` line,
     so `--no-status-line` removes exactly them. They are not put in
     `user_tier_scripts.txt` (see Design Picture): a machine that has not
     opted in gains no rule.
   - A machine with hand-written status line text (see "A machine that
     already has these pieces") is detected and refused without the
     `--status-line-no-text` flag.

5. **The hook gains a branch before the registry gate.** After the stdin and
   cwd are read and before `registry_resolve_session_dir`: if
   `$HOME/.claude/agent-workspace-status-line` exists and says `text=on`, print
   `.agent/status_line_instructions.md` with `{{AGENT_STATUS}}` replaced by
   the recorded path. With `scope=roots` the branch sits AFTER the gate
   instead, so the text is printed only under a registered root (see "Two
   pull requests" and "If the owner says no"). Under a registered root the
   text is printed once, not once by the branch and again by the layer.
   Without the opt-in file the hook is byte-for-byte what it is today.
   It still always exits 0.

6. **`status_line_command.sh` honours the scope.** With `scope=roots` it
   prints nothing outside the workspace checkout and registered roots
   (cheap registry lookup, `registry_resolve_session_dir`); with
   `scope=everywhere` it always draws.

7. **Tests** (list below), then **docs and records** (below), with the
   ADR in its own commit so it can be dropped if the answer is no.

## The shipped instruction text (draft)

Written from what the status line is for, in the workspace's plain style.
The hook prints it between a header and a footer line; `{{AGENT_STATUS}}`
becomes the recorded absolute path.

```text
=== agent_workspace status line (opt-in on this machine) ===
The person at this terminal runs several agents in several terminals and
reads each terminal's status line to see where each one stands. Keep this
terminal's status line current, in every project.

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

About 22 lines, about 300 words, roughly 400 tokens in every session on an
opted-in machine. The implementation measures it with the test (a ceiling
of 30 lines is asserted, so the cost cannot grow unnoticed).

## A machine that already has these pieces by hand (the owner's)

This plan changes nothing on this machine. What the install would do there:

- His `statusLine` is `bash ~/.claude/statusline-command.sh`: not ours, so
  it is left alone, `--check` says `your own status line left alone`, and
  the output tells him how to call `status_line_lines.sh` from his script if
  he wants the shipped colour rule (his own script already draws the two
  lines from the same file format, so nothing breaks either way).
- His `~/.claude/CLAUDE.md` already holds the status line section, so the
  opt-in's text would be a second copy in every session. The installer
  detects a mention of `agent-status` there and refuses `--status-line`
  with a message naming the finding; `--status-line --status-line-no-text`
  records the opt-in with `text=off` (hook prints nothing, the scripts and
  allow-rules still install). The owner decides whether to drop his own
  section later; the installer never edits that file.
- His `~/.claude/bin/agent-status` and our `agent_status.sh` write the same
  file in the same folder in the same two-line form, so a terminal whose
  agent calls either one is drawn correctly by either drawing script.

## Files to Change

Files on the AGENTS.md "Ask First" list (instruction and configuration
files) are marked **ASK**; the plan checkpoint covers them.

| File | Change |
|------|--------|
| `.agent/scripts/agent_status.sh` | New: set, show, clear the two lines; no-op without the opt-in; refuses a wrong prefix |
| `.agent/scripts/status_line_lines.sh` | New: draws the two lines with the colour rule; callable from a user's own script |
| `.agent/scripts/status_line_command.sh` | New: minimal status line (directory, model, then the two lines); honours `scope` |
| `.agent/status_line_instructions.md` **ASK** | New: the instruction text the hook prints (an instruction file delivered to every session) |
| `.claude/hooks/session_start_project_layer.sh` **ASK** | New branch that prints the text when the opt-in is recorded; unchanged without it |
| `.agent/scripts/user_tier_install.sh` **ASK** (writes `~/.claude/settings.json`) | `--status-line`, `--status-line-no-text`, `--no-status-line`, `--check` line, `--uninstall`, header and usage text |
| `.agent/scripts/tests/test_user_tier_install.sh` | New section in the existing sandbox-home suite (cases below) |
| `.agent/scripts/tests/test_session_start_layer.sh` | Hook cases: text with opt-in, none without, once under a root, no `KEY=value` line, line ceiling |
| `.agent/scripts/tests/test_user_tier_guard.sh` | Hook still silent outside roots without the opt-in; new opt-in scripts no-op from an unregistered repo without it |
| `.agent/scripts/tests/test_status_line.sh` | New: the three scripts in a sandbox home (cases below) |
| `.agent/knowledge/script_reference.md` | List the three scripts and the new installer flags |
| `docs/design.md` (Sessions and roots) | Bullet for the opt-in status line, change-log row, Decision register row for the new ADR (only if the ADR is accepted; see below) |
| `docs/decisions/0025-...md` **ASK** (new ADR), `docs/decisions/0016-...md` **ASK** (one pointer line in Status) | Only after the owner's yes: exact text below |

Not changed: `AGENTS.md`, `CLAUDE.md`, the user's `~/.claude/CLAUDE.md`,
`.agent/user_tier_scripts.txt`, CI, branch protection.

## Tests (sandbox home; never the real `~/.claude`)

Existing suites that cover the installer and the hook, found in
`.agent/scripts/tests/`: `test_user_tier_install.sh` (sandbox `HOME`, a
`claude` stub, 2106 lines), `test_user_tier_guard.sh` (hook silent and
scripts refusing from an unregistered repo, `HOME` redirected),
`test_session_start_layer.sh` (the hook's silent and inject branches, pinned
headings). Cases:

- Installer: `--status-line` on a settings file with no `statusLine` sets
  ours, adds the two allow-rules, writes the opt-in file, takes one backup;
  a second run changes nothing and takes no backup; a `statusLine` that is
  the user's is never overwritten (output names it, exit 0, `--check` says
  left alone); `--no-status-line` and `--uninstall` leave `jq -S` of the
  settings equal to what they were before the opt-in, with a `statusLine`
  that was the user's still there; a settings file that is not valid JSON
  is refused; a settings symlink is written through; a plain install after
  an opt-in keeps it; the `claude plugin` rewrite stub (#394) keeps
  `statusLine`; `--check` for installed / not installed / left alone, drift
  only when recorded and wrong; hand-written text in a sandbox
  `CLAUDE.md` refuses `--status-line` and `--status-line-no-text` succeeds;
  the sandbox `CLAUDE.md` is byte-identical afterwards; `--status-line`
  with another checkout owning the tier refuses as the rest of the
  installer does.
- Hook: opt-in with `scope=everywhere`, cwd in an unregistered repo: text
  printed, path substituted, no registry layer; opt-in absent: no output
  (the existing silent case); `scope=roots` outside a root: no output;
  under a registered root: text exactly once; `text=off`: none; the text
  has no `KEY=value` line (ADR-0016 decision 8); at most 30 lines; exit 0
  with the opt-in file unreadable.
- Scripts: no-op without the opt-in file; refuses a wrong prefix; per
  session files; 100-character cut; prune of old files only; `--show`,
  `--clear`; no session id refuses; the draw script's colour per prefix;
  absent file prints nothing; garbage on stdin prints nothing, exit 0; the
  command script under `scope=roots` outside a root prints nothing.
- Live (step 1, not hermetic): the sentinel check above, with and without
  `/compact`.

## Prior Art

- The owner's four pieces (read for behaviour; the agent-status script, the
  drawing script, the `statusLine` entry, the instruction section): taken
  the file format, the prefixes and the colour mapping; rejected the prompt
  line (host decision Q2) and copying any text.
- Claude Code documents the `statusLine` setting as a command that receives
  session JSON on stdin; used as is.
- The installer's own hook-classification and settings-merge code: reused,
  not rebuilt. The plugin delivery (ADR-0018, 0020) carries skills only, not
  always-on text, so it is not a route.
- Rejected route: a marked section in the user's `~/.claude/CLAUDE.md`
  (the owner asked for the route that does not touch it); it stays the
  stated fallback only if the live check fails.
- Rejected route: a second `SessionStart` entry. It would need a second
  hook name in the classification (`INSTALLER_HOOK_NAMES`) and a second
  settings entry for no gain: the existing hook already runs in every
  session, so a branch in it is smaller and removal is one file.

## Serves

Goals "Trust, control and information" and "Easy to use"
(`README.md#workspace-goals`); design section `docs/design.md#sessions-and-roots`
(the user tier), with `docs/design.md#instruction-layers` for the text.

## Design Picture

It alters it. `docs/design.md#sessions-and-roots` gains one bullet: an
opt-in status line, what the opt-in writes, and that it is the one user-tier
exception to inertness outside roots (if the owner says yes), with a
change-log row. The Decision register gets a row for the new ADR. The user
tier's manifest `.agent/user_tier_scripts.txt` stays as it is: its test
asserts every entry is inert outside roots, and these scripts are inert
outside roots only because they do nothing without the opt-in, which the
guard test asserts separately.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to | A per-user, per-machine feature lives in the user tier; nothing in any project root. |
| Light touch on projects | Nothing is written into any project; a user's own `statusLine` and `CLAUDE.md` are never overwritten or edited. |
| A safeguard has to earn its cost | About 400 tokens in every opted-in session, measured and capped by a test; off for everyone who has not opted in. |
| Keep one current design | `docs/design.md#sessions-and-roots` and the register change in the same pull request as the behaviour. |
| Only what's needed | Two lines and a colour rule; no prompt line; no new hook entry. |
| Test what is built, mechanism names no project | Every copied behaviour is re-tested in a sandbox home; shipped text and scripts name no project and nothing personal. |
| Verify before claiming | The live check's two unreached parts are stated as not verified and made step 1. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0016 decision 6 (inert outside roots) | Yes | Opt-in-gated exception, new ADR below; without the opt-in nothing changes and the guard test still holds. |
| 0016 decision 7 and 8 (hook output is text; no `KEY=value`) | Yes | The text is prose; a test asserts no `KEY=value` line; the script path is printed in the text, never exported. |
| 0018, 0020 (plugin at user scope) | Watch | Plugin carries skills only; unchanged. |
| 0013 (progress timeline) | Yes | Plan and review recorded there. |
| 0008 (addendums) | Yes | One pointer line on ADR-0016's Status is an addendum; the exception itself is substantive, so it is a new ADR. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `user_tier_install.sh` flags | its header and usage line, `script_reference.md` | Yes |
| The hook | `test_session_start_layer.sh`, `test_user_tier_guard.sh`, design.md "SessionStart hook" bullet | Yes |
| Design picture | `docs/design.md` Sessions and roots, register row, change log | Yes (register row only after a yes) |
| Hook issue 351 (hooks into the plugin) | the branch moves with the hook if that lands | Noted, not in this plan |
| The owner's own copy | his `CLAUDE.md` section and personal scripts: his to drop, not a task here | No (not ours) |

## Decisions made (listed for the owner's veto)

Host decisions on the review's questions:

- **Q1** Opt-in-gated exception to ADR-0016 decision 6, written as a new
  ADR for his answer; nothing depends on a yes (see the next two
  sections). Undo: say no; the status line covers roots only.
- **Q2** Ship only the two lines with the colour rule, callable from a
  user's own script, plus a minimal status line command. His prompt line is
  not shipped. Undo: add it later.

Mechanism decisions made in this plan, with what undoing each costs:

- **D1** Instruction text delivered by a branch of the existing
  `SessionStart` hook, not a second hook entry, not `CLAUDE.md`, not
  `rules/`. Undo: moving it to a rules file or the plugin (issue 351) is one
  file's print moved.
- **D2** The opt-in is one flat `key=value` file,
  `~/.claude/agent-workspace-status-line`, beside `agent-workspace-root`;
  it is both the record `--check` reads and the switch the hook and scripts
  test. Undo: another place is a one-path change plus a migration of one
  file.
- **D3** Flags: `--status-line`, `--status-line-no-text`, `--no-status-line`;
  `--uninstall` removes the opt-in. A plain install keeps an existing opt-in.
- **D4** The two allow-rules for `agent_status.sh` are added with the opt-in
  (without them every call asks for permission, which defeats the point) and
  are recorded in the opt-in file; they are not in the promoted-scripts
  manifest. Undo: `--no-status-line` removes exactly them.
- **D5** `agent_status.sh` is a no-op without the opt-in file, refuses a
  state with another prefix, and refuses to write with no session id.
- **D6** A hand-written status line section in the user's `CLAUDE.md` makes
  `--status-line` refuse, with `--status-line-no-text` as the way through; the
  installer never reads past a grep for `agent-status` in that file and
  never writes it. A clear refusal for this edge case is acceptable.
- **D7** Scope: the opt-in file records `scope=roots|everywhere`; the first
  pull request writes `roots`, the second (after a yes) writes `everywhere`.
- **D8** The shipped text is capped at 30 lines by a test.

## Two pull requests

Two, because the second depends on an answer the owner has not given.

- **Pull request 1** (no dependency on the ADR): the three scripts, the text,
  the installer opt-in with `scope=roots`, the hook branch behind the gate,
  tests, `script_reference.md`, the design bullet. It works as the owner
  wants for registered roots and the workspace checkout, and it is exactly
  what ships if he says no.
- **Pull request 2** (only after a yes to the ADR below): the ADR and its
  pointer, the design register row and the change-log row, the installer
  writing `scope=everywhere`, the hook branch moved before the gate for that
  scope, the guard-test cases for the opt-in outside roots. If he says yes
  before pull request 1 starts, the two merge into one pull request; the
  commit order (ADR in its own commit) makes either shape cheap.

## If the owner says no (to the ADR)

Pull request 2 is not made. No ADR is written or edited. `--status-line`
records `scope=roots`: the hook prints the text, and `status_line_command.sh`
draws, only in the workspace checkout and under registered roots. A terminal
in a folder registered nowhere shows no workspace status line and gets no
text; the user's own status line script, if any, still works there. The
installer's `statusLine` key is still a user-wide setting, but the command it
names prints nothing outside the roots, so it is inert there as decision 6
asks. Registering the folder (`register_session_root.sh`, ADR-0021) brings it
under the status line.

## The ADR text, in full (for the owner, in plain words)

### New: `docs/decisions/0025-an-opted-in-status-line-may-act-outside-registered-roots.md`

(0025 is the next free number on this branch; 0024 is the last. Renumber if
main has taken it by then.)

```markdown
# ADR-0025: An Opted-In Status Line May Act Outside Registered Roots

## Status

**Proposed** (2026-12-02, #649). Becomes Accepted on the owner's yes. Makes
one exception to decision 6 of
[ADR-0016](0016-session-roots-and-the-user-tier.md); the rest of ADR-0016
stands.

## Context

ADR-0016 decision 6 says a user-tier entry may be promoted only if it does
nothing outside the workspace checkout and the registered project roots.
That keeps an unrelated repository's session looking exactly as it did
before the workspace was installed.

The owner wants a status line in every terminal he runs, in every folder,
because he switches between several agents many times an hour and the
status line is the only thing that tells him which one needs him. A
terminal in a folder registered nowhere is one of them. He asked for it as
part of the user tier, "maybe optional".

## Decision

### 1. One exception, behind an explicit opt-in

The status line's entries may act in a session outside every registered
root, but only on a machine where its owner has opted in. The opt-in is
made by running `user_tier_install.sh --status-line` and is recorded in one
file, `~/.claude/agent-workspace-status-line`. Without that file nothing
changes: no hook output, no settings key, no permission rule, and each
status line script does nothing.

### 2. What the entries may do outside a root

Only these, and nothing else:

- the `SessionStart` hook prints the status line instruction text;
- the `statusLine` command draws the two status lines;
- `agent_status.sh` writes, reads or removes one small file per session
  under `~/.claude/agent-status/`.

They run no `git` or `gh` command, touch no repository, use no network, and
write nothing outside `~/.claude`.

### 3. Everything else stays under decision 6

Any other user-tier entry is still promoted only if it is inert outside the
workspace checkout and the registered roots. This record names the status
line entries and no others; adding another needs its own record.

### 4. The opt-in can be undone

`user_tier_install.sh --no-status-line` removes what the opt-in added and
leaves the settings file as it was before, and `--uninstall` removes it with
the rest. A `statusLine` setting that is not the workspace's own is never
overwritten, and the user's own `CLAUDE.md` is never edited.

## Consequences

- A machine that has not opted in is unchanged, and
  `test_user_tier_guard.sh` still asserts that.
- An opted-in machine carries about 400 tokens of instruction text in every
  session, in every folder.
- The guard test gains cases: with the opt-in, the hook prints only the
  status line text outside a root and nothing of the project layer; the
  scripts write only under `~/.claude/agent-status/`.

## Alternatives Considered

- **Registered roots only.** Rejected for the owner's use, kept as the
  fallback: a terminal in an unregistered folder would show no status line.
- **A section in the user's own `~/.claude/CLAUDE.md`.** Rejected: the
  owner asked for the route that does not edit that file.
- **Make decision 6 allow any opt-in entry.** Rejected: it would turn a
  rule that is enforced by a test into a general escape.

## References

- [ADR-0016](0016-session-roots-and-the-user-tier.md) decision 6, decision
  7 (hook output is text for the model)
- [ADR-0008](0008-permit-cross-reference-addendums-in-adrs.md), for the
  pointer on ADR-0016
- Issue #649
```

### Pointer on ADR-0016 (a cross-reference addendum, permitted by ADR-0008)

Added as a new paragraph at the end of ADR-0016's Status section:

```markdown
Decision 6 has one exception, for an opted-in status line, made by
[ADR-0025](0025-an-opted-in-status-line-may-act-outside-registered-roots.md).
```

### `docs/design.md#sessions-and-roots` (the Now block, after the user-tier-rule bullet)

```markdown
- One exception to that rule, by owner opt-in (ADR-0025, #649): a machine
  that runs `user_tier_install.sh --status-line` gets a status line in every
  session, in any folder. The `SessionStart` hook prints a short instruction
  text, `statusLine` names the workspace's minimal command, and
  `agent_status.sh` writes one small file per session under
  `~/.claude/agent-status/`. The opt-in is one file,
  `~/.claude/agent-workspace-status-line`; without it nothing changes.
  `--no-status-line` and `--uninstall` remove it; a `statusLine` setting or a
  `CLAUDE.md` that is the user's is never edited.
```

Plus a Decision register row for ADR-0025 (`in force` after the yes,
section Sessions and roots) and a change-log row.

## Open Questions

For the owner, one:

- **Q-ADR** Should ADR-0025 above (a new record, with a one-line pointer on
  ADR-0016) be written, so the opt-in status line works in every terminal
  and every folder? Yes: pull request 2 follows. No: only pull request 1,
  the status line for the workspace and registered roots. Recommendation:
  yes. Undoing a yes later is a one-line change to the opt-in's scope plus
  a superseding note on ADR-0025.

Not questions (decided, listed above for veto): the delivery route, the
opt-in file and flags, the allow-rules, the two-line scope, the two pull
requests.

## Estimated Scope

Two pull requests (above). Pull request 1: three small scripts, one text
file, an installer extension (the largest part, in a 1757-line script whose
settings handling is reused), one hook branch, test sections in three
existing suites plus one new suite, and docs. Pull request 2: one ADR, one
pointer line, design rows, a small installer/hook change and test cases.
