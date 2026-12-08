# Agent Workspace — Makefile
#
# Uses stamp-file dependencies so setup is idempotent from a fresh clone.
# See ADR-0007 for rationale.
#
# Stamp chain:
#   setup-dev.done  — venv + pre-commit installed
#   repos-manifest.done — the repos-manifest resolver installed in the venv
#   git-bug.done    — git-bug identity + GitHub bridge configured
#
# Target tiers:
#   Tier 1 — Setup chain (stamp-based, mostly invisible)
#   Tier 2 — Developer workflow (what users type)
#   Tier 3 — Agent/maintenance utilities

SHELL := /bin/bash

# --- Workspace root resolution ---
# The checkout make runs in, a worktree included: its own script copies run
# (issue #239). Issue #265 part 4 retired the .workspace-worktrees/ and
# project/worktrees/ shapes this used to walk up from.
MAIN_ROOT := $(CURDIR)

# --- Dev-tools root: the checkout that owns .git (issue #272) ---
# The venv, the stamps, and the pre-commit hook belong to the main checkout,
# never to a worktree: every worktree shares the main .git/hooks, and a hook
# installed from a worktree's own venv breaks for everyone once that
# worktree is removed ("`pre-commit` not found"). git's common dir names the
# main checkout from anywhere; fall back to MAIN_ROOT outside a repo.
# The shared venv is fed by the shared requirements.txt for the same reason
# (a branch that edits requirements.txt must not change dev-tool versions
# for every other worktree via `make setup` there), and `make clean` clears
# the shared stamps. (MAIN_ROOT itself still governs which script copies
# run — issue #239.) WS_ROOT is the common dir minus /.git: it decides only
# STAMP and VENV_DIR. It is not where the registry is found: a checkout
# made with `git clone --separate-git-dir` has its common dir elsewhere, so
# the registry is read through registry_main_checkout (_project_registry.sh;
# the `setup` recipe below), as make validate, make sync and the dashboard
# read it (issue #265 part 4, PR 454's F1).
WS_ROOT :=$(patsubst %/.git,%,$(shell git rev-parse --path-format=absolute --git-common-dir 2>/dev/null))
ifeq ($(WS_ROOT),)
  WS_ROOT := $(MAIN_ROOT)
endif
STAMP    := $(WS_ROOT)/.make
VENV_DIR := $(WS_ROOT)/.venv
VENV_BIN := $(VENV_DIR)/bin
PRE_COMMIT := $(VENV_BIN)/pre-commit
# The venv, stamps, and hook are shared by every worktree, so the recipes
# that mutate them (setup-dev, repair, clean) run under one lock: two agents
# running `make setup` on a fresh machine must not race pip or the hook
# install. flock is util-linux; without it (macOS) the recipe runs unlocked.
FLOCK := $(shell command -v flock 2>/dev/null)
LOCKED = $(if $(FLOCK),$(FLOCK) $(STAMP)/.lock sh -c,sh -c)

# --- Phony targets ---
.PHONY: help setup install-repos-manifest build test install lint clean dashboard validate sync lock unlock revert-feature pr-triage generate-skills generate-user-tier-skills user-tier-install skip-git-bug repair merge-pr

# =============================================================================
# Tier 2 — Developer workflow
# =============================================================================

