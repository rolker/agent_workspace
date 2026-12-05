# Plan: Spin repos-manifest out to rolker/repos-manifest, with its history

## Issue

https://github.com/rolker/agent_workspace/issues/674

## Context

`tools/repos-manifest/` (README, `docs/`, `pyproject.toml`, `src/`, `tests/`) is already a Python package that does not refer to the workspace. It moves to `rolker/repos-manifest` with its history (paths `tools/repos-manifest/` and the earlier `tools/ros-manifest/`, both moved to the repo top). Host decisions (Checkpoint entry, owner may veto): the tool's own `docs/` move with it; `docs/manifest/` stays in the workspace; commit messages are kept as written; acceptance stays as the issue writes it (the issue closes after #675 merges); each outward step waits for the owner's yes; `git-filter-repo` runs from a venv (ADR-0009).

This PR changes only the workspace's design record. #675 owns every other workspace reference (Makefile, workflow, scripts, skills, `docs/manifest/` links).

## Approach

Three parts. Part A and Part C are done by an agent, Part B only after the owner's yes at each checkpoint.

### Part A: agent work, nothing pushed

Scratch location: `.agent/scratchpad/repos-manifest-extract/` (outside the tracked tree; removed at the end).

1. **Pre-checks.** `gh pr list -R rolker/agent_workspace --state open --json number,files` for open PRs touching `tools/`; the remote branches `feature/issue-428`, `-550`, `-551`, `-560`, `-563`, `-579`, `-581`, `-585`, `-638`, `-661` checked with `git diff --stat origin/main...<branch> -- tools/repos-manifest tools/ros-manifest`. Any that touch the tool land or rebase first (reported to the owner). Record the `main` SHA extracted from, and the commit count: `git log --oneline -- tools/repos-manifest tools/ros-manifest | wc -l` (462 at review).
2. **Tooling.** `python3 -m venv <scratch>/venv && <scratch>/venv/bin/pip install git-filter-repo` (the venv's `bin` put on PATH for the run only).
3. **Extract.** `git clone --no-local <main checkout path> <scratch>/extract` (fresh clone, not the checkout itself), then `git filter-repo --path tools/repos-manifest/ --path tools/ros-manifest/ --path-rename tools/repos-manifest/: --path-rename tools/ros-manifest/:`. No `--message-callback`: messages stay.
4. **Verify the history.** `git log --follow` on `src/repos_manifest/cli.py` (and the pre-rename `ros_manifest` source path) reaches commits older than #505's rename; commit count equals step 1's within filter-repo's pruning of empty commits (explain any difference); `git log --diff-filter=A --format=%h -- README.md | tail -1` shows the first commit; no workspace-only paths remain (`git ls-files` is the tool's tree only); no secrets (`git log -p | grep` for token patterns, plus `gitleaks`/pre-commit's checks if available).
5. **Verify the tests in the extract**, with real tools: venv, `pip install -e .[test] colcon-common-extensions`, `REPOS_MANIFEST_REQUIRE_COLCON=1 pytest` (single process) on Python 3.10 and the newest installed; report the pass count (the issue says about 1,750; the real number is reported, not assumed). Fix path assumptions that moved (e.g. tests that find `README.md` or `docs/` through the old depth) as commits in the extract.
6. **Prepare the new repo's files** as commits on the extract's `main` after the history (the history itself is not touched by them):
   - `.github/workflows/test.yml`: matrix Python 3.10 and 3.14 (same as the workspace job today), `pip install -e .[test]`, `pip install colcon-common-extensions`, `git` and `cmake` present, vcs2l from the `test` extra, `REPOS_MANIFEST_REQUIRE_COLCON=1`, `pytest`; plus a pre-commit job (`pre-commit run --all-files`), since nothing else enforces the hooks in the new repo. Taken from the workspace's `validate-repos-manifest` job, with paths changed.
   - `.pre-commit-config.yaml`: what the tool needs: whitespace, end-of-file, yaml, merge-conflict, large files, `no-commit-to-branch main`, plus `black` and `flake8` with the workspace's versions and args (from the workspace's `.pre-commit-config.yaml` lines 116-126: black `23.12.1` `--line-length=100`; flake8 `7.0.0` `--max-line-length=100 --extend-ignore=E203,W503,E402`), because they check the tool's Python today. Not the workspace's custom hooks. The tool's code is run through both in the extract and any reformatting is committed there.
   - `README.md` addition: install from the git URL at a tag, `pipx install git+https://github.com/rolker/repos-manifest@v0.1.0` and `pip install ...` (written in the README before the tag exists; verified after B3), plus the `[vcs]` extra form and the `git`/`vcs`/`colcon` requirements; remove the "was called ros-manifest until #497" workspace-number reference only if it points at the wrong repo (it does: keep the sentence but cite it as "the rename of 2026-11-18" with no number).
   - `.gitignore` (venv, build, `__pycache__`, egg-info), `LICENSE` (Apache-2.0, as `pyproject.toml` declares; text from `gh api licenses/apache-2.0 --jq .body`, since the workspace has no LICENSE file), and `AGENTS.md`/`.agents/README.md` only if the registration step (B5) needs them: decided with the owner at B5, not created now.
   - Check `docs/*.md` for relative links that left the tool (`../../docs/...`, `../../.agent/...`); the issue says there are none, so the check is a grep, and fix any found.
   - Run the pre-commit and the tests again after these commits.
