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

## Plan Review
**Status**: complete
**When**: 2026-12-02 13:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #649 — Status line per terminal as an optional part of the user tier
**Plan**: `.agent/work-plans/issue-649/plan.md` at `b424d582`
**Branch**: `feature/issue-649`
**Repository**: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Needs work | One pull request's worth of work; the two-pull-request split adds a `scope=` key, a hook branch in two positions and a registry lookup in the status line command that exist only for a "no" the owner gives before any code starts (F3). |
| Issue alignment | Good | Serves: "Goals 'Trust, control and information' and 'Easy to use' (`README.md#workspace-goals`); design section `docs/design.md#sessions-and-roots` (the user tier), with `docs/design.md#instruction-layers` for the text." Both goals and both anchors exist. The owner's words are served: optional (opt-in, default off), no edit of his `CLAUDE.md`, "every terminal" (with a yes). Every issue-review action is carried; both host decisions (opt-in-gated exception with exact ADR text and a no-path; two lines only, no prompt line) are carried. |
| File targeting | Good | Hook, installer, three scripts, text file, three existing suites (all exist: `test_user_tier_install.sh` 2106 lines with sandbox `HOME` and claude stubs, `test_user_tier_guard.sh`, `test_session_start_layer.sh`) and one new suite. New suites are picked up by `suites_for_files.sh` automatically; no map to edit. |
| Consequences | Needs work | `--check`'s orphan-rule check is missed (F1). The hook's header comment ("Silence is the contract") and the guard test's header change with the hook; implied by the design-bullet row, worth naming. |
| Principle alignment | Needs work | "Only what's needed": the split (F3). "Test what breaks": good coverage, but the #394 rewrite-stub case cannot fail for the reason it names (F8). "Verify before claiming": the plan says the roots-only path covers the workspace checkout; the code says it does not (F2). |
| ADR compliance | Good | ADR-0016 decisions 6, 7, 8 handled; ADR-0008 permits only a Status pointer on ADR-0016, so the exception itself needs the new ADR the plan drafts (precedent: ADR-0018's scoped exception to ADR-0016 decision 2). 0025 is still the next free number on `origin/main`. Small accuracy points in the draft (F6). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences] must-fix: `--check` reports drift on every opted-in machine.** `user_tier_install.sh` lines 1397-1408 (`orphan_rules`) report as drift any allow-rule starting `Bash(<checkout>/` that the manifest does not generate. The opt-in's two rules for `agent_status.sh` are deliberately kept out of `.agent/user_tier_scripts.txt` (D4), so right after a successful `--status-line`, `--check` prints "allow-rule(s) for this checkout are no longer in the manifest" and exits 1, and `make validate` (Makefile line 134 runs `--check`) goes red. Resolution: the orphan check excludes the rules the opt-in file records (`allow=`), and a test asserts `--check` exits 0 straight after `--status-line`. Same for uninstall's order: it must read the opt-in's `allow=` and drop those rules and `statusLine` in the one settings rewrite before the opt-in file is removed (as the rules file is removed only after the rewrite today, line 1222).
2. **[Principle alignment] must-fix: with `scope=roots` the workspace checkout gets neither the text nor the status line.** The plan (step 5, "Two pull requests", "If the owner says no") puts the roots-only branch AFTER the hook's gate and has `status_line_command.sh` use `registry_resolve_session_dir`. That function matches registered roots and their `worktrees=` only; the workspace is not registered, and `test_session_start_layer.sh` line 145 asserts the hook is silent in the workspace checkout. So the roots-only shape, which the plan says "works ... for registered roots and the workspace checkout" and "is exactly what ships if he says no", leaves out the sessions where most of this loop runs. Resolution: for roots-only, test "workspace checkout or registered root" the way `registry_require_root` does (cwd under the hook's own `WS_ROOT`, else `registry_resolve_session_dir`), in both the hook and the command script, and add the workspace-checkout case to the hook and script tests.
3. **[Scope] suggestion: one pull request after his answer, not two.** The checkpoint entry says nothing is implemented before his answer, and the plan's own text merges the two if he answers first, so the split's only real output is code for both answers. Recommend one pull request that builds what he picks: on yes, the ADR, its pointer and "everywhere" with no `scope=` key; on no, roots only (with F2 fixed) and no ADR. That also drops a registry lookup from every status line redraw under "yes". If a `scope=` switch is wanted so a yes can be undone in one line, keep it, but it is then a feature, not a reason for two pull requests.
4. **[Issue alignment] suggestion: the live-check gate.** It is a real gate with an outcome for each result (text arrives and survives `/compact`: go on; either fails: the `CLAUDE.md` fallback goes to the owner as a question, never taken alone; `rules/` tried only as a candidate). Two notes: the "reaches the model" half is already shown in live use for the same hook's output under registered roots (the ADR-0016 acceptance run), and the installed `SessionStart` entry has no matcher, so it fires on `compact` and `resume` too; what is new is only the unregistered folder. It may be cheaper to run with the existing login and `claude -p --settings <sentinel settings file>` in a scratch folder registered nowhere, which needs no credentials copy and no write to `~/.claude`; if that flag does not add the hook, the owner-run route stands. Either way it waits on his go-ahead, so list it as his action. Also worth one sentence: in-process sub-agents do not get `SessionStart` text, so dispatched phases (which share the host's session id) will not overwrite the host's line; the owner's `CLAUDE.md` route does reach them.
5. **[Consequences] suggestion: who owns a `statusLine`.** "Equals our command" is planned as a whole-value compare; compare `.statusLine.type == "command"` and `.command` only, so a user who adds `padding` to ours is still ours. A `statusLine` naming another checkout's or a moved checkout's `status_line_command.sh` is reported as "your own" today; reusing `dir_class` (self, foreign, dead) would let `--force` take it over and `--check` name it. Refusing that case with a clear note is acceptable too (rare).
6. **[ADR compliance] suggestion: accuracy of the drafted ADR-0025.** Decision 1 says that without the opt-in file "each status line script does nothing", but step 2 has `status_line_lines.sh` draw from any session file without checking the opt-in: make it check, or reword. Decision 4's "leaves the settings file as it was before" overclaims; "removes exactly what it added" is what the code can promise. Status "Proposed ... becomes Accepted on the owner's yes": the ADR is written only after his yes, so it can be written Accepted with that date. A note on ADR-0016 alone would not do: ADR-0008 allows a Status pointer ("Scoped exception in ADR-N") but counts softening a decision as substantive, so the new ADR plus the one-line pointer is the minimal compliant form, as the plan has it.
7. **[File targeting] suggestion: small inconsistencies to settle while implementing.** The opt-in file's key list in step 4 omits the `allow=` line used two bullets later. The design bullet for a roots-only outcome is not drafted (the drafted one describes the exception). Under `scope=roots` (if kept), `agent_status.sh` still writes outside roots when called; making it honour the scope keeps decision 6 literally true there. Quote `{{AGENT_STATUS}}` in the printed command line, since a checkout path may hold a space. New flags must fit `set_mode`'s mutual exclusion (`--no-status-line` is a mode; `--status-line` a modifier of install).
8. **[Principle alignment] suggestion: the #394 test.** The suite's rewrite stub (`test_user_tier_install.sh` lines 394-411) drops only `_agent_workspace` and reorders keys, so "`statusLine` survives a CLI rewrite" passes by construction. Keep the case as a regression guard, but say in the plan and pull request that it does not show the real CLI keeps the key (it is a documented Claude Code setting, so it should).
9. **[Issue alignment] noted, no change: the owner's machine.** The plan says what the opt-in does where his pieces exist by hand: his `statusLine` is left alone, `--status-line` refuses on finding `agent-status` in his `CLAUDE.md`, and `--status-line-no-text` records `text=off`. It changes nothing on this machine. Shipped text and scripts name no project and nothing personal; no parallel build or test command appears in the plan.
10. **[ADR compliance] noted, no change: Ask First.** The plan marks the new instruction text file, the hook and the installer (writes user settings) for the checkpoint, and the ADR edits for the owner. It touches no `AGENTS.md`, `CLAUDE.md`, CI or branch protection. Nothing on the Ask First list is touched without being named.

### Summary