help:
	@echo "Agent Workspace - Makefile"
	@echo ""
	@echo "Setup:"
	@echo "  make setup            Full setup (venv + pre-commit + repos-manifest resolver + git-bug)"
	@echo "  make lint             Install and run pre-commit on all files"
	@echo "  make validate         Check workspace configuration is valid"
	@echo "  make repair           Fix stale venv/hooks/repos-manifest after workspace rename"
	@echo "  make install-repos-manifest  Install the repos-manifest resolver at the pinned version into the venv (part of setup)"
	@echo "                       (a local checkout, editable: make install-repos-manifest REPOS_MANIFEST_SRC=<path>; again without it goes back to the pin)"
	@echo ""
	@echo "Development:"
	@echo "  make build            Run the build command from the project's settings file (PROJECT=<name>)"
	@echo "  make test             Run the test command from the project's settings file (PROJECT=<name>)"
	@echo "  make install          Run the install command from the project's settings file (PROJECT=<name>)"
	@echo "  make dashboard        Show workspace + registered projects status"
	@echo "  make sync             Fetch/pull workspace + the selected project (PROJECT=<name>)"
	@echo ""
	@echo "  PROJECT=<name> selects a registered project from .agent/projects.local"
	@echo "  (e.g. make build PROJECT=demo); needed when more than one is registered"
	@echo "  or the current directory is inside none."
	@echo ""
	@echo "Worktrees:"
	@echo "  .agent/scripts/worktree_create.sh --issue <N> --type workspace"
	@echo "  .agent/scripts/worktree_create.sh --issue <N> --type project"
	@echo "  .agent/scripts/worktree_list.sh"
	@echo ""
	@echo "Utilities:"
	@echo "  make lock             Advisory workspace lock, shown by the dashboard (a second lock is refused)"
	@echo "  make unlock           Unlock workspace"
	@echo "  make merge-pr PR=<N|owner/repo#N> [REPO=owner/repo] [MERGE_PR_ARGS=--report-only|--force-unreviewed|--allow-pending-review]  Merge PR (review gate enforced by default on workspace PRs), remove worktree, delete branch, sync"
	@echo "  make pr-triage        Show PR status across workspace + project"
	@echo "  make revert-feature ISSUE=<N>   Revert commits for issue <N>"
	@echo "  make generate-skills  Regenerate /make_* slash commands"
	@echo "  make skip-git-bug     Skip git-bug setup (mark stamp without running configuration)"
	@echo "  make clean            Remove stamp files (forces re-setup)"
	@echo ""

setup: $(STAMP)/git-bug.done $(STAMP)/repos-manifest.done
	@echo "✅ Setup complete."
	@bash -c 'source "$$1/.agent/scripts/_project_registry.sh" || exit 0; grep -Eqs "^[[:space:]]*[^#[:space:]]" "$$(registry_main_checkout "$$1")/.agent/projects.local" && exit 0; if registry_main_checkout_fallback "$$1"; then echo "No registry found from this linked worktree; run it from the main checkout"; else echo "No project is registered. Register one: .agent/scripts/register_project.sh <path>"; fi' _ "$(MAIN_ROOT)"
	@echo "Optional, enable the workspace in project sessions: .agent/scripts/user_tier_install.sh"

# Multi-tenant hosting (issue #227): PROJECT=<name> selects a project from
# .agent/projects.local; unset means cwd discovery (a directory under a
# registered root), and from the workspace with nothing selected the
# adapter refuses, except `make sync`, which syncs the workspace alone
# (issue #265 part 4 retired the project/ default).
PROJECT_FLAG := $(if $(PROJECT),--project $(PROJECT))

build: $(STAMP)/setup-dev.done
	@$(MAIN_ROOT)/.agent/scripts/build.sh $(PROJECT_FLAG)

test: $(STAMP)/setup-dev.done
	@$(MAIN_ROOT)/.agent/scripts/test.sh $(PROJECT_FLAG)

install: $(STAMP)/setup-dev.done
	@$(MAIN_ROOT)/.agent/scripts/adapter $(PROJECT_FLAG) install

# Asked for by name, the install always runs (FORCE on the stamp, below):
# it is the step the ros2_colcon adapter names for a missing or broken
# command, which a current stamp would otherwise skip. Its probe then
# decides keep, force or stale. `make setup` still goes by the stamp.
install-repos-manifest: $(STAMP)/repos-manifest.done

lint: $(STAMP)/setup-dev.done
	$(PRE_COMMIT) run --all-files

clean: | $(STAMP)
	@$(LOCKED) 'rm -f $(STAMP)/*.done'
	@echo "Stamp files removed (shared by every worktree). Run 'make setup' to re-initialize."

dashboard:
	@$(MAIN_ROOT)/.agent/scripts/dashboard.sh

validate:
	python3 $(MAIN_ROOT)/.agent/scripts/validate_workspace.py --verbose
	@$(MAIN_ROOT)/.agent/scripts/user_tier_install.sh --check

# repair reinstalls the manifest tool too: its command's #! line names the
# venv's Python by path, dead after a rename. -W reruns its install, whose
# probe then reinstalls a pinned copy whose command runs another Python.
repair: | $(STAMP)
	@echo "--- Repairing venv, pre-commit hook and the repos-manifest resolver ---"
	@$(LOCKED) '$(VENV_BIN)/python3 -m pip install --quiet --force-reinstall -r $(WS_ROOT)/requirements.txt && cd $(WS_ROOT) && $(PRE_COMMIT) install && rm -f $(STAMP)/setup-dev.done'
	@$(MAKE) --no-print-directory $(STAMP)/setup-dev.done
	@$(MAKE) --no-print-directory -W $(REPOS_MANIFEST_PIN) $(STAMP)/repos-manifest.done
	@echo "✅ Repair complete. Run 'make validate' to verify."