7. **Show the owner** the result: commit count, `--follow` output, test counts, `git log --oneline | head`, the file list, and the repo path.

### Part B: owner checkpoints (no agent runs these; each waits for the owner's yes, in this order)

Order follows the issue review: create, push (no tag), CI green on `main` then the tag, protection, registration, transfers. The agent prepares the exact command; the owner (or the host with his yes in the moment) runs it.

1. **Create the repository.** `gh repo create rolker/repos-manifest --public --description "Manifest resolver and system manager for ROS 2 projects made of many repos" --disable-wiki`. Public or private is asked of the owner here, before the command runs (the tool's fixtures name only github.com URLs; the design says nothing against public); the `--public` flag follows his answer.
2. **Push history (no tag).** In `<scratch>/extract`: `git remote add origin git@github.com:rolker/repos-manifest.git && git push -u origin main`. No tag yet.
3. **CI green on `main`, then the first tag.** `gh run list -R rolker/repos-manifest --branch main`, then `gh run watch`. A red run is fixed in the new repo (before protection a direct commit is allowed only for this fix, with the owner's yes) and the run repeated. Only when green, with the owner's yes: `git tag -a v0.1.0 -m "First release from the workspace" && git push origin v0.1.0` on the green commit; the tag matches `pyproject.toml`'s `version = "0.1.0"`. The README's install line is then verified from a clean venv. Acceptance of "CI passes on main" cites the run URL.
4. **Branch protection on `main`** (AGENTS.md "Ask First"): `gh api -X PUT repos/rolker/repos-manifest/branches/main/protection` with required status checks (the test jobs of step A6), required PR (matching what `rolker/agent_workspace` has, read first with `gh api repos/rolker/agent_workspace/branches/main/protection` and copied), no force-push. The exact JSON body is shown to the owner first.
5. **Register as a project.** `.agent/scripts/register_project.sh <path> --name repos-manifest` (type and build/test commands from `project_setting.sh set repos-manifest build=... test=...`: `pip install -e .[test]`, `pytest`). Open question: where the registered checkout lives (the scratch extract is not it; the owner names the directory, or it is cloned fresh from GitHub). Followed by `/onboard-project` in a session there, which owns the project's `.agents/README.md` and the audit.
6. **Transfer the eight issues**, last, so links change once: `for n in 498 510 519 532 578 653 663 676; do gh issue transfer $n rolker/repos-manifest -R rolker/agent_workspace; done`. Not undoable; numbers change. Before it: dry list of titles and labels (`gh issue view`), labels that do not exist in the new repo are created or dropped (owner's choice). After it: a mapping table old to new number, recorded in this issue's progress.md and posted as a comment, for #675 and the roadmap to use.

### Part C: this worktree's PR changes (agent, in the workspace)

These are the design picture, not the reference updates of #675. One wording rule: this PR's merge is held until B5 (the repository registered as a project; moved from B2 by the Checkpoint of 13:05), so the text states a fact, "lives in a repository of its own", and never "is moving to". The workspace text does not name the repository (Rules row on project names). Links into `tools/repos-manifest/docs/...` stay relative, since the copy stays until #675, which flips them; the text says the copy here stays until #675.

1. `docs/design.md` Registry and adapters (line ~611): the resolver lives in `rolker/repos-manifest`. It is an external dependency (installed by `make install-repos-manifest`) and, after B5, a registered project: a root of its own with its own goals, design and roadmap in that repo, not a part of the workspace cited by URL (ADR-0022 decision 8 does not apply to it from then on). The Rules/Documentation layers example at line ~124 follows the same rule. Change-log row (date, section, summary, issue 674, line count) per the file's table form.
2. ADR-0022: the Context and the decision 6 example (`tools/repos-manifest/docs/design.md#<section>`, line 76) keep `tools/repos-manifest` as history, with a note that the tool has since moved to its own repository and is a registered project, so the example is a historical path. ADR edits are shown in the PR.
3. `docs/design.md#registry-and-adapters` status table entry, if the Status key has a row for the tool.
4. Not changed here (left to #675): Makefile, `.github/workflows/validate.yml`, `.gitignore`, `.agent/scripts/*` and tests, `host_standing_rules.md`, `docs/roadmap.md` including the Direction pointer row to the tool's roadmap (decision 8 does not support cross-repo roadmap pointers, so #675 removes it), `docs/fork_parity.md`, six skills, `docs/manifest/*`, and in `docs/design.md` the Rules row at line 212 (project-names exemption for `tools/repos-manifest/` prose) and the setup-stamp rows at lines 653 and 1301. All of these stay true while the copy exists; #675 removes the directory and with it these. This list is added to #675 (a comment on that issue) when the PR is opened.
5. Run `check_design_anchors.sh` and `make lint` (pre-commit; the suite stays with CI per the standing rule, never `--no-verify`).

## Files to Change

| File | Change |
|------|--------|
| `docs/design.md` | Registry and adapters: the tool's own repository; example at ~124; change-log row |
| `docs/decisions/0022-a-part-owns-its-inside.md` | Example and Context note for a part that moved to its own repository |
| New repo `rolker/repos-manifest` (not this tree) | History, `.github/workflows/test.yml`, `.pre-commit-config.yaml`, `.gitignore`, `LICENSE`, README install section |
| `.agent/work-plans/issue-674/` | plan.md, progress.md |

## Prior Art

The workspace's `validate-repos-manifest` job in `.github/workflows/validate.yml` is the CI to copy (matrix 3.10 and 3.14, real colcon, `REPOS_MANIFEST_REQUIRE_COLCON=1`). Taken: its steps. Rejected: the workspace's pre-commit hooks and its other jobs (the review's "safeguard earns its cost"). `git filter-repo` over `git subtree split` because it keeps both paths and renames. `--message-callback` rejected by the host decision.

## Serves

Roadmap Path 6, the manifest path; `docs/design.md#registry-and-adapters`. Also the tool roadmap's "The tool lives in its own repo and can be installed as a package" (`tools/repos-manifest/docs/roadmap.md`).

## Design Picture

Yes. `docs/design.md#registry-and-adapters` and ADR-0022 change in this PR (Part C). The tool's own design moves with it and changes nothing in content. `docs/manifest/design.md` and `docs/manifest/roadmap.md` stay; their links to the tool's docs change in #675.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design and ADR edits ship in the same PR (ADR-0017); the tool's design lives in one place after the move |
| Put each thing at the level it applies to | The tool gets its own repo; workspace-use docs stay in the workspace |
| Verify before claiming | Test count and `--follow` reach are measured in the extract and CI run URLs cited, not assumed from the issue |
| A safeguard has to earn its cost | New repo's pre-commit is the tool's own needs (including black and flake8, which check its Python today) |
| Only what's needed | No PyPI, no ROS path, no `AGENTS.md` copy until registration needs it |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0022 | Yes | Example kept as history with a note; the tool is a dependency and registered project, not a cited part (C1, C2) |
| 0017 | Yes | Design edit in this PR (C1) |
| 0009 | Yes | `git-filter-repo` in a scratch venv |
| 0013 | Yes | progress.md timeline |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The tool leaves `tools/` | Makefile, workflow, scripts, skills, `docs/manifest/` links, roadmap | No: #675, which also removes the roadmap Direction pointer row and the design.md line 212 and 653/1301 rows. Until it lands the `tools/repos-manifest` copy stays and the workspace keeps using it unchanged (`make install-repos-manifest` installs from it). Nothing is removed in this issue's PR |
| Eight issues get new numbers | Mentions of `#498` etc. in the workspace and in the tool's docs | Mapping table after B6; the rewrite is done in #675 (workspace) and in the new repo as a follow-up |
| The copy and the new repo coexist | Two copies could drift between B2 and #675 | Tool changes in that window are made in the new repo only; any landing in the workspace copy meanwhile is replayed (`git log` since the recorded SHA). Report if the recorded `main` SHA moved the tool paths before #675 |
| Registration | `.agents/README.md` in the new repo | Via `/onboard-project` at B5 |

## Open Questions

- New repo public or private? Asked of the owner at B1.
- Where does the registered checkout live (B5)?
- Labels in the transferred issues (B6): create the missing ones, or drop?

## Estimated Scope

One workspace PR (Part C, small) plus the extraction and owner steps; #675 separate. The issue closes after #675 merges.