The route is sound: a branch in the existing hook costs a session that has not opted in one file test, keeps the hook silent and the guard test true there, and the installer's backup, atomic write and classify-before-remove patterns fit the opt-in. Two ordinary cases break as planned: `--check` (and `make validate`) goes red on every opted-in machine, and the roots-only shape misses the workspace checkout. Both are small fixes to the plan; with them, and preferably one pull request after the owner's answer, it is ready.

### Recommended Actions

- [ ] Exclude the opt-in's recorded allow-rules from `--check`'s orphan-rule drift, and test `--check` exits 0 right after `--status-line`; uninstall removes them and `statusLine` in the same rewrite before deleting the opt-in file.
- [ ] Make the roots-only test "workspace checkout or registered root" in the hook and in `status_line_command.sh`, and add the workspace-checkout case to their tests.
- [ ] Recommended: one pull request built after the owner's answer, instead of two.
- [ ] Fix the two accuracy points in the ADR-0025 draft (lines script and the opt-in; "removes exactly what it added") before it goes to the owner.
- [ ] List the live check's go-ahead as an owner action; consider `claude -p --settings` with the existing login.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review of b424d582 is needs-work with two must-fixes, and the owner's answer below removes half the plan; revise is in the host's table. First host revise at plan on this issue.)
**After**: plan
**Decision**: revise

The owner's answer, verbatim, to the one design question the host asked alone before the revision ("Q1 Should the opt-in status line work in every folder, with ADR-0025 written as above?", with the proposed record's four decisions shown in full): "No, registered folders only". The option's text as shown to him: "No new record. The status line and its instruction work in the workspace checkout and in registered projects; a terminal in any other folder shows nothing until that folder is registered. Can be widened later with the same record."

This reverses the host's issue-actions decision to plan for the exception. So: no ADR-0025, no pointer on ADR-0016, no `scope=` key, no second pull request. ADR-0016 decision 6 stands unchanged and the status line's entries are inert outside the workspace checkout and the registered roots.

Into the revision, from the plan review (4db9e25c): F1 (must-fix: the installer's orphan-rule check must skip the allow-rules the opt-in records, so `--check` stays green after the opt-in; uninstall removes those rules and the settings key in one rewrite before deleting the opt-in file), F2 (must-fix: "workspace checkout or registered root" tested the way `registry_require_root` does, since the workspace checkout is not a registered root), F3 (one pull request), and F4 to F8 as written, less what concerned the withdrawn record.

Host decisions listed for his veto: one pull request; the live check that the hook's text reaches the model and survives compaction is the first implementation step, run with the existing login through a scratch settings file, no credentials copied and nothing written under the real `~/.claude`; the shipped instruction text as the plan drafts it, shown to him in the session.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 13:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-649/plan.md` at `440a6d63`

Revision after the plan review (4db9e25c) and the owner's answer "No, registered folders only": no ADR, no pointer on ADR-0016, no scope key, one pull request. F1 (installer orphan-rule check skips the opt-in's recorded allow-rules; uninstall removes rules and statusLine in one rewrite before deleting the opt-in file) and F2 (one scope helper: workspace checkout, else registered root; the hook prints only the status block in the workspace checkout; line 145 stays for a machine without the opt-in) are in; F4 to F8 taken; the live check is step 1 and its unknown part is named (compaction and resume). No question for the owner.

## Plan Review
**Status**: complete
**When**: 2026-12-02 13:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready
**Dispatch**: resumed (agent aacac5b5fed7d0fd2, resume 1 of 3)

**Issue**: #649 — Status line per terminal as an optional part of the user tier
**Plan**: `.agent/work-plans/issue-649/plan.md` at `440a6d63`
**Branch**: `feature/issue-649`
**Repository**: rolker/agent_workspace

Second review, after the owner's answer "No, registered folders only" (checkpoint c6109c6b). Read: the checkpoint and Plan Authored entries after 4db9e25c, the plan at 440a6d63 in full, and again `user_tier_install.sh` (orphan check 1397-1408, uninstall 1129-1232, install merge 1597-1679), the hook, `registry_resolve_session_dir` / `registry_require_root`, `test_session_start_layer.sh` line 145, the Bash tool's environment (no `CLAUDE_PROJECT_DIR` there; `CLAUDE_CODE_SESSION_ID` is set).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One pull request; no ADR, no `scope=` key, no dormant "everywhere" path. Four small scripts, one text file, installer, hook, three existing suites plus one new. |
| Issue alignment | Good | Serves: "Goals 'Trust, control and information' and 'Easy to use' (`README.md#workspace-goals`); design section `docs/design.md#sessions-and-roots` (the user tier), with `docs/design.md#instruction-layers` for the text." Optional, no edit of the user's `CLAUDE.md`, and within the owner's answer (registered folders and the workspace checkout only; the text no longer says "in every project"). |
| File targeting | Good | Every file the change reaches is listed, including the hook and guard-test headers and the design wording about the hook's silence. |
| Consequences | Good | F1 carried in full: orphan exclusion from the `allow=` lines, `--check` exit 0 after the opt-in tested, missing recorded rule is drift, uninstall and `--no-status-line` remove rules and `statusLine` in one rewrite and delete the opt-in file only after it (with a failing-rewrite test). |
| Principle alignment | Good | Small points under Findings (cost of the status line command outside scope not stated; one unverified claim in the design bullet). |
| ADR compliance | Good | ADR-0016 decision 6 stands in full and is now asserted with the opt-in present (`test_user_tier_guard.sh` cases); decisions 7 and 8 kept; no record edited, so ADR-0008 is not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Previous findings

- **F1 (must-fix): answered.** See Consequences row.
- **F2 (must-fix): answered.** One helper, `status_line_in_scope`: workspace root or under it (physical), else `registry_resolve_session_dir`, which covers a root's `worktrees=` directory; any error is false; used by the hook and all three scripts. Line 145 of `test_session_start_layer.sh` is kept as is for a home with no opt-in, and new cases cover the workspace checkout, a worktree under it, a registered root, a root's `worktrees=` path and an unrelated repo with the opt-in.
- **F3: answered** (one pull request). **F5: answered** (`.type` and `.command` only; `dir_class` for another or a dead checkout, refused and named, `--force` takes over). **F6: moot** (no ADR). **F7: answered** (`allow=` in the key list, design bullet drafted, `agent_status.sh` scoped, flags fit `set_mode`, quoting replaced by refusal, D9). **F8: answered** (called a regression guard in plan and pull request).
- **F4: answered with one gap**, finding 2 below.

### Findings

1. **[Principle alignment] suggestion: state what the `statusLine` command costs and does outside the scope.** `statusLine` is a user-wide setting, so `status_line_command.sh` runs on every redraw of every session on an opted-in machine, unregistered folders included. As planned it sources the registry and runs `registry_resolve_session_dir` (reads `projects.local` and the settings files, `cd`s into each root) then prints nothing: read-only, no git, no write, so decision 6 holds. Say so in the plan and the design bullet, test the cheap things first (opt-in file, then the workspace prefix, then the registry), and have a test time or at least bound it (no git call, no write).
2. **[Issue alignment] suggestion: the live check's outcomes, one missing.** Each result has an outcome except "hook event seen, but the model does not quote the sentinel"; that is the not-reaching case and should send the `CLAUDE.md` fallback to the owner as a question, like the compaction failure. The route is the smallest that answers the question without copying credentials; but "the one write under the real `~/.claude`" overclaims: any `claude` run also updates CLI bookkeeping (`~/.claude.json`, and possibly caches under `~/.claude`), with or without `--no-session-persistence`. Say "one session transcript plus the CLI's usual bookkeeping" when asking the host, and say whether the transcript is removed afterwards (a delete, in a command of its own).
3. **[Principle alignment] suggestion: "Sub-agents do not receive SessionStart text" is stated as fact and goes into the design bullet, but nothing here verified it** (it came from my first review, as reasoning). Either add it to the live check (a sub-agent asked to quote the sentinel) or word it as expected, not shown, until checked.
4. **[Consequences] suggestion: which directory decides scope in the draw script.** `status_line_lines.sh` takes `.workspace.current_dir`. The session root is the launch directory, which the status line JSON gives as `.workspace.project_dir`; if the session's current directory moves to an added directory outside every root, the line disappears while the session still belongs to a root. Prefer `project_dir`, falling back to `current_dir`, then `.cwd`. `agent_status.sh` has only `$PWD` (the Bash tool's environment has no `CLAUDE_PROJECT_DIR`), so its stderr refusal outside scope is the right behaviour and is clear.
5. **[File targeting] suggestion: guard-test wording.** The guard case says the hook and the scripts "print and write nothing" from an unregistered repo, while D5 has `agent_status.sh` print a note on stderr there. Assert empty stdout and no file written, and the stderr note, so the test matches the plan.
6. **[Principle alignment] suggestion: D9's refusal message.** Refusing a checkout path with a space or shell character is acceptable by the owner's rule and is tested (a space). The plan does not give the message: it should name the path, the character class, and that the rest of the tier installs without the opt-in. One more test with a non-space character from `NOT_LITERAL_RE` (a `$` or `#`) would cover the regex rather than one case of it.
7. **[Consequences] noted, no change: takeover.** A `--force` takeover from a checkout that had opted in leaves that checkout's `allow=` rules (they do not start with this checkout's prefix, so neither the orphan check nor the removal names them). Harmless permission rules for a script path; a note at takeover would do. Rare, an acceptable follow-up.

