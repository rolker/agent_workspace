## Step 7: tracked writes

- **Identity first.** Before the first commit or comment, set the agent identity in the
  same command chain as the write, in the worktree the drafts go in:
  `cd <worktree> && source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model id>" && …`.
  For an anchor in a package repository (Step 0, `references/anchor-checks.md`), `<worktree>` is `<drafts>`, the
  owning repository's checkout inside the package worktree, never the worktree's top
  folder.
  A write made before any worktree exists (opening the anchor issue, a comment on a
  path with no drafts yet) sources it in the root's own checkout instead, the session's
  starting directory: `cd <root> && source … && …`. At a root that is not a git
  repository, source it in the anchor repository's checkout (Step 0, `references/anchor-checks.md`) instead. The
  script reads `git config user.email` in the directory it runs in: a root outside
  every repository has only the global setting, and a root nested in another
  repository has that repository's.
  It sets the commit identity and `AGENT_NAME` and `AGENT_MODEL`, which the signature
  below needs.
- **Every comment is signed.** Each comment the skill posts (the pointer, and a record
  with no file location, "No document" in `references/record.md`), and each issue body it opens, is written
  to a file in the session's scratchpad and posted with `gh issue comment <N>
  --body-file <file>` (or `gh issue create --body-file <file>`), never `--body`; the
  file is removed afterwards. For an anchor in a package repository (Step 0, `references/anchor-checks.md`), each of these
  calls adds `-R github.com/<owner/repo>`, since the cwd's repository is not the
  anchor's. The body ends with the AI signature, the variables expanded to
  their values:

  ```markdown
  ---
  **Authored-By**: `$AGENT_NAME`
  **Model**: `$AGENT_MODEL`
  ```
- **Drafts live in the documents from the first session.** The first time the user says
  something is decided, propose the target document and section. On the user's yes, put
  the draft into that document on the anchor issue's branch and commit it. Each later
  decision is a tracked edit on a yes of its own, one at a time. A decision's draft text
  and its `reasons.md` entry (`references/record.md`) are shown together and committed together, on one
  yes *(untested)*. No decision waits in scratch. *Why: settled text lived only in
  scratch notes for days, and a deferral said in conversation and kept in a scratch file
  was later read as a gap (#370, 2026-10-02 and 2026-10-12).*
- **Drafts leave the machine.** A commit alone is on this machine only, and a session
  elsewhere cannot resume from it. After each draft commit, and at every ending, offer to
  push the branch, or to open a draft PR from it (which pushes it); do either on a yes.
  The user may instead give one standing yes to push after every draft commit for the
  rest of the session; then push each one and say so. Open a draft PR with
  `"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --draft --title <title> --body-file <file>`,
  never raw `gh pr create`: the wrapper adds the signature and refuses a repository
  that is not the workspace's or a registered project's. For an anchor in a package
  repository, push and run it from `<drafts>` (Step 0, `references/anchor-checks.md`), as
  `"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --draft -R github.com/<owner/repo> --base
  <base> --title <title> --body-file <file>`. `<base>` is the branch the drafts'
  branch started from, which the line `base=<base>` of
  `"$WS_ROOT/.agent/scripts/dispatch_phase.sh" base --issue <owner/repo#N> --type
  project --project <project>` prints (from the worktree's `.worktree-repos`). When it
  refuses or prints no `base=` line, show that and open no pull request. Without
  `-R` the wrapper refuses a package repository that is neither a registered root's
  nor the project's home repository. With `-R` it skips that check, so pass the
  `<owner/repo>` shown to the user in Step 0 (`references/anchor-checks.md`). Without `--base` the pull request
  targets the repository's default branch, not the branch the drafts started from.
- **Where each kind goes:**
  - a design decision into the level's design: one current picture, edited in place, no
    revision layers (ADR-0017); follow the design's own change rule, or say it is set
    aside;
  - work into the roadmap's `## Direction` section as a `| Line | Check |` row, each line
    with a check (grammar in the header of `sitrep_checks.sh` and, in the workspace's
    `docs/roadmap.md`, the `**Format.**` paragraph of its Direction section), and into the issues the lines cite, each issue body carrying the detail an
    implementer needs;
  - a parked or shelved item into the `| Deferral | Revisit check |` table, with its
    reason and what brings it back;
  - a pruned or rejected option under Decided Against, with its reason;
  - an offered but unsettled idea under To Consider, marked offered.

  In the design itself:
  - Each idea is stated once, in the section it belongs to. *Why: the same act was
    worded two ways in two sections (#370, 2026-12-16).*
  - A design already documented or built elsewhere is pointed to, not repeated. *Why:
    "we already have some of the ideas documented and implemented in various places"
    (#370, 2026-12-16).*
  - The design keeps no change log; git keeps its history (pull request 743, merged).
    *Why: a design grew an 850-line change log (#370, 2026-12-09).*
  - A term is looked up in the user's field before it is defined or reused. *Why: a
    design used a term that means something else in his field (#370, 2026-12-16).*
  - Where each statement came from is recorded with it (Step 5, whose wording).

  If the roadmap lacks the section or table for an item's kind, say so and record that
  item in the state file (`references/record.md`) rather than adding a section the readers do not know.
