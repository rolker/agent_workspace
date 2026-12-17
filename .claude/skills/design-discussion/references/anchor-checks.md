## Step 0: the anchor checks

### Contents

- A project that uses no issues: the audit's `issues` and `github` facts, the issues test, and where support comes from
- The anchor repository, at a root that is not the top of a git repository: the distro, the repository and its checkout, `<owner/repo>` and its origin, the issues test, the layer and the pin, the anchor issue, the drafts' worktree, where the drafts are written, and document paths in the drafts

- **A project that uses no issues is not supported yet.** Whether it uses them is the
  `issues` fact of `"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --facts
  --format text`, run in the project's root; ask the user when it is `unknown`. The
  audit's `no` covers more than one case. Read its `github` fact from the same output
  first:
  - `github` is `no` with the evidence `the root is not the top of a git repository, so
    it has no remote of its own`: the root's `github` and `issues` facts are about a
    folder with no repository, not about the project's repositories, so they do not
    stop the discussion. They stay as the audit prints them. The same evidence is
    printed for a root nested inside another git repository, so the anchor repository
    (below) must be a checkout under the root that is the top of its own repository
    before anything asks `gh` or git about it. Never ask `gh` from the root here: `gh`
    walks up from a folder, so at a nested root it would resolve the enclosing
    repository. Go through the anchor repository's checks (below), the issues test
    among them, in their order.
  - `github` is `no` with any other evidence, or `unknown` (no GitHub repository of the
    root's own, or one gh could not read): say so plainly and stop before any tracked
    write: no worktree, commit, comment or file.
  - `github` is `yes`: its evidence names the repository (`gh repo view resolves the
    repository to github.com/<owner/repo>`). Show that `<owner/repo>` to the user and
    query it explicitly, `gh repo view github.com/<owner/repo> --json hasIssuesEnabled --jq
    .hasIssuesEnabled` (the field the audit itself reads), passing `-R github.com/<owner/repo>`
    on every later `gh` call for this project too:
    - `false`, or the call fails (issues disabled, or cannot be read): say so
      plainly and stop before any tracked write: no worktree, commit, comment or file.
    - `true` (issues enabled, but none was ever opened, which the audit counts as not
      using them): explain that to the user, since the discussion is saved on an anchor
      issue's branch and the project has no issue yet, and ask whether to open the
      project's first issue as the anchor. On a yes, open it as the anchor issue
      (Step 0, "Anchor issue", in `SKILL.md`), with its title and body shown in full and checked against the project's
      `.agents/README.md` rules first, and the body written and signed as Step 7 says (`references/writes.md`)
      (identity in the same chain, `--body-file`). Write the body with a quoted heredoc
      and pass the title without shell expansion, never typed inside double quotes, so
      no backtick span, `$` or `$(...)` in either is run or expanded: the chain in `brainstorm` Step 4 item 2,
      with `-R github.com/<owner/repo>`. Report the issue's URL only when that chain exits 0. The
      session then proceeds as for any anchored discussion. On a no, say
      plainly that nothing can be saved and stop before any tracked write, as above.

  Where no anchor can be had, the skill has nothing to
  write to or resume from, and no worktree route that needs no issue. The
  modular-workflow issue (#544: GitHub-optional backends, files as work items, work keyed
  by branch) and the records-lookup issue (#393: where a project's records live) are
  where that support comes from.
- The anchor repository, at a root that is not the top of a git repository: the
  anchor issue belongs to the repository that owns the level, because each repository
  keeps its own records branch, close to its code, and the home repository keeps
  project-wide records only (decided on rolker/agent_workspace#727). Never fall back to
  the root and never guess a repository. Each check below only reads, and all of them
  come before the anchor issue is offered, so a refusal stops before any tracked write.
  - The distro. At a root that holds several distros, the directory a call comes from
    chooses the distro, and the adapter, the home lookup and the worktree route refuse
    a call from the root itself. So a discussion there is held in a session started
    inside the distro's folder (`<root>/<distro>/`). Ask the adapter from the session's
    directory, `"$WS_ROOT/.agent/scripts/adapter" --from "$PWD" --project <project>
    session_distro` (as `start-task` does). A distro name, or nothing (a type or route
    with no distro), goes on. A refusal: show its message as it is and stop before any
    tracked write; when it says the root holds several distros, the fix is a session
    started in the distro's folder. Every call below runs from the session's directory.
  - A part that lives inside one package repository anchors on an issue of that
    repository. Ask the user which repository it is. Its checkout is the path
    `"$WS_ROOT/.agent/scripts/adapter" --project <project> repos` prints for that name
    (each line is `<name>:<path>`, one per layer that holds it). When it refuses, or
    prints no line of that name, show what it printed and stop before any tracked
    write. When the name is on more than one line, show those lines and ask which
    one; the checkout and the layer (below) both come from that one line.
  - A level that spans the project (the project's own goals, design or roadmap)
    anchors on an issue of the project's home repository. Its checkout is what the
    workspace's home lookup prints, run from the session's directory:

    ```bash
    (source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && records_home_root "$PWD")
    ```

    When it refuses, show its message as printed and stop before any tracked write,
    whatever the reason (an unset `home_repo`, a name the project's repositories do
    not have, a path that is not the top of its own repository, an adapter that
    failed): none leaves a repository to anchor on, and none is guessed. Its message
    names `project_setting.sh set <project> home_repo=<repo>`; setting it is a write on
    its own yes, in the workspace checkout's settings file. `project_setting.sh list`
    is not used here: it resolves from the root, so at a root of several distros its
    `# home_repo:` line is never resolved.
  - The checkout must be a repository of its own under the root:
    `git -C <checkout> rev-parse --show-toplevel` prints the checkout itself (compare
    the two as physical paths, `pwd -P`), and the checkout is not the root. Otherwise
    say so and stop before any tracked write. At a single-repository project's root
    nested in another repository, `adapter repos` prints the root itself, and its
    origin is the enclosing repository's; this check is what keeps the anchor off that
    repository. Only a project type with layers has package repositories under its
    root.
  - The repository's `<owner/repo>` is what the adapter's contract verb prints for the
    checkout, `"$WS_ROOT/.agent/scripts/adapter" --project <project> scope_for_pr
    <checkout>` (ADR-0011), and every later `<owner/repo>` is spelled exactly as it
    printed. When it fails, show its message and stop before any tracked write. It
    drops the host, so check that origin's own URL names github.com, without printing
    the URL (it can hold a credential):

    ```bash
    git -C <checkout> remote get-url origin | grep -Eiq '^(https://([^/@]+@)?github\.com/|ssh://([^/@]+@)?github\.com(:[0-9]+)?/|[^/@:]+@github\.com:)' && echo "origin is on github.com" || echo "origin is not on github.com"
    ```

    Not on github.com: say so and stop before any tracked write. Then check that `gh`
    in the checkout resolves that same repository, `(cd <checkout> && gh repo view
    --json nameWithOwner --jq .nameWithOwner)`, the names compared ignoring case. Every
    `gh` call here names `-R`, but `dispatch_phase.sh where` (below) makes this check
    and refuses on a mismatch, after the anchor issue and the worktree exist; a
    checkout with an `upstream` remote is the usual cause, since `gh` prefers it when
    no default is set. On a mismatch or a failure, say so and stop before any tracked
    write (`gh repo set-default <owner/repo>` in the checkout fixes the mismatch, a
    change on its own yes). Show `<owner/repo>` to the user.
  - The issues test of the `yes` case, on that repository: `gh repo view
    github.com/<owner/repo> --json hasIssuesEnabled --jq .hasIssuesEnabled`, with
    `-R github.com/<owner/repo>` on every later `gh` call. `false`, or the call fails:
    say so plainly and stop before any tracked write. `true`: go on.
  - The layer is read from the checkout's own path, so the two cannot disagree: the
    path is `<layer folder>/src/<repo>`. A layer folder under `layers/main/` is named
    `<layer>_ws`, so the layer is its name without the `_ws`; anywhere else the folder's
    name is the layer, or `_unnamed` when the layer folder is the root itself or a
    distro's folder. The worktree route builds from that same path.
  - Check the layer and the pin, `"$WS_ROOT/.agent/scripts/adapter" --project <project>
    repo_pin <repo> --layer <layer>`, `<repo>` being the checkout's last folder. It
    refuses a layer the project does not define and a repository that layer does not
    pin: show the refusal and stop before any tracked write. It prints
    `<ref>` and its kind, separated by a tab. A `branch` is where the drafts' branch
    starts. A `tag`, `commit` or `unknown` is no branch, and the worktree route refuses
    it unless `--base` names a branch: ask the user which branch the drafts start from,
    and stop before any tracked write when none is named.
  - Only now offer the anchor issue, if the discussion has none, in that repository,
    `-R github.com/<owner/repo>`, its body written and signed as Step 7 says (`references/writes.md`).
  - The drafts' worktree is a package worktree of that one repository:
    `/start-task --issue <owner/repo#N> --type project --project <project> --layer
    <layer> --package-repos <repo>`, `<owner/repo>` spelled exactly as `scope_for_pr`
    printed it, case included: the adapter puts the drafts on `feature/issue-<N>` only
    when the two match exactly. Add `--base <branch>` naming the branch the
    drafts' branch starts from in two cases: that branch already exists (a discussion
    resumed after its worktree was removed), or the pin is no branch (above). Only a
    project type with layers has this route; another type refuses `--layer`. A refusal
    here comes after the anchor issue was opened: show it, and stop before any other
    tracked write.
  - Where the drafts are written. The package worktree's top folder is no git
    repository: the owning repository's checkout inside it is. Every write for this
    anchor runs there (`references/writes.md`: Step 7's identity, each commit, the push and `gh_create_pr.sh`,
    which refuses a folder outside every repository). That directory is the one line
    `"$WS_ROOT/.agent/scripts/dispatch_phase.sh" where --issue <owner/repo#N> --type
    project --project <project>` prints, the lookup `run-issue` uses for a package
    issue; it refuses when `gh` there resolves another repository. Call it `<drafts>`.
    When it refuses, show that and stop before any write.
  - The Documents lookup (`references/documents.md`) reads the project's settings, whose paths are relative
    to the root. A document's path in the drafts is its path under the anchor
    repository's checkout (`<checkout>` above), taken from under `<drafts>` instead: a
    document at `<root>/<x>/docs/design.md` with `<checkout>` at `<root>/<x>` is
    drafted at `<drafts>/docs/design.md`. A document outside the anchor repository's
    checkout is in another repository, which this route does not write: say so, and
    record its drafts on the anchor issue (Step 7, "No document", `references/record.md`).
