# Private research

Research and inspiration items can be private; the owner decides which. This note is the one place
the rule for private material is written. The `research`, `inspiration-tracker` and `brainstorm`
skills cite it, and `docs/design.md#research-and-inspiration` gives the design (issue 729).

## The private folder

Each root (the workspace and each registered project) has its own private folder on this machine.
`.agent/scripts/private_folder.sh` is the only place its path is worked out; from a project session
call it as `$WS_ROOT/.agent/scripts/private_folder.sh`.

```bash
"$WS_ROOT/.agent/scripts/private_folder.sh" path                 # print it, create it if missing
"$WS_ROOT/.agent/scripts/private_folder.sh" is-private "<name>"  # 0 private, 3 public, 1 no entry
"$WS_ROOT/.agent/scripts/private_folder.sh" add source "<name>"  # or: add topic|public "<text>"
```

Where it is: the root's `private_folder` setting, else
`~/.local/share/agent_workspace/private/<root name>/` (`workspace` for the workspace, the registered
name for a project). The workspace sets it in `.agent/settings.local`, a project with
`project_setting.sh set <name> private_folder=<path>`. A parent root has no settings file: its
setting is the `private_folder=<path>` field of its line in `.agent/projects.local` (no blanks, `=`
or `#` in the path). The value is an absolute path or starts with `~/`. A root registered under the
name `workspace` must set it, since its default would be the workspace's folder. Two roots may not
share a folder (they would share one list and its public answers): `path` and `add` refuse a folder
that is another root's too.

The script refuses a folder inside the workspace's repository or a registered project's (their
worktrees too, and a separate repository nested in the workspace's work tree or in a worktree of
either, which `git add -A` there would record), and a symbolic link inside the folder that points into one of those repositories,
or to a folder that holds one of their checkouts (a link to `~/src` holding a project, say). A link
to any other folder is followed, and the links in that folder are checked too, so a
chain of links into a checkout is refused. Every `path` and `add` reads the whole tree below such a
linked folder, so a link to a large tree (a data drive, say) makes each call slower. A folder there
that cannot be listed (a root-owned `lost+found`, say) is skipped with a warning: a checkout in a
folder you cannot read is not one you can commit from. Every folder in the private folder itself
must be listable.
A folder that holds a checkout (the workspace, a registered root's folder, or a worktree of
either's repository) is refused too: notes written in it, or through a link in it, could land in
that checkout. Choose a folder that holds none. A private source's clone under `clones/` is no
registered root, so it does not count.
A root registered as a folder inside a larger repository brings that whole repository under the
rule. If your home folder is itself a git repository (a dotfiles repository checked out at `~`, say)
and a root lies under it, every folder under your home folder is refused, the default
`~/.local/share/...` included; set `private_folder` to a folder outside that repository.
A folder that is a git repository of its own, a private one for example, is accepted. Such a repository should ignore `clones/`, since each clone there is a repository of its
own.

What the folder holds:

- `private_list`: one `source <name>`, `topic <text>` or `public <text>` (an answer of public, so
  the item is not asked about again) per line, `#` for comments. No script prints it.
- `research_digest.md`: private research entries, in the public digest's format.
- `inspiration_registry.yml`: private tracked sources, in the public registry's schema.
- `inspiration_<name>_digest.md`: the digest of a private source; for a private website it holds the
  dated summaries of its visits, for a private account its known repositories.
- `clones/<name>/`: the clone of a private repository source. A private account or website has no
  clone.
- `suggestions.md`: sources the inspiration tracker suggested from a private source or topic, under
  Pending Review until the owner says yes (the add flow) or no (moved to Skipped, not suggested
  again). Written by `inspiration_sources.sh suggest`, never committed.

Nothing in the folder is in a repository of the workspace or a project, so a private write needs no
worktree, issue, branch or pull request.

## Which items are private

Before an item is written, ask the script whether it is on the list. A listed item is private
without asking again, and one recorded as public (exit 3) is public. An item on no list is asked
about once (private or public) and the answer recorded with `add`: `add topic` or `add source` when
private, `add public` when public (a public inspiration source is recorded by its entry in the
public registry instead). With no one to ask (a dispatched phase, an unattended run), the item is
private, nothing is recorded and nothing public is written. Exit 2 (a list that cannot be read, for
one) stops the write.

## Reading private material

The private folder is read only when the owner's request asks for it. No skill or agent loads it by
default; `brainstorm`'s context does not include it, and the sit-rep reads only the tracked
`.agent/knowledge/research_digest.md`, so private entries never reach it.

## Searching

A private source's name, URL and interest areas, and a private topic, never go into a web search or
any other request that leaves this machine. A search for new sources (the inspiration tracker's
step 7a) uses only public entries; suggestions drawn from a private source come only from what the
run already read of it.

This is the one definition of what counts as private for a search; the skills and the design refer
to it. An entry counts as private when `private_folder.sh is-private` says so (exit 0) or does not
answer it as public: an entry with no answer on the list (exit 1) is public only when the root's
public registry has an entry of that name, since a public source's answer is its registry entry. An
entry answered public (exit 3) is searchable. Exit 2 (a list that cannot be read) stops the search.
The search terms themselves are checked too: a term that contains a private topic or source
anywhere in it, or that names any root's private source, stops the search. The containment check
ignores letter case in any locale, Unicode composition, and every character that is no letter or
digit, so `secret-plans`, `secret_plans` or `secretplans` all hold the topic `secret plans`.
`inspiration_sources.sh searchable` applies this rule (exit 0 search, 1 counts as private, 2
stop); when in doubt, no search.

A private website is fetched with `curl`, straight from this machine to the site, never through a
hosted fetch tool, which would send its URL to a third party.

## Writing public text

A public write that draws on a private item (a digest, a roadmap line, an issue, a comment, a commit
message, a branch name, a pull request body) is shown to the owner first, naming the private item
it uses, and made only on his yes for that text. A private source is never named in public text.

## The check at commit time

The `check-private-sources` and `check-private-sources-msg` hooks
(`.agent/scripts/check_private_sources.sh`) refuse a workspace commit whose staged added lines, staged
paths (a symbolic link's and a submodule's too, and a link's target text) or message name a `source`
entry of any root's list on this machine; `gh_create_pr.sh` refuses a pull request, and `gh_create_issue.sh` an issue (on its
git-bug path too), whose title, body, arguments or `--recover` file do (for a pull request with no
`--head`, the current branch's name too, since gh pushes it). Each
refusal names the file and line, never the entry; a staged file whose path names a private source is
given by its number in `git diff --cached --name-only`, never by its path. Its limits:

- It matches sources only; topics are the prose rule above.
- It reads the lists on this machine. Another machine, and CI, has none and passes.
- It fails closed: a list it cannot read, a root setting it cannot read, or a registry
  (`.agent/projects.local`) with errors stops the commit, the pull request or the issue, since the
  lists of the registry's broken lines cannot be found. Fix the lines the error names.
- It reads text only. A binary file's content (`git diff` reports "Binary files differ") is not
  scanned, nor the content a textconv filter would show; its path still is.
- It runs on workspace commits only. A commit in a project's repository is not checked; a pull
  request opened through `gh_create_pr.sh`, or an issue through `gh_create_issue.sh`, is, from any
  session. A comment, an issue or pull request made with `gh` directly, a body gh writes itself
  (`--fill`, `--template`, the editor), and a branch pushed with a plain `git push` are not checked.

The commit-message half needs the `commit-msg` git hook, which `make setup` and `make repair`
install. A machine set up before issue 729 runs `make repair` once; `make validate` says so until
then.
