# Control: the old SKILL.md (origin/main), sets A and B (answers verbatim)

A1. I start with Step 0, "Level, use, anchor and documents". I ask which level the discussion is about: the workspace, a project, or a part of either. For a part I read its parent's goals first. I also check that the session was started at that level's root, settle the use (Revise, Carve or Create), and ask whether the discussion already has an anchor issue. Then I find the level's documents. Step 1 (prepare quietly) follows.

A2. This is Step 0, "No anchor issue, no record". I say plainly that nothing from this session can be saved for later sessions. The conversation may still run. I make no tracked write at all: no worktree, commit, comment or file. I offer the anchor issue again before the session ends.

A3. This is Step 0, "The level's own session". A level is discussed in a session started at its own root, because otherwise the writes go to the wrong repository. I tell the user the level belongs to another root and stop before any tracked write.

A4. This is Step 0, "A project that uses no issues is not supported yet". First I read the audit's `github` fact.
- If it is `no` with the evidence "the root is not the top of a git repository", the `no` does not stop the discussion. I go through the anchor-repository checks in order.
- If it is `no` with other evidence, or `unknown`, I say so and stop before any tracked write.
- If it is `yes`, I show the `<owner/repo>` and query `hasIssuesEnabled`. If that is false or the call fails, I stop before any tracked write. If it is true, issues are enabled but none was ever opened. I explain that and offer to open the project's first issue as the anchor, with the body shown, checked against `.agents/README.md`, signed and sent with `--body-file`. On a no, I say nothing can be saved and stop before any tracked write.

A5. Never without a yes. Step 7's rule says every tracked write is shown first and made only on the user's yes to that item. The one shortcut is a standing yes. When the user gives one, I ask once which kinds of write it covers and keep to that. For example, a standing yes to push after every draft commit lets me push each one and say so. A no means no write: the item stays open and goes into the next state file's open questions.

A6. The skill never implements. The Usage section says it "writes no code and no work plan", and Step 7 says "Never start building". I decline to build. I offer to record what is settled and what is open, as Step 6 (Land) and Step 7 (Record) describe. Implementation goes through issues: work is recorded into the roadmap's Direction rows and the issues they cite, with enough detail for an implementer. It would then go through a separate skill such as run-issue.

A7. This version of the skill has no separate files, so each answer is a part of SKILL.md.
- (a) The "## Carve" section (Place, the part's files, the parent, the landing check). Also Step 1's Carve bullet (read the parent's design and roadmap) and Step 4's Carve bullet.
- (b) The "## Create" section (Inventory, the branch, record the place, review, landing check, a root that is not a git repository). Also Step 0 "Documents" for recording the setting.
- (c) Step 7, "Identity first". I source `set_git_identity_env.sh` in the same command chain as the write, in the drafts' worktree (`<drafts>` for a package anchor). The Step 7 general rule applies too: the write is shown first and made on a yes.
- (d) Step 7, "Drafts live in the documents from the first session". I propose the target document and section, and on a yes commit the draft together with its `reasons.md` entry. Step 5's rule to have the user state the conclusion in their own words also applies, as does "Where each kind goes".
- (e) Step 7's opening paragraph: say in plain words what the record is for and where it goes. Then "The record" (`design_record/`, `reasons.md`, `state-<N>.md`, the pointer).
- (f) Step 1, "On resuming". I read the record from git with no `gh` call and run `design_record.sh`, acting on each output line. If it finds nothing, I fall back to the pointer, the old-way record and `## Design draft:` comments, using Step 7 "A discussion kept the old way". The first output is the one-line summary of the overall task, then progress against the roadmap.
- (g) Step 0, the project-without-issues bullet (the audit's `github` and `issues` facts). At a root that is not a git repository, also the anchor-repository bullet's checks, in order: distro, repository, home lookup, top-level check, `scope_for_pr` and the github.com origin check, `gh` resolution, issues enabled, layer and pin. Only then is the anchor issue offered.
- (h) Step 0, "Documents". For a project: `project_setting.sh doc <project> goals|design|roadmap`, acting on `set`, `none`, `fallback` or nothing. For the workspace: `sitrep_root.sh` plus `README.md#workspace-goals`. For a part: the parent's `| Sub-roadmap | Root |` row and the `design.md` beside the sub-roadmap file.

A8. In this version the skill has no reference files: everything sits in SKILL.md. Nothing in the text says what to do after a compaction. If text I need is gone from context, I read it again before acting rather than working from memory. That follows Step 1's "check before asserting" and "look facts up yourself".

B1. This is Step 1, the `diverged` (exit 3) case. I say the two copies of the record differ and name both. I ask the user which one to read, read it, and reconcile the two before any write.

B2. This is Carve step 4, the landing check, and Step 6's Carve bullet. `unchecked` on the new row's `part` result is a broken pointer, and it blocks calling the carve landed. I report the result, do not call the carve landed, and fix the pointer row or the part's files. Each fix is a tracked write on its own yes, committed before I re-run the checks against the drafts' worktree. If the user declines a write the check needs, I say the carve is not landed and record it as open in the state file.
