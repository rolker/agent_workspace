---
name: research
description: Survey external sources on a topic and maintain living research digests. The workspace digest lives in the workspace repo; a project digest lives in the project's home repository. The default scope is the session's root. A run the owner starts ends with a summary for him.
session_scope: both
---

# Research

## Usage

```
/research <topic>                      # Add to the session root's digest (default)
/research --scope project <topic>      # Add to the project digest
/research --scope workspace <topic>    # Add to the workspace digest
/research --ingest <url>               # Extract takeaways from a URL
/research --refresh                    # Re-survey known topics, prune stale entries
```

No `--scope` means the digest of the session's root (see Scope below): the
workspace digest in a workspace session, the project digest in a project session.
`--ingest` is the exception: without `--scope` it picks the digest from the
content (Ingesting a URL, step 3).

## Overview

**Lifecycle position**: Utility — not tied to the per-issue lifecycle. Use any
time to survey external sources or maintain research digests.

Maintain living research digests that capture external best practices, emerging
techniques, and relevant developments. This is **external research** — surveying
sources outside the workspace. For project introspection, use
`gather-project-knowledge`.

## Workspace root

This skill can run in a **project** session — a session started in a project
checkout, not in the workspace. There, `.agent/scripts/...` does not resolve:
those paths belong to the workspace, and the cwd is somewhere else entirely.

Every workspace path below is therefore written `$WS_ROOT/.agent/...`.
Resolve `$WS_ROOT` at the head of each command chain, because shell state does
not persist between tool calls:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
"$WS_ROOT/.agent/scripts/<script>" ...
```

`~/.claude/agent-workspace-root` is written by
`.agent/scripts/user_tier_install.sh` (ADR-0016). The `|| echo .` fallback is
required: the user tier is optional, and without it a missing file would leave
`$WS_ROOT` empty and turn every path into `/.agent/scripts/...`. With the
fallback, a workspace session on a machine without the user tier keeps working. The
`WS_ROOT="${WS_ROOT:-.}"` that follows covers a file that exists but is empty,
which `|| echo .` does not (`cat` succeeds there and prints nothing).

## Scope

Run this before anything else:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
if [ -x "$WS_ROOT/.agent/scripts/session_root.sh" ]; then
    "$WS_ROOT/.agent/scripts/session_root.sh"
else
    echo "no workspace scripts under $WS_ROOT: stop" >&2; false
fi
```

