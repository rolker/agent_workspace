---
issue: 649
---

# Issue #649 — Status line per terminal as an optional part of the user tier

## Issue Review
**Status**: complete
**When**: 2026-12-02 13:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #649

### Scope Assessment

**Well-scoped?** Yes, with a split suggestion. One pull request can hold the installer opt-in, the settings key handling, the two scripts and the instruction text, but the instruction text's delivery needs an owner decision first (see Design picture). If that decision is slow, the scripts and the `statusLine` handling can land first and the text second.
**Right repo?** Yes. Workspace infrastructure (`user_tier_install.sh`, the user tier).
**Serves**: "Trust, control and information" and "Easy to use" — `docs/design.md#sessions-and-roots` (the user tier), with `docs/design.md#instruction-layers` for the instruction text.
**Design picture?** Changes `docs/design.md#sessions-and-roots` and likely ADR-0016 decision 6 (the user-tier rule). The status line is wanted in every terminal, including sessions under no registered root. Every user-tier entry today must be inert outside the workspace checkout and the registered roots (ADR-0016 decision 6, enforced by `test_user_tier_guard.sh`). An always-on status line is deliberately not inert there. That is a question for the owner, recorded as an Action below.
**Dependencies**: none open. Issue 351 (hooks into the plugin) is related: if hooks ever move into the plugin, the status-line hook moves with them.

### What the user tier can deliver as always-on instruction text (from the code)

Files read: `.agent/scripts/user_tier_install.sh`, `.claude/hooks/session_start_project_layer.sh`, `.claude-plugin/plugin.json`, `.agent/user_tier_scripts.txt`, ADR-0016 (decisions 6 and 7), ADR-0018, `docs/design.md` (Sessions and roots).

- The `SessionStart` hook is registered in the user's `~/.claude/settings.json`, so it runs for every session on the machine. It then resolves the session's cwd through the registry (`registry_resolve_session_dir ... || exit 0`) and prints nothing when the cwd is outside the workspace checkout and every registered root. Silence outside roots is the contract (header comment; ADR-0016 decision 6; the guard test runs the hook from an unregistered sandbox repo and requires silence). So today it does NOT reach a session outside a registered root, and the status line text cannot ride on its output as written.
- Hook stdout is context text for the model (ADR-0016 decision 7), so a `SessionStart` hook can deliver instruction text without touching the user's `CLAUDE.md`. Possible, without editing that file: (a) a second user-tier `SessionStart` entry, or a branch of the existing hook placed before the registry gate, that prints the status-line instructions only when the optional status line is installed (an opt-in marker the installer writes); (b) once issue 351 lands, the same hook shipped by the plugin.
- A third candidate I could not verify from this machine: a file under `~/.claude/rules/` that the installer owns and removes. Claude Code is documented to read user-level rules files, but I did not verify that here, and I did not test any of (a) to (c) in a live session. It would reach every session without a hook, but it is a new always-on file, so it has the same decision-6 question as (a).
- Not possible without editing the user's `~/.claude/CLAUDE.md`: nothing else in the user tier is always-on text. The plugin today carries only `skills` (`plugin.json`); skills are loaded on demand and are not always-on instructions. So the issue's fallback (marked section in `CLAUDE.md`) is needed only if (a) to (c) fail a live check.
- Could not verify here: that the hook text is read and kept by a session outside any root (including after compaction, since `SessionStart` also fires on compact and resume, which a live session must confirm); how much a short block costs in context in every session on the machine (the text should stay a few lines, not the owner's full section).

### The `statusLine` key

- `user_tier_install.sh` already edits `~/.claude/settings.json` safely: jq merge, backup first (`backup_settings`, newest few kept), atomic write that follows a symlinked settings file, an unparseable file reported as its own state, hook commands classified as ours or the user's, `--check` exiting 0 with a note when not installed and 1 on drift when installed, `--uninstall` removing only what it attributes to itself. The status line can follow the same pattern. It writes nothing about `statusLine` today.
- Add: with an explicit opt-in flag only, if `.statusLine` is absent, set it to a command naming this checkout's drawing script by absolute path. If it equals that command, nothing to do. If it is anything else, it is the user's: leave it, print a note, and exit without error (a user who has their own status line is a normal case, not drift). Draw the two lines by a separate small script the user can call from their own script, so they can add the lines without losing their own.
- `--check`: report `status line: installed / not installed / yours (left alone)`; drift only when the opt-in is recorded and the key no longer matches. Not installed is never a failure, as for the rest of the user tier.
- Remove: `--uninstall` (or a documented `--uninstall-status-line`) deletes `.statusLine` only when it equals our command, after a backup, so a settings file that had no `statusLine` ends as it began. Where the opt-in's record lives (marker file or the settings entry itself) is a mechanism point for the plan. Also to test: the `claude plugin` commands rewrite settings and drop unknown keys (#394); `statusLine` is a Claude Code key, so it should survive, but the plan's test should assert it.
- A second machine from a clean clone gets the same line because the installer writes the command per machine from its own checkout path, as it does for hooks. The `agent-status` script then needs to be called by an absolute path from the instruction text (resolved through `~/.claude/agent-workspace-root`, with the `|| echo .` fallback rules of ADR-0016 decision 7), and added to the allow-rules so each call is not a permission prompt.

### The four pieces today (read for reference, nothing copied)

`~/.claude/bin/agent-status` writes two lines per session id under `~/.claude/agent-status/` and prunes files older than 7 days. `~/.claude/statusline-command.sh` draws a prompt-style line (user, host, directory, git branch, model, context use) plus the two lines, coloured by state. The `statusLine` setting runs that script. The instruction section in `~/.claude/CLAUDE.md` states when to call it, the plain-words rule for line 1, and the four state prefixes. Note the drawing script mixes the owner's prompt line with the status lines; what the workspace ships by default is a scope question (below).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | A per-machine, per-user feature belongs in the user tier, not a project. |
| Light touch on projects | OK | Nothing is written into any project root. |
| A safeguard has to earn its cost | Watch | An always-on text block costs context in every session; keep it to a few lines and tell the owner the size. |
| Keep one current design | Action needed | The user-tier rule (ADR-0016 decision 6) says entries must be inert outside registered roots; a status line wanted in every terminal is not. Name the design section (`docs/design.md#sessions-and-roots`) and bring the choice to the owner on its own: an opt-in-gated exception to decision 6, or limiting the feature to registered roots. |
| Only what's needed | OK | Serves two goals; optional and off by default. |
| Test what is built, mechanism names no project | Action needed | Scripts copied from a personal machine are a draft: add tests (settings add, existing user key left alone, check output, remove restores the file, instruction text present only when installed), run them in a sandbox home, and keep the shipped text free of project and personal names. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0016 Session roots and the user tier | Yes | Decision 6 (inert outside roots) and decision 7 (hook output is context text, never shell environment); `.agent/user_tier_scripts.txt` and `test_user_tier_guard.sh` change if a script is promoted. A new or substantively edited ADR is the owner's call, asked at the plan checkpoint. |
| 0018 / 0020 Plugin delivery | Watch | The plugin carries skills only; shipping a hook through it is issue 351, not this one. |
| 0013 Progress timeline | Yes | This review is recorded there. |

### Consequences

- `docs/design.md` Sessions and roots gets the status line (what it installs, that it is opt-in) with a change-log row; `.agent/knowledge/script_reference.md` lists the new scripts; `.agent/user_tier_scripts.txt` and the guard test change if `agent-status` is promoted; the `--check` header comment and usage line in `user_tier_install.sh` grow the new flag.
- The owner's own `~/.claude/CLAUDE.md` section and personal scripts stay as they are; after the install lands, a clean-machine run in a sandbox home is the acceptance check, and the owner then decides whether to drop his personal copy (not a task here, and not in a public repo's text).