### Summary

Both must-fixes from the first review are answered against the code, the owner's answer is carried exactly (no record, registered folders and the workspace checkout only, one pull request), and ADR-0016 decision 6 now holds with the opt-in present and is asserted by the guard test. What remains are suggestions an implementer can follow from this entry. The plan is ready for implementation once the host answers the live check's one write (finding 2).

### Recommended Actions

- [ ] Host: say yes or no to the live check's persisted session (one transcript plus the CLI's usual bookkeeping), and whether the transcript is deleted afterwards.
- [ ] Add the outcome "hook seen, sentinel not quoted" to step 1 (fallback question to the owner).
- [ ] Check or soften the sub-agent claim before it goes into `docs/design.md`.
- [ ] Draw-script scope from `.workspace.project_dir` first; state the status line command's cost outside scope and order its checks cheapest first.
- [ ] Align the guard case with D5's stderr note; give D9's message and test one non-space character.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:23 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

The owner's answers, verbatim, to the plan dialog for the plan at 440a6d63 (second plan review 14da8d86, ready):

- Q1 "Go ahead with the plan, including E1, E2 and the E3 text?" (E1: the session-start hook gains one branch that prints the instruction text on an opted-in machine, inside the workspace or a registered project only; E2: the installer's `--status-line` opt-in writes the status line setting and two permission rules into the user's Claude settings and removes exactly those when undone, never overwriting a status line setting that is someone's own; E3: the new instruction text): "Yes, proceed (Recommended)".
- Q2 "May the implementer run that one test session?" (one short real Claude session with his existing login and a scratch settings file, to learn whether the hook's text survives a compaction and a resume; it writes one transcript under the real `~/.claude/projects` plus the CLI's usual bookkeeping; the transcript is left in place): "Yes, run it (Recommended)".

Directions for the implementation, from the second plan review's suggestions (host decisions, listed for his veto): 1 the status line command's cost outside scope stated and bounded by a test, cheapest checks first; 2 the live check gains the outcome "the hook runs but the model does not quote the sentinel", which goes to the owner as the fallback question, and the plan's "one write" is worded as a transcript plus the CLI's bookkeeping; 3 "sub-agents do not receive the SessionStart text" is checked in the live check or worded as expected, never stated as fact in `docs/design.md`; 4 the drawing script decides scope from the folder the session started in before the current folder; 5 the guard test asserts empty stdout, no file written and the stderr note; 6 the refusal for a checkout path with a space or shell character gives the path, the reason and that the rest of the tier still installs, tested for a space and for one other character; 7 a note at a `--force` takeover that the other checkout's two allow-rules stay behind.

If the live check shows the text does not reach the model or does not survive, the implementation stops before any code and the result goes to the owner.

## Implementation
**Status**: complete
**When**: 2026-12-02 13:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-649 at `7b4e53a8`

### Step 1, the live check (before any code): outcome (a)

One real session on the owner's login, run from a scratch folder registered nowhere, with `--settings <scratch>/settings.json --setting-sources ""`. The settings file's only hook was a `SessionStart` command that printed `SENTINEL-649: the harbour lamp code is bc24d0658886.` (a random code). Claude Code 2.1.334. One session id, `7a238069-1d87-4c86-9db4-e47a029be38f`, run three times with `claude -p`: the start, a resume that ran `/compact`, and a resume that asked the question. No retries were needed.

- The route adds the hook: the stream shows `hook_started` and `hook_response` for `SessionStart:startup`, with the sentinel as stdout.
- The text reaches the model: asked to quote the line, the model returned it exactly.
- Compaction: `/compact` worked in `-p` (`compact_boundary`, manual, 19085 to 3791 tokens), and `SessionStart:compact` fired. In the transcript, a new `hook_success` attachment from `SessionStart:compact` comes after the boundary. In the next turn the model named it as "SessionStart:compact hook success: SENTINEL-649: ..." in its context. The summary also quoted the code, because the first turn had quoted it, so a quote alone would not prove the point. The attachment and the model's own account of where the line came from do.
- Resume: `SessionStart:resume` ran on both resumes, but no new attachment was recorded. A resumed session keeps the hook text already in its history: the startup text before the compaction, then the compact text. The text is present after a resume, but the hook's fresh output is not added then. So a resumed session sees changed text (for example after `--no-status-line`) only after its next compaction.
- Sub-agent: the model called the Agent tool once (general-purpose) with a prompt that did not contain the sentinel. The sub-agent answered `NONE`, and its own transcript has no mention of the code. This is one sample. It is recorded in `docs/design.md` as the live check's result with the version, not as a general fact.
- Transcript, left in place: `/home/roland/.claude/projects/-tmp-claude-1000--home-roland-agent-workspace-d5c2870c-49b5-4462-866d-ec9a1a627ef6-scratchpad-live649-1IIH57-work/7a238069-1d87-4c86-9db4-e47a029be38f.jsonl` (with `.../7a238069-.../subagents/agent-a25fefac385544fb2.jsonl`). Nothing else under `~/.claude` was written by me; no credentials were copied.

### What changed (one pull request's worth, four commits)

- `490ca018` New code: `_status_line_scope.sh` (one scope function: the workspace checkout, else `registry_resolve_session_dir`; any error false), `agent_status.sh`, `status_line_lines.sh`, `status_line_command.sh`, the instruction text `.agent/status_line_instructions.md` (the plan's text, unchanged), and the new suite `test_status_line.sh`.
- `ee70a999` The hook's one branch: on an opted-in machine with `text=on`, the block comes after the layer under a registered root and is printed alone in the workspace checkout. It is never printed elsewhere. Without the opt-in, or with `text=off`, the output is the same as before, byte for byte (tested). Header comments of the hook and the guard test updated.
- `b30ce647` Installer: `--status-line`, `--status-line-no-text` (modifiers of install), and `--no-status-line` (a mode). It writes the record file with the full key list. `statusLine` is classified by `.type` and `.command` through `dir_class`. The opt-in's rules are excluded from the orphan check and checked as drift when recorded. `--uninstall` and `--no-status-line` each make one rewrite, and the record is deleted only after it. Header and usage text updated.
- `7b4e53a8` `docs/design.md#sessions-and-roots`: the plan's bullet (adapted) plus a change-log row (1388 lines, checked). `script_reference.md`: rows for the four scripts and for `user_tier_install.sh`, which had no row before.

### The checkpoint's seven directions

1. The draw scripts check the opt-in file, then the session file, then jq, then the scope. The cost outside the scope is stated in the headers and the design. A test checks that outside the scope they make no git call (git shim), write nothing under HOME, and finish within 5 s.
2. Covered by the live check's outcomes above. The result was (a), so there was no fallback question.
3. The sub-agent claim was checked live (one sample). It is worded as the live check's result.
4. The draw scripts take scope from `.workspace.project_dir`, then `.workspace.current_dir`, then `.cwd`. Tested both ways.
5. The guard test asserts empty stdout, an unchanged HOME and an unchanged repository, and the stderr note from `agent_status.sh`.
6. The refusal gives the path, the reason, and that the rest of the tier still installs without the flag. Tested for a space and for `$`.
7. A `--force` takeover prints a note listing the other checkout's allow-rules that stay behind. Tested.

### Suites (each run on its own at `7b4e53a8`, TMPDIR in my scratch folder)

- `test_status_line.sh`: `test_status_line: 60 passed, 0 failed` (new)
- `test_session_start_layer.sh`: `test_session_start_layer: 65 passed, 0 failed`
- `test_user_tier_guard.sh`: `test_user_tier_guard: 69 passed, 0 failed`
- `test_user_tier_install.sh`: `test_user_tier_install: 324 passed, 0 failed`
- These suites also name the installer: `test_fresh_clone_no_project.sh` `=== Results: 26 passed, 0 failed ===`, `test_plugin_manifest.sh` `12 passed, 0 failed`, `test_plugin_acceptance_helpers.sh` `31 passed, 0 failed`, `test_project_integration_audit.sh` `286 passed, 0 failed`, `test_sitrep_checks.sh` `305 passed, 0 failed`, `test_register_project.sh` `426 passed, 0 failed`, `test_skill_paths.sh` `289 passed, 0 failed` (I changed knowledge text).
- No new script lacks a suite. The full pass is left to the host. Every commit used `SKIP=validate-script-tests`; `--no-verify` was never used.

### Deviations from the plan, with reasons (mechanism choices, listed for veto)

- **A `statusLine` of another or a dead checkout**: the plan says "refused". Install leaves it in place with a note naming it and `--force`, and exits 0; `--check` reports drift (exit 1). This follows the installer's existing rule for another checkout's hook commands, which a plain install leaves and reports. The record gains a third `statusline=` value, `other`, for this case.
- **The refusals for a non-literal path and for hand-written `CLAUDE.md` text** exit 1 before anything is written, the installer's existing "refuse before writing" order. Direction 6's "the rest of the tier still installs" is met by the message saying so: it names the command without the flag. The run itself does not install the rest.
- A plain install whose record names another checkout (only reachable with `--force`, or with a stale file) moves the opt-in to this checkout. `--no-status-line` refuses a record made by another checkout, and `--uninstall` leaves such a record with a note.
- The record carries two `#` comment lines saying what it is and how to remove it.
- `agent_status.sh` also refuses an empty work line and a session id that is not a plain file name. A control character inside a line becomes a space.
- `--uninstall` and `--no-status-line` leave `~/.claude/agent-status/` in place: its files prune themselves after 7 days, and a hand-made script may share the folder.
- The `claude plugin` rewrite-stub case is called a regression guard only, in the test and in the commit (F8).

### For the owner

- The commit trailers say `Co-Authored-By: Claude Opus 5.5`, the model that wrote them. The handoff asked for `Claude Fable 5.2`, which would have named another model. Say if they should be reworded before the push.
- `docs/design.md#instruction-layers` (the always-loaded layer) does not mention the about 22 lines the hook adds on an opted-in machine. The plan scoped the design change to Sessions and roots, so I did not change it. Possibly a one-line follow-up.
- On a resumed session the hook's fresh text is not added (see the live check). Changing the opt-in therefore reaches a resumed session only after its next compaction, or in a new session.

## Implementation
**Status**: complete
**When**: 2026-12-02 14:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-649 at `9aad3d4e`
**Dispatch**: resumed (agent a4095bdc7f9e5fece, resume 1 of 3)

Merged main into this branch before the code review, so that the sha reviewed is the one pushed.

- `9aad3d4e` merges `ccd6c96a`, which was main's tip (`git rev-parse origin/main`): pull requests 647, 650 and 651. One conflict, the `docs/design.md` change log. Main's seven rows are kept unchanged, before this branch's row, whose own count stays 1388. A "Main merged into issue 649's branch" row is added, its count the merged file's, 1484. `.agent/knowledge/script_reference.md` merged cleanly, with this branch's rows kept.
- Main's additions beside this change: background checks, new settings keys, and CI running on main only. None of them touches the user tier, the SessionStart hook or the installer, and this branch's text makes no claim about CI. No clash of meaning.
- `b7d2d701` (its own commit) adds a `ROOT_READERS` entry for `test_status_line.sh` to `test_script_tests_hook_scope.sh`. Without it that suite failed (421 passed, 1 failed): the new suite copies files from the real checkout. The failure came from the implement pass, which had not run that suite, not from the merge.

Result lines, each run on its own at `b7d2d701`:
- `test_status_line: 60 passed, 0 failed`
- `test_session_start_layer: 65 passed, 0 failed`
- `test_user_tier_guard: 69 passed, 0 failed`
- `test_user_tier_install: 324 passed, 0 failed`
- `test_script_tests_hook_scope: 428 passed, 0 failed`
- `test_skill_paths: 292 passed, 0 failed`
- `SKIP=validate-script-tests pre-commit run --files docs/design.md`: exit 0, every hook Passed or Skipped (the anchor check Passed).

The full pass is left to the host. Nothing was pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 14:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-649 at `61d5a473` (code head `b7d2d701`)
**Base**: origin/main
**Depth**: Deep (reason: installer that writes ~/.claude/settings.json and a SessionStart hook change; 16 files, +2389 -12)
**Must-fix**: 0 | **Suggestions**: 4
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Checked: no opt-in, the old (origin/main) and new hook give byte-identical output in a registered root, the checkout, a subfolder and an outside folder, and with a broken registry. With the opt-in, the block prints in the root and the checkout and not outside. agent_status.sh refusals checked by hand (no session id, a bad session id, a wrong prefix, outside the scope). Outside the scope, the draw command took about 26 ms per run against the main registry, with no git call (a test bounds it). Suites run one at a time, each passed: test_status_line (60), test_user_tier_guard (69), test_session_start_layer (65), test_script_tests_hook_scope (428), test_user_tier_install (324). shellcheck --severity=warning: clean. Plan deviation judged: install leaves another or a dead checkout's statusLine in place with a note (exit 0, --check drift until --force) instead of refusing. Kept as acceptable; the owner decides.
Cross-model: Gemini ran with findings (its three must-fix items are judged as below: two contrived, one the deviation above). Codex failed: usage limit until 14:25.

### Findings
- [x] (suggestion) agent_status.sh decides scope from $PWD, but the line is drawn by the session's start folder; a session whose shell is outside writes nothing and exits 0 (only a stderr note), so the line goes stale. Exit non-zero, or say to cd back — `.agent/scripts/agent_status.sh:117`
- [x] (suggestion) the hook's workspace-checkout branch open-codes the prefix test instead of calling status_line_in_scope, although design.md says there is one scope function — `.claude/hooks/session_start_project_layer.sh:115`
- [x] (suggestion) the draw scripts parse fields with @tsv + IFS=tab read: empty fields collapse, so values shift, and backslashes double; jq's // does not skip "". Contrived for Claude Code's payload; a NUL- or newline-delimited read fixes it — `.agent/scripts/status_line_command.sh:33`, `.agent/scripts/status_line_lines.sh:93`
- [x] (suggestion) --status-line together with --status-line-no-text silently means no-text, neither refused nor tested — `.agent/scripts/user_tier_install.sh:278`

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:10 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 1 approved with no must-fix and four suggestions, each cheap and one of them a real staleness; address at publish is in the host's table)
**After**: publish
**Decision**: address

All four suggestions of the round 1 review (cf021389) go to one fix pass: S1 (`agent_status.sh` decides scope from the shell's current folder while the line is drawn by the folder the session started in, so a call made after the shell moved outside the scope writes nothing and exits 0: the line goes stale silently), S2 (the hook's workspace-checkout branch repeats the prefix test instead of calling the one scope function), S3 (tab-separated reads collapse empty fields), S4 (`--status-line` with `--status-line-no-text` silently means no-text).

Host decision, listed for the owner's veto: the deviation from the plan on another or a dead checkout's status line setting is kept (install leaves it with a note naming it and `--force`, records `statusline=other`, and `--check` reports drift), since a refusal would block every plain re-install on a machine with a stale line. Undoing it: one branch in the installer and its test.

No full pass at this checkpoint: the answer changes the code.

## Implementation
**Status**: complete
**When**: 2026-12-02 14:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a4095bdc7f9e5fece, resume 2 of 3)

**Branch**: feature/issue-649 at `a0a12d98`
**Addressed**: Local Review (Pre-Push) at `61d5a473` (2026-12-02 14:09 -05:00)
**Commits**: 29cc3b10, e09b634b, d7557034, a0a12d98

### Actions
- [x] S1: agent_status.sh decides the scope by the session's folder, as the line is drawn. Checked first: a Bash call's environment has CLAUDE_CODE_SESSION_ID but no variable naming the session's start folder. So status_line_lines.sh records `.workspace.project_dir` once per session, in scope only, in `~/.claude/agent-status/.<session id>.dir` (rewritten only when missing or different), and agent_status.sh uses it: a call from a shell that left the root still writes; a recorded folder that left the scope writes nothing, exit 0 with a note (no line is drawn to go stale). With nothing recorded and the shell outside, it writes nothing and exits 1, saying to cd to the session's folder. Without the opt-in: silent, exit 0, as before. Tests in test_status_line and test_user_tier_guard; script_reference and design.md (with a change-log row) updated where the old behaviour was stated — `.agent/scripts/agent_status.sh`, `.agent/scripts/status_line_lines.sh`
- [x] S2: the hook's status line block takes the folder and asks status_line_in_scope (after the opt-in checks, so without the opt-in it stops at one file test); the repeated prefix test is gone. Compared with origin/main's hook (ccd6c96a) on the same sandbox inputs with no opt-in: 32 cases, all byte-for-byte equal. That comparison is not kept as a test: after the merge it would compare the hook with itself, and a later branch that changes the output on purpose would fail it. Kept instead: three cases in test_session_start_layer (a plain subfolder of the checkout gets the block, a missing folder nothing, a broken registry leaves the checkout in scope and the root out) — `.claude/hooks/session_start_project_layer.sh`
- [x] S3: both draw scripts read their fields NUL-ended from one jq call (mapfile); field() takes the first value that is neither null nor "". Tests: an empty project_dir falls back, an empty session_id draws nothing, an empty current folder keeps its place, a folder with a backslash is drawn, recorded and printed with one. The four new tests fail on the old scripts — `.agent/scripts/status_line_command.sh`, `.agent/scripts/status_line_lines.sh`
- [x] S4: --status-line with --status-line-no-text, in either order, is refused with exit 2 and nothing written; repeating one flag is still fine. Tested in the combination list, plus the refusal text — `.agent/scripts/user_tier_install.sh`
- [x] Kept as built: another or a dead checkout's statusLine is left with a note, `statusline=other` (host decision at the checkpoint).

### Checks
Suites run one at a time (TMPDIR in the session scratchpad), each passed: test_status_line: 72 passed, 0 failed; test_session_start_layer: 68 passed, 0 failed; test_user_tier_guard: 69 passed, 0 failed; test_user_tier_install: 327 passed, 0 failed; test_script_tests_hook_scope: 428 passed, 0 failed. The other suites that name a changed file, and test_skill_paths for the knowledge edit, also passed: test_skill_paths 292, test_plugin_manifest 12, test_fresh_clone_no_project 26, test_project_integration_audit 286, test_plugin_acceptance_helpers 31, test_register_project 426, test_sitrep_checks 305 (0 failed each). shellcheck --severity=warning: clean on every changed script. Commits with SKIP=validate-script-tests; the full pass is left to the host. Not pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 14:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a23eff09eee60005b, resume 1 of 3)