It prints `root=`, `type=workspace|project` and `project=` (exit 1: this
directory is no session's root; stop and report its message). When it says
there are no workspace scripts, stop and tell the user to install the user
tier (`user_tier_install.sh`, run in the workspace checkout): in a
project session without it, `$WS_ROOT` falls back to `.`, the project
directory, so every later `$WS_ROOT` command would run against the project
(`session_root.sh` itself is not found, and `cd "$WS_ROOT" && gh repo view`
names the project's repo, not the workspace's).

- **No `--scope`**: the session root's digest — `type=workspace` gives the
  workspace digest, `type=project` the project digest of `project=`.
- **Workspace session**: both scopes work as before (`--scope project` writes
  through a project worktree; see Worktree setup).
- **Project session**: `--scope project` is the default. `--scope workspace`
  stays available for **reading and surveying** (reading across roots is
  allowed), but a session changes only its own root (ADR-0018 decision 6;
  `docs/design.md`, "Sessions and roots"). So a workspace-digest **write** from
  a project session does not create a workspace worktree. Instead:
  1. Draft the entry in the digest format and show the full entry text in the
     conversation, so the survey is not lost.
  2. Record it in the inbox. The topic and summary come from the web, so they
     are written to a temporary file through a quoted heredoc (`<<'RESEARCH_TEXT_END'`) and
     passed as `"$(cat "$f")"`: the quoted heredoc copies every character
     verbatim, and the text a command substitution returns inside double
     quotes is not expanded again, so a `$`, backtick, `$(...)` or quote in
     it stays text. Double quotes around the text itself would expand `$` and
     backticks; single quotes break on an apostrophe in it. The delimiter is
     `RESEARCH_TEXT_END`, not `EOF`: a heredoc ends at the first line that is
     exactly its delimiter, so a line `EOF` in web text would close it early
     and the shell would run the lines after it as commands. Check the text
     has no line `RESEARCH_TEXT_END` either; if it does, pick another
     delimiter no line of it equals.
     ```bash
     WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
     f="$(mktemp)"
     cat > "$f" <<'RESEARCH_TEXT_END'
     research for the workspace digest: <topic> — <one-line summary>
     RESEARCH_TEXT_END
     "$WS_ROOT/.agent/scripts/capture.sh" "$(cat "$f")"; rc=$?
     rm -f "$f"; [ "$rc" -eq 0 ]
     ```
     The exit status is `capture.sh`'s, not the `rm`'s; a non-zero one means
     no inbox line was written, so say so instead of reporting it recorded.
     The script tags the line with the project the cwd is in, so the text itself
     must say it is for the workspace digest.
  3. Offer a workspace issue that carries the drafted entry in its body; open it
     only after the user's yes. From a project cwd a bare `gh issue create`
     would land in the project's repo, so open it through the signing wrapper
     with `-R` naming the workspace repo, looked up with `gh` in `$WS_ROOT`
     (never built from a directory name). The title and body, which carry web
     text, go in through quoted heredocs, as in step 2. Pass no `--label`:
     inside the project's git checkout the wrapper checks labels against that
     checkout's list, not the workspace's. Run it with `GITBUG_CREATE` empty:
     with `GITBUG_CREATE=1` the wrapper creates the issue with `git bug new` in
     the cwd's repository and ignores `-R`, so the issue would land in the
     project's git-bug store and its bridge, not the workspace's.
     ```bash
     WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
     source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>"
     ws_repo="$(cd "$WS_ROOT" && gh repo view --json nameWithOwner --jq .nameWithOwner)"
     t="$(mktemp)"; b="$(mktemp)"
     cat > "$t" <<'RESEARCH_TEXT_END'
     research for the workspace digest: <topic>
     RESEARCH_TEXT_END
     cat > "$b" <<'RESEARCH_TEXT_END'
     <the drafted digest entry>
     RESEARCH_TEXT_END
     if [ -n "$ws_repo" ]; then
         GITBUG_CREATE= "$WS_ROOT/.agent/scripts/gh_create_issue.sh" -R "$ws_repo" --title "$(cat "$t")" --body-file "$b"; rc=$?
     else
         echo "could not look up the workspace repo in $WS_ROOT: no issue opened" >&2; rc=1
     fi
     rm -f "$t" "$b"; [ "$rc" -eq 0 ]
     ```
     An empty `$ws_repo` (the lookup failed) opens nothing rather than letting
     `-R ""` fall back to the cwd's repo; the exit status is the wrapper's, so a
     failure is reported as one.

## Private research

An entry can be private; the owner decides which. The rule is in
`$WS_ROOT/.agent/knowledge/private_research.md`: read it before the first
private entry of a session. Each root has its own list and folder, so first
resolve the target root, the root whose digest the entry is for (see Scope):
the session's `root=` when that is the scope, `$WS_ROOT` for `--scope
workspace` from a project session, and the project's registered folder for
`--scope project` from a workspace session. Then, before drafting any entry,
ask whether its topic is private, passing that root to every
`private_folder.sh` call (`is-private`, `add` and `path`) as `--dir`:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
"$WS_ROOT/.agent/scripts/private_folder.sh" is-private --dir "<target root>" "<topic>"
```

- Exit 0: the topic is private.
- Exit 3: the owner answered public before; it is public, do not ask again.
- Exit 1: it is on no list. Ask the owner once whether it is private or
  public, and record the answer so it is not asked again:
  `"$WS_ROOT/.agent/scripts/private_folder.sh" add --dir "<target root>" topic "<topic>"`
  when private, `... add --dir "<target root>" public "<topic>"` when public. With no one to ask (a
  dispatched phase, an unattended run), it is private, and nothing is
  recorded.
- Exit 2: the script says why (an unusable setting, a refused folder, a
  list it cannot read); stop and report it.

A private entry goes to `<folder>/research_digest.md`, in the Digest Format
below, where `<folder>` is what `private_folder.sh path --dir "<target root>"`
prints. Nothing in a
repository changes, so it needs no worktree, issue, branch or pull request:
Adding research and Ingesting a URL write it there and skip their worktree,
commit, push and PR steps. A public entry, issue or PR that draws on a private
item is shown to the owner first, naming that item, and written only on his
yes for that text; a private source is never named in public text. The
private digest is read, and refreshed, only when the owner asks for it.

## Digests

Two digests, each git-tracked so they're shared across agents and sessions:

### Workspace digest

**Location**: `<research worktree>/.agent/knowledge/research_digest.md` in the
workspace repo (git-tracked; create with the digest format below if it doesn't
exist). Write it in the `--skill research` worktree, at that path relative to
the worktree's root, never as `$WS_ROOT/.agent/knowledge/research_digest.md`: `$WS_ROOT` is
the main checkout, and a write there edits the main tree instead of the
worktree's branch. `$WS_ROOT/.agent/knowledge/research_digest.md` is for
reading only, for example to survey the workspace digest from a project
session.

Topics relevant to any project using this workspace:
- Agent workflow patterns and multi-framework coordination
- CI/CD for AI-assisted development
- Governance automation and enforcement patterns
- Build system and tooling developments
- Worktree and git workflow patterns

### Project digest

**Location**: `.agents/workspace-context/research_digest.md` in the project's
home repository, git-tracked, committed there through a `--skill research`
project worktree (see Worktree setup). This is the default for every project
type.

The home repository is the one the workspace's home lookup (`records_home_root`)
names for the project (the `root=` that `session_root.sh` prints, or the
registered root of `--project <name>`): the root's own repository when the root
is a git repository and its `home_repo` setting names no other; for a root that
is not a git repository (a plain directory holding several clones), the
repository its `home_repo` setting names. `worktree_create.sh --skill research
--type project` asks the lookup and makes the worktree in that repository; never
pick one of the clones by hand.

When the lookup refuses (a root that is not a git repository with no
`home_repo` set, for one), `worktree_create.sh` says why, names the setting and
makes nothing. The project then has no place for a digest yet. Show the drafted
entry in full in the conversation, record it in the inbox as in Scope step 2,
with the text starting `research for the <project> project digest (no home
repository):`, tell the owner the refusal and the setting it names
(`project_setting.sh set <name> home_repo=<repo>`), and stop.

Topics specific to the project domain (varies by project).

## Digest Format

```markdown
# Research Digest: <scope>

<!-- Last full refresh: YYYY-MM-DD -->
<!-- Run /research --refresh periodically to re-survey stale entries -->

## <Topic Title>

**Added**: YYYY-MM-DD | **Last verified**: YYYY-MM-DD | **Sources**: [link1](url), [link2](url)

Key takeaways:
- <concise finding>
- <concise finding>

**Relevance**: <why this matters to the workspace/project>

---

## <Topic From A Report Without Links>

**Added**: YYYY-MM-DD | **Last verified**: YYYY-MM-DD | **Sources**: pending

...
```

**Sources pending**: an entry carried over from a report that gave no links is
marked `**Sources**: pending` instead of inventing or dropping its sources.
`--refresh` takes pending entries first and replaces the mark with links.

**Staleness rules**: An entry is stale when its `Last verified` date (or `Added`
date if never verified) exceeds 30 days. Entries older than 90 days should be
flagged for review or removal. The top-level `Last full refresh` timestamp
records when `--refresh` last ran across all entries — it is not updated when
individual topics are added.

## Workflow

### Worktree setup

The worktree type depends on the scope:

- **Workspace scope** (workspace session only): use a `--skill research` worktree,
  no issue needed.
  ```bash
  WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
  "$WS_ROOT/.agent/scripts/worktree_create.sh" --skill research --type workspace
  "$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill research --type workspace --print-path
  ```

- **Project scope**: the project digest lives in the project's home repository
  (see Project digest), so use a `--skill research --type project` worktree, no
  issue needed. `worktree_create.sh` resolves the home repository, makes the
  worktree under the root's `worktrees/` folder on a `skill/research-...` branch of
  that repository, and refuses, making nothing, when the lookup refuses (see
  Project digest for what to do then).
  ```bash
  WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
  "$WS_ROOT/.agent/scripts/worktree_create.sh" --skill research --type project
  "$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill research --type project --print-path
  ```
  In a project session the project is the one the cwd is in; from a workspace
  session add `--project <name>` to both. For a root of several distros, run them
  from inside the distro's folder: from the root itself the lookup refuses.

The last command prints the worktree's path. A `cd`, and a `source`d
`worktree_enter.sh`'s `cd` with it, does not carry from one tool call to the
next where each command runs in a fresh shell, so the steps that touch the
worktree carry that path instead: edit the digest by its path under the
worktree, and in the commit, push and PR steps chain every command after
`cd "<worktree path>" &&` (after the `$WS_ROOT` line), so a failed `cd` runs
none of them in the wrong checkout.

### Project rules before editing a project digest

Before editing a project digest (not only before committing it), read the
project's `.agents/README.md` for rules about what may be committed (for
example: the repo is public, or no site data). When a rule applies: draft the
full report somewhere the project ignores or keeps private, write the digest
entries in generic terms, and commit only those entries. With no such rule,
commit as usual.