### Recommendations

- Take the preferred route: deliver the instruction text from the user tier (a gated `SessionStart` entry), not from the user's `CLAUDE.md`. The `CLAUDE.md` fallback is not needed unless a live check shows the hook text does not reach a session outside a root.
- Gate the text and the settings key on one opt-in (a flag on the installer, recorded where `--check` can read it), default off, and never overwrite a `statusLine` that is not ours.
- Run the live check before the plan is final: a session started in a folder registered nowhere, with the opt-in installed in a sandbox home, shows the text and, after compaction, still has it. Report what was seen, not what is expected.
- Keep the shipped drawing script to the two lines (plus the colour rule) as a function the user's own status line script can call, rather than shipping the owner's whole prompt line.

### Actions
- [ ] The user-tier rule (ADR-0016 decision 6) says entries must be inert outside registered roots; a status line wanted in every terminal is not. Name the design section (`docs/design.md#sessions-and-roots`) and bring the choice to the owner on its own: an opt-in-gated exception to decision 6, or limiting the feature to registered roots.
- [ ] Scripts copied from a personal machine are a draft: add tests (settings add, existing user key left alone, check output, remove restores the file, instruction text present only when installed), run them in a sandbox home, and keep the shipped text free of project and personal names.
- [ ] Take the preferred route: deliver the instruction text from the user tier (a gated `SessionStart` entry), not from the user's `CLAUDE.md`. The `CLAUDE.md` fallback is not needed unless a live check shows the hook text does not reach a session outside a root.
- [ ] Gate the text and the settings key on one opt-in (a flag on the installer, recorded where `--check` can read it), default off, and never overwrite a `statusLine` that is not ours.
- [ ] Run the live check before the plan is final: a session started in a folder registered nowhere, with the opt-in installed in a sandbox home, shows the text and, after compaction, still has it. Report what was seen, not what is expected.
- [ ] Keep the shipped drawing script to the two lines (plus the colour rule) as a function the user's own status line script can call, rather than shipping the owner's whole prompt line.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:01 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the issue review found the issue well-scoped and changes no scope; proceed is in the host's table)
**After**: issue-actions
**Decision**: proceed

The issue review (a70d214f) leaves two questions it calls the owner's. How the host carries them, listed for his veto:

- Q1 (ADR-0016 decision 6 says every promoted user-tier entry is inert outside registered roots; a status line in every terminal is not): the plan is written for an opt-in-gated exception, because the owner's own words for the status line are "every terminal, every project" and "part of the user tier, maybe optional". An edited ADR is his decision by name, so the plan gives the exact amendment text and he answers it at the plan checkpoint; the plan also says what changes if he says no (registered roots only). Nothing is implemented before that answer.
- Q2 (ship only the two work and state lines with their colours, or his whole prompt line): the two lines only, callable from a user's own status line script. His personal prompt line is his and is not shipped. Undoing it: add the rest later.

The review's action items go to the plan as written, the live check included (a session in a folder registered nowhere, opt-in installed in a sandbox home, then compaction) before the plan is final.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 13:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-649/plan.md` at `b424d582`

Opt-in status line for the user tier, delivered by a branch of the existing SessionStart hook (no CLAUDE.md edit), one opt-in file, installer flags --status-line / --status-line-no-text / --no-status-line, three small scripts (set, draw with colour per prefix, minimal command), two pull requests (the second only after the owner's yes to a new ADR-0025 making the opt-in exception to ADR-0016 decision 6; exact text in the plan). The live check showed the hook runs in an unregistered folder; that the model sees the text, and after compaction, was not verified (no login in a sandbox config dir) and is implementation step 1 with a stated fallback.
