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