The same rules hold for what a project session hands back to the workspace
(Scope steps 1 to 3): the inbox line and the workspace issue leave the project,
so read the rules first and keep project-private data (site names, locations,
unpublished results, anything the rules keep in the project) out of their text;
say it in generic terms or leave it out.

### Adding research (`/research <topic>`)

1. Resolve the scope (see Scope), then check whether the topic is private
   for that scope's root (see Private research). A private entry runs steps
   2 to 4 against `<folder>/research_digest.md`, step 5 writes it there, and
   steps 6 to 8 do not apply. For a public entry, two cases write no digest and set up no
   worktree: a workspace-digest write from a project session, and a project
   digest whose worktree `worktree_create.sh` refused because the home lookup
   refused (see Project digest). In both,
   follow Project rules now, run steps 2 to 4 (step 4 against
   `$WS_ROOT/.agent/knowledge/research_digest.md` for the workspace digest),
   then hand the drafted entry back instead of steps 5 to 8: as in Scope steps
   1 to 3 for the workspace digest, as Project digest says for a project with
   no home repository. Otherwise set up the worktree for it (see Worktree
   setup), and for a project digest follow Project rules now, before anything
   is drafted or edited
2. Search the web for current information on the topic, with generic queries
   only (see Guidelines: no real locations); pass that rule in the prompt of
   any sub-agent the search is delegated to