**Branch**: feature/issue-649 at `450be57f` (code head `a0a12d98`)
**Base**: origin/main
**Depth**: Deep (reason: convergence check of the round 1 fix diff cf021389..a0a12d98, per handoff; whole-diff tier Deep)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Round 1's four suggestions are all closed.
- S1 (29cc3b10): the draw script writes the `.<session id>.dir` record only after the opt-in test, the session id check and a passed scope test. A sandbox run confirmed no record outside the scope and none for the id `../evil`. agent_status.sh's 7-day prune removes old records too (checked by hand). The three outcomes and the no-record-outside-scope case each have a test.
- S2 (e09b634b): the hook calls `status_line_in_scope` in both branches. With no opt-in, a fresh sandbox run compared it with origin/main's hook: byte-identical in a root, the checkout, a subfolder, an outside folder, a missing folder, and with a broken registry. A draw without the opt-in writes nothing.
- S3 (d7557034): fields are read NUL-ended. Tests cover empty fields and a backslash.
- S4 (a0a12d98): the two modifiers are refused together in either order (exit 2), with a test.

Suites, each run on its own, all passed: test_status_line (72), test_user_tier_guard (69), test_session_start_layer (68), test_user_tier_install (327). shellcheck --severity=warning: clean. Cross-model: skipped (round-2 convergence check, per handoff).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:42 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

