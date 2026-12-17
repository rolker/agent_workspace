# Skill Workflows

## Per-Issue Lifecycle

The governance skills follow a sequence from idea exploration through merge:

```
brainstorm → review-issue → plan-task → review-plan → implement
  → review-code → triage-reviews → merge
```

`address-findings` works a review's open action items and loops back to
`review-code`. `run-issue` (Claude Code only) drives the whole sequence; the
full loop, with its pre-push and post-push reviews, is in
[`review_loop_lifecycle.md`](review_loop_lifecycle.md).

The steps before implementation are optional: simple issues can skip straight to `plan-task` or implementation.

## Skill Index

### Lifecycle skills (per-issue sequence)

| Skill | Position | Purpose |
|-------|----------|---------|
| `brainstorm` | Before review-issue | Explore possibilities using research digests and project knowledge |
| `review-issue` | Before plan-task | Evaluate issue scope, principle alignment, and ADR applicability |
| `plan-task` | Before implementation | Generate a principles-aware work plan, commit to branch |
| `review-plan` | After plan-task, before implementation | Independent evaluation of a committed work plan |
| `review-code` | After implementation | Lead reviewer orchestrating specialist sub-reviews (static analysis, governance, plan drift) |
| `address-findings` | After a review with open action items | Work the latest review entry's open items, one atomic commit per fix, and record `## Implementation` |
| `triage-reviews` | After the PR's reviews are in; records CI status as it stands | Integrate PR review comments, CI status and the progress timeline into one `## Integrated Review` with a fix plan |
| `run-issue` | Instead of driving the steps by hand (Claude Code only) | Drive one issue through the whole loop, each phase in a fresh sub-agent, pausing at checkpoints |
| `run-issue-light` | Instead of `run-issue`, only on an issue the owner names for it; trial (issue 544) | Work one issue at the light level in the session itself: implement with tests, one `review-code`, one fix pass, the owner's merge word (`--force-unreviewed`), and the trial's counts on issue 544 |

### Utility skills (on-demand / periodic)

| Skill | When to use | Purpose |
|-------|-------------|---------|
| `sitrep` | When asked "what's next?" or "where are we?" | Situation report for the session's root from checked facts: next step of each roadmap path, work in flight, problems to know about |
| `start-task` | Before work on an issue (Claude Code only) | Create or enter the issue's or skill's worktree and `cd` the session into it, under the worktree scripts' policy |
| `research` | Any time | Survey external sources, maintain living research digests |
| `gather-project-knowledge` | After repo changes | Scan repos and generate project knowledge summaries |
| `audit-workspace` | Periodically | Check workspace governance health: enforcement, drift, staleness |
| `audit-project` | Before or after work on a project, in a session at its root; offered at the end of `onboard-project` | Check the project against workspace and project conventions: governance coverage, documentation, tests, the hygiene checklist (pre-commit, CI, branch protection, independent review, component labels, git-bug bridge, license headers; items the facts from `project_integration_audit.sh --facts` make moot reported skipped) and the integration audit; report-only, with an optional final step answering each finding fix now, open issue, queue in the roadmap, or skip |
| `onboard-project` | After `register_project.sh`, in a session at the project's root; again whenever the project moves or changes | The project side of onboarding: footprint questions, the integration audit (`project_integration_audit.sh`), offers only when `instructions=tracked`; each finding answered fix now, open issue, queue in the roadmap, or skip; every write waits for a yes; ends by offering `audit-project` |
| `design-discussion` | When the goals, design or roadmap of the workspace, a project or a part need working out or challenging, before the first implementation issue of a new design; trial (Revise, Carve and Create) | A two-way conversation (purpose first, attack, defend, rounds, landing) that revises a level's goals, design and roadmap, creates a project's design and roadmap where it has none (its settings recorded first), or carves a part out as a sub-design (ADR-0022); every decision goes to the level's tracked documents, and the reasons and the open questions to record files beside its design (`design_record/`, on the discussion's branch; a pointer comment on the issue is offered), each on the user's yes, so later sessions resume from the files; never implements |
| `skill-importer` | When importing external skills | Evaluate, adapt, and import skills from external sources |
| `analyze-permissions` | Periodically | Analyze tool-use logs and propose permission allowlist additions grouped by safety tier |
| `unh-brand-guidelines` | Only for projects of the UNH Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC), when writing their documentation, README files, web content or presentations | Apply the Center's brand colors, typography, naming and editorial style, and the guidance for its repositories (README, logo, license, copyright, contact); also an example to copy for another institution |
| `document-project` | After audit-project flags doc gaps | Generate or update project README and API docs from source |
| `issue-triage` | Periodically | Cross-repo issue scanning, categorization, and stale issue detection |
| `test-engineering` | After audit-project flags test gaps | Test scaffolding, debugging, and coverage analysis |
| `inspiration-tracker` | Periodically | Track external sources (git repositories on any host, forge accounts, websites) for portable enhancements and patterns; suggests new sources without adding them |
| `orchestrator` | When the owner asks to run, drive or orchestrate issues (its dispatching needs Claude Code; a Codex or Gemini host follows it by hand) | Interim: runs issues through `/run-issue` with the owner at goal level, answers a checkpoint itself only where its table allows, under [`host_standing_rules.md`](host_standing_rules.md), and lists each decision for his veto |

### Carving a large skill

A skill whose `SKILL.md` has grown large is carved into a short entry
file and files in `references/` beside it (issue 258). Claude Code
re-attaches only the first 5,000 tokens of a skill after a compaction,
so the entry file holds the rules a session needs mid-conversation and
the stop conditions first. Moved text goes to a reference file read at
the step that names it, one level deep. A reference file over 100 lines
opens with a table of contents.

- The carve is a text move: no rule is added, dropped or changed.
  Moved text is not re-wrapped or re-indented.
- A pointer is one line at the step that needs the file: "read
  `references/<file>` in this skill's folder (beside this `SKILL.md`);
  it holds <the file's topics>." After "it holds" it names topics only,
  with no command, backtick span, number or rule word. A summary left in
  place is followed instead of the file.
- `.agent/scripts/skill_carve_check.sh --old <rev> --skill <name>
  --rewrites <file> --additions <file>` compares every line of the old
  `SKILL.md` with the new files. Each carve keeps its two lists beside
  its plan: `rewrites.tsv` (each re-pointed cross-reference, old line
  and new line) and `additions.txt` (each added line, pointers marked).
- The skill gets a line in `.agent/scripts/tests/skill_size_budget.txt`,
  its entry file's size rounded up to the next 500 bytes; the budget is
  only lowered.
- The pins of `test_skill_paths.sh` follow their text into the file it
  moved to.
- `test_skill_paths.sh` also pins where each pointer that must stay
  inside the cut ends in the entry file: design-discussion's
  `references/writes.md` and `references/record.md` pointers end by
  byte 17,500.

### Makefile skills

`make_*` skills are auto-generated wrappers around Makefile targets (e.g.,
`/make_build`, `/make_test`). Run `make generate-skills` after adding or
removing `.PHONY` targets to keep them current.