3. Read and synthesize relevant sources
4. Check the existing digest for related entries — update rather than duplicate
5. Append or update the entry in the appropriate digest (set both `Added` and
   `Last verified` to today for new entries; update `Last verified` for existing)
6. Commit in the correct repo: workspace digest commits go in the workspace
   repo; project digest commits go in the project's home repository (not the
   workspace), holding to the project rules read in step 1. Source the identity in the
   same chain as the commit: shell state does not carry between tool calls,
   so an identity sourced in an earlier call (or only in step 7's) leaves the
   commit with the default author. No hook checks a project repository's
   commit for private sources (the workspace's `check-private-sources` hooks run
   only on workspace commits), so the chain runs the same check itself, on
   every staged file (no file names: `git commit` commits the whole index, so
   a leftover staged in a resumed worktree is checked too) and on the commit
   message, and commits nothing when either finds one: remove the name, or
   ask the owner (see Private research).
   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
   m="$(mktemp)"; printf '%s\n' "research: <topic>" > "$m"
   cd "<worktree path>" && \
   source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \
   git add "<digest path>" && \
   "$WS_ROOT/.agent/scripts/check_private_sources.sh" && \
   "$WS_ROOT/.agent/scripts/check_private_sources.sh" --text "$m" "commit message" && \
   git commit -F "$m"; rc=$?
   rm -f "$m"; [ "$rc" -eq 0 ]
   ```
   The digest is `<worktree path>/.agent/knowledge/research_digest.md`
   (workspace) or `<worktree path>/.agents/workspace-context/research_digest.md`
   (project); `<digest path>` is that path without the `<worktree path>/`
   prefix (the chain has changed into the worktree), quoted as shown; the message, like the PR title, is your own wording, with no `$`,
   backtick or quote in it. The exit status is the chain's: a non-zero one
   means nothing was committed, so say so.
7. Push and create the PR with the wrapper, which adds the AI signature and
   checks the target repo (a bare `gh pr create --fill` does neither). Run it
   from the worktree, so the PR goes to the repo the digest was committed in.
   A `--skill research` worktree, workspace or project, has no issue, so the body
   names none.
   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
   cd "<worktree path>" && \
   source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \
   git push -u origin HEAD && \
   "$WS_ROOT/.agent/scripts/gh_create_pr.sh" --title "research: <topic>" --body-file <body file>
   ```
   The title is your own short wording, with no `$`, backtick or quote in it;
   anything taken from the web goes in the body file, written through a quoted
   heredoc (`<<'RESEARCH_TEXT_END'`) as in Scope.
8. Leave the worktree in place: once the owner says to merge, the PR is
   merged, and the worktree cleaned up, by `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <N>`
   (never `gh pr merge --delete-branch` from the worktree); for a project digest it
   finds the PR in the project's home repository (for a root of several
   distros, only when run from inside the distro's folder, as for the worktree
   commands). It removes the
   worktree on the PR's branch and its branches; until then review fixes land there.