sync:
	python3 $(MAIN_ROOT)/.agent/scripts/sync_project.py $(PROJECT_FLAG)

lock:
	@$(MAIN_ROOT)/.agent/scripts/lock.sh

unlock:
	@$(MAIN_ROOT)/.agent/scripts/unlock.sh

pr-triage:
	@$(MAIN_ROOT)/.agent/scripts/pr_status.sh --all-repos

revert-feature:
	@if [ -z "$(ISSUE)" ]; then echo "Usage: make revert-feature ISSUE=<N>"; exit 1; fi
	@$(MAIN_ROOT)/.agent/scripts/revert_feature.sh --issue $(ISSUE)

merge-pr:
	@if [ -z "$(PR)" ]; then echo "Usage: make merge-pr PR=<N|owner/repo#N> [REPO=owner/repo] [MERGE_PR_ARGS=...]"; exit 1; fi
	@$(MAIN_ROOT)/.agent/scripts/merge_pr.sh --pr "$(PR)" $(if $(REPO),--repo "$(REPO)") $(MERGE_PR_ARGS)

generate-skills:
	@$(MAIN_ROOT)/.agent/scripts/generate_make_skills.sh

# The agent-workspace plugin's skill list (.claude-plugin/plugin.json
# `skills`), derived from each SKILL.md's session_scope frontmatter (project
# and both; no field means workspace). Rewrites the tracked manifest in the
# checkout you run it from -- commit the result. ADR-0018. Unrelated to
# generate-skills, which writes the /make_* slash commands.
generate-user-tier-skills:
	@$(CURDIR)/.agent/scripts/user_tier_install.sh --generate-plugin-manifest

user-tier-install:
	@$(MAIN_ROOT)/.agent/scripts/user_tier_install.sh

skip-git-bug:
	@mkdir -p $(STAMP)
	@touch $(STAMP)/git-bug.done
	@echo "git-bug setup marked as done. Run 'make clean' to reset."

# =============================================================================
# Tier 1 — Setup chain (stamp-based)
# =============================================================================

$(STAMP):
	mkdir -p $(STAMP)

# setup-dev: install venv + pre-commit
$(STAMP)/setup-dev.done: $(WS_ROOT)/requirements.txt | $(STAMP)
	@echo "--- Setting up dev tools ---"
	@$(LOCKED) 'python3 -m venv $(VENV_DIR) && $(VENV_BIN)/python3 -m pip install --quiet --upgrade pip && $(VENV_BIN)/python3 -m pip install --quiet -r $(WS_ROOT)/requirements.txt && cd $(WS_ROOT) && $(PRE_COMMIT) install && touch $@'

