---
name: inspiration-tracker
description: Track external projects for portable enhancements and interesting patterns. Supports fork-style file diffs and inspiration-style surveys with per-project digests. Runs for the session's root, the workspace or a project; a run the owner starts ends with a summary for him.
session_scope: both
---

# Inspiration Tracker

## Usage

```
/inspiration-tracker                  # List tracked projects, pick one to check
/inspiration-tracker <name>           # Check a specific tracked project
/inspiration-tracker add              # Add a new project interactively
/inspiration-tracker add <repo-url>   # Add a specific repo to the registry
```

## Overview

**Lifecycle position**: Utility — run periodically to discover portable
enhancements and interesting patterns from tracked external projects.

Maintains a registry of external projects and per-project digests that track
what's been reviewed, ported, skipped, or deferred, for the session's root (see
Root and records place). Supports two project types with different comparison
strategies:

- **fork**: File-level diff for repos with shared structure (e.g., the original
  workspace this repo was forked from)
- **inspiration**: Structured survey + changelog for unrelated projects with
  interesting patterns

## Workspace root

This skill can run in a **project** session, a session started in a project
checkout, not in the workspace. There, `.agent/scripts/...` does not resolve:
those paths belong to the workspace, and the cwd is somewhere else entirely.
Every workspace path below is therefore written `$WS_ROOT/.agent/...`. Resolve
`$WS_ROOT` at the head of each command chain, because shell state does not
persist between tool calls:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
"$WS_ROOT/.agent/scripts/<script>" ...
```

`~/.claude/agent-workspace-root` is written by
`.agent/scripts/user_tier_install.sh` (ADR-0016). The `|| echo .` fallback keeps
a workspace session on a machine without the user tier working; the
`WS_ROOT="${WS_ROOT:-.}"` after it covers a file that exists but is empty.

## Root and records place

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
there are no workspace scripts, stop and tell the user to install the user tier
(`user_tier_install.sh`, run in the workspace checkout): without it `$WS_ROOT`
falls back to `.`, the project directory.

The run is for that root, and changes only that root's places (a session
changes only its own root; `docs/design.md`, "Sessions and roots"). Its public
records live in one place per root, `<records>`, a folder of the skill
worktree (see step 3):

<!-- skill-paths: patterns-not-commands -->
| Root | Skill worktree | `<records>` |
|---|---|---|
| workspace | `--skill inspiration-tracker --type workspace`, of the workspace repository | `.agent/knowledge/` |
| project | `--skill inspiration-tracker --type project`, of the project's home repository | `.agents/workspace-context/` |

The registry is `<records>/inspiration_registry.yml` and each source's digest
`<records>/inspiration_<name>_digest.md`. A project's home repository is the
one the workspace's home lookup (`records_home_root`) names: the root's own
repository when the root is a git repository and its `home_repo` setting names
no other; for a root that is not a git repository, the repository `home_repo`
names. `worktree_create.sh` asks the lookup; when it refuses (no `home_repo` on
a root that is not a git repository, say), it names the setting and makes
nothing, and a public run stops there: tell the owner the refusal and the
setting (`project_setting.sh set <name> home_repo=<repo>`). Reading is no write:
the registry and digests can be read from the home checkout itself before any
worktree exists (steps 1 and 4). For the workspace that checkout is `$WS_ROOT`;
for a project, the lookup prints it (from inside the distro's folder for a
root of several distros, as in step 3), and a refusal is handled as above:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
(source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && cd "<root, or the distro's folder>" && records_home_root)
```

Before step 3, `<records>` is read under that checkout; from step 3 on, under
`<worktree path>`.

## Registry

The project registry lives at `<records>/inspiration_registry.yml` (git-tracked;
see Root and records place).

```yaml
projects:
  ros2_agent_workspace:
    type: fork
    repo: rolker/ros2_agent_workspace
    description: Original ROS2 agent workspace this repo was forked from
    domain_patterns: [ros2, colcon, layer, overlay, gazebo, launch]
    categories: [scripts, skills, adrs, templates, knowledge, makefile, config]

  superpowers:
    type: inspiration
    repo: obra/superpowers
    description: Composable skills framework for Claude Code
    interest_areas:
      - skills architecture
      - TDD methodology
      - subagent patterns
```

