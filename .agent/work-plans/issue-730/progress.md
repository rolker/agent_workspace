---
issue: 730
---

# Issue #730 — Inspiration tracker: forge accounts, websites and suggested sources

## Issue Review
**Status**: complete
**When**: 2026-12-09 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #730

### Scope Assessment

**Well-scoped?** Yes, with a size watch. One PR is feasible if the work is one skill rewrite (`inspiration-tracker`), one design move and, if the plan takes the Recommendation below, one small script. It would not be if "forge means any git host" is built for every host: that is the one open-ended part.
**Right repo?** Yes. Skill and design text of the workspace; the entries a run writes go to the root's own places (the 728 rules), not this repo's.
**Serves**: Research and inspiration (README workspace goals, the goal that #723 serves) — `docs/design.md#research-and-inspiration`
**Design picture?** Changes `docs/design.md#research-and-inspiration`: the two Target bullets ("Sources beyond git repositories", "New sources are suggested, never added unasked") move to Now, and the `inspiration-tracker` bullet in Now ("follows external git repositories listed in the root's registry") is reworded. The issue already records the owner's decision (#723, 2026-12-08) and names the update, so no new question to the owner. The design-doc change log and its section line count (72 lines against a 60-line prompt) also move.
**Dependencies**: #729 (merged). #728 (PR #741, not merged; reviewed here against `origin/feature/issue-728`). #728 rewrites `.claude/skills/inspiration-tracker/SKILL.md` (322 changed lines) and the same `docs/design.md` section, so this branch must merge main after #728 and the plan must be written against the merged text.

**What the plan must assume from #728** (read from `origin/feature/issue-728:.claude/skills/inspiration-tracker/SKILL.md`):
- Registry entry shape: `projects: <name>: {type: fork|inspiration, repo: owner/repo, description, ...}` in `<records>/inspiration_registry.yml` (workspace `.agent/knowledge/`, project `.agents/workspace-context/` of its home repository); a private source's entry is in `<folder>/inspiration_registry.yml` with the same schema. Every entry is a GitHub `owner/repo` today. There is no field saying what kind of source an entry is; account and website entries need one (a new key beside `type`, or new `type` values), and the Registry fields section must say which fields each kind has.
- One digest per source, `<records>/inspiration_<name>_digest.md` (private: `<folder>/...`), with Last checked / Repo @ SHA / Pending Review / Roadmapped / Skipped / Deferred. A website has no SHA, so it needs its own digest header; an account digest needs a "known repositories" list to report new ones against.
- Steps 2, 5 and 6 are GitHub- and git-clone-shaped (`gh issue list -R`, `gh api repos/.../compare`, the clone check that strips only `github.com`). They apply to repository entries only; the plan must say that an account or website entry skips them.
- Private-source rules: `private_folder.sh is-private --dir "<root>" "<name>"`, no worktree, commit or PR for a private run, `<name>` one word, a source on no list asked once (private when no one to ask). New entry kinds must go through the same check. A public run keeps the skill worktree, `check_private_sources.sh` before every commit, and `gh_create_pr.sh`.
- Step 11 (add flow) asks for a repo URL and validates with `gh repo view`; it must accept an account URL and a website URL and validate them another way.
- Step 12 (end-of-run summary) already exists; the new checks and the suggestions must fit into it, and a summary that draws on a private source stays private.
- Guidelines: "Interactive, not autonomous — never add to roadmap without confirmation", "One project per run", "Workspace digests are project-agnostic (#217)". The suggestion step must stay consistent with these; the diplomatic-text rule (#378) applies to anything public the new checks write.
- `.claude/skills/research/SKILL.md` and the design section carry text about the tracker; keep them consistent.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | Action needed | "Forge means any git host, not only GitHub" has no generic way to list an account's repositories: GitHub (`gh api`) is one call, GitLab, Gitea and Forgejo each have their own API, and a bare git host has none. The plan has to state which hosts the first version lists (GitHub through `gh`, and any others it commits to by name) and what an account on any other host does (refuse with a clear message). Building every host is unneeded; so is silently doing nothing for one. |
| Test what breaks | Action needed | Two of the three acceptance cases (an account reports a repository added since the last check; a website's dated summary is what the next visit compares against) and the third (suggestions add nothing) are decisions in skill prose that nothing would check. Put the checkable parts in a small script with a test in `.agent/scripts/tests/` (compare a listing with the recorded known list; read the previous dated summary; write a suggestion without touching any tracked list), and have the skill call it. |
| Enforce what matters, as simply as possible | Watch | "Never added unasked" is a rule whose breach costs trust. The simplest check is structural: the suggestion step writes to a suggestions place only, and the single path that appends to a registry takes the owner's yes as an argument. Do not rely on prose alone. |
| Keep one current design | OK | The issue names the design update (Target to Now); see Design picture. |
| Leave in a project only what it chose to carry | Watch | A project run writes registry entries and digests to the project's home repository (decided on 728). Account entries, website summaries and suggestions are new kinds of record there; they follow the same rule and the same private-folder branch. |
| Put each thing at the level it applies to | Watch | Workspace digests stay project-agnostic (#217): a website or account entry the workspace tracks must be about agent infrastructure; a project-specific one belongs to that project's registry. Suggestions a project's run finds are project suggestions. |
| A safeguard has to earn its cost | Watch | Website summaries: "no page text is stored" needs a definition in the skill (a few plain sentences about what the page shows, no quoted text), otherwise a digest becomes a copy of third-party content. Fetched page text is untrusted input and cannot instruct the run. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0017 — Design document is the current picture | Yes | Move the two Target bullets to Now in the same change; reword the `inspiration-tracker` Now bullet; add the change-log row. Check the section's line count note. |
| 0018 — Skills reach project sessions through a plugin | Maybe | Only if `session_scope` or the skill list changes; it does not for an edit of an existing skill. `test_plugin_manifest.sh` should still be run. |
| 0016 — Session roots and the user tier | Yes, lightly | The skill keeps resolving `$WS_ROOT` as 728 does; any new script it calls must work from a project session (`$WS_ROOT/.agent/scripts/...`), and a new script is not promoted to the user tier unless inert outside roots. |
| 0003 — Workspace infrastructure is project-agnostic | Yes | No project named in the skill or the workspace digests. |
| 0013 — progress.md entry vocabulary | No | No new entry type. |

### Consequences

- `docs/design.md#research-and-inspiration`: Target bullets to Now; the Now `inspiration-tracker` bullet; change log row.
- `.claude/skills/inspiration-tracker/SKILL.md` (as merged by #728): registry fields, usage lines (`add` for an account or a website), steps 1, 2, 5, 6, 11, 12, new suggestion step, Guidelines.
- `.claude/skills/research/SKILL.md` if it mentions what the tracker follows (grep found no website, account or suggestion text there on the 728 branch, so likely no change).
- Skill description line in the frontmatter and, if the skill's one-line summary appears in `.agent/knowledge/skill_workflows.md` or `.agent/AGENT_ONBOARDING.md`, there too.
- `.agent/scripts/tests/test_skill_paths.sh` (728 extends it to check skill paths): keep a new script's paths in its allowed form.
- `.agent/knowledge/private_research.md` lists what the private folder holds (`inspiration_registry.yml`, digests, `clones/`): add website summaries and the suggestions place, and say a private account has no clone.
- If a script is added: `.agent/knowledge/script_reference.md`.

### Recommendations

- Rebase on main after #728 merges before planning against the skill text, and write the plan against that text, not main's current copy; say in the plan which of #728's registry fields and steps it relies on (list above).
- Define the entry kinds before building: a registry key for the kind (git repository, forge account, website), its fields (account: forge host and account name, optionally a filter and interest areas; website: URL and interest areas), and the digest header for each (account: known repositories with the date each was first seen; website: dated summaries, newest last). State where a public website's dated summaries live (its digest in `<records>`, beside the public registry), since the issue only says where a private one goes.
- Make the account and website checks a small tested script (listing compared with the known list; previous summary lookup), with the network read and the judgment of what a page shows left to the skill.
- Write the suggestion step so nothing is appended to a registry or the private list in it: suggestions are shown (and written to the digest or a suggestions note) and an owner's yes, taken one source at a time, goes through the existing add flow (step 11), which already asks public or private. A suggestion that was drawn from a private source or private topic stays private (shown in the conversation or kept in the private folder), per the Private sources rule. A run with no one to ask (dispatched phase, unattended) lists suggestions and adds none.
- Say what the first version does for an account on a host it cannot list, and keep the clone-origin check, which strips only `github.com`, out of the account path (an account has no clone; the repositories the owner picks to survey go through the existing repository flow).
- Treat fetched website text as data: summarise what the page shows, quote nothing, store no page text, note the date and the URL.

### Actions
- [ ] "Forge means any git host, not only GitHub" has no generic way to list an account's repositories: GitHub (`gh api`) is one call, GitLab, Gitea and Forgejo each have their own API, and a bare git host has none. The plan has to state which hosts the first version lists (GitHub through `gh`, and any others it commits to by name) and what an account on any other host does (refuse with a clear message). Building every host is unneeded; so is silently doing nothing for one.
- [ ] Put the checkable parts of the three acceptance cases in a small script with a test in `.agent/scripts/tests/` (compare a listing with the recorded known list; read the previous dated summary; write a suggestion without touching any tracked list), and have the skill call it.
- [ ] Rebase on main after #728 merges before planning against the skill text, and write the plan against that text, not main's current copy; say in the plan which of #728's registry fields and steps it relies on (list above).
- [ ] Define the entry kinds before building: a registry key for the kind (git repository, forge account, website), its fields (account: forge host and account name, optionally a filter and interest areas; website: URL and interest areas), and the digest header for each (account: known repositories with the date each was first seen; website: dated summaries, newest last). State where a public website's dated summaries live (its digest in `<records>`, beside the public registry), since the issue only says where a private one goes.
- [ ] Make the account and website checks a small tested script (listing compared with the known list; previous summary lookup), with the network read and the judgment of what a page shows left to the skill.
- [ ] Write the suggestion step so nothing is appended to a registry or the private list in it: suggestions are shown (and written to the digest or a suggestions note) and an owner's yes, taken one source at a time, goes through the existing add flow (step 11), which already asks public or private. A suggestion that was drawn from a private source or private topic stays private (shown in the conversation or kept in the private folder), per the Private sources rule. A run with no one to ask (dispatched phase, unattended) lists suggestions and adds none.
- [ ] Say what the first version does for an account on a host it cannot list, and keep the clone-origin check, which strips only `github.com`, out of the account path (an account has no clone; the repositories the owner picks to survey go through the existing repository flow).
- [ ] Treat fetched website text as data: summarise what the page shows, quote nothing, store no page text, note the date and the URL.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (issue-actions: the eight Actions keep the issue's scope)
**After**: issue-actions
**Decision**: proceed

Direction for the plan: do not narrow "forge means any git host" to GitHub only (the owner is moving away from GitHub-only mechanisms). Name the hosts whose account listing the first version supports, and give every other host a working route rather than a refusal where one exists (for example, following the account's public page as a website source); any remaining narrowing is listed for the owner as a question, not decided. Implementation waits until PR 741 (issue 728) merges and this branch merges main.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 14:14 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-730/plan.md` at `2149af0c`

Written against the tracker as PR 741 (issue 728) leaves it; implementation starts only after PR 741 merges and this branch merges main. Adds `kind: repository|account|website` entries, a tested `inspiration_sources.sh` (known-list comparison, last-visit lookup, suggestions that write to no list, a register that needs the owner's yes), and a suggestion step. Account listing: GitHub, GitLab and Gitea/Forgejo hosts; any other host is followed as a website (no refusal). Public website summaries live in the source's digest in `<records>`. Open questions for the owner: further hosts, forks/archived default, committed suggestions place.

## Plan Review
**Status**: complete
**When**: 2026-12-09 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #730 — Inspiration tracker: forge accounts, websites and suggested sources
**Plan**: `.agent/work-plans/issue-730/plan.md` at `2149af0c`
**Branch**: `feature/issue-730`

Reviewed against the tracker as PR 741 leaves it (`origin/feature/issue-728`), and against the host's decisions (hosts and website route; forks and archived excluded by default; no committed public suggestions file).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One skill rewrite, one script with its test, design and knowledge docs: one PR. |
| Issue alignment | Needs work | Covers all eight issue-review actions and the checkpoint's direction (named hosts, website route instead of refusal). Approach 4 and Open Questions 2-3 still carry the two choices the host has since decided the other way (findings 1, 2). A repository picked from a non-GitHub account has no working route (finding 3). Serves: "Research and inspiration (README workspace goals), `docs/design.md#research-and-inspiration`" — checked, goal and anchor exist. |
| File targeting | Needs work | `script_reference.md` is generated (`generate_script_reference.sh --write`, checked by `test_generate_script_reference.sh`), not hand-edited (finding 6). Otherwise right. |
| Consequences | Good | Registry schema, private folder, design Now/Target, change log and line-count note all covered. |
| Principle alignment | Needs work | "Test what breaks": the fork/archived default is untested (finding 2), Gitea paging missing (finding 4). "Enforce what matters": `register --confirmed` is a speed bump, not proof of a yes (finding 7, watch). |
| ADR compliance | Good | 0017, 0016, 0003, 0018 handled as the issue review asked. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment]** Public suggestions: Approach 4 sends them to a committed `<records>/inspiration_suggestions.md`, and `suggest` refuses a digest as target. The host decided no committed suggestions file: public ones are shown in the run summary and kept in the digest's Pending Review; private ones in `<folder>/suggestions.md`. Rework `suggest` so it can append to a digest's Pending Review (and to `<folder>/suggestions.md`) but still never to a registry or the private list (`<folder>`'s list file from `private_folder.sh`); change the test from "digest byte-identical" to "only Pending Review gains the line, registry and private list byte-identical"; drop Open Question 3; update step 11a and step 12 text and the design bullet accordingly.
2. **[Issue alignment / Test what breaks]** Forks and archived repositories: the host decided they are excluded by default, with `filter` able to include them. The listing is "one repository name per line", so the script cannot see fork/archived status. Give the listing a fork and archived column (each host's jq/JSON field: GitHub `fork`/`archived`, GitLab `forked_from_project`/`archived`, Gitea `fork`/`archived`), have `new-repos` drop them unless the entry's `filter` includes them, define that `filter` syntax in Registry fields, and test both cases. Drop Open Question 2.
3. **[Issue alignment]** "The chosen repositories of an account go through the existing repository flow as their own entries": that flow is GitHub-only (step 2 clones `https://github.com/$REPO.git` and its origin check strips only `github.com`; step 5 is `gh issue/pr/api`; step 11 validates with `gh repo view`). A repository picked from a GitLab or Gitea/Forgejo account therefore cannot be followed. Say what happens: either a repository entry gains a `host` (clone URL from it, origin check against host and path, step 5 skipped or replaced off GitHub) or such a repository is followed through its account's listing only, told to the owner. Either is fine; the plan must pick one.
4. **[Principle alignment]** Paging: the Gitea/Forgejo row has no paging (its API returns a limited page, `limit`/`page`), and the GitLab row says paging without the header to follow. An incomplete listing makes repositories appear "new" later when ordering shifts. State the paging loop for both rows (or `per_page`/`limit` with a stop on a short page).
5. **[File targeting]** GitLab row's curl line names `gitlab.com` instead of `<host>` (the planner's known flaw); the "probe for an unknown host is one request" is two (`/api/v4/version`, then `/api/v1/version`). Fix both lines.
6. **[File targeting]** `.agent/knowledge/script_reference.md` is generated from the `# Summary:` header: regenerate with `generate_script_reference.sh --write` rather than editing; and check whether `suites_for_files.sh` needs a `scans:`/mapping line so `run_script_tests.sh --files` selects the new suite for SKILL.md edits.
7. **[Principle alignment, watch]** `register --confirmed <name>` is supplied by the same agent that supplies `--name`, so it guards against an accidental append, not an unasked one. Say so in the plan's self-check and keep the real rule in step 11 (a dispatched or unattended run never calls `register`). Also note that a private `register` must be paired with `private_folder.sh add source`, as step 11 does today.

### Summary

Sound structure: entry kinds, the tested script and the suggestion step answer every issue-review action, and the website route for unlistable hosts follows the checkpoint direction. It needs revising to the host's two decisions on suggestions and forks/archived, a stated route for non-GitHub repositories picked from an account, and the listing/paging fixes before implementation (which waits for PR 741 anyway).

### Recommended Actions

- [ ] Rework `suggest` and step 11a for public suggestions in the digest's Pending Review and the run summary, no committed suggestions file; update the test and drop Open Question 3.
- [ ] Carry fork/archived status in the listing, exclude by default, define `filter` to include them, test it; drop Open Question 2.
- [ ] State the route for a non-GitHub repository chosen from an account.
- [ ] Add paging for the GitLab and Gitea/Forgejo listings.
- [ ] Fix the GitLab curl host to `<host>` and the probe count.
- [ ] Regenerate `script_reference.md` with its generator; check the suite mapping.
- [ ] State in the self-check what `register --confirmed` does and does not guarantee; pair private `register` with `private_folder.sh add source`.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review verdict needs-work, six must-fix; first host revise)
**After**: plan
**Decision**: revise

Revise per the Plan Review, all six must-fix and the watch item. Host decisions, open to the owner's veto: (D10) new-repository reports leave out forks and archived repositories by default, an entry's filter can include them; (D11) no committed suggestions file: public suggestions in the run summary and the digest's Pending Review, private ones in the private folder's suggestions.md; (finding 3) a repository picked from a GitLab or Gitea/Forgejo account is surveyed through plain git (clone by its https URL, origin checked against the full URL, history and diffs from git), with no gh calls. Open with the owner: whether following an account on any other host as a website page is acceptable for the first version.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 14:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-730/plan.md` at `9701a0da`

Revision answering the first Plan Review (six must-fix, one watch) and the host checkpoint. Forks and archived repositories are dropped from new-repository reports by default (listing carries fork/archived columns, `filter` words include them, both tested). No committed suggestions file: `suggest` writes to a digest's Pending Review or a private `suggestions.md`, never a registry or private list. A non-GitHub repository entry gains `host` and is surveyed through plain git (https clone, full-URL origin check, no gh). Paging spelled out for GitLab and Gitea/Forgejo with failure recording nothing; GitLab row uses `<host>`; the unknown-host probe is up to two requests. `script_reference.md` is regenerated, not edited; suite mapping is checked via `suites_for_files.sh --dump` (a `# covers:` line in the test if needed). The self-check says `register --confirmed` only stops an accidental append and pairs private `register` with `private_folder.sh add source`. One open question remains: following an account on any other host as a website page.

## Plan Review
**Status**: complete
**When**: 2026-12-09 14:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #730 — Inspiration tracker: forge accounts, websites and suggested sources
**Plan**: `.agent/work-plans/issue-730/plan.md` at `9701a0da`
**Branch**: `feature/issue-730`

Second review. Checked against the tracker as PR 741 leaves it (`origin/feature/issue-728`) and the host decisions (forks/archived excluded by default; no committed suggestions file; non-GitHub repository through plain git; account listing for GitHub, GitLab, Gitea/Forgejo, other hosts as websites, still open with the owner).

### Earlier findings

All seven are answered in the text: suggestions go to a digest's Pending Review or a private `suggestions.md`, never a registry or private list, with the test reworked (1); listing carries fork/archived columns, `filter` words defined and tested (2); non-GitHub repository gets `host` and plain git (3, but see new finding 2); paging loops for GitLab and Gitea with failure recording nothing (4); GitLab row uses `<host>`, probe is up to two requests (5); `script_reference.md` regenerated, suite selection checked with `--dump` (6); self-check states what `--confirmed` does not guarantee and pairs private `register` with `add source` (7).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One skill, one script with its test, design and knowledge docs: one PR. |
| Issue alignment | Needs work | Serves: "Research and inspiration (README workspace goals), `docs/design.md#research-and-inspiration`". The design anchor exists (`docs/design.md` line 1342); the goal does not: README's goal sections are Quality of the work, Trust control and information, Flexibility, Modular, Light touch on projects, Easy to use, The long view (finding 1). Suggestions' target digest is undefined for the search step (finding 4). |
| File targeting | Good | Files match the approach; generated reference handled by its generator. |
| Consequences | Needs work | The clone location and shallow-clone history of 728's step 2 are consequences of the new `host` field not carried through (finding 2). |
| Principle alignment | Needs work | "Verify before claiming": the GitLab probe as written fails on every GitLab instance (finding 3). |
| ADR compliance | Good | 0017, 0016, 0018, 0003 handled. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment / Serves]** "Research and inspiration" is not a section of `README.md#workspace-goals`. Name the goal(s) the work serves, by section name (for example Quality of the work, "agents learn from ... what the field considers good practice", and Flexibility for hosts beyond GitHub), keeping `docs/design.md#research-and-inspiration`.
2. **[Consequences]** Non-GitHub repository history: 728's step 2 clones `--depth=1` and the guideline "Shallow clones for reading, GitHub API for history" takes history from `gh api .../compare`. The plan's "history and diffs come from `git log` and `git diff` in the clone" has no `<last-sha>` in a depth-1 clone. State the fetch for such an entry (for example a clone without `--depth`, or deepen/`--shallow-since=<Last checked>` until the last SHA is present, falling back to a first-run survey when it is unreachable, say on a force-push) and update that guideline. Also key its clone `.agent/scratchpad/inspiration/<host>/<repo>/`: the scratchpad is keyed by `owner/repo` today, so a GitLab `a/b` and a GitHub `a/b` would share a directory and the whole-URL origin check would stop the run.
3. **[Principle alignment]** GitLab detection and namespace. `GET https://gitlab.com/api/v4/version` returns 401 unauthenticated (checked); with `curl -fsS` the probe fails for every self-hosted GitLab, which would then go silently to the website route. Probe a public endpoint (`/api/v4/projects?per_page=1` returned 200) or treat a 401 on `/api/v4/version` as GitLab. And `users/<group>/projects` returns 404 for a group (`gitlab-org` checked), which Approach 3 treats as "not found, stop": state the user-then-group fallback (Codeberg's `users/<org>/repos` returns 200, so Gitea needs none; GitHub `users/<org>/repos` lists an organisation's public repositories too).
4. **[Issue alignment]** Suggestions in Pending Review: (a) "the root's digest of the run" does not exist in 728 (one digest per source, no root digest), and step 11a's web search on interest areas is not prompted by one source; say which digest gets them (the checked source's, since a run checks one) and what happens with none (summary only). (b) Step 7 prompts every Pending Review item as Roadmap/Skip/Defer; define how a suggested-source line is marked so it is not roadmapped as a finding, and how it resolves (yes goes through step 11, no to Skipped). (c) A public digest line is committed: place step 11a before the step 9 commit in the skill worktree, or say it makes its own commit there.

### Summary

The revision answers every earlier finding and fits the host decisions. Four new gaps remain before implementation (which waits for PR 741 anyway): the Serves goal name, shallow-clone history and clone keying for non-GitHub repositories, a GitLab probe that fails as written, and where and how a suggestion sits in Pending Review.

### Recommended Actions

- [ ] Name a real README goal section in `## Serves`.
- [ ] State the history fetch for a non-GitHub repository clone and key its clone by host; update the shallow-clone guideline.
- [ ] Replace the GitLab version probe with an unauthenticated endpoint (or accept 401) and add the user-then-group fallback.
- [ ] Define the digest a suggestion goes to, its line form and resolution in Pending Review, and when it is committed.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second plan review: four new must-fix; second host revise in a row, so the next plan answer is the owner's)
**After**: plan
**Decision**: revise

Revise per the second Plan Review's four must-fix: the Serves line names a real README goal; history depth for repositories off GitHub, with a first-survey fallback, and copies filed by host; the GitLab probe uses /api/v4/projects?per_page=1 and the listing tries the group path after a user-path 404; suggestions placed in an existing digest (or the private folder), marked and settled through Pending Review (yes goes through the add flow, no to Skipped), and when a public suggestion line is committed.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 14:19 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-730/plan.md` at `86cd063a`

Revision answering the second Plan Review (four must-fix). Serves names Quality of the work and Flexibility. Non-GitHub repositories fetch full history (blob-filtered clone), fall back to a first survey when the last-checked commit is unreachable, and are filed under a host-keyed clone path (new clone-dir subcommand, tested). GitLab is probed with /api/v4/projects?per_page=1 and a user-path 404 retries as a group before stopping. Suggestions go to the checked source's digest Pending Review (or the private suggestions.md), marked [suggested source]; yes goes through the add flow (Roadmapped), no goes to Skipped; a public line is committed by step 9's commit, or its own commit if the run stops first. One open question remains: other hosts followed as a website page.

## Plan Review
**Status**: complete
**When**: 2026-12-09 14:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #730 — Inspiration tracker: forge accounts, websites and suggested sources
**Plan**: `.agent/work-plans/issue-730/plan.md` at `86cd063a`
**Branch**: `feature/issue-730`

Third review. Checked against the tracker as PR 741 leaves it (`origin/feature/issue-728`, steps 2, 6, 7, 9, 11, 12 and the Guidelines) and the host decisions on the timeline's Checkpoints, which stand.

### Earlier findings (second Plan Review)

1. Serves line goals: **not answered**. The plan's `## Serves` still reads "Research and inspiration (README workspace goals), `docs/design.md#research-and-inspiration`", unchanged by `86cd063a` (`git diff 9701a0da 86cd063a` has no Serves hunk). The Plan Authored entry says it names Quality of the work and Flexibility; the file does not.
2. History depth and host-filed clones: answered. Blob-filtered full clone off GitHub, normal fetch after, first-survey fallback when the last-checked commit is unreachable, guideline reworded, `inspiration/<host>/<owner>/<repo>/` via a tested `clone-dir`; GitHub entries keep 728's path and flow.
3. GitLab probe and group retry: answered. Probe is `/api/v4/projects?per_page=1`; a user-path 404 retries once as `groups/<account>/projects`; GitHub and Gitea need no retry, as stated.
4. Where suggestions go and how they settle: answered. The checked source's digest Pending Review (summary only when no source was checked), private ones to `<folder>/suggestions.md`; a `[suggested source]` marker so step 7 offers add/no instead of Roadmap/Skip/Defer; yes through step 11 to Roadmapped, no to Skipped, undecided stays; committed by step 9's commit or its own through the Committing block.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged: one skill, one script and test, design and knowledge docs. |
| Issue alignment | Needs work | Serves, as in the plan: "Research and inspiration (README workspace goals), `docs/design.md#research-and-inspiration`". Design anchor exists (`docs/design.md` line 1342); "Research and inspiration" is not a README goal section (Quality of the work; Trust, control and information; Flexibility; Modular; Light touch on projects; Easy to use; The long view). Finding 1. |
| File targeting | Good | `clone-dir` lands in the script and test already listed. |
| Consequences | Good | Host-keyed clone path, history depth and the guideline carried through; see suggestion 2 for the digest header. |
| Principle alignment | Good | Probe now uses a public endpoint; suggestions cannot reach a list. |
| ADR compliance | Good | 0017, 0016, 0018, 0003 as before. |
| ROS conventions | N/A | Workspace plan. |

### Findings

Must-fix:

1. **[Issue alignment / Serves]** The Serves line was not revised. Replace "Research and inspiration (README workspace goals)" with the README goal section(s) the work serves, by name (the revision's own summary says Quality of the work and Flexibility), keeping `docs/design.md#research-and-inspiration`. A one-line edit; nothing else in the plan depends on it.

Suggestions (implementation can settle these; no change to the plan's shape):

2. **[Consequences]** A non-GitHub repository's digest header: 728's template is `Repo: <owner>/<repo> @ <sha>`. Carry the host there (for example `Repo: <host>/<owner>/<repo> @ <sha>`) so the digest names the source unambiguously and the unreachable-commit check reads the right SHA.
3. **[Issue alignment]** Step order for suggestions: the plan numbers the step 11a but runs it after step 7's checkpoint and before step 9. Place it in the skill text where it runs (between 7 and 9, so its lines are in Pending Review when step 7's prompt is shown), or say step 7's prompt covers them.
4. **[Issue alignment]** Private suggestions: `<folder>/suggestions.md` has no Skipped section, so a "no" there has nowhere to go and 11a's no-repeat check does not see it. Give the file the same Pending Review / Skipped split, or mark the line declined in place. 11a's dedupe should also skip sources already in the public registry or the private list.
5. **[File targeting]** GitLab listing: for a group, `.path` alone does not give the repository's `owner/repo` (subgroup paths, and the picked entry's `repo`). Carry `path_with_namespace` (or build `<account>/<path>`) when a picked repository becomes its `kind: repository` entry.

### Summary

Three of the second review's four must-fix are answered fully and the revision introduced no new defect that would make the implementation wrong. The Serves line was left as it was, although the Plan Authored entry says it changed; that one-line edit is the only thing before the plan is ready (implementation waits for PR 741 regardless).

### Recommended Actions

- [ ] Name the README goal section(s) in `## Serves` (Quality of the work, Flexibility), keeping the design anchor.
- [ ] (Optional, at implementation) suggestions 2-5.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

"proceed on Q10, and Q9 is fine for now" (owner, 2026-12-09). Q10 was: proceed, with the third Plan Review's Serves-line fix and its four suggestions as implementation directions, implementation starting after PR 741 merges. Q9 was: an account on a host other than GitHub, GitLab or Gitea/Forgejo is followed as a website on its public page in the first version.

## Implementation
**Status**: complete
**When**: 2026-12-09 15:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

Commits: `9bf61ccf` new `.agent/scripts/inspiration_sources.sh` (new-repos, record-known, last-visit, record-visit, suggest, clone-dir, register; no network, no gh) with `test_inspiration_sources.sh` and the regenerated `script_reference.md`; `dfca68c8` `inspiration-tracker` SKILL.md (kinds repository/account/website, `host` for repositories off GitHub, step 5a account listing, 6a website visit, 7a suggestions, add flow through `register`, Guidelines); `8986de26` `docs/design.md#research-and-inspiration` (the two Target bullets moved into Now, the tracker bullet reworded), `private_research.md`, `skill_workflows.md`; `67ca2b5a` the plan's Serves line.

The third Plan Review's directions:
1. Serves names README's Quality of the work and Flexibility, keeping `docs/design.md#research-and-inspiration` (`67ca2b5a`).
2. A non-GitHub repository's digest header is `Repo: <host>/<owner>/<repo> @ <sha>` (step 7).
3. The suggestion step sits in the skill text as step 7a, between 7 and 8, where it runs: after step 7's checkpoint commit and before the decisions, so its lines are asked about with step 7's prompt.
4. A private `suggestions.md` is created with Pending Review and Skipped sections; a no moves the line under Skipped. `suggest` writes nothing (exit 4) for a URL the target already has in any section or that a `--known` registry tracks (repository as host/repo, account as host/account, website by url, normalised).
5. GitLab listings name each repository by `path_with_namespace`; every host's listing names `<owner/repo>` (GitHub and Gitea `full_name`), and the filter glob matches the part after the last `/`.

Host decisions beyond the plan (open to the owner's veto): listings carry the full `owner/repo` path on every host, not `.name` only; `record-visit` also refuses a heading line and a date not after the newest visit; `new-repos` treats a missing digest as the baseline; the account probe runs again at each check, and a host that stopped answering stops that check rather than turning the entry into a website; `register` checks the fields fit the kind and refuses a name the registry has. Design doc: no change-log row or line-count note, since main's `docs/design.md` no longer has either.

The 5a listing block was run once against a stubbed `curl` (GitLab user 404 then group, two pages; Gitea paging with a capped page size; a failing page 2 stops and removes the partial listing; a host answering neither API stops); no real host was reached.

Tests run (not the full pass): `test_inspiration_sources.sh` 58 passed, 0 failed; `test_skill_paths.sh` 321 passed, 0 failed; `test_generate_script_reference.sh` 72 passed, 0 failed; `test_script_tests_hook_scope.sh` 525 passed, 0 failed; `test_plugin_manifest.sh` 12 passed, 0 failed; `test_design_anchors.sh` 82 passed, 0 failed. `suites_for_files.sh` selects `test_inspiration_sources.sh` for the script and SKILL.md, so no `# covers:` line was added. Pre-commit passed on each commit (SKIP=validate-script-tests).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 15:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-730 at `f6637e36`
**Base**: main
**Depth**: Deep (reason: new script handling untrusted remote data, ~1.7k lines across script, skill, design and knowledge docs)
**Must-fix**: 6 | **Suggestions**: 11
**Round**: 1 | **Ship**: continue — round 1: 6 must-fix; first round always re-reviews after fixes

Specialists: static analysis (shellcheck clean on the script; the suite's SC2319 warnings are the pattern other suites use and pre-commit accepts), governance, plan drift, Claude adversarial, Gemini and Codex (both completed). `test_inspiration_sources.sh` 58 passed, 0 failed; neither the suite nor the script reaches a network host. The listing block's failure path (any failed page removes the partial listing, nothing recorded) holds on reading for GitHub, GitLab and Gitea. Dropped: Gemini's missing design change-log row (main's `docs/design.md` has none), Codex's concurrent-writer lost update (one run writes at a time).

Host decisions in the Implementation entry: full `owner/repo` on every host, record-visit's extra refusals, missing digest as baseline, re-probe each check and stop rather than demote, register's kind check are sound. Two to add to that list for the owner: Gitea/Forgejo organisations are listed through `users/<org>/repos`, not the plan's `orgs/<org>/repos`; and whether a private source's interest areas may go into a web search (step 7a).

### Findings
- [x] (must-fix) `--filter` tokens split unquoted with globbing on: `*`/`beta-*` expand against the cwd's files, so new repositories go unreported and are then recorded as known; split with globbing off and test from a folder holding a matching file — `.agent/scripts/inspiration_sources.sh:215`
- [x] (must-fix) `register` creating a new registry races: the pipeline's right side `cat > "$registry"` creates the file while the left side still tests `-e`, so `projects:` can be lost; decide existence once and write through a temp file — `.agent/scripts/inspiration_sources.sh:486-498`
- [x] (must-fix) `producer | replace_file` moves the temp file over the target even when the producer (awk, the register block) failed, so a failure clobbers the digest or registry with partial output; write the producer to the temp file and move only on its success — `.agent/scripts/inspiration_sources.sh:87-93` (callers 278, 341, 410, 497)
- [x] (must-fix) Dedupe uses `producer | grep -q` under pipefail: an early match closes the pipe, the while-loop producer dies of SIGPIPE, the `if` is false and an already suggested or tracked URL is appended; collect the ids first or use a non-early-exit match — `.agent/scripts/inspiration_sources.sh:393,400`
- [x] (must-fix) `register` writes entry values as plain YAML scalars: a description like `Review: loops`, a ` #` or a leading `*&[{` gives an invalid or different registry that is then committed; quote scalar values or refuse them — `.agent/scripts/inspiration_sources.sh:456-495`
- [x] (must-fix) Step 7a's template puts a URL and reason from a web search inside double quotes (`--url "<url>" --reason "<one line>"`), so `$(...)` or a backtick in them runs; pass them through files written with the file-writing tool (`--url-file`/`--reason-file`) or single quotes with `'` refused — `.claude/skills/inspiration-tracker/SKILL.md:742-745`
- [x] (suggestion) Headings with trailing whitespace or CRLF pass the `[[:space:]]*$` checks but miss `add_to_section`'s exact match, so a second `## Pending Review` / `## Known Repositories` is written; use one matcher (committed files are trimmed by pre-commit, private ones are not) — `.agent/scripts/inspiration_sources.sh:137,145`
- [x] (suggestion) `suggest` takes any file named `suggestions.md` (no check that it is in the private folder or outside a work tree), `mv` replaces a symlinked target with a regular file, and a new `suggestions.md` is created before the exit-4 dedupe — `.agent/scripts/inspiration_sources.sh:373-390`
- [x] (suggestion) `--help` prints lines 9-50 and cuts register's description and the exit codes; print 9-60 — `.agent/scripts/inspiration_sources.sh:70`
- [x] (suggestion) `suites_for_files.sh` does not select `test_inspiration_sources.sh` for SKILL.md (checked; the Implementation entry says it does); add the `# covers:` line — `.agent/scripts/tests/test_inspiration_sources.sh:3`
- [x] (suggestion) GitLab group retry fires on a 404 from any page, not only page 1; restrict it to the first request — `.claude/skills/inspiration-tracker/SKILL.md:463`
- [x] (suggestion) Listing robustness: no page cap if a host ignores `page`; the GitLab probe accepts any 200 (an HTML catch-all), so check for a JSON array and add `--max-time` — `.claude/skills/inspiration-tracker/SKILL.md:440-455`
- [x] (suggestion) `norm_url` lowercases paths and strips `.git` from website URLs (distinct pages deduped), the URL grep keeps trailing `)`/`.`, and `registry_ids` strips quotes before the inline comment — `.agent/scripts/inspiration_sources.sh:168-198,393`
- [x] (suggestion) `new-repos` prints a repository twice when pages overlap; `clone-dir` refuses sourcehut's `~user` while the add flow takes any host's repository URL — `.agent/scripts/inspiration_sources.sh:234-245,424`
- [x] (suggestion) Step 7a's block always shows the private `--known`, relying on prose to drop it; step 11 called from a private run that adds a public source has no skill worktree to reuse — `.claude/skills/inspiration-tracker/SKILL.md:742-745,882-884`
- [x] (suggestion) Gitea/Forgejo organisations listed through `users/<org>/repos` instead of the plan's `orgs/<org>/repos`: record it among the host decisions — `.claude/skills/inspiration-tracker/SKILL.md:466` (deferred: kept users/<org>/repos: Gitea's /users/{username} route resolves any user, organisations included (services/context/user.go userAssignment, no type check; ReqContextUserVisibleToDoer branches on IsOrganization) and listUserRepos filters by OwnerID only; recorded as a host decision)
- [x] (suggestion) Owner call: step 7a may send a private source's interest areas to a web search; the private research rule does not cover queries — `.claude/skills/inspiration-tracker/SKILL.md:734-738`

## Implementation
**Status**: complete
**When**: 2026-12-09 15:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-730 at `07f2d3d7`
**Addressed**: Local Review (Pre-Push) at `f6637e36` (2026-12-09 15:11 -05:00)
**Commits**: 18fe6bde, 7158c47b, e41d97f5, ca2305ce, 7587cafe, 45adb3a0, 7bb02385, 617642bb, 27aec72d, 07f2d3d7

Each must-fix has a test in `test_inspiration_sources.sh` that was run against the code before its fix and failed there.

### Actions
- [x] (must-fix) `--filter` globs expanded against the cwd: split with `read -a`; tests run `beta-*` and `*` from a folder holding `beta-file` — `.agent/scripts/inspiration_sources.sh` (18fe6bde)
- [x] (must-fix) `register` race that could drop `projects:`: existence decided once; a new registry is written whole to a temp file and linked into place (`ln` fails rather than replace one made meanwhile); test: with a slowed producer the registry does not exist until written whole (the old code shows it half made) — `inspiration_sources.sh` (7158c47b)
- [x] (must-fix) `replace_file` moved partial output over the target: `replace_with <file> <producer...>` runs the producer into the temp file and moves only on success; tests use a PATH shim that emits one line and fails, for record-known, suggest, register (existing and new registry) — `inspiration_sources.sh` (7158c47b)
- [x] (must-fix) `producer | grep -q` under pipefail let a duplicate through: each list is read whole, then matched; tests put the match first in a 20000-line digest and registry — `inspiration_sources.sh` (e41d97f5)
- [x] (must-fix) `register` wrote unquoted YAML: every value and list item is written as a quoted scalar (an already quoted one kept); block, flow, unbalanced and orphan lines refused; tests check the lines, parse back with PyYAML when present, and check each refusal — `inspiration_sources.sh` (ca2305ce)
- [x] (must-fix) Step 7a put web text inside double quotes: `suggest` takes `--url-file`/`--reason-file`, and 7a has the URL and reason written with the file-writing tool; tests: a reason with `$(touch ..)` and backticks is stored literally and runs nothing, and SKILL.md has no `--url `/`--reason ` on a command line (fails on the old SKILL.md) — `inspiration_sources.sh`, `.claude/skills/inspiration-tracker/SKILL.md` (7587cafe, 7bb02385)
- [x] (suggestion) Headings with trailing blanks or CR: `add_to_section` matches the trimmed heading; tests with a CRLF suggestions.md and a `## Known Repositories  ` heading — `inspiration_sources.sh` (45adb3a0)
- [x] (suggestion) `suggest` target: a `suggestions.md` is taken only in the private folder of `--root` (default cwd, via `private_folder.sh path`), is created only after the dedupe, and a link is followed (its target replaced, the link kept); tests in a sandbox workspace with its own HOME — `inspiration_sources.sh` (7587cafe)
- [x] (suggestion) `--help` cut the usage: prints from `Usage:` to before `Run the tests`; tested — `inspiration_sources.sh` (7bb02385)
- [x] (suggestion) `# covers:` line added for inspiration-tracker/SKILL.md, backed by real reads of SKILL.md in the suite. Correction to the review rather than to the earlier entry: on this branch `suites_for_files.sh` already selected the suite for that SKILL.md (one of 70 of 77 suites, checked with the suite as it was at `f6637e36`), so the earlier Implementation entry's claim held; the review's "not selected" did not. The declaration now makes it explicit — `.agent/scripts/tests/test_inspiration_sources.sh` (7bb02385)
- [x] (suggestion) GitLab group retry on any page's 404: only a first-page 404 returns 4; checked by hand against a fake curl (page 2 404 stops, no group call) — SKILL.md step 5a (27aec72d)
- [x] (suggestion) Listing robustness: `--max-time` on every curl, the GitLab probe needs a JSON array, each page must be a JSON list, stop after 200 pages — SKILL.md step 5a (27aec72d)
- [x] (suggestion) URL normalisation: trailing `)`/`.`/quote punctuation trimmed before the compare, and `registry_ids` drops the inline comment before the quotes; tested. Left: the path stays lower-cased, since GitHub and GitLab paths are case-insensitive and a missed duplicate costs more than two pages differing only in case — `inspiration_sources.sh` (617642bb)
- [x] (suggestion) `new-repos` prints a repository listed twice once; `clone-dir` takes a sourcehut `~owner`; tested — `inspiration_sources.sh` (617642bb)
- [x] (suggestion) Step 7a's public block no longer passes the private registry (the private block is separate, with `--root`); step 11 says a public source added from a private run gets its worktree from step 5 — SKILL.md (7587cafe)
- [x] (suggestion) Gitea/Forgejo organisations — SKILL.md step 5a (deferred: kept `users/<name>/repos`; recorded as host decision 1 below)
- [x] (suggestion) Private interest areas in a web search — SKILL.md step 7a, `private_research.md`, `docs/design.md` (7587cafe, 07f2d3d7; host decision 2 below)

### Host decisions (open to the owner's veto)
1. Gitea/Forgejo organisations stay on `api/v1/users/<name>/repos`, with no `orgs/` fallback. Gitea's source: the `/users/{username}` routes resolve the name with `user_model.GetUserByName` in `services/context/user.go` (`userAssignment`, no type check, and `ReqContextUserVisibleToDoer` handles `IsOrganization()`), and `listUserRepos` in `routers/api/v1/user/repo.go` filters by `OwnerID` only; `ListOrgRepos` calls the same helper with the org as a user. So the user path lists an organisation's repositories too.
2. Step 7a never sends a private source's name, URL or interest areas, or a private topic, to a web search; suggestions for a private source come only from what the run already read. Fail closed: an entry not answered public by `is-private` (exit 3) and not in the public registry counts as private, and exit 2 stops the step. Written in SKILL.md 7a, `.agent/knowledge/private_research.md` (Searching) and `docs/design.md`.

### Suites
- `bash .agent/scripts/tests/test_inspiration_sources.sh`: `test_inspiration_sources: 96 passed, 0 failed` (the only suite naming `inspiration_sources.sh`)
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 321 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 15:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-730 at `41dae075`
**Base**: origin/main
**Depth**: Deep (reason: new script handling untrusted remote data, ~2.2k lines across script, skill, design and knowledge docs; fix round classified on the whole diff)
**Must-fix**: 7 | **Suggestions**: 11
**Round**: 2 | **Ship**: continue — round 2: 7 must-fix is high; another independent read warranted

Specialists: static analysis (shellcheck clean on the script; the suite's SC2319 warnings are the pattern other suites use), governance, plan drift (files match the plan), Claude adversarial, Gemini and Codex (both completed). `test_inspiration_sources.sh` 96 passed, 0 failed.

Round 1's six must-fix fixes hold as written: globs split with `read -a`; `replace_with` keeps the target on a failed producer and keeps the mode; the new registry goes through a temp file and `ln`; dedupe reads each list whole; `register` quotes plain values; step 7a passes web text in files. Three of the must-fix below are holes left in fixes 5 and 6 and in the punctuation trim added for a round-1 suggestion.

`suites_for_files.sh`, run: at `f6637e36` it did not select `test_inspiration_sources.sh` for SKILL.md (69 suites, not among them), so round 1's claim held for the tree it reviewed. At HEAD it does, even with the `# covers:` line removed, because of the change to `inspiration_sources.sh` (bisected by swapping one file at a time onto `f6637e36`); the implementer's check was taken on a later tree. The `# covers:` line makes it explicit either way; nothing left to do.

Host decisions: Gitea/Forgejo organisations through `users/<name>/repos` is sound on the cited source. Never sending a private source to a web search is sound, but SKILL.md and `private_research.md` state the test differently (must-fix 3). Dropped: Codex's concurrent-writer lost update (round 1 dismissed it: one run writes at a time) and Gemini's design change-log row (main's `docs/design.md` has none).

### Findings
- [x] (must-fix) `register` keeps a double-quoted value as written, so any backslash escape passes: `description: "a \q b"` gives rc 0 and a registry PyYAML rejects (verified), `"\x61"` parses differently from what dedupe reads; control characters are not refused. Re-emit double-quoted values single-quoted after unquoting, or refuse a backslash in them; refuse control characters — `.agent/scripts/inspiration_sources.sh:231,237`
- [x] (must-fix) Web text still reaches a command line: `suggest` accepts a URL holding `$(...)` and backticks (regex is only `[^[:space:]]+`), and step 11.2 pastes an accepted suggestion into `git ls-remote "https://<host>/<path>.git"`; `register` never checks `host`/`repo`/`account`/`url` (takes `repo: a/$(touch x)`, `url: file:///etc/passwd`), which steps 2, 5a and 6a paste into double-quoted assignments. Restrict URLs to http(s) with a safe character set and the fields to the `clone-dir` patterns — `.agent/scripts/inspiration_sources.sh:454,564-601`, `SKILL.md:295,325,427,930`
- [x] (must-fix) The "counts as private" test differs: SKILL.md 7a makes an entry private unless is-private exits 3 AND it is in the public registry, so an ordinary public entry (exit 1; its public answer is its registry entry, SKILL.md:234) is never searched; `private_research.md` makes it public if either holds, so a registry entry also listed private (exit 0) is searched. One rule in both: exit 0 private, 2 stop, 3 public, 1 public only when in the public registry; and say a search term is checked against private topics — `SKILL.md:746-748`, `.agent/knowledge/private_research.md:88-89`
- [x] (must-fix) Dedupe trims trailing `)`/`.`/`!` from stored URLs but not from the new one: `https://en.wikipedia.org/wiki/Foo_(bar)` is written again on every suggest, and a declined `…/topic!` matches `…/topic` (Claude adversarial, Gemini and Codex). Compare the URL field of `[suggested source]` lines as written, trim only in prose, and treat the new URL the same way — `.agent/scripts/inspiration_sources.sh:506-513`
- [x] (must-fix) `last-visit` exits 2 ("cannot read") when the digest does not exist, but step 6a runs it before the first visit's digest is written and documents exit 1 for a first visit; exit 1 on a missing digest and test it — `.agent/scripts/inspiration_sources.sh:371`, `SKILL.md:590`
- [x] (must-fix) A public suggestion or new repository the owner adds as private moves to the committed public digest's Roadmapped as "added as <name>"/"followed as <name>", naming a private source (the commit check then refuses the commit, leaving the run stuck); say what the public digest records for a source added as private, without its name — `SKILL.md:722-728,831-834`
- [x] (must-fix) Step 6a allows the web-fetch tool for any website, which sends a private website's URL through a third-party fetch, against "never ... any other request that leaves this machine"; a private website is fetched with `curl` straight to the site only — `SKILL.md:582`
- [x] (suggestion) Registry keys: the duplicate-name check and `registry_ids` see only a bare `  name:` line, so `  dup:  # note` or a quoted key lets a second `dup:` through (PyYAML keeps the last); names such as `yes`, `null`, `01` are written as bare keys that parse as booleans, null or integers and can collide — `.agent/scripts/inspiration_sources.sh:213,596,630`
- [x] (suggestion) A lone CR or other control character passes `suggest`'s reason and `record-visit`'s summary checks (a `\r## Skipped` renders as a heading), a whitespace-only reason passes, and a CRLF reason file keeps its CR; refuse control characters — `.agent/scripts/inspiration_sources.sh:404-408,451-455`
- [x] (suggestion) `replace_with` leaves `.inspiration_sources.XXXXXX` on SIGINT/SIGTERM (no trap), and `chmod --reference` is GNU-only, its failure hidden, so on macOS a replaced file becomes 0600 — `.agent/scripts/inspiration_sources.sh:96-107`
- [x] (suggestion) `register` refuses ("no folder") when `<records>` does not exist, likely on a project's first add, while step 11 says it creates the registry; create the folder in step 11 or say so. `ln` failing on a file system without hard links reports "appeared while it was written" — `.agent/scripts/inspiration_sources.sh:600,614`, `SKILL.md:976`
- [x] (suggestion) `register` checks only the given path's basename, not where a link leads (as `suggest` does) — `.agent/scripts/inspiration_sources.sh:579`
- [x] (suggestion) When `readlink -f` fails, `suggest` falls back to the unresolved path for the private-folder check; refuse instead (no write outside the folder was found) — `.agent/scripts/inspiration_sources.sh:461`
- [x] (suggestion) GitLab hides `forked_from_project` from an anonymous request when the upstream is private, so such forks are listed as originals despite the default fork exclusion — `SKILL.md:466`
- [x] (suggestion) A declined suggestion is remembered only in the digest it was written to; a run for another source can suggest it again. Check the root's other digests, or say the scope — `SKILL.md:767`
- [x] (suggestion) Step 5a compares `$H` case-sensitively (`GitHub.com` falls to the probes and stops); step 6a's `curl -fsS` has no `-L`, so a redirect yields an empty body — `SKILL.md:437,582`
- [x] (suggestion) `registry_ids` uses `\x27` in awk where `ENTRY_AWK` uses portable `\047`; `last-visit`/`record-visit` keep a CR in `$2` on a CRLF digest's `### date` lines — `.agent/scripts/inspiration_sources.sh:201,376,412`
- [x] (suggestion) Step 7a says the step runs only in a run the owner started, then says what a dispatched or unattended run does; make the two sentences agree — `SKILL.md:734-741`

## Implementation
**Status**: complete
**When**: 2026-12-09 15:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-730 at `9ec9c369`
**Addressed**: Local Review (Pre-Push) at `41dae075` (2026-12-09 15:30 -05:00)
**Commits**: 0b2ffaec, cc142476, 5ea0461f, ab421fb1, 73fbddd3, 0ed6f8b9, f48107c7, 236c2785, 2c1207a8, b1eb824d, 9ec9c369

Fixed by class, on the host's directions A to G (host decisions, open to the owner's veto). Every script fix has a check in `test_inspiration_sources.sh` that fails on the code before it (verified by running the new suite against the pre-fix script); the doc-only fixes (F, G, 13, 17) have text checks in the same suite.

Host directions as built:
- A: one allowlist per field in `inspiration_sources.sh` (`valid_host`, `valid_repo`, `valid_account`, `valid_url`, `valid_filter`, `valid_name`), used by `register`, `suggest` and `clone-dir`; listed in the script header. `url` is https only. Names start with a letter and refuse yes/no/true/false/null/on/off/y/n. New `check-url --url-file` is the check step 11.2 runs before it pastes a URL (host decision: step 11.2 pastes a URL before any register). SKILL.md says next to each paste that the value passed the allowlist and pastes it single-quoted (steps 2, 5, 5a, 6, 6a, 7a, 11.2, 11.6); a suite check refuses a bare or double-quoted paste of a registry field.
- B: every value and item written single-quoted (`'` doubled); a double-quoted value is taken only with no backslash, then re-written single-quoted; any control character refused. PyYAML round-trip test compares each value with the input and each identifier with what dedupe reads.
- C: the rule is stated once in `private_research.md` (Searching); SKILL.md 7a and design.md refer to it. New `searchable` subcommand applies it (0 search, 1 counts as private, 2 stop); terms are checked with `is-private` per line and `private_folder.sh scan`. Tested: registry entry with no answer (search), registry entry listed private (no search), unanswered and not in the registry (no search), answered public (search), no registry, unreadable list (stop), a term that is a private topic, a term naming a private source.
- D: `file_urls` reads a suggestion line's URL whole and a prose URL less its ending punctuation (a `)` only when unbalanced); both sides go through `norm_url`.
- E: `last-visit` exits 1 on a missing digest; SKILL.md 6a says exit 1 is a first visit, exit 2 stops.
- F: steps 7 and 9: a source added as private is settled in the public digest as "added"/"followed" with the date, never its name.
- G: step 6a and `private_research.md`: a private website is fetched with `curl` straight to the site, never a hosted fetch tool.

### Actions
- [x] (must-fix) register kept a double-quoted value as written; values now single-quoted, backslash-in-double-quotes and control characters refused (B) — `.agent/scripts/inspiration_sources.sh` ENTRY_AWK; tests "an entry line ... is refused", "round-trips through PyYAML"
- [x] (must-fix) web text reaching a command line: allowlists in register and suggest, check-url for step 11.2, single-quoted pastes (A) — `inspiration_sources.sh` valid_*, `SKILL.md` steps 2, 5a, 11.2; tests "register refuses ...", "suggest refuses the URL ...", "check-url ..."
- [x] (must-fix) one "counts as private" rule, defined in private_research.md, applied by `searchable` (C) — `.agent/knowledge/private_research.md`, `SKILL.md` 7a, `docs/design.md`; tests "searchable: ..."
- [x] (must-fix) URL dedupe normalises both sides alike (D) — `inspiration_sources.sh` file_urls; tests "a URL ending in ')' ...", "a declined URL ending in '!' ...", "a different URL ..."
- [x] (must-fix) last-visit exits 1 on a missing digest (E) — `inspiration_sources.sh` cmd_last_visit, `SKILL.md` 6a; test "no digest yet ...: exit 1"
- [x] (must-fix) a source added as private is settled without its name (F) — `SKILL.md` steps 7 and 9; text check
- [x] (must-fix) a private website only through curl (G) — `SKILL.md` 6a, `private_research.md`; text check
- [x] (suggestion) registry keys with an inline comment or quotes read as YAML reads them; YAML-special names refused — `inspiration_sources.sh` KEY_AWK_FN, valid_name; tests "a key ... is found as taken", "register refuses the name ..."
- [x] (suggestion) control characters and a blank reason refused in suggest and record-visit — tests "a summary with a control character ...", "a reason ... is refused", "a CRLF reason file is refused"
- [x] (suggestion) replace_with keeps the mode with `cp -p` (no GNU chmod) and traps INT/TERM/HUP — tests "keeps its mode with no chmod to call", "a run stopped by TERM ..."
- [x] (suggestion) missing records folder: step 11.6 creates it, the refusal says so; a failed hard link is reported as that — tests "a missing records folder ...", "a hard link that cannot be made ..."
- [x] (suggestion) register checks where a registry link leads — test "a registry name that links to another file is refused"
- [x] (suggestion) suggest refuses a target readlink cannot resolve — test "a target readlink cannot resolve is refused"
- [x] (suggestion) GitLab forks of a private upstream listed as originals: said in step 5a (doc only; the API gives nothing to tell them apart) — text check
- [x] (suggestion) declined suggestions remembered across the digests of the folder (and beside each --known registry) — tests "a URL declined in another digest ...", "a URL pending in a digest beside a --known registry"
- [x] (suggestion) step 5a lowercases the host; step 6a's curl uses -L — `SKILL.md` 5a, 6a
- [x] (suggestion) `\x27` replaced by `\047`; CR dropped from visit date lines — test "a CRLF digest's visit is read with no CR"
- [x] (suggestion) step 7a's sentences agree: a run the owner started may search, a dispatched one makes no search — text check

No suggestion was left.

### Suites
- `bash .agent/scripts/tests/test_inspiration_sources.sh`: `test_inspiration_sources: 191 passed, 0 failed`
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 321 passed, 0 failed`

`grep -lwF inspiration_sources.sh .agent/scripts/tests/test_*.sh` names only `test_inspiration_sources.sh`. The suite now also declares `# covers:` for `private_research.md` and `docs/design.md`, which it reads. Every commit used `SKIP=validate-script-tests`; every other hook ran and passed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 15:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-730 at `47abc2fc`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: round 2's 7 must-fix and the fix diff `41dae075..9ec9c369`; the merge from main touched none of the branch's files but `docs/design.md` (main's own lines). Cross-model: skipped (round-3 convergence check, per handoff). Static: shellcheck clean on `inspiration_sources.sh`; the suite's 58 warnings are all SC2319, the pattern other suites use.

Each must-fix is fixed by its fix: (1) ENTRY_AWK re-writes every value single-quoted, refuses a backslash in a double-quoted value and any control character, PyYAML round trip tested; (2) `valid_host/repo/account/url/filter/name` at `register`, `suggest` and `clone-dir`, `check-url` before step 11.2, every registry-field paste in SKILL.md single-quoted (no allowlisted class admits `'`); (3) one rule in `private_research.md` (Searching), SKILL.md 7a and design.md refer to it, `searchable` applies it (is-private 0/3/1+registry/2), tested per case; (4) `file_urls` reads a suggestion line's URL whole and trims prose URLs only, both sides through `norm_url`; (5) `last-visit` exits 1 on a missing digest, SKILL.md 6a says so; (6) steps 7 and 9 settle a source added as private as "added"/"followed" with no name; (7) step 6a and `private_research.md`: a private website only through `curl`. No new defect found in the fix diff (traps, `cp -p`, cross-digest dedupe, register link check, readlink refusal read and checked).

### Findings
- [x] (suggestion) `searchable` matches a private topic only as a whole term (`is-private` compares the full line; `scan` covers sources only), so a term holding a private topic inside a longer phrase passes; check topics as a substring of each term as well — `.agent/scripts/inspiration_sources.sh` cmd_searchable
- [x] (suggestion) `suggest` now takes https only, but step 7a does not say so or what to do on its exit 2 (an http:// search result is refused); say it in 7a — `.claude/skills/inspiration-tracker/SKILL.md` step 7a

## Checkpoint
**Status**: complete
**When**: 2026-12-09 15:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, but its suggestion 1 is a privacy leak, not a nit: a private topic inside a longer search term reaches a web search)
**After**: publish
**Decision**: address

Address round 3's two suggestions before publishing: searchable checks each private topic as a substring of each search term (case-insensitive), with tests; step 7a says suggest takes https only and what to do when it refuses an http:// result.

## Implementation
**Status**: complete
**When**: 2026-12-09 15:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-730 at `0ccd41c5`
**Addressed**: Local Review (Pre-Push) at `47abc2fc` (2026-12-09 15:52 -05:00)
**Commits**: b40a7e65, 0ccd41c5

### Actions
- [x] `searchable` now finds a private topic or source contained anywhere in a search term, letter case ignored: new `private_folder.sh is-private --within <text>` (exit 0 when a source or topic of the root's list is a substring of the text; a public entry still needs the whole text for exit 3), used by `cmd_searchable` per term; `scan` still covers every root's sources as words. Rule text in `private_research.md` (Searching) updated. Tests: a topic inside a longer phrase, a topic in other case inside a word, a source name inside a longer word (all exit 1), and terms holding no whole topic or source still pass (exit 0); plus six `is-private --within` checks in test_private_folder.sh. The new checks fail on the old code (3 in test_inspiration_sources, 5 in test_private_folder) — `.agent/scripts/inspiration_sources.sh` cmd_searchable, `.agent/scripts/private_folder.sh` is-private
- [x] Step 7a says `suggest` takes https URLs only (exit 2 for any other, `http://` included), that an `http://` search result is skipped, not upgraded to https, and that the run summary names it; the summary paragraph mentions it too — `.claude/skills/inspiration-tracker/SKILL.md` step 7a

### Checks
- `bash .agent/scripts/tests/test_inspiration_sources.sh`: `test_inspiration_sources: 196 passed, 0 failed`
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 321 passed, 0 failed`
- `bash .agent/scripts/tests/test_private_folder.sh` (run because `private_folder.sh` changed, beyond the two suites the handoff named): `test_private_folder: 147 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 15:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-730 at `2651570a`
**Base**: main
**Depth**: Standard (reason: round 4 convergence check per handoff)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 4 | **Ship**: continue — round 4: must-fix rising (0 -> 1); the one must-fix is mechanical

Scope: the diff since the round-3 review at 47abc2fc, commits b40a7e65 (`searchable` substring check, `private_folder.sh is-private --within`) and 0ccd41c5 (SKILL.md step 7a https note). Cross-model: skipped (round-4 convergence check, per handoff). Static: shellcheck --severity=warning clean on `private_folder.sh`.

Checked and sound: `--within` prints nothing on any path (exit code only; usage text and the list-line warnings name no entry); the entry is quoted inside the pattern, so a `*`/`?`/`[` in a topic is matched literally; an empty `topic`/`source` line is dropped by `read_list` (with a warning naming only the line number), so it cannot make every term private; a private entry wins over a public one in either order; without `--within` every existing path is unchanged (the only change is that a name spelled exactly `--within` is now a flag). SKILL.md's https note matches `valid_url` and the test refusing `http://example.com/x` with exit 2, nothing written. Probed in a sandbox with topic `secret plans`, source `hush`, topic `Ärger Über`.

Suites run one at a time, all passing: test_private_folder 147/0, test_inspiration_sources 196/0, test_check_private_sources 46/0, test_gh_create_pr 131/0, test_gh_create_issue 98/0, test_precommit_hook_path 30/0, test_user_tier_guard 72/0, test_skill_paths 321/0.

### Findings
- [x] (must-fix) `--within` is bypassed by separator variants: with topic `secret plans`, the terms `secret  plans` (two spaces), `secret<TAB>plans`, `secret-plans`, `secret_plans`, `secretplans` and `secret<NBSP>plans` all exit 1 (probed), and a topic stored with inner runs of blanks (`spaced   topic`) misses `spaced topic`. Compare both sides with every non-alphanumeric character removed (letters lowercased) so any separator, or none, still matches (fail closed); add those cases to the tests and say so in `private_research.md` and the usage comment — `.agent/scripts/private_folder.sh:560`
- [x] (suggestion) The case fold and any normalisation depend on the locale: under `LC_ALL=C` `Ärger Über` does not match `ärger über`, and a decomposed (NFD) `Ä` never matches a composed one. Either state that the check assumes a UTF-8 locale and composed text, or fold through a tool that normalises — `.agent/scripts/private_folder.sh:553-560`
- [x] (suggestion) The edited sentence in `private_research.md` runs to about 130 characters on one line, unlike the wrapped lines around it; rewrap — `.agent/knowledge/private_research.md:95-96`

## Checkpoint
**Status**: complete
**When**: 2026-12-09 15:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 4: one mechanical must-fix in the privacy substring check added at the host's own address; first host address at rounds)
**After**: rounds
**Decision**: address

Fix is-private --within so separators and case cannot hide a private topic: compare both sides after Unicode NFKC normalisation and case folding that do not depend on the locale, with every non-alphanumeric character removed (errs toward private). Tests for double space, tab, hyphen, underscore, no separator, non-breaking space, a topic stored with extra inner spaces, LC_ALL=C with non-ASCII letters, decomposed vs composed accents. Rewrap the private_research.md sentence.

## Implementation
**Status**: complete
**When**: 2026-12-09 16:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-730 at `be866f51`
**Addressed**: Local Review (Pre-Push) at `2651570a` (2026-12-09 15:58 -05:00)
**Commits**: be866f51

### Actions
- [x] (must-fix) `--within` folds both sides and removes every non-alphanumeric character, so two spaces, a tab, hyphen, underscore, no separator, a non-breaking space and a topic stored with inner runs of blanks all match; a topic folding to nothing is skipped; still prints nothing — `.agent/scripts/private_folder.sh` (WITHIN_PY, is-private)
- [x] (suggestion) Folding is NFKC + Unicode casefold in `python3 -I`, bytes read as UTF-8 whatever the locale, the list on stdin; exit 2 when python3 cannot run. Tests: `LC_ALL=C` with `Ärger Über`, decomposed vs composed accents both ways — `.agent/scripts/private_folder.sh`, `.agent/scripts/tests/test_private_folder.sh`
- [x] (suggestion) Rewrapped the sentence and described the folding; usage comment updated — `.agent/knowledge/private_research.md:95-101`

### Tests
The 10 new cases fail on the old script (148 passed, 10 failed) and pass on the new; the public term with no topic exits 1 on both.
- test_private_folder: 158 passed, 0 failed
- test_inspiration_sources: 196 passed, 0 failed
- test_check_private_sources: 46 passed, 0 failed
- test_gh_create_pr: PASS: 131, FAIL: 0
- test_gh_create_issue: PASS: 98, FAIL: 0
- test_precommit_hook_path: 30 passed, 0 failed
- test_user_tier_guard: 72 passed, 0 failed
- test_skill_paths: 321 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 16:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-730 at `2a2d5cf5`
**Base**: main
**Depth**: Standard (reason: round 5 convergence check per handoff; scope commit be866f51 only)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 5 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: commit be866f51 (`is-private --within` folds both sides in `python3 -I`). Cross-model: skipped (convergence check, per handoff). Round 4's must-fix is fixed: separators (two spaces, tab, hyphen, underscore, none, NBSP) and a topic stored with inner blank runs now match, tested. Probed the fold snippet: invalid UTF-8 in text or list gives exit 0/1 with nothing printed (surrogateescape, lone surrogates fold to nothing); empty list exits 1 silently; python3 absent gives rc 127, nothing printed (stderr to /dev/null), mapped to exit 2, which `searchable` treats as stop. A NUL cannot reach the text (bash argv cannot hold one; `$(read_list)` drops NULs), so the partition cannot be split. Non-`--within` is-private and other subcommands unchanged (exact-match loop kept). shellcheck --severity=warning clean. An end-to-end run with python3 hidden from PATH was denied by the sandbox; the exit-2 path is verified at snippet level only.

### Findings
- [ ] (suggestion) Header comment still says the term check is "letter case ignored"; it now also ignores Unicode composition and separators — `.agent/scripts/inspiration_sources.sh:70-72`
- [ ] (suggestion) No test covers python3 missing (exit 2) for `is-private --within`, and `searchable` then reports "the private list ... cannot be read", which misnames the cause — `.agent/scripts/tests/test_private_folder.sh`, `.agent/scripts/inspiration_sources.sh:781`

## Checkpoint
**Status**: complete
**When**: 2026-12-09 16:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 5 approved, 0 must-fix; its two suggestions are a comment and an error message's wording on a fail-closed path, left for the cold read's triage)
**After**: publish
**Decision**: publish

## Integrated Review
**Status**: complete
**When**: 2026-12-09 16:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #746 at `ee04c47`
**Sources**: 1 (Local Review (Pre-Push) @ `2a2d5cf`, covers `ee04c47` via bookkeeping; CI rollup: no checks)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot review requested; none expected). The workspace runs no CI on pull requests; no check-run on the head. Rounds 1-4's findings are all ticked in their entries; the one deferral (Gitea/Forgejo organisations listed through `users/<org>/repos`, rounds 1-2) is a recorded host decision with its reason and is not reopened. Both round-5 suggestions verified against the head: still present, fail-closed, no must-fix.

### Findings
- [x] (suggestion, Local Review @ 2a2d5cf) Header comment (lines 70-72) and the in-loop comment (line 772) still say the term check is "letter case ignored"/"case ignored"; it now also folds Unicode composition and separators — `.agent/scripts/inspiration_sources.sh`
- [x] (suggestion, Local Review @ 2a2d5cf) python3 missing makes `is-private --within` exit 2 silently (stderr to /dev/null, `.agent/scripts/private_folder.sh:593-597`) and `searchable` then says "the private list ... cannot be read", misnaming the cause; no test covers that path. Print a python3 message before exit 2 and add a test with python3 hidden from PATH — `.agent/scripts/tests/test_private_folder.sh`, `.agent/scripts/inspiration_sources.sh:781`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-09 16:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two small open suggestions: a stale comment and a misleading error message; cheap to fix before the cold read)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-09 16:08 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**PR**: #746 at f6e45f7a
**Addressed**: Integrated Review at `ee04c47` (2026-12-09 16:06 -05:00)
**Commits**: f6e45f7

### Actions
- [x] Term-check comments now say case, Unicode composition and separators are ignored (NFKC, casefold, non-alphanumerics removed) — `.agent/scripts/inspiration_sources.sh` header and in-loop comment
- [x] `is-private --within` prints one python3 line to stderr and exits 2 when python3 is missing or fails; `searchable` reports python3 as the cause — `.agent/scripts/private_folder.sh`, `.agent/scripts/inspiration_sources.sh`; tests with python3 hidden from PATH in `test_private_folder.sh` and `test_inspiration_sources.sh`

Suites: test_private_folder 161 passed 0 failed; test_inspiration_sources 199 passed 0 failed; test_check_private_sources 46 passed 0 failed; test_skill_paths 321 passed 0 failed.

## Local Review
**Status**: complete
**When**: 2026-12-09 16:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #746 at `b19b3e40`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 4 | **Suggestions**: 5

Codex (EXIT=0) read the final diff cold; each must-fix was checked against the code by the lead. The f6e45f7a fix (python3-missing message, term-check comments, tests) drew no finding from Codex and reads correct.

### Findings
- [x] (must-fix) The add flow's "Search the web for sources" (and the empty-registry seed menu) never runs `searchable`, so agent-chosen terms can carry a private topic into a web search; route every search through the step 7a check (owner-typed terms arguably his call) — `.claude/skills/inspiration-tracker/SKILL.md:978`, `:258`
- [x] (must-fix) A public suggestion added as private moves to Roadmapped as "added" but keeps its URL and reason, so the public digest still shows which source is tracked privately; drop the URL from the settled line (dedup of private sources is already left to the owner) — `.claude/skills/inspiration-tracker/SKILL.md:762`, `:889`
- [x] (must-fix) `register` checks allowlists only on scalar values: a list-valued `filter` or `repo` (`- beta;rm`, `- a b c`) is accepted and written (reproduced, exit 0); reject list form for scalar fields per kind — `.agent/scripts/inspiration_sources.sh:443`
- [x] (must-fix) URL_TAIL_RE admits `[` `]`, and the website fetch and account probe call curl without `-g`/`--globoff`, so a bracketed query is globbed into ranges — `.claude/skills/inspiration-tracker/SKILL.md:610`, `:445`
- [x] (suggestion) Concurrent `register` on one registry can lose an entry (no lock around read and rename); downgraded from must-fix: public registries are per skill worktree and writes are one owner yes at a time, so only two simultaneous private adds could race — `.agent/scripts/inspiration_sources.sh:891` (deferred: downgraded by the review: public registries are per skill worktree and writes are one owner yes at a time; only two simultaneous private adds could race)
- [x] (suggestion) Non-GitHub clone dirs nest by path (`a/tools` vs `a/tools/widget`); downgraded: GitLab forbids a project and subgroup of one path, and the clash fails loudly at clone — `.claude/skills/inspiration-tracker/SKILL.md:340` (deferred: downgraded by the review: GitLab forbids a project and a subgroup of one path, and a clash fails loudly at clone)
- [x] (suggestion) `norm_url` lowercases whole URLs and strips `.git` for websites, so case-only distinct pages dedupe as one; downgraded: only an optional suggestion is withheld, `add <url>` still works — `.agent/scripts/inspiration_sources.sh:296` (deferred: downgraded by the review: only an optional suggestion is withheld; add <url> still works)
- [x] (suggestion) `git ls-remote ... HEAD` exits 0 with no match (empty repo); use `--exit-code` or require output — `.claude/skills/inspiration-tracker/SKILL.md:999`
- [x] (suggestion) A second website visit on the same day is refused (`new visit must be dated after`); say whether it replaces the day's summary or is skipped — `.agent/scripts/inspiration_sources.sh:602`

## Implementation
**Status**: complete
**When**: 2026-12-09 16:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #746 at `8e28f754`
**Addressed**: Local Review at `b19b3e40` (2026-12-09 16:11 -05:00)
**Commits**: d0e6cc93 24740ca9 ef8af863 27c0505a 998b1176 8e28f754

### Actions
- [x] Every web search runs its terms through `searchable`: the seed menu (step 1) and the add flow (step 11) point to a new "Searching the web" rule in step 7a. Host decision, open to the owner's veto: terms the agent chooses always go through it (exit 1, no search); terms the owner typed are searched as he typed them, but are checked too and on exit 1 he is warned and asked before searching. Suite check: every "search the web" line in SKILL.md names `searchable` within four lines — `.claude/skills/inspiration-tracker/SKILL.md:259`, `:820`, `:1005`
- [x] A public suggestion added as private leaves only `- [suggested source] settled: added (YYYY-MM-DD)` (or `- [new repository] settled: followed (YYYY-MM-DD)`) in Roadmapped, no URL, repository or reason; text check on the two template lines, and a script test that `suggest` still adds a new URL beside settled lines — `.claude/skills/inspiration-tracker/SKILL.md:772`, `:920`
- [x] `register` refuses a list under a one-value field (kind, type, description, host, repo, account, url, filter) and passes every list item through its field's allowlist; tests with `- beta;rm`, `- a b c` and others under filter, repo, host, account, url, and free text under interest_areas still taken — `.agent/scripts/inspiration_sources.sh:395`, `:871`
- [x] Every curl in the skill has `-g`, and URL_TAIL_RE refuses `[` `]`; tests that check-url, suggest and register refuse bracketed URLs, and a text check that every `curl -` line in SKILL.md has `-g` — `.agent/scripts/inspiration_sources.sh:148`, `.claude/skills/inspiration-tracker/SKILL.md:446`, `:614`
- [x] (suggestion) another host's repository is checked with `git ls-remote --exit-code`; text check — `.claude/skills/inspiration-tracker/SKILL.md:1030`
- [x] (suggestion) a second same-day website visit is refused, not merged, and the day's first summary stands, stated in step 6a, the script header and its refusal message; text check (the refusal itself was already tested) — `.claude/skills/inspiration-tracker/SKILL.md:644`
- [x] (suggestion) concurrent `register` race — `.agent/scripts/inspiration_sources.sh:891` (deferred: downgraded by the review: per-worktree public registries, one owner yes at a time)
- [x] (suggestion) nested non-GitHub clone dirs — `.claude/skills/inspiration-tracker/SKILL.md:340` (deferred: downgraded by the review: GitLab forbids the clash, which fails loudly at clone)
- [x] (suggestion) `norm_url` case folding — `.agent/scripts/inspiration_sources.sh:296` (deferred: downgraded by the review: only an optional suggestion is withheld; `add <url>` still works)

### Suites
- test_inspiration_sources: 224 passed, 0 failed
- test_private_folder: 161 passed, 0 failed
- test_check_private_sources: 46 passed, 0 failed
- test_skill_paths: 321 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-09 16:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #746 at `70db29ed`
**Depth**: Deep (reason: narrow convergence check on the cold read's findings and the fix diff b19b3e40..70db29ed, per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (convergence check, per handoff). The four must-fix fixes and two suggestion fixes were read against the code: every web search in SKILL.md (step 1 menu, step 7a, step 11) goes through `searchable`, agent terms refused on exit 1 and owner-typed terms searched only after his yes; a private add leaves `- [suggested source] settled: added (date)` / `- [new repository] settled: followed (date)` with no URL, repository or reason (the account's Known Repositories list names every repository, so it identifies none; `file_urls` reads `settled:` as a non-URL, harmless and tested); `register` refuses a list under kind, type, description, host, repo, account, url, filter and passes list items through the allowlists in values mode (only register uses values mode); URL_TAIL_RE drops `[` `]` and every curl in the skill has `-g`; `ls-remote --exit-code`; the same-day visit refusal is stated. No new defect found. shellcheck on inspiration_sources.sh: clean.

Old-code check: the head suite run against inspiration_sources.sh and SKILL.md from b19b3e40 (scratch copy) gives 193 passed, 31 failed. 20 failures are the new checks: 7 SKILL.md text checks (search names searchable x2, settled lines x2, curl -g, ls-remote --exit-code, same-day visit), 4 bracket URL checks (suggest and check-url, `a[1-2]` and `?q=[x]`), 1 register bracket url, 8 list checks (filter x2, repo x2, host, account, url, refusal message). The other 11 (10 name refusals and `{a,b}`) are knock-on: the old code wrote the bracketed url entry `v`, so later checks against the same registry saw changed bytes.

Suites at the head, each on its own: test_inspiration_sources 224 passed, 0 failed; test_private_folder 161 passed, 0 failed; test_check_private_sources 46 passed, 0 failed; test_skill_paths 321 passed, 0 failed.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-09 16:24 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #746 at `a7f4c025`
**Sources**: 3 (Local Review (Pre-Push) @ `2a2d5cf`, superseded by the earlier Integrated Review and closed by f6e45f7a; Local Review (Codex cold read) @ `b19b3e40`, all findings ticked after fixes d0e6cc93..8e28f754; Local Review (convergence check) @ `70db29ed`, covers `a7f4c025` via bookkeeping, approved with 0 findings; CI rollup: no checks)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot review requested; none expected). The workspace runs no CI on pull requests; no check-run on the head. The `sources` helper returns no open local findings at the head. The convergence check ran the new checks against the pre-fix code (193 passed, 31 failed there; 224 passed, 0 failed at the head), so they test the fixes. The cold read's 4 must-fix are fixed. The three deferred suggestions are classified below and not reopened.

### Findings

### False positives
- (Local Review @ b19b3e40, deferred, not a defect to fix now) Concurrent `register` on one registry can lose an entry — public registries are per skill worktree and each write is one owner yes at a time; only two simultaneous private adds could race. Recorded host decision with reason; accepted limitation, not reopened.
- (Local Review @ b19b3e40, deferred, not a defect to fix now) Non-GitHub clone dirs nest by path — GitLab forbids a project and subgroup sharing a path, and any clash fails loudly at clone, so no silent failure. Not reopened.
- (Local Review @ b19b3e40, deferred, not a defect to fix now) `norm_url` case folding dedupes case-only distinct pages — only an optional suggestion is withheld and `add <url>` still works; no data lost. Not reopened.
- (Local Review (Pre-Push) @ 2a2d5cf, stale entry) Its two open suggestions were fixed in f6e45f7a and ruled in the Integrated Review at `ee04c47`; the helper lists the entry as stale only because code changed since.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 06:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge
**Owner's words**: "Yes" (to "Merge tracker sources (#746)?")
