# Workspace UX Roadmap

Living document tracking planned improvements, prioritized by pain relief.
Maintained through `/brainstorm` sessions; fed by `/inspiration-tracker` findings.

**Guiding goal** (from initial brainstorm on #63): "How I interact with the system
and keep track of what's relevant while not needing to micromanage."

## Direction

Where the workspace is going: seven paths, each a lasting direction, with the
lines that must be true on each, the check that says whether a line is true
today, and what was set aside on purpose or is kept in view until its issue
closes. The sit-rep (`/sitrep`) reads this section through
`.agent/scripts/sitrep_checks.sh` and runs every check each time; this
section holds no status and no dates, and results stay on the machine that
ran them.

**Paths.** Seven paths run in parallel. In the owner's words (2026-11-10):
"We can do stuff in parallel", and (2026-11-23) "having paths move
independently so I can push one more as needed". When he asks for a sit-rep,
he decides which to focus on. The order of work agreed on 2026-11-23: first
finish what the design in [`docs/design.md`](design.md) already decided or
proposed and did not build, which the lines below name; try a lighter level
by hand before building one; and keep the parts that have no design yet as
notes, listed as "Design later" in the deferral table.

**Path 1, ROS 2 projects.** In the owner's words (2026-11-23): "supporting a
ROS2 project like project11". The path's test is the acceptance case below.
The same test shows whether this workspace can replace the old ROS workspace
(`ros2_agent_workspace`), and it drives the manifest format; retiring the old
workspace belongs to this path. The workspace's manifest support has a
roadmap of its own, in the pointer table at the end of this section.

**Acceptance case.** Project11 is developed on a second machine against
ROS 2 Rolling through this workspace. In the owner's words (2026-11-10):
"I also want to move project11 to this workspace ... test on pickerel, the
new desktop machine I have, and set it up to develop project11 against
ROS2 rolling." It is done when the simulator works in Rolling: "a working
simulator in Rolling" (2026-09-21). It is the test of Path 1, not the
direction of the whole workspace.

| Line | Check |
|------|-------|
| `/run-issue` drives an issue in a package repository of a multi-repository project (#429) | `gh-issue 429 closed` |
| The workspace installs on the second machine from a clean clone, user tier included (#430) | `gh-issue 430 closed` |
| The Rolling instance builds on the second machine, and a `/run-issue` run on a project11 package issue, started at the project root there, reaches the merge checkpoint (#433) | `gh-issue 433 closed` |
| The simulator comes up from the Rolling manifest and a basic mission runs (rolker/unh_marine_autonomy#396) | `gh-issue rolker/unh_marine_autonomy#396 closed` |

**Path 2, modular workflows.** In the owner's words (2026-11-23): "making the
workflows modular to support various task types, not just coding issues".
Three things a project or a piece of work can choose: the kind of work, how
much checking it gets, and whether its records need a hosting service's
issues and pull requests (#544). A low-stakes project, in the owner's words
(2026-11-23), "does not need the full scrutiny, but I did feel like it was
lacking the ability to keep all the threads organized. I also missed some of
the structure we have to keep branches organized and flowing back into
main." So a lighter level drops checks and keeps that organisation. The
default stays the full loop: "Limits on what agents do on their own start
strict, and only the user relaxes them" ([`docs/principles.md`](principles.md)).
Field mode working from this workspace is the dated need: spring 2027. Kinds
of work beyond coding issues have no design yet.

| Line | Check |
|------|-------|
| A project chooses where its records live, and a session finds them through one lookup (#393) | `gh-issue 393 closed` |
| The issue loop ignores timeline entries that belong to another kind of work, so two kinds of work can share one issue (#544) | |
| A backport is a short kind of work of its own: a merged fix goes to a second branch of the same repository with CI as its check, and the owner's merge is recorded (#520) | `gh-issue 520 closed` |
| A lighter level is tried by hand on a low-stakes project, and what it must keep is written down | |
| Field mode works from this workspace: work goes in with its review owed, against a remote that is not GitHub (#208, #209) | `gh-issue 208 closed ; gh-issue 209 closed` |

**Path 3, less waiting for the same care.** In the owner's words
(2026-11-13): "We have a lot of safeguards to make sure we don't produce
slop, but I fear we may be over cautious." and "We need to re-think the
workflow to not depend on github and to be efficient with how we run tests
and ci." Path 3 work removes a wait or a review round that does not find
problems, and keeps the steps that do. The wait in view (2026-11-23): "I do
see a lot of merge once CI is green statuses while agents are working".
In the owner's words (2026-12-02): "my goal is to make github ci a
nice-to-have, but not a critical part of our pipeline", and "We could run
our own CI there on a schedule and use that as a guard for some of the
problems that slip by." Issue #550 was, in his words, "the quick fix to
speed up the dev cycle without putting in place the replacement". The
replacement is scheduled runs on a machine of his own, through the
background-check runner (#644), "starting with daily". On projects, in his
words: "Project11 is a good example of a complex system to test using tests
and CI."

| Line | Check |
|------|-------|
| Whether a merge waits for CI is each root's choice, and CI still catches defects (#550) | `gh-issue 550 closed` |
| A review round that raises only suggestions goes to the merge question, not to another round (#777) | `gh-issue 777 closed` |
| Defects found after a merge are counted, so it is known what a lighter level or a removed step costs | |
| The workspace's own test suite runs on a schedule on a machine of the owner's, as a background check, and a failed run shows in the sit-rep | `gh-issue 693 closed` |
| A project's tests run the same way; project11 is the first | `gh-issue 694 closed` |

**Path 4, kinds of projects and knowledge.** In the owner's words
(2026-11-23): "supporting various project types that vary in scale and
purposes in a modular fashion". A project type says how a project is
fetched, built and tested. Knowledge is separate: what the work is about,
organised, in his words, "in a way that is context efficient, yet accessible
to project agents when needed", in three tiers: general knowledge for all
agents, deeper topics that some agents get, and a project's own knowledge. A
topic can serve projects of different kinds, so ROS 2 knowledge (#440) is a
topic, not a part of the ROS project type. Knowledge has no design yet; a
topic is built only after a small test with and without it shows it helps.

| Line | Check |
|------|-------|
| A project says where it keeps its goals, design and roadmap (#551) | `gh-issue 551 closed` |
| The design says how one project lives on two machines | |
| The workspace is a registered project of its own (#295) | `gh-issue 295 closed` |
| Research and inspiration-tracker run in a project session as well as the workspace, write to that root's own places, and end each run the owner starts with a summary for him (#728) | `gh-issue 728 closed` |
| Each root has a private folder for research and inspiration, private material is read only when a task asks for it, and it reaches public text only on the owner's yes for that text (#729) | `gh-issue 729 closed` |
| The inspiration tracker follows forge accounts and websites as well as git repositories, and suggests new sources without adding any unasked (#730) | `gh-issue 730 closed` |

**Path 5, top-level work organisation.** In the owner's words (2026-11-23):
"support ~ as a sort of project representing my top level work
organization". The home level holds work that fits no project and gives "a
glimpse of what other agents are working on to keep a global big picture".
In his words (2026-11-23): "I think read only is fine with occasional asking
at my request", and "I'm not sure I want a layer between what I see and do
now with each project agent." It has no design yet.

**Path 6, the manifest tool.** In the owner's words (2026-12-02): "The one
thing I do want to track as a path is the repos-manifest completion and
finally spinning it out in it's own repo." Its detail is in the tool's own
roadmap, in its repository
([docs/roadmap.md](https://github.com/rolker/repos-manifest/blob/main/docs/roadmap.md)); the workspace installs
the tool at the version pinned in `.agent/repos-manifest.version` (#675).

| Line | Check |
|------|-------|
| The manifest tool's own roadmap lines are true | |
| The manifest tool lives in its own repository and installs as a package | `gh-issue rolker/repos-manifest#8 closed` |

**Path 7, more than one agent CLI.** In the owner's words (2026-12-03),
after nearly running out of weekly Claude usage: "not keep too many eggs in
one basket so cross-CLI becomes a path to track and possibly monitor with
the janitor". The workspace works from Codex and Antigravity (`agy`) as
well as Claude Code. Its detail is in the cross-CLI integration roadmap, in
the pointer table at the end of this section.

| Line | Check |
|------|-------|
| The cross-CLI integration roadmap's own lines are true | |

**Across the paths.** The sit-rep reports each path on its own, with its
lines in no fixed order, and marks work in flight by the path whose line
names it.

| Line | Check |
|------|-------|
| The sit-rep reports each path on its own, and its marks for work in flight follow the paths as written here | `file-contains .agent/scripts/sitrep_checks.sh a path row governs the line rows up to the next path row` |

**Format.** `sitrep_checks.sh` has the full grammar in its header. In a
project the grammar applies to the file its `roadmap` setting names, else
the first of `docs/roadmap.md`, `docs/ROADMAP.md` and `ROADMAP.md` (#551).

- Three tables, picked by their header: `| Line | Check |`,
  `| Deferral | Revisit check |` and `| Sub-roadmap | Root |`. Any other
  table here is ignored.
- A `Sub-roadmap | Root` row points at the roadmap of a part with goals,
  design and roadmap of its own (ADR-0022): the sub-roadmap file and the
  directory its checks' paths are relative to, both relative to this
  repository's root (an empty Root is `.`). The sit-rep follows each
  pointer one level, reports each part's next step by the sub-roadmap's
  path, and keeps a part's lines out of this roadmap's counts; a broken
  pointer is reported, and a pointer inside a sub-roadmap is listed as not
  followed. A prose link to a part's roadmap is for the reader; the table
  row is what the sit-rep reads. A part's design is cited by its path,
  `<path>/design.md#<section>`. A Markdown link resolves from the file
  holding it; a citation in backticks or prose resolves from that file's
  directory when the file is there, else from the repository root, so in
  this file `manifest/design.md#<section>` names `docs/manifest/` either
  way and `docs/design.md#<section>` the root's design. From a file whose
  directory has a `docs/design.md` of its own, such as a part's
  `tools/<t>/ROADMAP.md`, `docs/design.md#<section>` names that part's
  design; `/docs/design.md#<section>` names the root's from any file.
- A check starts with its kind: `file-exists <path>`,
  `file-contains <path> <text>`, `adr-status <path> <word>` (the first line
  under the file's `## Status` heading starts with that word),
  `gh-issue <N> <open|closed>` (or
  `gh-issue <owner/repo>#<N> <state>`), or `script` followed by exactly one of
  `adapter --project <name> validate`, `user_tier_install.sh --check`,
  `user_tier_install.sh --check --require`, `check_design_anchors.sh`. Paths
  are relative to the repository root. Several checks in one cell are joined
  with ` ; `. An empty cell is reported as `unchecked`.
- A check cell is never just an issue number, and deferrals are never
  checklist items: `update_roadmap.sh` marks both done when that issue
  merges. Put issue numbers in the prose instead, written `(#N)`.
- A deferral's check says when to look at it again, or, for one kept in
  view, that its issue is still open; while the check is true the sit-rep
  lists the deferral as due.
- A path's lines sit in a `| Line | Check |` table of their own under the
  path's paragraph. A table belongs to the nearest path or Across
  paragraph above it. A part still to be designed is a deferral row with an
  empty check, so it is listed and never reported as due.

| Deferral | Revisit check |
|----------|---------------|
| Follow-up: small tooling fixes (#323) | `gh-issue 323 open` |
| Follow-up: fixes from the first GeoZui4D onboarding run (#415) | `gh-issue 415 open` |
| Follow-up: loop defects seen on the GeoZui4D drives (#428) | `gh-issue 428 open` |
| Follow-up: the orchestrator skill's first updates from the dogfooding log (#431) | `gh-issue 431 open` |
| Instruction-file trim (#338), the backlog sweep | `gh-issue 430 closed` |
| The fork cutover (#260 to #262) | `gh-issue rolker/unh_marine_autonomy#396 closed` |
| Deployment mode (#582, with its logging convention #580 and recovery checklist #583), after field mode | `gh-issue 208 closed ; gh-issue 209 closed` |
| Design later: the home level (Path 5) | |
| The orchestrator design session (#398) | `gh-issue rolker/unh_marine_autonomy#396 closed` |
| Design later: kinds of work beyond coding issues (Path 2) | |
| Design later: knowledge as a part of its own, in three tiers (Path 4) | |

Workspace manifest support and cross-CLI integration each have their own
roadmap (ADR-0022), with checks relative to the workspace root. The
workspace's manifest support belongs to Path 1, and cross-CLI integration to
Path 7. The manifest tool (Path 6) is a project of its own: its roadmap is
in its own repository, not in this table.

| Sub-roadmap | Root |
|-------------|------|
| `docs/manifest/roadmap.md` | . |
| `docs/agent-cli/roadmap.md` | . |

Things set aside for good are under [Decided Against](#decided-against).

## User Scenarios

These scenarios describe the target experience. Roadmap items are prioritized
by how much they improve these workflows.

### 1. Feature implementation (end-to-end)

Agent searches before recommending, pushes back honestly, carries context
through brainstorm -> plan -> implement. Runs local pre-flight review before
pushing. When Copilot finds something local review missed, it becomes a
learning signal that improves future local reviews. PRs open clean.

### 2. Design iteration (symptom-driven)

Triggered by issue accumulation suggesting the higher-level design has gaps.
Agent reads design docs + open issues, identifies root causes across issues
(not treating them individually), challenges assumptions, updates the design
doc, and opens issues for fixes.

### 3. Managing concurrent agents

Dashboard replaces terminal tabs + browser for monitoring. Permission profiles
reduce interrupts. Agents self-manage review loops. One place to look instead
of 5 terminals + a browser.

### 4. Monday morning bootstrap

Start of day: need to figure out what to work on. Currently requires manually
checking PRs, reviews, issues, worktree state, and uncommitted changes across
repos. A morning status skill gathers all state, surfaces pending decisions
(PRs needing review response, stale worktrees, ready-to-start issues), and
suggests a prioritized work plan for the day.

First form: the sit-rep (#386). It opens with the first sentence of the
acceptance case, then the next step: the first [Direction](#direction)
line not yet true, checked that run, and the work in flight for it. Then
where work in flight stands, and problems to know about: an audit or
research due, documentation that may have fallen behind, from dates and
the commits since, and deferrals that are due (#395). Each piece of work
in flight names the path it serves, and the report ends by asking which
path to focus on (#321). The counts and the inbox follow. It is also what answers "What's
next?": it replaced the `what-next` skill (#389), and its suggested next
step names the fact it rests on.

### Pain points (ranked by severity)

1. **Permission interrupts** across 4-5 agents — constant tab-switching to approve routine ops
2. **Copilot review loop** — push, switch to browser, wait, check if review triggered (manually trigger if not), read findings, switch to terminal, relay findings, fix, repeat 2-3 times per PR
3. **Browser + terminals** — two separate interfaces to monitor
4. **Agent sycophancy** — wastes brainstorm/planning rounds
5. **No context carryover** between skill invocations
6. **Manual cleanup** after merges

### Key insight: Copilot learning loop

The goal isn't to replace Copilot review — it's to pre-clear locally so PRs
pass on first try. Misses become learning signals:

```
Local pre-flight review -> Fix locally
    |
    v
Push -> Copilot review
    |
    v
Clean? -> Merge
Findings? -> Fix + "Why did local review miss this?" -> Update local patterns
    |
    v
Push again (should be clean)
```

Over time, local review gets smarter. Copilot round-trips go from 2-3 per PR
to 0-1.

## Priority: Workspace Redesign (#172)

Multi-tenant workspace + project-type adapters + per-project manifests.
The full design and migration sketch live in #172 (the durable record);
this table tracks the seven migration steps.

| Step | Item | Issue | Status | Notes |
|------|------|-------|--------|-------|
| 1 | Adapter contract + `single_project` adapter | #210 | done | 10-verb contract (ADR-0011); pure facade over the pre-adapter scripts (PR #226) |
| 2 | Multi-tenant hosting: `projects/<name>/` + registry | #227 | done | `.agent/projects.local`, `--project`/cwd discovery, worktree `--project` wiring (was `--repo`, #255) (PR #232) |
| 3 | `multi_repo` adapter | — | deferred | Re-sequenced 2026-07-24 (see #172 comment): waits for a sibling-repos project to materialize; design section: [Registry and adapters](design.md#registry-and-adapters) |
| 4 | Manifest support | #267 | done | A manifest resolver (repos-manifest, chosen over west, in its own repository since #674 and #675) that the `ros2_colcon` adapter calls. The resolver prototype landed on PR #268, and an adapter manifest route came with #436 and was later removed (issue 569); the adapter now calls the manifest tool on its tool route (issue 503), and acceptance is the manifest sub-roadmap's. What comes next is in the manifest sub-roadmap, [manifest/roadmap.md](manifest/roadmap.md); design: [manifest/design.md](manifest/design.md) and [Registry and adapters](design.md#registry-and-adapters) |
| 5 | Hosted projects anywhere, project-rooted sessions via the user tier (design B) | #265 | done | Plan revision 2 on PR #266 (reviewed 2026-09-16). Projects live anywhere; registry is the only link; separate session roots; worktrees under each root; registry-gated user-tier SessionStart hook injects workspace + project layers. PR 1 (registry fields, parent roots, worktree dirs, root guard) landed with the plan; PRs 2–4: worktrees under roots, user tier, retire `project/`/`projects/`. Acceptance: project11 port-to-rolling under `~/project11-ng` before cutover; design section: [Sessions and roots](design.md#sessions-and-roots). Part 4 (retire) merged; registering the project11 instances on the second machine is tracked by #433 (the acceptance sentence above is the owner's and is not tracked here) |
| 6 | Port `ros2_colcon` adapter | #235, #237, #248, #252 | done | Pulled forward (target: host project11 with multi-distro). Phase 1 adapter core done (#235, PR #236). Phase 2 real-project smoke done (#237, PR #238): `setup` bootstraps a fresh hosting dir; `p11-jazzy` built end to end. Phase 4 isolation smoke done (#248): `p11-rolling` registered beside `p11-jazzy` from the project's `rolling` manifest branch (uma#384); setup/validate/env/discovery isolate per instance, no adapter changes needed; no Rolling build until the project is ported. Phase 3 (layer/package worktrees) complete as of PR 2 of #252: PR 1 landed the `worktree_repos`/`worktree_env` adapter verbs (ADR-0012), `.worktree-repos` manifest, manifest-driven `worktree_create`/`enter`/`remove`/`list`/`dashboard`, hermetic tests, no-symlink structural guarantee, and the real `p11-jazzy` smoke test; PR 2 adds `merge_pr.sh` repo-qualified PR resolution (`--repo`/qualified `owner/repo#N`), manifest-driven package-worktree lookup, and the sibling-PR cleanup rule. #252 closed; design section: [Registry and adapters](design.md#registry-and-adapters) |
| 7 | Variant-branch refinement | — | planned | `agent/manifest/base` + per-machine variant branches; builds on step 4; design section: [Registry and adapters](design.md#registry-and-adapters) |

### Cutover sequence: project11 moves to this workspace

The current acceptance case, project11 on a second machine against ROS 2
Rolling, and its lines are in [Direction](#direction). Direction defers
rows 5, 6 and 8 (#260 to #262) until its simulator line is true, so row
7 does not wait for rows 5 and 6.

Ordered by dependency, deliberately without dates: each row starts when the
rows above it are done, and nothing here is time-boxed. Goal (owner,
2026-09-15): absorb everything `ros2_agent_workspace` does, keep non-ROS
project types working, and stop the fork diverging. Divergence policy in the
meantime (recorded in #253): non-ROS changes land here first; the fork takes
ROS-only fixes.

| Order | Item | Issue | Status | Notes |
|-------|------|-------|--------|-------|
| 1 | Package worktrees, PR 2 (`merge_pr.sh`) | #252 | done | PR 1 (#254) and PR 2 (#264) merged |
| 2 | Hosted projects anywhere (step 5, design B) | #265 | done | See step 5 above. project11 test instances register under `~/project11-ng/<distro>` (renamed to `~/project11` at cutover; auto-memory deliberately left behind); design section: [Sessions and roots](design.md#sessions-and-roots) |
| 3 | Manifest support (step 4) | #267 | done | See step 4 of the Workspace Redesign table above and the manifest sub-roadmap, [manifest/roadmap.md](manifest/roadmap.md) |
| 4 | Parity audit of the fork | #253 | done | Feature by feature against the fork's tree, including its `.agent/knowledge`, work plans and work artifacts, not just scripts. Closed-since-fork issues are accounted for here, as features. Record: [Fork parity](fork_parity.md) |
| 5 | Triage and transfer the fork's open issues | #260 | planned | Four buckets: transfer, close as covered, move to a project11 product repo, close as obsolete. Sonnet classifies, owner adjudicates proposals |
| 6 | Migrate and triage fork memories | #261 | planned | Auto-memory is path-keyed; copy, then verify each memory against this tree |
| 7 | Acceptance case, see [Direction](#direction): project11 simulator runs on ROS 2 Rolling from this workspace | rolker/unh_marine_autonomy#396 | in progress | Near-term goal (owner, 2026-09-21): port enough of project11 to Rolling that the simulation bring-up launches from the `rolling` manifest and a basic mission runs. The porting itself is project work tracked in that issue (milestones: size → builds → simulator → switch trunk); here it is the proof that the multi-project, multi-distro design holds. Runs alongside rows 2–3 on the `p11-rolling` instance (registered from uma#384; step 5 relocates it). It does not reorder or skip rows 2–4 — cleanup and retirement land as we go |
| 8 | Cutover | #262 | planned | ROS machine runs this workspace; fork archived read-only with a pointer here |
| 9 | Variant-branch refinement (step 7) | — | planned | After cutover, on the live instance; design section: [Registry and adapters](design.md#registry-and-adapters) |

## Priority: Improve Local Reviews

The biggest actionable time sink: push -> wait for Copilot review -> triage
findings -> fix -> push again. If local pre-flight review catches what Copilot
would flag, PRs pass on first try.

| Item | Issue | Status | Source | Notes |
|------|-------|--------|--------|-------|
| Adaptive review depth | #47 | done | gstack | Scale effort to change risk; cross-model via Gemini CLI (PR #76) |
| Cognitive review patterns | #54 | done | gstack | Reusable checklists for common mistake types |
| Fix-first review workflow | #52 | done | gstack | Fix issues during review, don't just report |
| Spec compliance vs quality split | #27 | done | superpowers | Separate "does it meet spec" from "is it good" |
| Adversarial self-review | #55 | done | gstack | Agent challenges its own work |
| Review summary in plan files | #83 | done | brainstorm | Append review findings to plan file; lighter alternative to JSONL |
| JSONL review tracking | — | deferred | gstack | Issue #51 was closed 2026-03-23 when it moved to this roadmap, not because the work was done. Machine-queryable layer; reconsider if plan-file approach (#83) isn't sufficient; design section: [Review loop and timeline](design.md#review-loop-and-timeline) |
| Plan status tracking in reviews | #49 | subsumed by #88 | gstack | Reviews update progress.md instead of tracking in plan file |
| Continual learning from reviews | #42 | done | microsoft/skills | Misses feed back into local review patterns |
| JS/web static analysis profile | #81 | done | review session | JS/TS added to linter tables (PR #94); no-match fallback message added (PR #100) |
| Copilot review loop automation | #69 | done | brainstorm | Autonomous push/review/fix cycle |
| Anti-sycophancy patterns | #48 | done | gstack | Banned phrases, worked pushback examples; general patterns applied to AGENTS.md |
| AI slop detection in design review | #61 | done | gstack | Check for generic AI patterns (hero sections, card grids, stock imagery) |
| Diff-aware test targeting | #53 | done | gstack | Map git diff to affected test targets, focus QA on what changed |
| Two-mode push policy | — | planned | 2026-04-19 session | Mode 1 push-early vs Mode 2 push-when-ready; doc change + `unpushed_branches.sh` helper; design section: [Review loop and timeline](design.md#review-loop-and-timeline) |
| Add branch mode to /review-code | #3 | done | 2026-04-19 session | Pre-push local review via `/review-code --branch <ref>`; `cross_model_review.sh --branch` too. Subsumes prior "review-branch skill" scope of #3. Must work for workspace AND project from day one |
| Feed shell-surface misses back into /review-code | — | planned | 2026-04-19 session | Specific patterns: echo-concat (bash -n accepts), `set -u` + `$1` before check, flag-as-value parsing, gh-failure fall-through. Formalize the Copilot-miss capture loop |
| Flag script/skill changes without tests | #136 | planned | — | review-code enhancement |
| Verification-before-completion skill | #29 | planned | superpowers | Observable verification before marking tasks done |

## Priority: Reduce Agent Coordination Overhead

Roland runs 4-5 concurrent agents. Coordination is currently manual: browser
for Copilot status, telling agents to cleanup/sync, permission prompts.

| Item | Issue | Status | Source | Notes |
|------|-------|--------|--------|-------|
| Web dashboard | #64 | done | ros2_agent_workspace | Anchor for multi-agent visibility; inspired by upstream #398 |
| Agent health monitoring | #34 | done | gastown | Dashboard surfaces agent status |
| Lifecycle progress tracking | #88 | done | brainstorm | progress.md + workflow templates by involvement level; consolidates #33, #36, #49 |
| Persistent work state | #33 | subsumed by #88 | gastown | Survives crashes; progress.md is the persistent state |
| Session continuity | #36 | subsumed by #88 | gastown + brainstorm | progress.md gives new sessions full context |
| Inter-agent messaging | #35 | done | gastown | Structured communication between agents |
| Structured agent handoffs | #40 | done | microsoft/skills | Tool scoping per agent role |
| Permission prompt reduction | #110 | done | brainstorm | Share workspace-level rules and automate analysis; #1 friction point |
| Morning status / standup skill | #386 | done | brainstorm | Gather PR, review, issue, worktree state; suggest prioritized work plan (scenario 4). Covered by the sit-rep (next row); #389 made it answer "What's next?" |
| Sit-rep for the session's own root | #418 | done | owner | `/sitrep` in a project session reports that project (its Direction section in `docs/roadmap.md` or `ROADMAP.md`, worktrees, pull requests, problems its files allow, run record under its name); the workspace report lists project work only where its Direction lines name it; `sitrep_root.sh` decides the root; design section: [Documentation layers](design.md#documentation-layers) |
| Sit-rep, Direction section and one-line inbox | #386 | done | — | First form of scenario 4: `/sitrep` reports the Direction lines checked that run, the inbox, work in flight and due deferrals, and (#389) answers "What's next?" with one suggested next step, replacing the `what-next` skill; `capture.sh` writes the inbox; design section: [Documentation layers](design.md#documentation-layers) |
| Post-PR merge/cleanup/sync | #38 | done | session friction | `merge_pr.sh` + `make merge-pr PR=<N>` automates merge, worktree removal, branch cleanup, and sync |
| Crash recovery skill | #70 | done | brainstorm | Session-specific scratchpad subdirs |
| Agent friction self-reporting | #58 | done | gstack | Agent rates experience 0-10 after workflow steps, files field reports when not 10 |
| tmux session strategy | #65 | done | ros2_agent_workspace | Named sessions for agents and applications, dashboard integration |
| Enhanced start-task with tmux | #66 | done | ros2_agent_workspace | Worktree + tmux session + agent launch in one command |
| Workflow modes | #67 | done | ros2_agent_workspace | Autonomous / collaborative / pair per-session, with permission implications |
| Port tmux session management | #2 | declined | ros2_agent_workspace | Closed 2026-04-19: wholesale port declined — the ATC protocol solves multi-machine visibility this single-machine workspace doesn't have (see #2 and the Decided Against entry) |
| Draft zones | #87 | planned | — | Human-edited paths with agent-driven PR incorporation |
| Local integration branches | — | planned | 2026-04-19 session | Per-type dedicated worktrees (`worktrees/workspace/integration/`, `worktrees/project/<repo>/integration/`), declarative config per type, local-only branches, `integration_rebuild.sh --type workspace\|project\|both`. Lets multi-feature integration testing happen without merging to main or pushing prematurely. Unlocks Mode 2; design section: [Worktrees](design.md#worktrees) |
| Coordinator agent (simmering) | — | deferred | 2026-04-19 session | Question triage + context restoration across parallel agents. **Hard constraints**: additive-only (never a filter — Roland debugs by watching terminals); cannot handle permission prompts (per-session). Scope = design/scope/confirmation questions (~1/3 of interrupts). Not implementing yet. MVP mechanism: shared question file → coordinator skill → ranked summary. Revisit after other items land |

## Priority: Improve How Agents Think

How agents approach problems at different levels of abstraction.

| Item | Issue | Status | Source | Notes |
|------|-------|--------|--------|-------|
| Brainstorm multi-level modes | #71 | done | gstack | Vision/strategy/architecture/design with auto-detection |
| Success indicators in AGENTS.md | #43 | done | microsoft/skills | Observable behaviors confirming principles work |
| Systematic debugging | #31 | done | superpowers + gstack | "No fixes without root cause" discipline |
| Explicit scope modes for planning | #56 | done | gstack | Four modes: expansion, selective expansion, hold, reduction |
| Search-before-building step | #50 | done | gstack | Search for runtime built-ins and best practices before recommending infrastructure |
| Completeness principle | #59 | done | gstack | Prefer full implementation when AI compresses effort 10-100x |

## Priority: Skill Infrastructure

Foundation pieces that make the skill library scalable and reliable.

| Item | Issue | Status | Source | Notes |
|------|-------|--------|--------|-------|
| Progressive skill disclosure | #39 | done | microsoft/skills | Three-level loading (metadata/body/references) to reduce context pressure |
| Skill chaining / proactive suggestions | #60 | done | gstack + superpowers | Skills suggest next skill; gstack's `benefits-from` + superpowers' auto-triggering |
| Headless integration tests | #28 | done | superpowers | Run skills in headless mode, parse JSONL transcripts |
| YAML scenario-based skill testing | #41 | planned | microsoft/skills | Declarative YAML scenarios; complementary approach to #28 |
| Prevent gh CLI wrong-repo targeting | #72 | done | brainstorm | Always use -R, added safeguard to gh_create_issue.sh |
| PreToolUse safety hooks | #57 | done | gstack | Three-tier hierarchy: careful (warn), freeze (block edits outside path), guard (both) |
| Auto-triggering skills | #26 | planned | superpowers | Trigger skills based on context |
| Design skill | #74 | declined | — | Design skill for the workspace. Closed 2026-09-28 as not planned |
| Visual companion UI | #30 | declined | superpowers | Interactive skills with visual companion. Closed 2026-09-28 as not planned |

## Priority: Challenge Existing Solutions

Evaluate whether ecosystem developments replace or reshape what we
already do. Drives from the 2026-04-19 research refresh + inspiration
scan + meta-reflection session. Each row is a one-time decision;
Status column records the outcome.

**Decision vocabulary**:
- **Absorb** — port patterns into existing tooling; keep our surface
- **Sweep** — one-time audit/update pass across existing files
- **Evaluate** — timeboxed spike; keep or kill based on feel
- **Defer** — revisit on specific trigger criteria
- **Decline** — explicit "not pursuing," reason recorded

| Candidate | Our current solution | Decision | Notes |
|-----------|----------------------|----------|-------|
| `just` + `just-mcp` as Make replacement | Make + .PHONY + generated /make_* skills | **Defer** | Motivation is framework resilience (Claude outages force fallback to Gemini/Codex/Copilot). Revisit trigger: concrete Claude-outage or multi-framework moment where `make`-based commands aren't framework-agnostic enough. Parallel adapter-file sweep (CODEX.md, Gemini, Copilot) covers ~80% of the same motivation cheaper |
| Session Intelligence Layer (`/focus` + `/context-save` + `/context-restore`) | progress.md + plan.md | **Absorb** | Don't replace — add discipline. `/focus` = condensed "you are here" peek; `/context-save` replaces top `## Checkpoint (latest)` block in progress.md; `/context-restore` rehydrates on return. Subsumes prior "per-session context card" Consider item. Source: gstack #733, #1064. Working example: engram's session-start orientation header — bounded context, active-files rollup, version-drift check (shiblon/engram v0.11, 2026-07-14) |
| `/review-code` absorb anti-skip + subagent isolation + cross-review dedup + swarm-of-personas | Existing /review-code with silence filter | **Absorb** | All additive. Anti-skip forces reviews to actually execute. Subagent isolation mitigates context-rot. Cross-review dedup refines silence filter. Swarm-of-personas (shell, security, logic, docs) spawns parallel adversarial reviewers — addresses today's shell-surface misses. Source: gstack #804, #1030, #760 + Row 7 extract |
| Opus 4.7 prompt audit sweep | Prompts written for 4.6 judgment-filling | **Sweep** | One-time pass across AGENTS.md + skill SKILL.md files + prompt-like knowledge docs. Find wiggle words ("when appropriate") and mode-biased example sets; tighten or add paired examples. Structured as 3 PRs (AGENTS.md needs "Ask First" approval per our boundaries). Anthropic explicitly warns 4.6-era prompts need review |
| MCP layer exposure of workspace commands | Per-framework adapter files | **Defer** | Cross-framework standard, but infrastructure investment without concrete non-Claude driver yet. Revisit on (a) adapter files proving inadequate during outage, or (b) non-Claude agent becoming primary driver |
| Tier 3 orchestration (overnight backlog drain) | Tier 2 (parallel supervised sprints) | **Defer** | Most of our backlog isn't mechanical — benefits from Roland's eye. Revisit trigger: concrete mechanical-backlog forcing function (e.g., 50 stacked dep-bump PRs) |
| Agent Teams (experimental) | Manual per-terminal | **Decline**; absorb concepts | Unique Agent Teams value (persistence, peer mailbox, shared task list) doesn't map to our patterns. Extracted concepts: **swarm-of-personas** → rolled into /review-code absorb above; **watchdog alerts** → separate small item below, implemented as file-polling bash not Agent Teams infrastructure |
| Ultraplan evaluation | No inline-plan-comments UI | **Evaluate** | Anthropic early preview (Week 15 Apr 2026) ships CLI→web-editor→run-or-pull-back-local flow. Matches the Antigravity-style inline-plan-review UX Roland described wanting. 1-hour spike on a real issue. Subsumes prior "inline-comment review UI" Consider item |
| Prompt cache 1h (`ENABLE_PROMPT_CACHING_1H`) | Default 5m | **Adopt** | Immediate win for long sessions. Set in `.claude/settings.json` |
| Away summary (`CLAUDE_CODE_ENABLE_AWAY_SUMMARY`) | Unclear default behavior | **Investigate first** | May already be active via telemetry path. Understand interaction with /focus before enabling |

### Related new roadmap items (simpler-tool implementations)

| Item | Source | Status | Notes |
|------|--------|--------|-------|
| File-polling watchdog helper | Row 7 extract | planned | `.agent/scripts/watch_progress.sh` — polls progress.md across worktrees, terminal bell / notification on status change. ~50 LOC bash. Implements watchdog pattern without Agent Teams |
| Swarm-of-personas for /review-code | Row 7 extract | planned | Already captured as sub-item of the /review-code enhancement row above. Parallel `Agent()` subagents with distinct personas |
| Run `/fewer-permission-prompts` on recent transcripts | session catch-up | planned | Immediate win; feeds #110 |
| Apply gstack #993 tilde-in-assignment fix | session catch-up | planned | Concrete permission-prompt reduction pattern |
| Audit #56 scope modes + #71 brainstorm for mode-posture bias | session catch-up | planned | Paired-examples pattern check on known multi-mode skills. Becomes more important under Opus 4.7 literal-following |

### Principles to add (not roadmap items, but design constraints)

- **Framework resilience** — Skills and commands should work under any supported framework. `AGENTS.md`, which Codex and agy read directly, and the adapter files (CLAUDE.md, Copilot) must cover the same ground. Motivation: Claude outages force fallback
- **CLI-first** — Augment the terminal; don't replace it. Management-layer tools live alongside direct observation, never between user and agents (D5 visibility)
- **Workspace/project parity** — Every practical tool handles both types. `--type workspace|project` is the canonical shape

These go in AGENTS.md under a new "Design principles for new tooling" section (separate PR — AGENTS.md changes require "Ask First" approval).

## Unphased

Small fixes that can be done anytime.

| Item | Issue | Status | Notes |
|------|-------|--------|-------|
| Research skill worktree fix | #45 | done | Fix project worktree path + staleness tracking |
| Gemini CLI PATH resilience | #82 | done | Fallback path detection added (PR #99) |
| Stale venv/hook detection after rename | #13 | done | `make validate` detects, `make repair` fixes (PR #101) |
| worktree_list.sh stray local_porcelain | #134 | done | Bug: command-not-found error |
| cross_model_review.sh outside worktree | #133 | done | Bug: fails when invoked outside target repo worktree |
| Git-bug fallback warnings + smoke test | — | planned | Lesson from ros2 #418 silent-fallback trap. `_issue_helpers.sh` falls through to `gh` silently; add visible warning on miss. Smoke-test `git bug bug --format json` in `make validate` |
| Workspace/project parity audit | — | planned | Generalize workspace-only tooling: `dashboard.sh`, `update_roadmap.sh`, `validate_workspace.py`. Per 2026-04-19 session principle: every practical tool works with both types; design section: [Registry and adapters](design.md#registry-and-adapters) |
| Port ros2 #436 behavioral-patterns knowledge | — | planned | From 2026-04-19 reflection on ros2 field work. New knowledge docs: agent behavioral patterns (time blindness, spec rigidity, unauthorized policy decisions), autonomous logging, discuss-before-editing, approval scope discipline. Port concept-not-mechanism: coordinator role, research-agent-as-shared-resource |

## Decided Against

Items considered and rejected, with reasons. An item here can be reconsidered if things change.

| Item | Considered | Reason |
|------|-----------|--------|
| Forgejo / local self-hosted git forge | 2026-04-19 session (prompted by ros2 #423/#355) | Ros2 needs it because field machines can't reach GitHub. We have no comparable constraint — always-online single-machine setup. Hosting cost + new dependency without addressing real pain here. Revisit only if GitHub-dependency friction grows materially |
| Coordinator-intermediated mode | 2026-04-19 session | Would require the coordinator to sit between Roland and sub-agents. Incompatible with direct terminal visibility that Roland uses for debugging (watch agents in action, scroll back to see process). Any coordinator must be additive-only |
| Ros2 tmux ATC protocol (verbatim port) | 2026-04-19 session | Solves multi-machine/remote-agent visibility problem. this workspace is single-machine local — agents don't drive each other's tmux panes. Protocol would add overhead without fitting the actual failure mode |
| Mandatory commit squashing before push | 2026-04-19 session | We merge with `--merge` (not `--squash`), so branch history = PR history. Squashing would hide useful intermediate state. Commits are cheap; keep them honest. `fixup!` autosquash remains optional per-developer |
| One sit-rep over the workspace and every registered root | 2026-11-09, #418 | The owner, 2026-11-09: "a sit rep in gz4d is just for that project and one in the workspace is just for the workspace. The idea of having a personal assistant type skill or something for ~ is where a sitrep that combines workspace and all projects might belong." The sit-rep reads the session's own root (#418); the combined view goes to that later personal-root skill, which does not exist yet, so there is nothing to check until it does. Replaces the Direction deferral "The sit-rep over every registered root with a Direction section" |
| Git refs for per-issue review state (`refs/agent-state/issue-N/reviews`) | 2026-03-22 brainstorm (Storage model) | Explored in depth: crash-safe, shared across worktrees, scoped per issue. Deferred as premature complexity; review state lives in `.agent/work-plans/issue-N/progress.md` (design section: [Review loop and timeline](design.md#review-loop-and-timeline)) |

## To Consider

New findings from inspiration tracker, not yet discussed in a brainstorm session.

### Cross-Workspace Analysis
- **Cross-project retrospective** — Analyze git history, PR reviews, and issue patterns across workspaces to surface recurring friction and coordination issues. Start with fork-type sources (ros2_agent_workspace) where history is deeper. Source: gstack /retro global
- **Test coverage catalog** — Shared audit showing test status across skills and scripts. Aggregates what's tested, what's missing, as a dashboard layer on top of skill testing (#41). Source: gstack test coverage catalog

### From session reflection (2026-04-19)

Cherry-picked from a recon scan of tracked inspirations since last refresh (2026-03-31). Not yet triaged — evaluate during a future brainstorm.

- **Tilde-in-assignment permission-prompt fix** — Bash pattern change that silences Claude Code permission prompts on common script patterns. Concrete, portable. Source: gstack #993. Feeds #110
- **Subagent isolation for context rot** — Strengthen `/review-code`'s adversarial specialist against long-context degradation. Source: gstack #1030
- **`/context-save` + `/context-restore` skill pair** — Compare against our `progress.md` pattern; may offer a formalization or complementary capability. Source: gstack #1064 (renamed from `/checkpoint`)
- **Cross-model benchmark skill** — Compare outputs across models for the same review/task. Possible enhancement to `cross_model_review.sh`. Source: gstack #1040
- **Worktree consent pattern during implementation** — Adds a confirmation gate we don't have. Source: superpowers #1124
- **Multi-repo worktree guidance** — Their docs may be sharper than ours. Source: superpowers #1123
- **Agent behavioral patterns (from ros2 field experience)** — Time blindness, spec rigidity, unauthorized policy decisions, inventing causal narratives. Source: ros2 #436
- **Autonomous logging during operations** — Batch-write findings without per-entry commits. Source: ros2 #436
- **Discuss design before editing** — For content/creative changes; direct edits are fine for code fixes. Source: ros2 #436
- **Approval scope discipline** — One approved command ≠ approval for follow-ups. Source: ros2 #436
- **Research-agent-as-shared-resource** — One agent does research while another implements. Source: ros2 #436

### From superpowers (2026-05-07)

- **drill / evals harness** — Python-based skill compliance benchmark with multi-backend support (Claude / Codex / Gemini variants), 30+ scenario YAMLs, LLM verifier + deterministic assertions, 122-test pytest suite. The workspace has ~25 skills with no behavioral tests; explore a scaled-down version for our context. Source: obra/superpowers — `evals/` on dev branch (PR #1488)
- **plan-review-cycle skill** — Adversarial plan review skill that sits between writing-plans and executing-plans. Compare against our existing `/review-plan` skill body; absorb stronger patterns. Source: obra/superpowers — PR #1473 (merged)

### From gstack (2026-05-07)

- **Plan-* skill STOP gates + anti-shortcut clause + floor tests** — Harden `/plan-task` and `/review-plan` against the "agent claims phase done without firing the gate" failure mode (esp. under Opus 4.7 literal-following). Pattern: explicit anti-shortcut prose forbidding skip-ahead, gate-tier tests verifying `AskUserQuestion` floor count, optional sub-LLM recommendation judge. Complements row 192's mode-posture audit. Source: gstack v1.21–v1.27 (#1255, #1296, #1313, #1354)
- **AskUserQuestion cadence + Pros/Cons format** — Knowledge-doc entry capturing cadence rules (don't batch unrelated; ask in natural decision order; don't front-load) plus Pros/Cons-style option framing for tradeoff-shaped decisions. Audit pass on heavily-used skills. Source: gstack v1.10.0.0 (#1178)
- **Operational-learning vs Layer 5 clarification (research item)** — Investigate gstack's gbrain transcript ingest + per-skill manifests as an "operational learning" pattern and contrast with our Layer 5 review-architecture (continual learning via #42 → #69). Determine whether anything portable beyond what Layer 5 already encodes. Source: gstack #647 (v0.13.8.0) + gbrain federation surface (v1.9–v1.27)

### From ros2_agent_workspace (2026-09-14)

Framing for this round was "does anything change the #172 path?" — it doesn't; upstream spent the period patching root/manifest resolution problems that the registry + adapter model removes structurally, and its new manifest fallback converges on the bootstrap landed in #237.

- **Sync false-green fix** — Both sync paths (`ros2_colcon` `adapter_sync`: `pull failed (continuing)` then `Sync complete.` exit 0; `single_project` `sync.py`: prints `✅ Sync complete.` regardless of `sync_repo` outcome) report success after per-repo failures. Port the per-repo outcome classification (updated / skipped / FAILED with cause), "no repos enumerated is not all-clear", and a documented exit-code contract, with cases in both adapter suites. Source: rolker/ros2_agent_workspace — #609 / PR #611
- **Janitor sweep** — Scheduled staleness/drift loop chaining the detectors we already have (`audit-workspace`, `audit-project` rotation, `issue-triage` at 90 days, research-digest freshness header) into one timestamped report where every check ends OK / FINDINGS / SKIPPED(reason) / FAILED(reason) and "clean" requires all checks to have run. Report-only first; publish + trigger (Routines vs cron) decided separately — pairs with #187. Source: rolker/ros2_agent_workspace — #569, PR #625 `janitor-sweep` skill
- **Documentation & instruction impact seam** — `plan-task` gains a "Documentation & Instruction Impact" section, `review-plan` a matching evaluation dimension, `review-code` governance specialist a doc-impact check; the principles guide's Consequences Map gets doc-impact rows. Source: rolker/ros2_agent_workspace — #596 / PR #597
- **No-symlink rule for package worktrees (#172 step 6 phase 3 constraint)** — When `git worktree add` fails for a git repo, hard-stop with the collected stderr; never fall back to symlinking the real checkout into the worktree (upstream's fallback let a dispatched phase switch the main clone's branch). Symlinks stay only for genuinely-not-a-git-repo paths. Source: rolker/ros2_agent_workspace — #598
- **ADR "Provisional" status** — Third ADR status for decisions that are made and binding but whose details are still being proven by implementation, so refinements don't require a superseding ADR. ADR-0011 (adapter contract, verbs proven one project type at a time) is the local case. Adopt once upstream's ADR lands or write ours first. Source: rolker/ros2_agent_workspace — #620
- **`merge_pr.sh --skill <name>`** — Skill worktrees (research, inspiration-tracker) still need the headless `--pr` path plus manual `worktree_remove.sh --skill` after merge. Fold into the #191 `/merge-pr` work. Source: rolker/ros2_agent_workspace — #562

### From ros2_agent_workspace (2026-07-14)

- **Per-repo root AGENTS.md for the project repo** — Copilot code review reads a repo's root `AGENTS.md` (since 2026-06-18); project repos get Copilot PR reviews with zero instructions today. Port the thin "reference, never fork" template (~40–60 lines with a standalone context block for Copilot) + ADR + onboard-project/audit-project wiring. Source: rolker/ros2_agent_workspace — ADR-0017, `.agent/templates/project_agents_md.md`, PR #567
- **Run .agent/scripts/tests/ in CI** — Add a `make test-scripts` target + CI job running our 4 hermetic script tests (currently manual-only; `validate.yml` has lint + docs jobs but no test job). Source: rolker/ros2_agent_workspace — #509/PR #510, `.agent/scripts/tests/run_script_tests.sh`
- **Agent-identity CI check** — Env-independent CI check rejecting PRs where an agent-convention branch has commits whose primary author email matches a human pattern (Co-Authored-By trailers deliberately exempt). Complements the fragile env-var-based local enforcement; adapt the patterns to the derived identity (`<local>+<framework>@<domain>` from the checkout's git email, `identity_base.py`, #455). Source: rolker/ros2_agent_workspace — #468, `.agent/hooks/check_pr_authors.py` + `identity_patterns.py`
- **Review convergence/ship signal** — Pre-push review rounds get a ship-vs-continue verdict (round = prior review entries + 1; ship when no must-fixes, or round ≥ 2 with ≤2 mechanical, non-rising must-fixes) so review loops don't run indefinitely. Related data point: they made Copilot Adversarial opt-in after measuring context cost, defaulting to a dual-lens Claude pass. Source: rolker/ros2_agent_workspace — #537/PR #543, #467/PR #517
- **Orchestration reference design (updates Tier-3 stance)** — `dispatch_subagent.sh` + `/run-issue` + `/address-findings` + ADR-0015 handoff contract: local-first, terminal-based, `AskUserQuestion`-checkpointed lifecycle orchestration where the host fetches inputs and publishes outputs and the sandboxed phase has no GitHub auth. Not a port candidate now, but the closest-to-home reference if mechanical backlog pressure ever makes orchestration (agent-orchestrator Tier-3 defer, D5 additive-only) worthwhile — it satisfies most of our CLI-first constraint. Source: rolker/ros2_agent_workspace — #470/#481, ADR-0013/0015

### From the 2026-09-14 inspiration sweep (gstack, superpowers, engram, project-codeguard, harness-starter-kit, cc-harness-skills, diffx)

Seven sources refreshed in one pass (one digest PR each; the ros2_agent_workspace round is recorded separately above). Framing question was whether anything changes the #172 redesign path. Nothing does; four sources independently supply design input for it, grouped first.

#### Design inputs for #172 (adapters, registry, manifests, variants)

- **Adapter-config factory with parity proof** — Collapse per-type adapter config into a defaults + overrides factory; a dump-diff test proves the refactor changed nothing, a test pins "accepted verbs ⊆ dispatched verbs", and an unread-field audit catches config nobody consumes. Input to ADR-0011's contract as more types land. Source: garrytan/gstack — `defineHost()` wave (v1.60–v1.84)
- **Harness-adapter contract checklist** — Per-adapter definition-of-done with a live acceptance test, a never-write-into-external-repo rule (maps to the P-X level in #172), a manifest registry that keeps N per-host manifests in lockstep, and an "does an existing type already cover this?" gate before adding a type. Source: obra/superpowers — `docs/porting-to-a-new-harness.md` rewrite, `.version-bump.json` (v6.3.0)
- **State-root discipline for multi-project hosting** — One resolver for every reader and writer of agent state; per-project state keyed by canonical slug with self-heal; agent state is never written into a project checkout; registering one project must not reclassify another. Rules for the registry (#227) and for #239. Source: garrytan/gstack — multi-project state-root bug cluster
- **Setup-time variant rendering** — Render host × model (here: role × distro) variants from one template at setup time, keyed off project-owned config, instead of maintaining copies. Shape for #172 step 7 role variants. Source: garrytan/gstack — per-model overlay rendering
- **Policy kernel + on-demand topic bodies** — Split agent guidance into a small always-loaded kernel of WHEN/DO/READ/BOUNDARY entries plus topic bodies loaded on demand, with a body-load histogram to find dead guidance. Shape for shared-kernel-plus-variant instruction files across #172 variants; also the enforcement half of the skill-carving row. Source: shiblon/engram v0.16.0
- **Manifest source tracking + update/refresh verbs** — A manifest records the workspace commit it was last reconciled against; `update`/`refresh` classify each incoming change as applied / skipped / deferred, never overwrite, and report. Concrete cascade model for the M level in #172 step 4. Source: harnessworks/harness-starter-kit — `.harness/source.json`, `/harness update`
- **Manifest-carried rule packs** — Project rule packs (security or convention rules with frontmatter) travel as manifest payload and are refreshed by `adapter sync`, mirroring a consumer-side update workflow. Additive #172 step 4 input. Source: cosai-oasis/project-codeguard — rule packaging + consumer update flow
- **Ownership gate for generated files** — Generated files carry a provenance marker; regeneration proves ownership before overwriting, backs up customized copies, and reports foreign entries. Protects `make generate-skills` output and manifest-generated files. Source: garrytan/gstack — generated-file ownership wave

#### Enforcement and drift

- **Failure memory with a detection link** — A failure record must cite an existing detection check (path or make target verified to exist; non-committal prose rejected). Mechanical form of "a change includes its consequences". Source: harnessworks/harness-starter-kit — memory validation
- **Decision-memory diff warning** — PR check: watched infrastructure paths changed without a `docs/decisions/` diff triggers ADR-or-explain. Source: harnessworks/harness-starter-kit
- **Coupling findings taxonomy for audit-workspace** — Orphan Constraint / Orphan Feedback / Unoperationalized Memory / Ungoverned Change Type / Promotion Gap as named finding classes so audits are comparable run to run. Source: harnessworks/harness-starter-kit — coupling diagnostic
- **Adapter-file drift check** — CI check that CLAUDE.md, CODEX.md, and the Copilot/Gemini instruction files stay thin routers over AGENTS.md (ADR-0006). Source: harnessworks/harness-starter-kit
- **Governance wording regression tests** — Unit tests pinning load-bearing AGENTS.md / PRINCIPLES.md sentences; lighter than the drill/evals harness. Source: harnessworks/harness-starter-kit
- **Forbidden-filenames hook** — Pre-commit rejection of `*_old`, `*_backup`, `temp_*`, `*.bak`. Source: harnessworks/harness-starter-kit
- **Context-budget ratchet** — Committed size fixture + ratchet test for always-loaded instruction mass; the enforcement half of the skill-carving row (ros2 #564 lacks it). Issue 258 (open) adds it for carved skills: `test_skill_size.sh` with a budget file that is only lowered. Source: garrytan/gstack
- **Test-lane honesty tripwires** — Every suite must provably run in some CI lane; exit codes must survive `| tee`; a suite that runs 4% of itself must not exit green. Fold into the test-coverage catalog row; #235 made the adapter suites live in CI. Source: garrytan/gstack — fail-open sweeps
- **Experiment registry with exit conditions** — Every non-stable feature declares a hypothesis and the observable events that promote or remove it; a test checks registry/CLI agreement; each minor release reviews entries. Fits #172 trials and audit-workspace. Source: shiblon/engram
- **Skill frontmatter schema + version gate** — CI validator for skill frontmatter and a one-version-everywhere check; audit-workspace has no skill schema check today. Source: cosai-oasis/project-codeguard

#### Review, dispatch, and untrusted input

- **Spawned-session dispatch contract** — Dispatcher sets a spawned marker; gates auto-resolve except destructive ones; decisions are returned to the parent as an array; the completion trigger must be a verified signal; `run_in_background:false` pinned where a result is needed. This sweep exercised exactly this. Source: garrytan/gstack
- **Rulings, not stalls** — A controller ledgers non-catastrophic rulings instead of parking on the human; only four hard stops; decisions surfaced at finish. Fixes the ask-user-stall default in multi-step skills. Source: obra/superpowers SDD (v6.2–v6.3)
- **Tracker-text trust envelope** — One ingress helper envelopes PR/issue/comment text as data before it enters context; a CI scanner fails raw reads. Five skills/scripts here read tracker text raw. Source: garrytan/gstack
- **Content-bound review evidence** — "Tests passed" / "reviewed" claims bind to a content fingerprint of tree + command + max age; revives the deferred #51 idea with its missing piece. Source: garrytan/gstack
- **Dispatch fan-out lessons** — Closed-set read-only authority for reviewers, plan mode redirects writes, accepted ≠ enforced, measured context-suppression cost, keep one whole-change reviewer. Audit `cross_model_review.sh` and review-code against it. Source: shiblon/engram — dispatch design notes
- **Agent-skill security checklist** — Tool allowlists, filesystem/network bounds, logging, human-in-the-loop for high-risk actions; concrete checklist for skill-importer's safety step. Source: cosai-oasis/project-codeguard PR #112
- **Question vs change-request split in triage-reviews** — Questions get a reply and stay open; change requests get applied, replied, resolved. Small absorb. Source: wong2/diffx
- **Skill activation and targeting evidence** — Field evidence that "applies to any code" skills get skipped and over-broad targeting loads most of a corpus; addendum to the skill-authoring guidance row. Update 2026-11-13: the targeting half (#121) was fixed upstream; the activation half (#117) is still open. Source: cosai-oasis/project-codeguard #117/#121

#### Method and memory

- **Writing-good-tests principles** — Name the break, assert behaviour not text, mutation check; for `test-engineering` and our script tests (several grep script text today). Source: obra/superpowers `writing-good-tests`
- **Three-path brainstorm router** — Spike / bounded / architectural off-ramp with stage-bound approval and a one-way ratchet, for `/plan-task` → `/review-plan` instead of always-full-ceremony. Source: obra/superpowers
- **Memory consolidation rule** — Surface contradictions and duplicates before writing memory instead of appending. Cheap anti-drift rule for MEMORY.md. Source: shiblon/engram
- **Reuse ladder + shortcut-debt markers** — Reuse-ladder paragraph in skill guidance; shortcut decision-id markers harvested at retro. Native `/simplify` covers the lens. Source: garrytan/gstack
- **Verification tri-state vocabulary** — verified / unverified / failed output contract and "never imply validation ran"; annotation on #29. Source: LearnPrompt/cc-harness-skills
- **Continuation-summary template** — Nine-section compaction summary preserving every user correction and the next aligned step; shapes the progress.md checkpoint block in the Session Intelligence Layer row. Source: LearnPrompt/cc-harness-skills

### From gstack (2026-07-14)

- **Skill carving / token reduction** — Carve large skill bodies into a thin always-loaded skeleton + on-demand `references/` sections, with an eval floor so carving can't silently break behavior. Gstack cut catalog tokens 56% and /ship's always-loaded mass 59%; ros2's open #564 (slim AGENTS.md via enforcement-backed criterion) is the same concern from the fork side. Audit our largest SKILL.md bodies first. Part one of issue 258 (open) carves `design-discussion` (an entry file of about 22 KB, from 63 KB, its budget in `.agent/scripts/tests/skill_size_budget.txt`, and eight reference files), checked by `skill_carve_check.sh` and fresh-agent runs; `sitrep`, `run-issue`, `inspiration-tracker`, `onboard-project` and `review-code` are later parts. Source: garrytan/gstack v1.46/v1.54/v1.56/v1.57.0, issues #2214/#2238
- **AUQ fallback + AUTO_DECIDE contract** — Extension to the existing AskUserQuestion-cadence item: prose fallbacks to question gates get abused unless scoped to verified runtime tool failure, and agent self-decide needs an explicit declared carve-out (AUTO_DECIDE class), not ad-hoc judgment. Source: garrytan/gstack v1.31.0.0 → v1.48.0.0 → v1.57.2.0 arc
- **Consult memory before asking** — Ask-side rule for skills: read memory, progress.md, and ROADMAP context before AskUserQuestion; only ask what can't be looked up. Knowledge-doc entry + audit pass on question-heavy skills. Source: garrytan/gstack v1.52.1.0 (brain-aware planning)
- **Unresolved-decisions declaration in review reports** — Review/triage report formats must explicitly list decisions raised but not resolved, so nothing silently drops between rounds. Convergent with ros2 #527 (surface deferred findings across rounds). Source: garrytan/gstack v1.57.7.0
- **Fail-closed hook audit** — Verify enforcement hooks (e.g. pre-commit) fail closed when their own machinery breaks; gstack's community bug wave found 4 security guards failing open. Add explicit fail-closed cases to hook tests. Source: garrytan/gstack v1.57.6.0

### From superpowers (2026-07-14)

- **Subagent review economics** — Adopt v6.0.0's field-tested dispatch rules piecemeal in review-code / cross_model_review: controller may not coach reviewers (no suppressing findings or pre-rating severity); task text + diffs handed to subagents as files, never pasted into the prompt; every dispatch names its model explicitly (unnamed inherits the most expensive tier — convergent with ros2 #539); reviewers are read-only and skeptical of implementer rationales; progress ledger enables context-loss resume. Upstream evals: ~2× faster, ~50% fewer tokens at par quality. Source: obra/superpowers v6.0.0 release notes, #1717/#1744
- **Plan structure blocks for plan-task** — Add a Global Constraints block (binding rules copied verbatim so they reach downstream implementers/reviewers), per-task Interfaces block (what each task consumes/produces), and right-sizing guidance (a task earns its own test cycle + review pass). Upstream A/B: one fix round vs two-to-four for control. Source: obra/superpowers v6.0.0 Writing Plans
- **Skill-authoring guidance knowledge doc** — "Match the Form to the Failure" (flat prohibitions fix discipline slips; worked examples fix output-shape problems) + "Micro-Test Wording" (sample a phrasing against a no-guidance control before committing; variance is a warning). Closes the older script-vs-prose deferral. Addendum 2026-11-13: cite project-codeguard's published three-condition SecurityEval numbers — a short secure prompt gave 22 findings at +19% cost, the full skill 26 at +188%, on one model; 30 vs 35 on the other (scanner findings, upstream's own cost estimates, not independently checked) — and cross-reference the retirement-criterion line in the 2026-11-13 block below. Source: obra/superpowers v6.0.0 Writing Skills, #1741; cosai-oasis/project-codeguard SecurityEval results

### From engram (2026-07-14)

- **Authoritative-channel promotion for load-bearing memories** — Audit rule: a standing correction or hard rule stored only in recall-style memory (`<system-reminder>` blocks) is silently beaten by instruction-file text; promote load-bearing feedback/preference memories into CLAUDE.md/AGENTS.md (or the memory index) where they compete at the right priority. Engram hit exactly this ("a preference stored only in engram is silently beaten by harness") and now renders invariants+preferences into the authoritative channel. Source: shiblon/engram v0.11 priority-ladder commits

### From agent-orchestrator (2026-07-14, archival round)

- **CI-failure watcher (minimal reaction system)** — Small script that watches `gh run list` for the branches of active worktrees and notifies/wakes the responsible session on failure. The minimal-extraction version of AO's webhook reaction system; pairs with the ros2 dispatch/run-issue reference design. Source: ComposioHQ/agent-orchestrator #1347 + feedback-routing design doc
- **Duplicate-spawn prevention** — Before starting work on an issue, check whether a worktree/agent already exists for it and fail loud (worktree_create.sh partially covers this; the gap is cross-session awareness). Source: ComposioHQ/agent-orchestrator #1337
- **Code-review-as-slot** — Treat reviewer personas as pluggable implementations behind one review interface, so alternate reviewers (different models, different lenses) can be swapped without editing the review-code skill body. Source: ComposioHQ/agent-orchestrator #1339/#2572

### From overstory (2026-07-14, archival round)

- **STEELMAN document pattern** — Before adopting any workspace-wide approach (orchestration, new skill class, major tooling), write the strongest case *against* it — as a STEELMAN section in the ADR or a standalone doc. Overstory's own STEELMAN.md (compounding error rates, cost amplification, debugging-as-forensics) remains the model artifact and validated our own Tier-3 defer reasoning. Source: jayminwest/overstory STEELMAN.md (archived, readable)
- **Base+overlay prompt split** — Separate role HOW (reusable base: workflow, constraints, capabilities) from task WHAT (per-invocation overlay: task ID, scope, branch). Candidate outcome of the existing prompt-audit sweep row rather than a separate effort. Source: jayminwest/overstory agents/*.md + ov sling overlay architecture
- **Agent role vocabulary** — Named role catalog (builder, coordinator, lead, merger, monitor, reviewer, scout, supervisor) as the working vocabulary when formalizing multi-persona review (swarm-of-personas row). Source: jayminwest/overstory agents/ catalog

### From the 2026-11-13 inspiration sweep (claude-code, gstack, superpowers, worktrunk, project-codeguard)

Items the owner roadmapped from this round; the rest of each source's findings are decided or still pending in its digest.

- **Try `/doctor prompt-audit` on the workspace** — Run Claude Code's `/doctor prompt-audit` (2.1.283; audits CLAUDE.md, skills, agents and commands for patterns written for older models) once, read the report, then decide whether `/audit-workspace` should use it. Owner's note: "it might become part of the janitor routines" — see the "Janitor sweep" line above. Source: anthropics/claude-code — changelog 2.1.283
- **Dispatcher to Workflow scripts and agent files** — Replace `dispatch_phase.sh`'s hand-rolled state machine with Workflow tool scripts + `.claude/agents/*.md`, keeping `progress.md` as the durable timeline. Note 2026-11-13: Workflow resume now serves finished agents from the run's journal (2.1.305, 2.1.318) and `CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL` sets one model for workflow agents, so two reasons for the hand-written dispatcher are weaker; read from the changelog, not tried here. Source: anthropics/claude-code — changelog 2.1.305, 2.1.318
- **Retirement criterion for skills and review phases** — Keep a skill or review phase only if it finds things a plain model does not, measured on a known case. Gstack cut a review skill after a plain model found 15 of 16 planted flaws without it and the skill cost 7.1x (their numbers, not verified). Source: garrytan/gstack — plan-eng-review retirement
- **Progress entries record their commit** — Every progress entry records the commit it describes, and a resuming phase states the commits landed since before acting. Owner's note: "this seems like it could be useful". Source: garrytan/gstack — `/context-save` / `/context-restore`
- **Friction counts from existing records** — A small reader that counts, per skill or phase, questions to the owner, refusals and review rounds from existing records (transcripts, progress records), printing "not tracked" where there is no data. Feeds the friction log and the retirement-criterion line above. Source: garrytan/gstack — friction-by-skill metric
- **Skill size vs the compaction re-attach limit** — Long skills may be cut at 20,000 characters when re-attached after compaction (superpowers release notes; not confirmed in the Claude Code changelog). First confirm the limit; only if it holds, split and add a size check. Measured 2026-11-13, six `SKILL.md` files over 20,000 bytes: sitrep 64,934; run-issue 52,000; review-code 37,180; audit-project 24,489; onboard-project 24,446; triage-reviews 23,702. Owner's note: "this is part of a bigger effort to streamline instructions". Source: obra/superpowers v7.0.1 release notes, `tests/skill-size/test-skill-size.sh`
- **Native worktree entry vs `cd` in `/start-task`** — Read worktrunk's `plugins/worktrunk/skills/wt-switch-create/rationale.md` in full and try its sequence once (leave the current worktree session, `cd` into the other repository, enter the worktree by path with the native tool) to decide whether `/start-task` should use native entry instead of `cd`. The session-root rule (a session only changes the root it was launched in) may shrink the gain. Source: max-sixty/worktrunk — `wt-switch-create` skill

### Research topics to add (not tracker items)

Candidates for `.agent/knowledge/research_digest.md`, separate from roadmap items.

- **Claude Opus 4.7 behavioral changes since 4.6** — What shifted, especially for cache-warm session management, subagent dispatch, context handling. New topic.
- **Permission prompt patterns across frameworks** — Cross-reference gstack #993 + our #110. What do other frameworks do? New topic.
- **Git-bug v0.10.1 syntax drift lesson** — Brief entry capturing what ros2 #418 found and how we avoided it (for future-us when we upgrade git-bug again)

## Cross-cutting Decisions

Decisions that apply across multiple items.

History, kept as dated rationale and not kept current. How the parts fit today is in the sections of [`docs/design.md`](design.md#the-design).

### Storage model

Now in [Review loop and timeline](design.md#review-loop-and-timeline).

### Review architecture (5-layer model)

Unifies review-related items from superpowers (#27), gstack (#47, #49, #51,
#52, #54, #55), and brainstorm into a single coherent system:

```
Layer 1: Adaptive depth (#47)
  Scale review effort to change risk (diff size, file type, complexity)

Layer 2: Cognitive patterns (#54) + spec/quality split (#27) + adversarial (#55)
  What to look for, organized by concern type. Spec compliance (does it
  meet requirements?) separated from code quality (is it well-written?).
  Adversarial pass challenges the agent's own work.

Layer 3: Fix-first (#52)
  Fix mechanical issues during review, only flag judgment calls.

Layer 4: Tracking (#51) + plan status (#49)
  JSONL records what was found and fixed. Plan file shows whether the
  review addressed all planned items.

Layer 5: Continual learning (#42 -> #69)
  Misses feed back into cognitive patterns. Copilot review findings
  that local review missed become learning signals.
```

### Progress as lifecycle record

Now in [Review loop and timeline](design.md#review-loop-and-timeline).

### Roadmap over issues for planning

Inspiration tracker adds findings to the "To Consider" section instead of
creating GitHub issues. Issues are created only when work is ready to begin.
This keeps brainstorming local (no GitHub API calls to fetch 25 issue bodies)
and reduces issue noise.

### Triage-and-fix sessions

During brainstorm or triage sessions, obviously correct fixes (doc updates,
config, skill text) can be included in the same PR rather than opening
separate issues. Harder fixes that need verification stay as issues. The
draft PR serves as the review checkpoint — review the diff and let Copilot
check it before merging. Review layers are batched, not bypassed.

### Permission prompt reduction strategy

1. Log all tool use via PreToolUse hook to `~/.claude/tool-use-log.jsonl`
2. After a week, analyze patterns to find always-approve commands
3. Build targeted allowlist (e.g., read-only git commands)
4. Migrate multi-step skill sequences to scripts (fewer permission checks
   + fewer tokens)
5. Add explicit progress reporting to skills to replace the visibility
   lost from fewer prompts

## Design History

### Original C->B->A phasing

The initial brainstorm organized items into three phases based on dependency
reasoning: Phase C (Honest Advisor — how agent thinks) must come first
because everything downstream benefits from better thinking. Phase B
(Careful Builder — how agent works) depends on honest thinking. Phase A
(Diligent Reviewer — how agent evaluates) depends on careful building.

This was revised to pain-first prioritization because the C->B->A ordering
optimized for architectural elegance but scheduled the biggest pain points
(permission prompts, Copilot review loop) last. The dependency reasoning
remains valid — items within each priority group are still sequenced so
foundations come before things that depend on them.

### Inspiration sources

This roadmap draws from four external projects tracked by `/inspiration-tracker`:

- **gstack** (garrytan/gstack) — Skills framework with hierarchical review
  pipeline (office-hours -> CEO review -> eng review -> design review -> ship),
  anti-sycophancy patterns, completeness principle, safety hooks, friction
  self-reporting, JSONL analytics
- **superpowers** (obra/superpowers) — Headless skill testing, spec/quality
  review split, auto-triggering skills, systematic debugging, verification
  before completion
- **microsoft/skills** — Progressive skill disclosure, YAML scenario testing,
  structured agent handoffs, success indicators, continual learning
- **gastown** — Git-backed persistent work state ("beads"), agent health
  monitoring, inter-agent messaging (nudge/mail), session continuity ("seance")
- **ros2_agent_workspace** (rolker/ros2_agent_workspace) — Fork origin of this
  workspace. Web dashboard, tmux session strategy, workflow modes, enhanced
  start-task

Several roadmap items blend ideas from multiple sources. Key blends:
- **5-layer review architecture**: superpowers spec/quality split + gstack
  adaptive depth, cognitive patterns, fix-first, JSONL tracking, adversarial
  review
- **Systematic debugging** (#31): superpowers 4-phase investigation + gstack
  "Iron Law: no fixes without root cause"
- **Skill chaining** (#60): gstack `benefits-from` field + superpowers
  auto-triggering
- **Brainstorm multi-level modes** (#71): gstack's 4-skill hierarchy (office-hours,
  plan-ceo-review, plan-eng-review, plan-design-review) adapted as modes within
  a single skill with auto-detection
- **Session continuity** (#36 + #70): gastown's "seance" cross-session query +
  workspace-specific crash recovery needs
- **Skill testing** (#28 + #41): superpowers headless JSONL transcript parsing +
  microsoft declarative YAML scenarios as complementary approaches