### Registry fields

**Common fields (both types)**:
- `type`: `fork` or `inspiration`
- `repo`: GitHub `owner/repo` slug
- `description`: One-line description of the project

**Fork-only fields**:
- `domain_patterns`: list of strings — filenames matching these are auto-tagged
  as "domain-specific — probably skip"
- `categories`: which directories to compare (see fork comparison table below)

**Inspiration-only fields**:
- `interest_areas`: list of topics/patterns to focus on during surveys and
  changelog reviews

## Private sources

A tracked source can be private; the owner decides which. The rule is in
`$WS_ROOT/.agent/knowledge/private_research.md`: read it before the first private
source of a session. A private source is listed in the root's private folder,
never in the public registry, so even which sources are tracked privately
stays private. Each root has its own folder and list: pass the session's
`root=` to every call as `--dir`:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
"$WS_ROOT/.agent/scripts/private_folder.sh" path --dir "<root>"                  # the folder
"$WS_ROOT/.agent/scripts/private_folder.sh" is-private --dir "<root>" "<name>"   # 0 private, 3 public, 1 no entry, 2 stop
"$WS_ROOT/.agent/scripts/private_folder.sh" add --dir "<root>" source "<name>"   # record a private source
```

For a private source, `<folder>/inspiration_registry.yml` (the public
registry's schema) holds its entry, `<folder>/clones/<name>/` its clone and
`<folder>/inspiration_<name>_digest.md` its digest. Nothing in a repository
changes, so a run for a private source creates no worktree and makes no
commit, push or pull request (steps 3, the commits of 7 and 9, and 10 do not
apply; step 12, the summary, does). A source on no list is asked about once (private or public), and a
private answer recorded with `add source`; with no one to ask (a dispatched
phase, an unattended run), it is private. A roadmap line, issue or comment
that draws on a private source is shown to the owner first and written only
on his yes for that text, and never names the source; the commit hook (in the
workspace), the skill's own check before a commit in a project's repository
(Committing, step 9), `gh_create_pr.sh` and `gh_create_issue.sh` refuse a text
that names it. A
public source's answer is recorded by its entry in the public registry. Exit
2 from `is-private` (a list it cannot read, say) stops the run. `<name>` is one word with no
blanks (the registry key).

## Steps

### 1. Entry point

**No arguments**:
- Read the registry. If empty, offer to seed it:
  - Add `ros2_agent_workspace` (fork type)
  - Search the web for interesting projects
  - Enter a repo URL manually
- If registry has entries, list them and ask which to check. The private
  registry (`<folder>/inspiration_registry.yml`) is read, and its sources
  listed, only when the owner asks for private sources (see Private sources).

**`<name>`**: Run `private_folder.sh is-private --dir "<root>" "<name>"` first (see
Private sources). On 0 (private), look it up in the private registry
(`<folder>/inspiration_registry.yml`) and follow Private sources from step 2;
on 2, stop. Otherwise look it up in the public registry and proceed to
step 2.

**`add`**: Jump to the interactive add flow (step 11).

**`add <repo-url>`**: Pre-fill the repo URL and jump to the add flow (step 11).

### 2. Ensure local copy

A private source's clone lives at `<folder>/clones/<name>/` instead (see
Private sources); every other clone lives in the workspace main tree's
scratchpad at `$WS_ROOT/.agent/scratchpad/inspiration/<repo>/` (gitignored),
for a project's run too: a clone is a working copy, never a record, and the
scratchpad is outside every project repository. Using the main tree instead of
the worktree means clones persist across skill worktree lifecycles, avoiding
re-cloning on every run.

The scratchpad is shared by every root, and each root's registry names its
own entries, so two roots can use one `<name>` for different repositories.
The clone is therefore keyed by the entry's `<repo>` (`owner/repo`), never
by `<name>`, and an existing clone is used only when its origin is that
repository; any other stops the run, naming both, and nothing is fetched or
surveyed from it. The origin is read with `extract_gh_slug`, which takes the
`owner/repo` only from a URL whose host is `github.com` itself (an origin on
`notgithub.com` gives none, and stops the run).

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
source "$WS_ROOT/.agent/scripts/_issue_helpers.sh"   # extract_gh_slug
MAIN_ROOT=$(git -C "$WS_ROOT" worktree list --porcelain | head -1 | sed 's/^worktree //')
REPO="<repo>"   # the entry's owner/repo
CLONE_DIR="$MAIN_ROOT/.agent/scratchpad/inspiration/$REPO"
if [ -d "$CLONE_DIR/.git" ]; then
    HAVE=$(extract_gh_slug "$(git -C "$CLONE_DIR" remote get-url origin 2>/dev/null)")
    if [ "$HAVE" != "$REPO" ]; then
        echo "STOP: $CLONE_DIR is a clone of '${HAVE:-no origin}', not $REPO" >&2
        exit 1
    fi
    # fetch does not move the clone's HEAD: reset it to the fetched
    # default branch, so the survey and UPSTREAM_SHA are of upstream's tip.
    git -C "$CLONE_DIR" fetch --depth=1 origin HEAD &&
        git -C "$CLONE_DIR" reset --hard --quiet FETCH_HEAD || exit 1
else
    git clone --depth=1 "https://github.com/$REPO.git" "$CLONE_DIR"
fi
UPSTREAM_SHA=$(git -C "$CLONE_DIR" rev-parse HEAD)
```

