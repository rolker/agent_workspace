## Step 1: on resuming

- **On resuming** (the user comes back to a discussion, or its branch `feature/issue-<N>`
  exists), read the record from git, with no `gh` call while it is found, then the
  level's design, the roadmap's Direction lines, the draft PR and open issues that cite
  them. With no record folder yet (Step 7, "No document", `references/record.md`), go to `none` below. Else run
  `"$WS_ROOT/.agent/scripts/design_record.sh" --issue <N> --dir <record folder> --doc
  <design> --doc <roadmap>` (paths absolute or from the repository's top; its header
  lists the options and answers) and act on each:
  - Exit 1 or 2: show its message and stop; for a missing base, pass `--base`.
  - `fetch=failed`: say origin could not be checked. `shallow=yes`: say `behind=` and
    `branch_commits=` may be short in this clone.
  - `worktree=`: every write goes there (`none`: the worktree route makes it first).
    `local=behind`: first run `git merge --ff-only origin/feature/issue-<N>` in that
    worktree; when it refuses, say so and ask. `uncommitted=`: say each; an uncommitted
    state file is the newest state, read first and never written over.
  - `in-flight`: read the state file and `reasons.md` at `ref=`, and the `## Design
    draft:` comments the state file lists. A `behind=` line is a commit after the state
    file: say the state may be behind (expected after a session cut off), offer a new one.
  - `diverged` (exit 3): say the two copies differ, name both, ask which to read; read
    it, and reconcile the two before any write.
  - `none`: an uncommitted state file is the state. Else look for the record, in order:
    this level's pointer (its latest `## Design record: <level>` comment, Step 7, `references/record.md`) naming
    another folder or a branch it merged into (run again with that `--dir` or `--base`),
    the old way (Step 7, `references/record.md`), `## Design draft:` comments. With none of those but `reasons.md`
    entries for issue <N> at `ref=` or `branch_commits=` above 0 (name the branch and that
    count), say no state file was found: ended, cut off, folder moved (ask where), or
    other work on the issue. Read the entries; say which when they or the user make it
    plain, else ask. Then offer a state file, started only on a yes. Else it is new.

  For an anchor in a package repository, pass `-C <checkout>` and `--base` the merge
  target: what `dispatch_phase.sh base` prints (Step 7, `references/writes.md`), else the pin's branch
  (`repo_pin`), run again with the base the state file names if it differs, or asked of
  the user when the branch merged elsewhere and was deleted. Pass `-R
  github.com/<owner/repo>` to `gh`. Re-enter its worktree with `/start-task --issue
  <owner/repo#N> --type project --project <project>`, never with `--layer` or
  `--package-repos` again (creation only; `worktree_enter.sh` does not take them).
  The first output is the one-liner of the overall task, then progress against the
  roadmap's lines (which are true, which is next), then only the context needed for the
  detail being resumed. *Why: a resumed session went straight into the detail, and the
  user had to ask for the context; another resumed without the status and produced it
  only when asked (#370, 2026-10-05).*
