## Step 0: Documents

- **Documents.** Find the level's documents where every reader finds them. Where one is
  missing, say so and ask; never guess a location.
  - **A project's root:** its goals, design and roadmap are where the project's settings
    say. `"$WS_ROOT/.agent/scripts/session_root.sh"` prints the project's name as
    `project=`; ask the one lookup every reader uses, once per document:

    ```bash
    WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> goals
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> design
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> roadmap
    ```

    - `set <path>[#<heading>]`: the project's recorded answer. Use it without asking.
    - `none`: the project keeps no such document, by its own answer. Look nowhere else;
      Step 7's "No document" (`references/record.md`) applies to it.
    - `fallback <path>`: not recorded; a fixed list of names (roadmap: `docs/roadmap.md`,
      `docs/ROADMAP.md`, `ROADMAP.md`; design: `docs/design.md`) found `<path>`. It is a
      suggestion: ask whether it is the project's roadmap (or design) before relying on
      it.
    - nothing, with the reason on stderr: not recorded and nothing found (exit 1; goals
      has no fixed list, so unrecorded goals always land here), a recorded file that is
      missing (exit 1), or a recorded value the lookup refuses (exit 2). Say so, with the
      reason. For goals, offer the goals the project's own design or README names; else
      ask where they are.
    - nothing, exit 2 with the reason `the registry <file> has errors`: the registry
      itself is broken, not this setting. Nothing, exit 3: no project is registered under
      that name. Neither is about the document: show the message, offer to record
      nothing, and have the registry (from a workspace session) or the name fixed first.

    When the user names or confirms a place that is not recorded, offer to record it,
    `"$WS_ROOT/.agent/scripts/project_setting.sh" set <project> '<key>=<value>'` (the
    value `<path>`, `<path>#<heading>` or `none` when the project keeps no such document,
    quoted as one argument in single quotes, since a `` ` `` or `$` in a heading would
    run in double quotes; a `'` in it is written `'\''`), as a write on its own yes. Then run `doc` for that key
    again: exit 0 is recorded; exit 1 means the file it names is not written yet (say
    so); exit 2 means the lookup refuses what `set` took (a roadmap that is a symbolic
    link or reached through one): show the reason, and offer to remove the key
    (`project_setting.sh unset <project> <key>`) or name another file, each its own yes.
    That settings file lives in the workspace checkout, per machine and untracked;
    it is the one thing a project session writes outside its root. `set` refuses a value
    a reader cannot follow and says why (the limits are listed in `onboard-project`
    step 3c: inside the project, only ASCII letters, digits, `.`, `_`, `-` and `/` in
    the path, and a roadmap that is a whole Markdown file, not the README, an agent
    instruction file or the design): show the refusal as printed, as a limit of the
    workspace's readers, never as a fault of the project, and never suggest moving the
    project's files to fit. When it cannot be recorded, or the user declines, keep the
    answer as an open item as Step 7 "No document" (`references/record.md`) says, so later sessions find it.
  - **The workspace:** it is not a registered project and has no settings.
    `"$WS_ROOT/.agent/scripts/sitrep_root.sh"` reports its roadmap as `roadmap=` and its
    design as `design=` (the fixed lists above); its goals are
    `README.md#workspace-goals`.
  - **A part:** its roadmap is the sub-roadmap file its parent's `| Sub-roadmap | Root |`
    row names (a part has no settings of its own; ADR-0022). Its design is the
    `design.md` in the same directory as its sub-roadmap file (`check_design_anchors.sh`
    reads "the design.md beside it"); the row's `Root` cell is only the directory the
    sub-roadmap's check paths resolve against, not where the design is. Cite a part's
    design section as `<path>/design.md#<section>`, `<path>` being the design file's
    directory. Its goals are the goals section of its `design.md`.