### 3. Create skill worktree

Create a skill worktree for the digest commit, of the type the root's row in
Root and records place names. This gives the skill a branch to commit to
throughout the run.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
# workspace session:
"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill inspiration-tracker --type workspace
"$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill inspiration-tracker --type workspace --print-path
# project session (the project is the one the cwd is in):
"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill inspiration-tracker --type project
"$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill inspiration-tracker --type project --print-path
```

The last command prints the worktree's path. A `cd` does not carry from one
tool call to the next, so every later step that touches the worktree names
files by their path under it and chains its commands after
`cd "<worktree path>" &&` (after the `$WS_ROOT` line), so a failed `cd` runs
none of them in the wrong checkout. For a root of several distros, run the
project commands from inside the distro's folder: from the root itself the
home lookup refuses. If a skill worktree already exists (from a previous
incomplete run), use its path.

### 4. Load digest state

Read `<home checkout>/<records>/inspiration_<name>_digest.md`, or
`<worktree path>/<records>/...` once step 3 has made it (for a private source,
`<folder>/inspiration_<name>_digest.md`; if it exists) to check
which items have already been reviewed and what decisions were made (ported,
skipped, deferred). The digest also records the last-checked commit SHA,
needed for changelog mode in step 6.

### 5. Gather GitHub context

For both project types, query the upstream repo for activity:

```bash
# Open issues (most recent 20)
gh issue list -R <repo> --limit 20 --json number,title,labels,updatedAt

# Recently closed issues (last 30 days)
gh issue list -R <repo> --state closed --json number,title,labels,updatedAt \
  | jq '[.[] | select(.updatedAt > "YYYY-MM-DDT00:00:00Z")]'

# Open PRs
gh pr list -R <repo> --json number,title,labels,updatedAt,headRefName

# Recently merged PRs (last 30 days)
gh pr list -R <repo> --state merged --json number,title,labels,updatedAt \
  | jq '[.[] | select(.updatedAt > "YYYY-MM-DDT00:00:00Z")]'
