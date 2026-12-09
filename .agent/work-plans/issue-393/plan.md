# Plan: Records lookup: one place that says where a project's work plans and timelines live

## Issue

https://github.com/rolker/agent_workspace/issues/393

## Context

Three pull requests (owner, "Split as proposed", 2026-12-08; "Revise once more, split", 2026-12-09).
Scope: mechanisms 1 and 3 and the one rule, honouring `location`, `location_path` and `tracking`;
acceptance is the single-repository project shape. Not here: the merge gate reading records elsewhere and
the off-branch question (#727); outside records for a project of several repositories (#737).

**Part 1, done (#733, merged 2026-12-08).** `records_root`, `records_dir`, `records_file` in
`.agent/scripts/_resolve_work_plans_dir.sh` (563-605) are the one lookup; its answer is still `<dir>`'s git
top. **On main since (#726, #729):** `records_owner [dir]` (624-679; rc 1 no owner, rc 2 registry errors,
message at 647), `records_home_root [dir]`, `private_folder`, `check_private_sources.sh`.

**Still to do.** No script reads the records keys. `project_file_set` refuses any combination but
(project, project) (`_project_registry.sh` 3125-3131) and never runs the records check;
`register_project.sh` 1197-1205 has its own copy of that refusal; `_project_records_check_entries` (2835)
returns 3 for one written by hand and mixes file checks with a disk check (`_records_repo_workspace_reason`);
the audit (`project_integration_audit.sh` 884) swallows a refusal with `|| true` and reads it as (project,
project); `review-plan` step 1 (218-241), `sitrep` 390 and `triage-reviews` 171 build the path by hand.

## Part 2: shared test sandbox (next pull request; no behaviour change)

After Part 3 every records call reads the machine's registry, so a suite that runs the records scripts in
place would read the developer's own `projects.local`. Part 2 moves them into sandboxes first, alone.

1. **`tests/_records_sandbox.sh`** (sourced, not a suite; no `test_` prefix so no runner picks it up):
   `rs_make` builds a sandbox workspace (git repository, copies of `.agent/scripts/` and the Python
   helpers, an empty `.agent/projects.local`, `projects.d/`), so the copies find the sandbox as their
   workspace (`_wpd_workspace_root` is the scripts folder's grandparent); `rs_register <name> <type>
   <root>`, `rs_settings <name> <key=value>...`, `rs_worktree <issue>`; one top-level trap (issue #297).
   Modelled on `mk_sandbox`/`mk_project_sandbox` in `test_dispatch_phase.sh` (35, 1330).
2. **Suites moved onto it** (run the records scripts in place today): `test_progress_append.sh`,
   `test_plan_correlation.sh`, `test_address_findings.sh`, `test_review_code_convergence.sh`,
   `test_triage_reviews_integration.sh`, `test_records_write_gate.sh`, `test_resolve_work_plans_dir.sh`,
   `test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_package_issue_loop.sh`, `test_worktree_create.sh`,
   `test_cross_model_review.sh`, `test_project_integration_audit.sh`. **Switched to the helper** (own
   sandbox today): `test_dispatch_phase.sh`, `test_merge_pr_skill.sh`, `test_issue_review_entry.sh`.
   Untouched (text only): `test_checkpoint_269.sh`, `test_sitrep_carried.sh`, `test_project_documents.sh`,
   `test_skill_paths.sh`. No assertion is added, removed or reworded.
3. **New suite `test_records_sandbox.sh`** (`chmod +x`): the sandbox's `records_owner` answers
   `workspace\t<sandbox>`; a registry error written in the sandbox is seen there and a project registered
   only in the sandbox resolves; each moved suite sources the helper and calls no records script
   (`progress_append.sh`, `review_progress.sh`, `dispatch_phase.sh`, `merge_pr.sh`, `_resolve_work_plans_dir.sh`)
   through the real scripts folder.

**Acceptance.** No file outside `.agent/scripts/tests/` changes. Each of the 16 suites passes before and
after with the same count of checks; `test_records_sandbox.sh` passes. `script_reference.md` gains no row
(tests are not listed there); `docs/design.md` unchanged (no design picture change).

## Part 3: honour the settings (the pull request after)

1. **File rule** `_project_records_check_entries <root> <name> <entries> [<type> <clone>]`: judges the file
   only; codes 0 (valid) and 2 (refused); exit 3, its WARNING (2869-2872), `PROJECT_RECORDS_LOOKUP_ISSUE`
   (950) and comments at 244, 1269, 2891 go. Checks: the combination (`_project_records_combination`);
   outside without `location_path` and no default layout; **1a** a type other than `single_project` with
   any combination but (project, project), citing #737. `<type>`/`<clone>` come from the registry line,
   or from the caller at registration (not registered yet); `project_records_default` takes the clone.
2. **Disk rule** `project_records_usable <root> <name>` (new, beside it; 0 usable, 2 refused, the reason
   and its remedy on stderr), run only where records are used or diagnosed (step 3). Moved here from the
   file rule: the workspace-repo refusal (`_records_repo_workspace_reason` rc 0). New: **1b** outside
   `location_path` missing: `mkdir -p <path>` (untracked) or `git clone <url> <path>` (repo); nothing
   creates it. **1c** (outside, repo) and `location_path` not a clone's top (rc 3 today a NOTE).
   **1d** (project, untracked) while the home checkout tracks `.agent/work-plans/` (`git -C <home>
   ls-files`), naming `git rm -r --cached .agent/work-plans`; when `records_home_root` refuses, 1d refuses
   with that refusal's text (the lookup could not find B either). **1e** `location_path` equal to,
   inside or containing another instance's (physical paths). Other instances are read raw: each registry
   line, its file through `project_file_entries` (parse only; a file that does not parse is skipped, its
   own check reports it), `location`/`location_path` taken as written, an omitted outside path from
   `project_records_default` for that clone; never `_project_records_check_entries` or this rule for
   another project, so no recursion. **1f** outside `location_path` (either tracking) inside the workspace
   main checkout, `wt_workspace_base`, or any registered root (this one's included): records there are one
   `git add` from a commit into the wrong repository.
3. **Callers, one rule each.** `project_setting.sh get` (249-259): file rule only, so `get test` answers
   whatever the disk holds. `list` (305-312): file rule; a disk refusal prints `# records: not usable on
   this machine: <reason>`. `check` (369): file refusal exit 2; disk refusal exit 4 (new code, so an old
   reader never mistakes it for valid); header 80-84, 97-106 rewritten. `set`: `project_file_set` calls the
   file rule on the temporary entries where the refusal was (3125-3131; refused: "not writing", exit 2),
   then the disk rule: 1e and 1f refuse (exit 1, nothing written); 1b-1d store and print a WARNING with the
   remedy. `register_project.sh --set` (1197-1205): the same two calls on the temporary file before anything
   is written, passing `$TYPE` and `$PROJECT_ROOT` (1e/1f against the registry plus this root); 1b-1d warn.
   `dashboard.sh` (204-210): file → `check_fail`; disk → `check_warn` with the reason. `registration_verify.sh`
   (126-139): file → fail; disk → warn. Audit (884): the `|| true` goes; a file refusal is finding
   `records-refused` (fail) and the records checks are skipped, never read as (project, project); a disk
   refusal is `records-not-usable` (warn).
4. **Lookup reads the settings, through `records_owner`.** `workspace`/`none`: B = the printed git top.
   `project`: a parent root goes to its default instance (`registry_default_instance`), then both rules;
   (project, project): B = `dir`'s git top; (project, untracked): B = `records_home_root dir`; outside: B =
   `location_path`. Refusals, never a fallback: `records_owner` rc 1/2, either rule, and a non-default
   combination for a folder inside a package worktree (`.worktree-repos`). New `records_tracking <N> [dir]`.
   **Broken registry** (fail-closed): `records_owner`'s message (647) becomes "the registry <file> has
   errors (above), so no records can be read or written, the workspace's included: fix it (make validate
   names each bad line), then run this again".
5. **Write rule (F1).** `records_path --write` admits B other than the caller's top exactly when the
   caller's top passes `_wpd_checkout_is_issue`, the physical path is under `phys(B)/.agent/work-plans/issue-N`
   and the path minus its tail resolves to `phys(B)`; the worktree's own copy while B is elsewhere is refused.
6. **Committers by tracking.** `progress_append.sh`, `review_progress.sh persist`/`check`: untracked: append,
   no commit, `appended (untracked records, not committed)`, replay guard kept. repo: `check_private_sources.sh
   --text` on the entry before appending, append, `--text` on the message, `git add` and the staged check
   from inside the clone, `git -C <B> commit` (exported identity, never pushed); any refusal exits with no
   commit. Skills: `plan-task` step 6, `address-findings` 3-4, `run-issue` host commit (~700); `review-plan`
   (461) `--ref` only for project tracking.
7. **`plan-sha` for untracked: ADR-0025** (scoped exception to ADR-0013's commit key; ADR-0008 addendum on
   0013). Untracked: first 12 hex of `git hash-object --no-filters plan.md`, stderr note; repo: run in the
   clone. `plan-task` (357-358), `plan-sha` header (743-748), a `principles_review_guide.md` row.
8. **Exclusion.** `project_records_ensure_exclusion <root> <name>` (as `wt_ensure_exclusion`, `_worktree_helpers.sh`
   267) adds `.agent/work-plans/` to the home checkout's `.git/info/exclude`; called by `set` on storing
   (project, untracked) and by `worktree_create.sh` (1039).
9. **Readers onto the lookup.** `review-plan` step 1 `--issue` (218-241): `records_file <N> plan`, then the
   workspace worktree as today; the file-path form admits the lookup's path for that issue. `sitrep` 390:
   `records_file "$issue" progress "$d"` (read-only); a refusal shows `timeline: records lookup refused`.
   `triage-reviews` 171: `--progress "$(records_file <issue> progress .)"` (its check at 197 holds: B's
   path still ends `/.agent/work-plans/issue-<N>/progress.md`). `merge_pr.sh` `_gate_rel` (1105) from
   `records_file` (1304-1316, 1386-1396, 1515-1538); tracking not project, or the file outside the PR
   checkout, refused citing #727 before any gate read.
10. **Audit (F5).** `records-two-places` (903-908) checks the home checkout and each worktree (`git worktree
    list`) for `.agent/work-plans/` files outside B. `--work-plans-dir` stays the explicit override.
11. **Design and docs, same PR.** `docs/design.md#worktrees` (845-851: built; default and `<clone>-records`
    layout provisional, revisable after the first real onboarding; mechanism 2 → #727; several
    repositories → #737), `#sessions-and-roots` (324), `#registry-and-adapters` (550),
    `#review-loop-and-timeline` (1043); `project_records_default`'s comment (1267-1273); change log;
    `script_reference.md`. Skills: `onboard-project` (515, 771), `audit-project` (501), `design-discussion`
    (123), `run-issue` (1402) drop "not yet honoured".

**Tests (on Part 2's sandbox).** Assertions that change: `test_project_file.sh` 358-359 ((project, untracked)
exit 3 → 0, no "not yet honoured"), 511 (inside another repository: 3 → `check` 4, 1c), 517 (once cloned:
3 → 0), 544-564 (`get` answers for a workspace-repo file, `check` exits 4), 1489 (dashboard warns with the
disk reason, never "not yet honoured"); `test_register_project.sh` 371 (stored; outside/project still
refused); `test_project_integration_audit.sh` 390-391 (no registration note). New: `test_project_file.sh`
file rule 1a via `set`, `check` and registration (same text), disk refusals 1b-1f via `check` (exit 4),
`set` (1e/1f refuse, 1b-1d warn) and `get test` (answers); 1d with a refusing home; 1e with a malformed
other file (skipped, no recursion); audit `records-refused`/`records-not-usable`. `test_resolve_work_plans_dir.sh`:
B per combination, parent root, every refusal, and a broken registry from a workspace folder refused with
"the workspace's included" and "make validate". `test_records_write_gate.sh` (F1); `test_progress_append.sh`,
`test_issue_review_entry.sh`, `test_review_code_convergence.sh` (untracked/repo commit, private refusal);
`test_plan_correlation.sh` (ADR-0025 key); `test_project_registry.sh`, `test_worktree_create.sh`
(exclusion); `test_merge_pr_gate.sh` (#727 refusal); `test_project_integration_audit.sh` (F5);
`test_cross_model_review.sh` (override wins); `test_skill_paths.sh` (review-plan, sitrep, triage-reviews
call `records_file`, no hand-built path).

**Acceptance.** Every suite passes. A scripted run on a throwaway single-repository project with no forge,
for (outside, untracked), (outside, repo) and (project, untracked): plan, append, `review-plan --issue`
finds the plan, dispatch `next`. project11 stays on (project, project).

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/tests/_records_sandbox.sh`, `test_records_sandbox.sh`, 16 suites | Part 2 |
| `.agent/scripts/_project_registry.sh` | file rule; disk rule; exclusion helper; drop refusal, exit 3, constant |
| `.agent/scripts/_resolve_work_plans_dir.sh` | lookup via settings; `records_tracking`; write rule; registry message |
| `.agent/scripts/project_setting.sh`, `register_project.sh`, `dashboard.sh`, `registration_verify.sh`, `project_integration_audit.sh` | both rules per step 3 |
| `.agent/scripts/progress_append.sh`, `review_progress.sh`, `merge_pr.sh`, `worktree_create.sh` | steps 6-9 |
| `docs/decisions/0025-*.md`, `0013-*.md`; `principles_review_guide.md`, `script_reference.md` | step 7, 11 |
| `.claude/skills/` plan-task, review-plan, sitrep, triage-reviews, run-issue, address-findings, onboard-project, audit-project, design-discussion | steps 6, 7, 9, 11 |
| `docs/design.md` | step 11 |

## Prior Art

`records_owner`, `records_home_root`, `registry_default_instance` (#726); `_records_repo_workspace_reason`;
`wt_ensure_exclusion`; the sandboxes in `test_dispatch_phase.sh` and `test_records_owner` in
`test_resolve_work_plans_dir.sh` (350); ADR-0014 as a scoped exception to ADR-0013. Rejected: an
environment override of the registry location; symlinking outside records into the worktree (#437 refuses
symlinks); creating a missing `location_path`.

## Serves

Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target).

## Design Picture

Part 2: no change. Part 3 alters `docs/design.md#worktrees`, `#sessions-and-roots`, `#registry-and-adapters`,
`#review-loop-and-timeline` in the same PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Four sections, the default's comment and the change log with Part 3 |
| Only what's needed | No cross-repository gate walk (#727); several repositories left to #737 |
| Put each thing at the level it applies to | File rule judges the file; disk rule the machine; ownership is `records_owner`'s |
| A change includes its consequences | Every caller of the rule and every changed assertion named (step 3, Tests) |
| Test what breaks | Part 2 first so Part 3's suites never read the real registry |
| Verify before claiming | Lines checked against main e26f1901 |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 / 0008 | Yes | Entries through `progress_append.sh`; ADR-0025 and a cross-reference addendum |
| 0014 | Yes | Handoff and exit contract carry the looked-up path |
| 0016 | Yes | Records location counts as the root's own (named bend) |
| 0017 | Yes | Design updated with Part 3 |
| 0011/0012 | Yes | Several-repository types keep (project, project) (1a, #737) |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Records location | callers, committers, readers in skills, audit, tests | Yes |
| Settings accepted | setting, registration, dashboard, verify, audit, onboarding, design | Yes |
| Registry read in every records call | sandbox (Part 2); fail-closed message | Yes |
| Plan key for untracked records | ADR-0025, 0013 addendum, plan-task, plan-sha | Yes |
| Merge gate reading elsewhere | #727 | No, follow-up there |
| Outside records for several repositories | #737 | No, follow-up there |

## Open Questions

- None for the owner. Host decisions open to veto: `check` exit 4 for "valid file, not usable here";
  `set` storing with a warning for 1b-1d but refusing 1e/1f; the workspace-repo refusal moving from the
  file rule to the disk rule (so `get` answers); refusing, not creating, a missing `location_path`; the
  12-hex content hash. Still provisional (owner, 2026-10-13): the default combination and layout.

## Estimated Scope

Three pull requests: Part 1 done (#733); Part 2 the sandbox (tests only); Part 3 the behaviour change.