9. End the run with a summary for the owner (see End-of-run summary).

### Ingesting a URL (`/research --ingest <url>`)

1. Fetch and read the URL content (reading needs no worktree)
2. Extract key takeaways relevant to the workspace or project
3. Decide the scope before anything is set up: `--scope` when given;
   otherwise from the content, the session root's digest when it fits there,
   the other root's when it is clearly about that root, and ask when unclear.
   Then check whether the content's topic is private for that scope's root
   (see Private research): a private entry runs step 5 on
   `<folder>/research_digest.md`, and steps 4 and 6 do not apply
4. Apply that scope as Adding research step 1 does: a workspace-digest write
   from a project session hands back (see Scope) and stops here, and so does
   a project digest whose home lookup refused (see Project digest).
   Before handing back, follow Project rules for the hand-back text and check
   the target digest for related entries (for the workspace,
   `$WS_ROOT/.agent/knowledge/research_digest.md`), so the drafted entry
   updates one rather than duplicating it. Otherwise set up the worktree for
   it (see Worktree setup), and for a project digest follow Project rules
   before writing it
5. Check the digest for related entries, then append or update (dates as in
   Adding research step 5)
6. Commit, push and create the PR as in Adding research steps 6 and 7; it is merged, and the worktree cleaned up, by `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <N>`
7. End the run with a summary for the owner (see End-of-run summary)

### Refreshing (`/research --refresh`)

1. Resolve the scope (see Scope: `--scope`, else the session root). A refresh
   of the workspace digest from a project session reads and re-surveys but
   writes nothing: steps 2 to 4 run on the digest read from `$WS_ROOT`, and the
   updated entries are handed back together, once, as in Scope; no step 5 or
   6. Otherwise set up the worktree for it (see Worktree setup), and for a
   project digest follow Project rules before editing it
2. Read the digest for the target scope
3. Identify the entries to re-survey:
   - **`**Sources**: pending`**: first in line, to get links
   - then by each entry's `Last verified` date (or `Added` date if never verified):
     **>30 days**: prioritize for re-survey; **>90 days**: flag for review or removal
4. For each entry (pending first, then oldest first):
   - Search for updates on the topic (generic queries, as in Adding research)
   - Update findings if new information exists, and replace a pending mark with links
   - Update the entry's `Last verified` date to today
   - Mark as stale or remove if no longer relevant
5. Update the top-level `Last full refresh` timestamp to today
6. Commit, push and create the PR as in Adding research steps 6 and 7; it is merged, and the worktree cleaned up, by `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <N>`
7. End the run with a summary for the owner (see End-of-run summary)

### End-of-run summary

Every run the owner starts ends with a summary for him, and so does any time he
asks for one. Agents read the digest; the summary is for the owner. Write it in
the conversation, in a few plain sentences: what is new since the last run, and
what it means for the root's work (the workspace's or the project's). It is not
a list of sources or entries; name a source only where the point needs it. A
run that handed back instead of writing (Scope, Project digest) says that too.

A summary that draws on a private item stays in the conversation, or goes to the
root's private folder when the owner wants it kept (`<folder>/summaries.md`,
where `<folder>` is what `private_folder.sh path --dir "<target root>"` prints).
It is never committed, and never put in a pull request, an issue or a comment.

## Guidelines

- **External sources only** — this skill surveys the web, papers, docs, and
  community resources. It does not scan the workspace codebase.
- **No real locations in web queries** — web searches, and any research agent
  they are delegated to, use generic queries: no real coordinates, bounding
  boxes, site names or addresses, unless the owner approves that query. Pass
  this rule in every sub-agent prompt.
- **Concise entries** — each topic should be 5-15 lines. The digest is a
  reference, not a literature review.
- **Cite sources** — every entry needs at least one link, except one marked
  `**Sources**: pending` because its source report had none.
- **Dedup** — check for existing entries on the same topic before adding.
  Update existing entries rather than creating duplicates.
- **Commit each update** — so the digest history is traceable.
- **Staleness** — tracked per entry via `Last verified`. Entries >30 days
  are prioritized for refresh; >90 days are flagged for review or removal.
  Fast-moving topics may need shorter windows.