```

Present a summary: "What's happening in `<name>`" — grouped by theme
(infrastructure, skills, docs, etc.).

### 6. Run type-specific comparison

#### Fork type — file-level diff

Compare these categories between the local clone and the root (the
workspace; for a project, the project's repository the source shares its layout
with, comparing the folders the registry entry's `categories` name):

<!-- skill-paths: patterns-not-commands -->
| Category | Path pattern | Method |
|----------|-------------|--------|
| Scripts | `.agent/scripts/` | File listing diff + content diff for shared files |
| Skills | `.claude/skills/` | Directory listing diff |
| ADRs | `docs/decisions/` | File listing diff + title comparison |
| Templates | `.agent/templates/` | File listing diff |
| Knowledge | `.agent/knowledge/` | File listing diff |
| Makefile | `Makefile` | `.PHONY` target listing diff |
| Config | `AGENTS.md`, `ARCHITECTURE.md` | Size/hash as change indicator |

For each category, identify:
- **Upstream-only files**: candidates to port
- **Shared files with differences**: potential enhancements (show brief diff summary)
- **Local-only files**: informational, no action needed

Auto-classify items matching `domain_patterns` as "domain-specific — probably skip".

#### Inspiration type — survey or changelog

**First run** (no digest exists yet): Perform an initial survey.
- Read the repo's README, directory structure, and key config files
- Produce a structured summary mapped to workspace categories:
  governance model, skills/commands, isolation strategy, identity management,
  testing approach, CI/CD patterns, documentation patterns
- Focus on `interest_areas` from the registry entry
- Record the summary in the digest

**Subsequent runs** (digest exists): Changelog mode.
- Use the GitHub compare API to see what changed since the last-checked SHA:
  ```bash
  gh api repos/<owner>/<repo>/compare/<last-sha>...<current-sha> \
    --jq '{commits: [.commits[].commit.message], files: [.files[].filename]}'
  ```
- Cross-reference with GitHub activity from step 5
- Highlight changes relevant to `interest_areas`
- Read changed files in the local clone for detailed understanding
- Summarize what's new since last check

### 7. Present findings and commit digest checkpoint

**Section 1: Upstream Activity**
- Summary of open/recent issues and PRs from step 5

**Section 2: Findings**
- Fork type: new/changed files with domain-specific auto-tags
- Inspiration type: survey results or changelog highlights

Present all findings to the user, then **commit the digest checkpoint**
before asking for decisions. This preserves the research even if the
conversation ends before the user triages all items.

Write/update `<worktree path>/<records>/inspiration_<name>_digest.md` with:

```markdown
# Inspiration Digest: <name>

Type: fork | inspiration
Last checked: YYYY-MM-DD
Repo: <owner>/<repo> @ <commit-sha>

## Survey Summary (inspiration type only)

<structured summary from initial survey>

## Activity Snapshot

- N open issues, M open PRs
- Notable: <brief summary of relevant items>

## Pending Review

- `item` — <brief description> (YYYY-MM-DD)

## Roadmapped

- `feature` — added to docs/roadmap.md (YYYY-MM-DD)

## Skipped

- `feature` — reason (YYYY-MM-DD)

## Deferred

- `feature` — revisit later (YYYY-MM-DD)
```

For a private source the digest is `<folder>/inspiration_<name>_digest.md`
and is not committed. Otherwise commit the digest in the skill worktree (see
Committing, step 9), with the message
`docs: update inspiration digest for <name>` (research checkpoint: findings
gathered, decisions pending).

Then, for each **new or changed** item not already decided in the digest,
ask the user to choose:

- **Add to roadmap** — append to the "To Consider" section of `docs/roadmap.md`
- **Skip** (with reason) — record in digest, won't be re-prompted
- **Defer** — record in digest, will be re-prompted on next run

Items with existing decisions are shown as a summary at the end.

### 8. Act on decisions

**Add to roadmap**: Append items to the "To Consider" section of the root's
roadmap, grouped under a heading for this project and date: `docs/roadmap.md`
for the workspace; for a project, the file
`"$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> roadmap` names, when
it is a file of the skill worktree's repository (edited at its path under the
worktree). When it is not (a project that keeps no roadmap, or one in another
of its repositories), record the item in the digest under Roadmapped as
"proposed" and tell the owner where it would go. Do NOT create GitHub issues —
issues are created later when work is ready to begin, typically during a
`/brainstorm` session that reviews the roadmap.

```markdown
### From <name> (YYYY-MM-DD)

- **<title>** — <brief description>. Source: <repo> — <file or pattern>
```