Round 2 of the pre-push review (993f705c) approved with no must-fix and no suggestions. The host's full pass did not pass, so the answer was the owner's:

Full pass: failed on 993f705c8a7fc23d02c3e9ab7262d8b80504bd27, contains main ccd6c96a1c703514ef42c1fb05935765557f5ca9

Every hook ran with no SKIP (407 s). One hook failed, the script-test suite, in one suite of 66: `run_script_tests: 1 of 66 suites failed in 396s: test_background_checks.sh`, with the one line "FAIL: a whole run: no file for the parent / expected: _workspace inst / actual: inst _workspace". That suite came with pull request 647 (issue 644); this branch does not change it; it fails the same way on a clean copy of main on this machine and passes in GitHub's CI (run 46947890142 on main ccd6c96a, Lint job, script-test hook Passed). The other 65 suites passed, the four this branch touches included.

Shown that, the owner was asked "Publish issue 649's pull request now with that known failure recorded? ... Triage and the cold read would run tomorrow, and the merge stays yours." His answer, verbatim: "yes".

## Integrated Review
**Status**: complete
**When**: 2026-12-02 15:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #654 at `8415b266`
**Sources**: 2 (Local Review (Pre-Push) @ `61d5a473` round 1, Local Review (Pre-Push) @ `450be57f` round 2 (code head `a0a12d98`, covers `8415b266` via bookkeeping: only this issue's progress.md changed since); CI rollup: no check ran)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, no conversation comments and no check-runs on its head (the workspace's CI runs on pushes to main, daily and by hand, not on pull requests; this root's `ci_wait` is `never`). No Copilot review was requested. `review_progress.sh sources` at `8415b266` returned no open local findings and no dropped entries. Round 1's four suggestions (S1 status scope from the session's folder, S2 one scope function in the hook, S3 NUL-ended field reads, S4 refusing the two status-line modifiers together) were fixed in 29cc3b10, e09b634b, d7557034 and a0a12d98, and round 2 confirmed each closed with no new findings. The checkpoint's full-pass failure is in `test_background_checks.sh`, a suite this branch does not change, which fails the same way on main on that machine: not a finding of this pull request. The plan deviation (installer leaves another or a dead checkout's statusLine with a note instead of refusing) is a host decision listed for the owner's veto, not an open finding.

### Findings
None open.

### False positives
None.

## Local Review
**Status**: failed
**When**: 2026-12-02 15:10 -05:00
**By**: Claude Code (claude-opus-5-5)
**Verdict**: none (the cold read did not run)

**PR**: #654 at `e084e6e`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff; 2660 changed lines)
**Must-fix**: 0 | **Suggestions**: 0

Codex failed before reviewing: `cross_model_review.sh --pr 654 --agents codex` returned EXIT=1 for codex, "codex exited 1 ... ERROR: You've hit your usage limit ... try again at 7:26 PM." No other agent was substituted, per the handoff. The cold read has not run for this pull request and must be dispatched again once Codex's quota resets.

### Findings
- [ ] Re-run the cold read (Codex usage limit; retry after 7:26 PM local)

## Checkpoint
**Status**: complete
**When**: 2026-12-02 15:11 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the cold read's agent failed before reading anything; one retry with the other agent is in the host's table)
**After**: phase-failed
**Decision**: retry
**Phase**: review-code

The cold read of pull request 654 failed: Codex returned "You've hit your usage limit ... try again at 7:26 PM" before it read the diff, so the entry is **Status**: failed with no findings. The retry is the cold read again (not a plain PR-mode review), naming Gemini, as run-issue step 9a says when Codex was the agent that failed. Gemini has failed in every review on this machine today with an empty response after a headless tool denial; if it fails again, there is no cold read possible today and the merge question goes to the owner saying so.

## Local Review
**Status**: complete
**When**: 2026-12-02 15:17 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #654 at `e084e6e`
**Depth**: Deep (reason: cold read, cross-model only: gemini, per handoff)
**Must-fix**: 1 | **Suggestions**: 4

### Findings
- [x] (must-fix) `--uninstall` skips this checkout's own status-line allow-rules when the opt-in record names another checkout (left behind by that checkout's `--force` takeover); always include `status_rules_json`, add the recorded ones only when the record is this checkout's, and add a test — `.agent/scripts/user_tier_install.sh:1373`
- [x] (suggestion) A foreign or dead `statusLine` without `--force` installs with exit 0, records `text=on` / `statusline=other`, and `--check` then reports drift; for a dead checkout nothing draws while sessions are told to call `agent_status.sh`. Reconcile with plan D9's "refused" (exit non-zero, or withhold the text) or reword the plan — `.agent/scripts/user_tier_install.sh:1956`
- [x] (suggestion) `"statusLine": null` classifies as `yours` (prints the pipe-through hint, never sets ours); treat null as absent — `.agent/scripts/user_tier_install.sh:735`
- [x] (suggestion) `--check` tests `agent_status.sh` is executable but not `status_line_command.sh` (run directly by Claude Code when ours) or `status_line_lines.sh` — `.agent/scripts/user_tier_install.sh:1681`
- [x] (suggestion) Put `2>/dev/null` before `< "$FILE"` / `< "$RECORD"` so a file pruned or cleared between the test and the open does not print a bash error when a user's own status line calls the script — `.agent/scripts/status_line_lines.sh:72`

## Implementation
**Status**: complete
**When**: 2026-12-03 08:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #654 at `3f2c2e6d`
**Addressed**: Local Review at `e084e6e` (2026-12-02 15:17 -05:00)
**Commits**: 81639dc6, 2489da14, 6fa84b38, c534fd5a, 3f2c2e6d

The cold read's must-fix and four suggestions are fixed, each with a test that was run and seen to fail before its fix.

### Actions
- [x] (must-fix) `--uninstall` now always removes this checkout's two status line rules, adds the recorded ones only when the record is this checkout's, and leaves another checkout's record and rules (2489da14). New test: a second checkout copy takes the opt-in over with `--status-line --force`, then this checkout's `--uninstall` leaves none of its own rules and keeps the other checkout's rules, statusLine and record; failed before the fix. — `.agent/scripts/user_tier_install.sh:1373`
- [x] (suggestion) The foreign/dead behaviour is kept (the recorded host decision, still the owner's to veto). The hole is closed: while a dead checkout's statusLine is left, the text asked for is recorded `text=held`, which the SessionStart hook does not print (it prints only `text=on`); the next run that finds a statusLine that draws records `text=on` again, an asked-for `text=off` stays off, and `--force` takes over with the text on. `--check` accepts `held`, says nothing draws, and reports `held` with no dead statusLine left as drift. Plan D9 (and its two other "refused" sentences and key list), the installer header, the hook header and script_reference.md say what the code does (3f2c2e6d). Tests: seven install cases (foreign stays on; dead held with a note; --check; plain install still held; held without a dead statusLine is drift; text on again once it is gone; no-text stays off; --force on) and a `text=held` case in test_session_start_layer.sh; four of the install cases failed before the fix. docs/design.md does not describe this case and is unchanged. — `.agent/scripts/user_tier_install.sh:1956`
- [x] (suggestion) `"statusLine": null` is classified absent: install sets this checkout's and records `statusline=ours` (6fa84b38). Test failed before the fix. — `.agent/scripts/user_tier_install.sh:735`
- [x] (suggestion) `--check` tests `status_line_command.sh` and `status_line_lines.sh` are executable, as it did `agent_status.sh` (c534fd5a). One test per script; the two new ones failed before the fix. — `.agent/scripts/user_tier_install.sh:1681`
- [x] (suggestion) stderr is redirected before the input in both reads of `status_line_lines.sh` (81639dc6). Deterministic tests: a session record and a session file that pass `-f`/`-r` but fail to open (a symlink to `/proc/1/maps` as a non-root user; skipped with a note where it opens, e.g. as root); both failed before the fix with "Permission denied" on stderr. — `.agent/scripts/status_line_lines.sh:72`

### Checks
Suites, each run on its own after the last fix (sandbox homes under the session scratchpad via TMPDIR): test_user_tier_install (341 passed, 0 failed), test_status_line (74 passed, 0 failed), test_session_start_layer (69 passed, 0 failed), test_user_tier_guard (69 passed, 0 failed), test_skill_paths (292 passed, 0 failed), test_plugin_manifest (12 passed, 0 failed), test_project_integration_audit (286 passed, 0 failed), test_fresh_clone_no_project (26 passed, 0 failed), test_plugin_acceptance_helpers (31 passed, 0 failed), test_sitrep_checks (305 passed, 0 failed), test_register_project (426 passed, 0 failed). shellcheck --severity=warning on every changed shell file: clean. Every commit used `SKIP=validate-script-tests`; the full pre-commit pass is left to the host. Nothing pushed.

## Local Review
**Status**: complete
**When**: 2026-12-03 08:35 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #654 at `6945d7d`
**Depth**: Deep (reason: 2850 lines, installer writing ~/.claude/settings.json; fix-round re-review on the whole diff, cross-model gemini,codex)
**Must-fix**: 1 | **Suggestions**: 7

All five fixes of the cold read are real: each fix reverted on its own in a scratch copy makes its new test fail (81639dc6: 2 fails in test_status_line; 2489da14: 1; 6fa84b38: 1; c534fd5a: 2; 3f2c2e6d: 4, in test_user_tier_install). At HEAD: test_user_tier_install 341/0, test_status_line 74/0, test_session_start_layer 69/0, test_user_tier_guard 69/0; shellcheck --severity=warning clean. No path found that changes settings.json when it should not or loses a user's own statusLine (absent, null, self, foreign, dead, yours traced through install, re-install, --force, --check, --no-status-line, --uninstall).

### Findings
- [x] (must-fix) text=held covers only a dead checkout: a foreign statusLine whose status_line_command.sh is missing or not executable (another checkout on a branch without it; the test fixture at test_user_tier_install.sh:2258 is that state) also draws nothing, yet install records text=on and the hook prints the instructions; treat it as not drawing (hold the text) and test it (codex, gemini, Claude adversarial) — `.agent/scripts/user_tier_install.sh:1987`
- [x] (suggestion) held/on is a snapshot of the last installer run: the hook prints text=on after statusLine is later deleted, set null, or its checkout removed, and keeps holding after a dead checkout's drive is remounted or the statusLine replaced; --check names it, but either have the hook check the statusLine command is executable or say plainly in the header that the text follows statusLine only as of the last run — `.claude/hooks/session_start_project_layer.sh:102`
- [x] (suggestion) the 7-day prune also deletes the active session's own `.<sid>.dir` record (redraws never refresh its mtime), so a session older than 7 days that has cd'd out of scope gets exit 1 until the next redraw; exclude or touch it (codex, gemini) — `.agent/scripts/agent_status.sh:145`
- [x] (suggestion) `--no-status-line` with another mode prints the nonexistent flag `--status-line-off` (reproduced: "--check and --status-line-off are mutually exclusive") — `.agent/scripts/user_tier_install.sh:297`
- [x] (suggestion) an unreadable opt-in file reads as empty: --no-status-line/--uninstall skip the other-checkout guard and recorded rules and delete it, a plain install turns text=off into on; refuse when it exists but cannot be read (gemini) — `.agent/scripts/user_tier_install.sh:731`
- [x] (suggestion) an opt-in path that is a directory makes `mv` put the record inside it and report success; refuse a non-file destination (codex) — `.agent/scripts/user_tier_install.sh:2128`
- [x] (suggestion) a session launched in a worktree that is later removed: its recorded folder fails `cd`, so the final DONE: is refused and nothing draws; consider falling back to current_dir (gemini) — `.agent/scripts/_status_line_scope.sh:32` (deferred: a removed worktree's session ends with it; left for a follow-up)
- [x] (suggestion) `basename` without `--` on current_dir, and `cd` without `--`/CDPATH="" in the scope helper (gemini) — `.agent/scripts/status_line_command.sh:48`

## Implementation
**Status**: complete
**When**: 2026-12-03 08:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ad49fff77e09fd154, resume 1 of 3)

**PR**: #654 at `d828ed5a`
**Addressed**: Local Review at `6945d7d` (2026-12-03 08:35 -05:00)
**Commits**: 50f3fa0f, 82c76402, e7a0b4a6, d13aa56d, 6d48f035, d828ed5a

I fixed the must-fix and six suggestions, and deferred one suggestion as directed. Every fix but suggestion 7 has a test that I ran and saw fail before the fix.

### Actions
- [x] (must-fix) `text=held` now follows one rule: another or a dead checkout's statusLine left in place whose `status_line_command.sh` is not an executable file draws nothing, so the text is held. The record now also names that command (`statusline_command=`, not for the user's own). `--check` compares it with the statusLine, says nothing draws, and reports `held` as drift once something draws (e7a0b4a6). Tests: another checkout's script executable (text on, command recorded), not executable and missing (held, a note, and `--check`), then restored (drift, then on); seven failed before the fix. The plan, the header and `script_reference.md` were updated. — `.agent/scripts/user_tier_install.sh:1987`
- [x] (suggestion) The hook prints the text only while the recorded `statusline_command`, if any, is an executable file now. That is one file test; `settings.json` is not read. The hook header, the installer header and the plan say that a statusLine changed by hand is followed only that far until the installer runs again (d13aa56d). Tests in `test_session_start_layer.sh`: executable (printed), not executable (nothing, every place as before), gone (nothing); two failed before the fix. — `.claude/hooks/session_start_project_layer.sh:102`
- [x] (suggestion) The 7-day prune excludes the writing session's own `.<sid>.dir` record (6d48f035). Test: own record 8 days old kept, another session's removed; it failed before the fix. — `.agent/scripts/agent_status.sh:145`
- [x] (suggestion) Mode refusals name `--no-status-line` (`mode_flag`, 50f3fa0f). Tests for both argument orders; both failed before the fix. — `.agent/scripts/user_tier_install.sh:297`
- [x] (suggestion) An opt-in path that exists but is not a readable file makes every mode except `--list-skills` and `--generate-plugin-manifest` refuse with exit 1, naming the path; nothing changes (82c76402). Test: a mode-000 file; install, both modifiers, `--no-status-line`, `--uninstall` and `--check` each refuse, and settings, record and root file are unchanged. It failed before the fix, and is skipped with a note where mode 000 stays readable (root). — `.agent/scripts/user_tier_install.sh:731`
- [x] (suggestion) The same guard covers a directory at the opt-in path (82c76402). The test runs the same six modes and checks nothing was written into the directory; it failed before the fix. — `.agent/scripts/user_tier_install.sh:2128`
- [x] (suggestion) a session launched in a worktree that is later removed — `.agent/scripts/_status_line_scope.sh:32` (deferred: a removed worktree's session ends with it; left for a follow-up)
- [x] (suggestion) `basename --`, `dirname --` and `CDPATH='' cd --` are now used in the status line scripts and the scope helper (d828ed5a). There is no test: every path they take is absolute in practice, so neither case can be set up cheaply. The same commit fixes the stderr-before-input order of `agent_status.sh`'s folder-record read, the bug class fixed in `status_line_lines.sh` last round. Its test (a record symlinked to `/proc/1/maps`) failed before the fix. — `.agent/scripts/status_line_command.sh:48`

### Checks
Each suite ran on its own after the last fix, with sandbox homes under the session scratchpad:
- `test_user_tier_install`: 351 passed, 0 failed
- `test_status_line`: 76 passed, 0 failed
- `test_session_start_layer`: 72 passed, 0 failed
- `test_user_tier_guard`: 69 passed, 0 failed
- `test_skill_paths`: 292 passed, 0 failed
- `test_plugin_manifest`: 12 passed, 0 failed
- `test_project_integration_audit`: 286 passed, 0 failed
- `test_fresh_clone_no_project`: 26 passed, 0 failed
- `test_plugin_acceptance_helpers`: 31 passed, 0 failed
- `test_sitrep_checks`: 305 passed, 0 failed
- `test_register_project`: 426 passed, 0 failed

shellcheck at warning level is clean on every changed shell file. Every commit used `SKIP=validate-script-tests`, and the full pre-commit pass is left to the host. `docs/design.md` is unchanged: nothing it says became untrue. Nothing was pushed.

## Local Review
**Status**: complete
**When**: 2026-12-03 09:12 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**PR**: #654 at `08a86a5`
**Depth**: Deep (reason: ~3100 lines, installer writing ~/.claude/settings.json; fix-round re-review on the whole diff, cross-model gemini,codex)
**Must-fix**: 0 | **Suggestions**: 6

Every fix of the last round is real: each reverted on its own in a scratch clone makes its new test fail (50f3fa0f: 2 fails; 82c76402: 61; e7a0b4a6, reverted with d13aa56d's header lines: 7; d13aa56d: 2 in test_session_start_layer; 6d48f035: 1 and d828ed5a's agent_status.sh read: 1 in test_status_line). At HEAD: test_user_tier_install 351/0, test_status_line 76/0, test_session_start_layer 72/0; shellcheck --severity=warning clean. The `statusline_command=` key was traced through install, re-install, --force, --check, --no-status-line and --uninstall from absent, null, self, foreign (script executable, not executable, missing), dead and the user's own statusLine, and with a record that has no key: no path writes settings.json wrongly or loses a user's own statusLine. A keyless record is rewritten by the next install and --check reports it as drift until then. Dropped: gemini's grep/pipefail must-fix (the installer runs `set -uo pipefail` without -e, so a non-matching grep only leaves sl_hand empty), codex's "--no-status-line drops a self statusLine with no record" (intended; --check tells the user to run it for that), and minor jq-input and dangling-symlink notes.

### Findings
- [ ] (suggestion) A record with no `statusline_command=` is treated as the user's own statusLine without checking `statusline=yours`, so a keyless `statusline=other` record from an earlier build of this branch prints the text while nothing draws, until the next install; require `statusline=yours` when the key is absent (Claude adversarial) — `.claude/hooks/session_start_project_layer.sh:114`
- [ ] (suggestion) The prune still deletes another active session's `.<sid>.dir` once it is 7 days old (it is never refreshed); that session's agent_status.sh calls from outside the scope exit 1 until its next redraw rewrites it. Touching the session's own record on each write would cover both cases (gemini, codex) — `.agent/scripts/agent_status.sh:149`
- [ ] (suggestion) `--uninstall` ignores a failed `rm` of the opt-in record and exits 0 with "user tier removed", while `--no-status-line` exits 1; set uninstall_rc (codex) — `.agent/scripts/user_tier_install.sh:1513`
- [ ] (suggestion) Opt-out removes the two exact agent_status.sh allow-rules even if the user had added them before the opt-in; edge case, recording only the rules the opt-in added would keep them (codex) — `.agent/scripts/user_tier_install.sh:1353`
- [ ] (suggestion) `--no-status-line` and `--uninstall` drop a statusLine naming this checkout's script even when the record is another checkout's, leaving that record `text=on` with no statusLine; edge case (Claude adversarial) — `.agent/scripts/user_tier_install.sh:1430`
- [ ] (suggestion) The plan says the draw scope comes from `.workspace.current_dir`, else `.cwd`; the code (and the script header and script_reference.md) prefers `.workspace.project_dir` first; update the plan (codex) — `.agent/work-plans/issue-649/plan.md:147`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 11:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #654 at `769c3d0`
**Sources**: 2 (Local Review @ `08a86a5` (covers 769c3d0 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No PR reviews or conversation comments; no Copilot review was requested (owner's rule). No check-run exists on the head, most likely because the branch does not merge cleanly with main. The Local Review @ `e084e6e` is stale (its open finding was ruled on by the later review). The cold read's findings were all fixed before `08a86a5`. Each suggestion below was checked against the code at the head and still applies.

### Findings
- [x] (must-fix, triage) The branch is 372 commits behind origin/main and `git merge-tree` reports a content conflict in `docs/design.md` (`.agent/knowledge/script_reference.md` and `.agent/scripts/tests/test_script_tests_hook_scope.sh` auto-merge); bring main in, resolve the conflict, and let CI run on the merged head before the merge decision — `docs/design.md`
- [x] (suggestion, Local Review @ `08a86a5`) A record with no `statusline_command=` is treated as the user's own statusLine without checking `statusline=yours` (line 114: empty cmd passes), so a keyless `statusline=other` record from an earlier build of this branch prints the text while nothing draws; require `statusline=yours` when the key is absent — `.claude/hooks/session_start_project_layer.sh`
- [x] (suggestion, Local Review @ `08a86a5`) The 7-day prune keeps only the writing session's own `.<sid>.dir`; another active session's record is deleted once 7 days old and its agent_status.sh calls from outside the scope exit 1 until its next redraw; touch the session's own record on each write — `.agent/scripts/agent_status.sh`
- [x] (suggestion, Local Review @ `08a86a5`) `--uninstall` runs `rm -f "$STATUS_FILE" && echo` without setting uninstall_rc on failure, so it exits 0 with "user tier removed" while `--no-status-line` exits 1 for the same failure; set uninstall_rc=1 — `.agent/scripts/user_tier_install.sh`
- [x] (suggestion, Local Review @ `08a86a5`) Opt-out removes the two exact agent_status.sh allow-rules even when the user had them before opting in (`status_rules_json` is unioned into the removal set); record and remove only the rules the opt-in added — `.agent/scripts/user_tier_install.sh`
- [x] (suggestion, Local Review @ `08a86a5`) `--uninstall` drops a statusLine naming this checkout's script (class `self`) even when the opt-in record belongs to another checkout, leaving that record `text=on` with no statusLine; edge case — `.agent/scripts/user_tier_install.sh`
- [x] (suggestion, Local Review @ `08a86a5`) plan.md says the draw scope comes from `.workspace.current_dir`, else `.cwd`; the code, script header and script_reference.md prefer `.workspace.project_dir` first; update the plan — `.agent/work-plans/issue-649/plan.md`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 11:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (a must-fix is open: the branch conflicts with main; address is the host's answer at findings)
**After**: findings
**Decision**: address

The fix pass brings origin/main into the branch with a merge commit, resolves the docs/design.md conflict, and works the six small suggestions of the Local Review at 08a86a5 (each is a few lines, with a test). The merged head then gets CI and the host's full pass before the merge question.

## Implementation
**Status**: complete
**When**: 2026-12-04 11:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #654 at `40c39d9`
**Addressed**: Integrated Review at `769c3d0` (2026-12-04 11:44 -05:00)
**Commits**: 069e5ff (merge of origin/main), bdf22b7, 9c6a112, 805d244, 994f82f, 3af4741, 120d054, 40c39d9

### Actions
- [x] Main merged into the branch (merge commit 069e5ff, no rebase); the `docs/design.md` change-log conflict kept both sides, main's fifteen rows before #649's three, plus a row for this merge; the auto-merged `script_reference.md` and `test_script_tests_hook_scope.sh` read right (both sides' rows present) — `docs/design.md`
- [x] The hook prints the block for a record with no `statusline_command=` only when it says `statusline=yours`; tests for keyless `ours` and `other` records failed before the fix (2 FAIL) — `.claude/hooks/session_start_project_layer.sh`
- [x] Each `agent_status.sh` write refreshes the session's own `.<sid>.dir`, so another session's prune keeps it; 2 tests failed before the fix — `.agent/scripts/agent_status.sh`
- [x] `--uninstall` that cannot delete the opt-in record exits 1 and names it; the final failure line no longer says "user tier removed"; test failed before the fix — `.agent/scripts/user_tier_install.sh`
- [x] The record lists, and `--no-status-line`/`--uninstall` remove, only the rules the opt-in added (a re-run keeps its earlier list); `--check` does not call a user's own rule an orphan; with no record, this checkout's two go as before; 4 tests failed before the fix — `.agent/scripts/user_tier_install.sh`
- [x] `--uninstall` leaves a `statusLine` naming this checkout's script when another checkout's record relies on it, with a note; test failed before the fix — `.agent/scripts/user_tier_install.sh`
- [x] plan.md says the draw scope is `.workspace.project_dir`, else `.workspace.current_dir`, else `.cwd` — `.agent/work-plans/issue-649/plan.md`

### Suites run (each on its own; the full pass is left to the host)
- After the merge: test_status_line 76/0, test_session_start_layer 72/0, test_user_tier_install 351/0, test_user_tier_guard 69/0, test_script_tests_hook_scope 464/0
- After the fixes: test_status_line 78/0, test_session_start_layer 74/0, test_user_tier_install 358/0, test_user_tier_guard 69/0, test_register_project 450/0, test_project_integration_audit 286/0, test_sitrep_checks 312/0, test_skill_paths 293/0, test_fresh_clone_no_project 26/0, test_plugin_acceptance_helpers 31/0, test_plugin_manifest 12/0

## Local Review
**Status**: complete
**When**: 2026-12-04 12:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #654 at `e71a460`
**Depth**: Deep (reason: whole PR ~3100 lines, installer writing ~/.claude/settings.json; this pass scoped per handoff to the fix diff since 769c3d02 (069e5ff..e71a460) plus the docs/design.md conflict resolution; the cold read already ran, no cross-model dispatch)
**Must-fix**: 0 | **Suggestions**: 2

Each of the six suggestions from the Local Review at 08a86a5 is fixed as described, each with a test. The design.md conflict keeps both sides' change-log rows, and the merge row's count (1536) is the file's length now. At e71a460: test_status_line 78/0, test_session_start_layer 74/0, test_user_tier_install 358/0, test_user_tier_guard 69/0; shellcheck --severity=warning clean on the three changed scripts. Both findings below come from the new "record only the rules the opt-in added" logic and the new --uninstall note. Neither breaks a common path.

### Findings
- [ ] (suggestion) Taking the opt-in back after another checkout's --force takeover (A, then B --force, then A --status-line --force) records no rules: B's takeover left A's two rules in settings.json, so SL_RECORD_RULES counts them as the user's own (sl_own_rec is [] when the record is another checkout's). A's later --no-status-line or --uninstall then leaves them, where before this fix they were removed. --check reports them as orphans, so the user can see them. When SL_OTHER_REC is set, count this checkout's rules already in settings.json as added — `.agent/scripts/user_tier_install.sh:2097`
- [ ] (suggestion) The new --uninstall note says the other checkout's "--no-status-line or --uninstall ... deals with" the statusLine left in place, but both of those leave a statusLine naming another checkout's script ("left as it is"). Only that checkout's --status-line --force replaces it, or this checkout's --uninstall run again once the record is gone. Make the note say so — `.agent/scripts/user_tier_install.sh:1457`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 12:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #654 at `1b5ea05`
**Sources**: 2 (Local Review @ `e71a460` (covers 1b5ea05 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments; no Copilot review was requested. No check-run ran on the head (this repo's CI runs on pushes to main only); the host's full pre-commit pass on the pushed head exited 0. The two Local Review entries at e084e6e and 08a86a5 are stale (code changed since); the Local Review at e71a460 records 08a86a5's six suggestions as fixed with tests. Both open suggestions below were checked against the code at the head (only progress.md changed since e71a460) and stand: at user_tier_install.sh:2093-2104 sl_own_rec stays [] when SL_OTHER_REC is set, so rules already in settings.json are excluded from SL_RECORD_RULES; and line 1396 shows --no-status-line/--uninstall leave a foreign statusLine "left as it is", contradicting the note at line 1457. Neither is must-fix.

### Findings
- [x] (suggestion, Local Review @ e71a460) After another checkout's --force takeover, this checkout's --status-line --force records none of its rules (they are already in settings.json and sl_own_rec is [] when SL_OTHER_REC is set), so its later --no-status-line/--uninstall leaves them; --check shows them as orphans. When SL_OTHER_REC is set, count this checkout's rules already in settings.json as added, with a test — `.agent/scripts/user_tier_install.sh:2097` (deferred: issue #690, at the owner's merge answer)
- [x] (suggestion, Local Review @ e71a460) The --uninstall note says the other checkout's --no-status-line or --uninstall deals with the statusLine left in place, but both leave a statusLine naming another checkout's script; only that checkout's --status-line --force replaces it, or this checkout's --uninstall run again once the record is gone. Reword the note — `.agent/scripts/user_tier_install.sh:1457` (deferred: issue #690, at the owner's merge answer)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 12:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner answered "Merge" with the two suggestions of the Integrated Review at 1b5ea05 open. They are deferred to issue #690 (status line per terminal: suggestions deferred from pull request 654), opened by the host on that answer.