# repos-manifest: the manifest resolver, a separate repository
# (https://github.com/rolker/repos-manifest) installed into the shared venv
# from the main checkout, so the ros2_colcon adapter finds it at
# .venv/bin/repos-manifest from any worktree. It is installed from PyPI,
# as repos-manifest==<version>, at the version pinned in
# .agent/repos-manifest.version, which CI reads too; the stamp depends on
# that file, so a pin bump reinstalls on `make setup` (`make
# install-repos-manifest` runs the install every time). A make target and not a
# requirements.txt line (ADR-0009 tier 1): the pin lives in one file that
# make and CI both read.
# The pinned install runs before anything is removed, so an install that
# fails (offline, PyPI down, a pin bump pulled with no network) leaves the
# working tool in place: pip downloads first, replaces the
# installed repos-manifest only then, and puts it back if the replacement
# fails. pip replaces it when its version differs from the pin's; a copy
# of the pin's version from anywhere but the index (the git tag installed
# before the tool was on PyPI, a fork, a local `pip install <checkout>`,
# an editable install) it would keep as "already satisfied", so a probe
# (REPOS_MANIFEST_PROBE) reads the installed copy's direct_url.json, which
# pip writes for every such copy and never for an index install (PEP 610),
# and, for such a copy, the install adds --force-reinstall (dependencies
# included: pip resolves and installs them as for any install). Only what
# must go is removed:
# before the install, an editable repos-manifest whose source directory no
# longer exists (until #675 an editable install of a copy in this
# repository; it is no working tool, so nothing is lost); after it, the
# tool's name until #497, ros-manifest (distribution, command and stamp).
# pip exits 0 when a distribution is not installed, so a non-zero exit is
# a real failure and stops the recipe before the stamp is written; -qq
# hides pip's "not installed" warning and keeps its errors. The stamp is
# removed first, so a failed run leaves no stamp and the next `make setup`
# tries again.
# `make install-repos-manifest REPOS_MANIFEST_SRC=<path to a repos-manifest
# checkout>` installs that checkout editable instead, for work that changes
# the tool and the adapter together. It always runs (FORCE) and leaves no
# stamp, since the venv then holds something other than the pin: the next
# `make setup` or `make install-repos-manifest` goes back to the pin
# (over a checkout at the pin's version too: its direct_url.json makes the
# probe answer force).
# The path reaches the recipe's shell, which trims blanks from its ends, in
# the environment (REPOS_MANIFEST_SRC_PATH), never pasted into its text, so
# a space or a shell character in it is taken as it is (read with $(value),
# so make does not expand a $ in it either); a relative path is
# made absolute from the directory make runs in (as ./<path>, with no
# CDPATH, so neither a CDPATH entry nor `-` for the last directory is
# taken instead), and one that is not a directory, or has no
# pyproject.toml, stops the recipe before pip runs.
REPOS_MANIFEST_PIN := $(WS_ROOT)/.agent/repos-manifest.version
REPOS_MANIFEST_SRC ?=
# Raw: $(strip) would also collapse a run of blanks inside the path; the
# recipe trims its ends. $(if) strips only its condition's text, not the
# value it expands to, so a value of blanks alone (from the environment or
# the command line) would count as set: the $(if)s below test
# REPOS_MANIFEST_SRC_SET, the stripped copy, and such a value installs the pin.
REPOS_MANIFEST_SRC_PATH := $(value REPOS_MANIFEST_SRC)
REPOS_MANIFEST_SRC_SET := $(strip $(REPOS_MANIFEST_SRC_PATH))
REPOS_MANIFEST_SRC_CHECK = p="$$REPOS_MANIFEST_SRC_PATH" && p="$${p\#"$${p%%[![:space:]]*}"}" && p="$${p%"$${p\#\#*[![:space:]]}"}" && case "$$p" in /*) src="$$p" ;; *) src="./$$p" ;; esac && src="$$(CDPATH= cd -- "$$src" >/dev/null 2>&1 && pwd -P)" || { echo "REPOS_MANIFEST_SRC: $$p is not a directory (a repos-manifest checkout)" >&2; exit 1; }; [ -f "$$src/pyproject.toml" ] || { echo "REPOS_MANIFEST_SRC: $$src has no pyproject.toml, so it is not a repos-manifest checkout" >&2; exit 1; }
# Given the pin, prints what the installed repos-manifest needs, from its
# version and whether it has a direct_url.json: "stale" (an editable install
# whose source directory is gone: uninstall it first), "force" (the pin's
# version with a direct_url.json, so from anywhere but the index: the git
# tag installed before the tool was on PyPI, a fork, a local or editable
# install; or the pin's version from the index whose command
# .venv/bin/repos-manifest is missing or runs another Python: reinstall,
# as pip, finding the pin "already satisfied", would neither replace the
# copy nor rewrite the command, say after the workspace is renamed) or
# "keep" (none, another version, which a plain install replaces, or the
# pin's version from the index, with no direct_url.json, with its command,
# itself executable, beside the venv's Python, which exists and is
# executable: a plain install is right). The command's Python is its
# #! line's, or, for the
# #!/bin/sh wrapper pip writes when that path is long or has a space,
# the one its second line execs. Versions are compared (N) with a local
# label (+...) and any epoch (N!) dropped, numbers read as numbers and
# trailing zeros ignored. For the forms build backends write, that is how
# pip's repos-manifest==<pin> matches them, so a copy pip counts as the
# pin's version but whose version is not the pin's text (0.2.0+local,
# 0.2.0.0) answers force, as pip would keep it. It is not pip's match for
# every form: a non-zero epoch answers force where a plain install would
# do, and a v prefix or blanks around the version answer keep though pip
# matches them. The pin is X.Y.Z, the tool's own form
# (test_repos_manifest_install.sh checks it). A probe that fails (a corrupt
# direct_url.json, a dist-info with no METADATA) answers force: the
# reinstall is what heals it.
# Run as python3 -I, so PYTHONPATH or a file in the directory make runs in
# cannot shadow a module it imports; .get, since a distribution's metadata
# can lack a Name (a missing key warns from Python 3.12 on).
REPOS_MANIFEST_PROBE = import json, os, shlex, sys, urllib.parse as u, importlib.metadata as m; pin = sys.argv[1]; N = lambda v: (lambda r: r[:max([k + 1 for k, x in enumerate(r) if x] or [0])])([int(x) if x.isdecimal() else x for x in v.split(\"+\")[0].split(\"!\")[-1].split(\".\")]); d = [x for x in m.distributions() if ((x.metadata or {}).get(\"Name\") or \"\").lower().replace(\"_\", \"-\") == \"repos-manifest\"]; t = d[0].read_text(\"direct_url.json\") if d else None; j = json.loads(t or \"{}\"); e = (j.get(\"dir_info\") or {}).get(\"editable\"); b = os.path.dirname(sys.executable); c = os.path.join(b, \"repos-manifest\"); L = open(c, \"rb\").read(4096).decode(\"utf-8\", \"replace\").splitlines() + [\"\", \"\"] if os.path.isfile(c) else [\"\", \"\"]; i = shlex.split(L[1])[1:2] if L[0].strip() == \"\#!/bin/sh\" else L[0][2:].split()[:1] if L[0].startswith(\"\#!\") else []; ok = bool(i) and os.path.realpath(os.path.dirname(i[0])) == os.path.realpath(b) and os.access(i[0], os.X_OK) and os.access(c, os.X_OK); print(\"stale\" if e and not os.path.isdir(u.unquote(u.urlparse(j.get(\"url\", \"\")).path)) else \"keep\" if not d or N(d[0].version) != N(pin) or (t is None and ok and d[0].version == pin) else \"force\")
REPOS_MANIFEST_DROP_OLD_NAME = $(VENV_BIN)/python3 -m pip uninstall -qq -y ros-manifest && rm -f $(VENV_BIN)/ros-manifest $(STAMP)/ros-manifest.done
# REPOS_MANIFEST_SRC: checked, then the checkout installed editable before
# anything is removed, as on the pinned path: that install can fail too
# (build isolation fetches the build backend from PyPI, or the checkout is
# broken), and pip replaces any installed repos-manifest for an editable
# candidate, so no uninstall comes first; the old name goes after. No stamp.
REPOS_MANIFEST_SRC_INSTALL = $(REPOS_MANIFEST_SRC_CHECK) && rm -f $@ && $(VENV_BIN)/python3 -m pip install --quiet -e "$$src" && $(REPOS_MANIFEST_DROP_OLD_NAME)
# The pin: install first, then remove what must go (see above). A worktree
# branched before #724 still runs the git-tag recipe against the shared venv
# and stamp, installing the same release from the tag v<pin>, so make setup
# keeps that copy; make install-repos-manifest from the main checkout moves
# it to the PyPI one.
REPOS_MANIFEST_PIN_INSTALL = rm -f $@ && pin="$$(cat $(REPOS_MANIFEST_PIN))" && { act="$$($(VENV_BIN)/python3 -I -c "$(REPOS_MANIFEST_PROBE)" "$$pin")" || { echo "repos-manifest: the installed copy could not be read (above); reinstalling it" >&2; act=force; }; } && { [ "$$act" != stale ] || $(VENV_BIN)/python3 -m pip uninstall -qq -y repos-manifest; } && $(VENV_BIN)/python3 -m pip install --quiet $$([ "$$act" != force ] || echo --force-reinstall) "repos-manifest==$$pin" && $(REPOS_MANIFEST_DROP_OLD_NAME) && touch $@
$(STAMP)/repos-manifest.done: export REPOS_MANIFEST_SRC_PATH := $(REPOS_MANIFEST_SRC_PATH)
$(STAMP)/repos-manifest.done: $(REPOS_MANIFEST_PIN) $(STAMP)/setup-dev.done $(if $(or $(REPOS_MANIFEST_SRC_SET),$(filter install-repos-manifest,$(MAKECMDGOALS))),FORCE)
	@echo "--- Installing the repos-manifest resolver ---"
	@$(LOCKED) '$(if $(REPOS_MANIFEST_SRC_SET),$(REPOS_MANIFEST_SRC_INSTALL),$(REPOS_MANIFEST_PIN_INSTALL))'

# A .PHONY line of its own: generate_make_skills.sh reads only the first,
# and FORCE is no command to offer.
.PHONY: FORCE
FORCE:

# git-bug: configure identity + GitHub bridge
$(STAMP)/git-bug.done: $(STAMP)/setup-dev.done
	@mkdir -p $(STAMP)
	@$(MAIN_ROOT)/.agent/scripts/git_bug_setup.sh
	@touch $@