**Add to roadmap, for a private source**: no `docs/roadmap.md` entry is made
(the run has no worktree, and that template names the source). The item goes
in a private note instead, `<folder>/roadmap_notes.md`, in the template above;
the note is not committed. A public roadmap line that draws on it is a public
write of its own (see Private sources): its text is shown to the owner first,
names no private source, and is written only on his yes for that text, in a
worktree of its own. The check before every commit (Committing, step 9)
refuses a line that names a listed source; in the workspace the commit hook
does too.

**Skip/Defer**: Record in digest only.

### 9. Update digest with decisions

Update the digest to move items from "Pending Review" to their final
sections (Roadmapped, Skipped, or Deferred). Commit the update, with the roadmap
file when step 8 changed it (see Committing, below), with the message
`docs: record inspiration-tracker decisions for <name>`.

#### Committing

Every commit of this skill is made in the skill worktree, with the identity
sourced in the same chain, and checked for private sources before it is made.
In the workspace the `check-private-sources` hooks check it; no hook does in a
project's repository, so the chain runs the same check itself, on every
staged file (no file names: `git commit` commits the whole index, so a
leftover staged in a resumed worktree is checked too) and on the message,
and commits nothing when either finds one (remove
the name, or ask the owner; see Private sources). Running it in the workspace
too is harmless. The message, your own wording, has no `$`, backtick or quote
in it; web text goes in the PR body, not the message.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
m="$(mktemp)"; printf '%s\n' "<message>" > "$m"
cd "<worktree path>" && \
source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \
git add <files> && \
"$WS_ROOT/.agent/scripts/check_private_sources.sh" && \
"$WS_ROOT/.agent/scripts/check_private_sources.sh" --text "$m" "commit message" && \
git commit -F "$m"; rc=$?
rm -f "$m"; [ "$rc" -eq 0 ]
```

`<files>` are paths relative to the worktree (`<records>/inspiration_<name>_digest.md`,
the registry, the roadmap file). A non-zero exit status means nothing was
committed: say so.

### 10. Push and create PR

Push the skill branch and create a PR for the digest update with the signing
wrapper, which adds the AI signature, checks the target repo and refuses a text
that names a private source. Run it from the worktree, so the PR goes to the
repository the digest was committed in (the workspace's, or the project's home
repository).

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
b="$(mktemp)"
cat > "$b" <<'TRACKER_TEXT_END'
## Inspiration Tracker: <name>

<Brief summary of findings and decisions>
TRACKER_TEXT_END
cd "<worktree path>" && \
source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \
git push -u origin HEAD && \
"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --title "Update inspiration digest: <name>" --body-file "$b"; rc=$?
rm -f "$b"; [ "$rc" -eq 0 ]
```

The body is written through a quoted heredoc, so a `$` or backtick in text taken
from the web stays text; check no line of it is `TRACKER_TEXT_END`. A body that
draws on a private source is shown to the owner first (see Private sources).

Leave the worktree in place. Once the owner says to merge, the PR is merged,
and the worktree cleaned up, by `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <N>` (never
`gh pr merge --delete-branch` from the worktree): it removes the worktree on
the PR's branch and deletes its branches; for a project it finds the PR in the
project's home repository (for a root of several distros, only when run from
inside the distro's folder, as for the worktree commands in step 3). A skill PR has no issue timeline, so
the merge gate is report-only for it and records a `## Merge (report-only)`
comment on the PR.

Then end the run with a summary for the owner (step 12).

### 11. Interactive add flow

When invoked with `add` or `add <url>`:

1. **Get the repo**: If URL provided, extract `owner/repo`. Otherwise, ask:
   - Enter a GitHub repo URL or `owner/repo` slug
   - Search the web for projects (optionally with user-supplied search terms)
   - Browse search results and select

2. **Validate**: Check the repo exists via `gh repo view -R <repo>`.

3. **Choose type**: Ask fork or inspiration. Ask too whether the source is
   private, unless `private_folder.sh is-private --dir "<root>" <name>` already says so; a
   private source skips step 5, and step 6 appends it to
   `<folder>/inspiration_registry.yml` with no commit (see Private sources).

4. **Configure type-specific fields**:
   - Fork: ask which categories to compare, any domain patterns to filter
   - Inspiration: ask which interest areas to focus on

5. **Create/enter skill worktree**: The registry is git-tracked, so edits
   must go through a PR. Create the skill worktree before writing, of the
   type the root's row in Root and records place names, as in step 3. If a
   skill worktree already exists (from a previous run), use its path.

6. **Add to registry**: Append the new entry to
   `<worktree path>/<records>/inspiration_registry.yml` (create it with a
   `projects:` key when the root has none yet) and commit it in the skill
   worktree (see Committing, step 9).

7. **Optionally run first check**: Offer to immediately check the newly added
   project (reuses the skill worktree created in step 5). If the user declines,
   push the branch and create a PR for the registry commit (per main workflow
   step 10). A private source has no worktree, commit or PR: its first check,
   if taken, writes to the private folder only, and declining it leaves
   nothing to push.

8. **End the run** with a summary for the owner (step 12).

### 12. End-of-run summary

Every run the owner starts ends with a summary for him, and so does any time
he asks for one. Agents read the digests; the summary is for the owner. Write
it in the conversation, in a few plain sentences: what is new in the source
since the last check, and what it means for the root's work (the workspace's
or the project's), with the decisions taken. It is not a list of sources, files
or items; name one only where the point needs it.

A summary that draws on a private source stays in the conversation, or goes to
the root's private folder when the owner wants it kept (`<folder>/summaries.md`),
and never names the source in anything public. It is never committed, and
never put in a pull request, an issue or a comment.

## Guidelines

- **Interactive, not autonomous** — always present findings and let the user
  decide. Never add to roadmap without confirmation.
- **Workspace digests are project-agnostic** (issue #217) — the workspace's
  digests (its `<records>`), registry comments, and `docs/roadmap.md` entries assess
  **workspace relevance** (agent infrastructure: skills, scripts,
  governance, worktrees) and never name or depend on a specific managed
  project. Use "the project repo" / "this workspace" phrasing. A finding
  that only matters to a specific project belongs in that project's own
  registry and digests (`.agents/workspace-context/` in its home repository),
  recorded by a run in that project's session, not in the workspace digest.
  A workspace session does not write a project's records (a session changes
  only its own root): it tells the owner, or records an inbox line.
- **Discovery, not implementation** — this skill identifies and triages
  enhancements. Findings go to the roadmap's "To Consider" section. GitHub
  issues are created later (during `/brainstorm`) when work is ready to begin.
- **One project per run** — check one project at a time for focused review.
- **Single PR per run** — each run produces at most one PR (the digest
  update in the skill worktree). Implementation work gets its own issues
  and PRs.
- **Idempotent** — safe to re-run. Items with decisions aren't re-prompted
  (except deferred items, which resurface).
- **Commit early, update later** — the digest is committed after research
  (step 7) and updated after decisions (step 9). This preserves research
  even if the conversation is interrupted.
- **Scratchpad clones use the main tree** — all public clones live in the
  workspace main tree's `.agent/scratchpad/inspiration/<repo>/` (gitignored,
  keyed by the entry's `owner/repo`, so roots that use one name for different
  repositories never share a clone), not the worktree, for a project's run too. This avoids re-cloning on every skill worktree run. Registry
  and digests are git-tracked and portable across machines.
- **Shallow clones for reading, GitHub API for history** — local clones use
  `--depth=1` for speed; changelog tracking uses the GitHub compare API
  instead of local git history. This keeps clones lightweight.
- **GitHub API rate limits** — the skill uses ~6-7 API calls per project per
  run (issues, PRs, compare). Authenticated GitHub API allows 5000 calls/hour,
  so periodic manual use is well within limits.
- **Domain pattern filtering** — fork type only. Reduces noise for repos that
  share structure but have domain-specific content.
- **Skill worktree created at start** — the worktree is created in step 3
  and used for all digest commits throughout the run.
