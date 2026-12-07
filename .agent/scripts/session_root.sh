#!/usr/bin/env bash
# .agent/scripts/session_root.sh
# Summary: Print the root of a session started in a directory, and whether an issue of a --type belongs to it
#
# The root of a session started in <dir>, and whether an issue belongs to
# it (ADR-0018 decision 6; docs/design.md, "Sessions and roots").
#
# The rule (owner, 2026-10-13): an agent works on stuff in the directory
# where it was launched. A session's root is the directory it was launched
# in -- the workspace checkout or a registered project root -- and it only
# changes things under that root. Work that belongs to another root becomes
# an issue (or an inbox line) there, not a fix from here. Reading across
# roots stays allowed. A multi-repo project's root is its registered
# hosting directory, never a package repository nested in it.
#
#   session_root.sh [--dir <dir>]
#       Prints the root of a session in <dir> (default: the current
#       directory) and exits 0:
#           root=<absolute pwd -P path>
#           type=workspace|project
#           project=<registered name>      (empty for the workspace)
#           subdir=<x>                     (only for a session accepted in
#                                           <root>/<x>/ of a root in no git
#                                           repository; see below)
#
#   session_root.sh [--dir <dir>] --type workspace|project [--project <name>]
#       Also resolves the root an issue of that --type/--project belongs to,
#       the way worktree_create.sh resolves it, and exits 1 -- naming the
#       directory to start a session in -- when it is not <dir>'s root.
#       On success it prints the same three lines.
#
# <dir>'s root: the registered root that contains it (longest match, so an
# instance beats its parent; registered roots before the workspace, so a
# root inside the workspace tree is its own root), or one whose
# worktrees= directory contains it, else the workspace checkout when <dir>
# is inside it or in its repository. Anywhere else: exit 1. Under a root,
# some directories are refused (exit 1), each for its own reason:
#   - a git repository nested in a root (a package repository under src/,
#     or one of a package worktree's repositories): a multi-repo project's
#     root is its registered hosting directory, never a package repository
#     nested in it (docs/design.md, "Sessions and roots");
#   - under a root in no git repository, the root's registered worktrees
#     directory and everything in it, a git repository there included
#     (checked first, so this is the reason given): a session is started
#     at the root, and a worktree is entered from there;
#   - under a root in no git repository, a dot-directory of the root
#     (<root>/.<name>/ and below, such as the manifest tool's
#     .repos-manifest/): the root's own records or tooling, not a
#     directory to work in;
#   - a subdirectory of a root in no git repository when the root, or any
#     directory between the root and it (not the directory itself), holds
#     a .claude (any, even empty) or a .mcp.json (a file or a link): a
#     session started outside git reads the settings of its own directory
#     only, so what a directory above it holds (hooks, permission rules,
#     MCP servers) would never reach it. The message names each path found
#     and what to do.
# A plain subdirectory <root>/<x>/ (or below) of a root in no git
# repository with none of these is accepted (ADR-0023, owner 2026-11-30),
# and the output gains subdir=<x>, the first path component under the
# root, taken only after those rules accepted it. Such a session has its
# own memory, history and approvals (Claude Code keys them by the start
# directory). subdir= names a directory, never a distro: the script names
# no project type, and what the directory a session runs from means to a
# type is the adapter's to say (`adapter session_distro`, the only answer
# that names a distro).
# None of this is about the workspace plugin, which is enabled once, at
# user scope, and reaches every directory (skill_prefix.sh answers
# agent-workspace: there).
#
# Run by the skills /run-issue, /start-task, /onboard-project,
# /audit-project, /research and /design-discussion, and by the scripts
# sitrep_root.sh, registration_verify.sh and project_integration_audit.sh.

# The issue's root, for --type project: --project <name> (a parent root
# becomes its default or only instance). Without --project, in a project
# session it is the session's own project -- callers then pass that name on
# as --project, so worktree_create.sh agrees -- and in a workspace session
# it follows worktree_create.sh's fallback: the single registered project;
# with none or several it refuses, listing them (issue #265 part 4 retired
# the project/ checkout this used to fall back on).
# A parent root also owns its instances: an issue of an instance passes in
# a session started at the parent root.
#
# Worktrees live under their root, so a session that keeps to this rule
# stays under its root. Callers read this, and skill_prefix.sh, once,
# before the run enters any worktree.
#
# Exits 1 with the reason on stderr; 2 on a usage or registry parse error.
#
# user-tier: inert -- read-only: prints a verdict on stdout (or the reason
# on stderr) and writes nothing; no gh call and no repo-changing git call.
# Outside the workspace and every registered root it exits 1 saying so,
# which is its job, so a registry_require_root guard would only replace
# that message with a less useful one (test_user_tier_guard.sh checks it).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The main checkout, resolved the way dispatch_phase.sh resolves it (#146),
# not $SCRIPT_DIR/../..: a copy of this script in a worktree of the
# workspace (the `|| echo .` fallback in a session launched in one) would
# otherwise read that worktree's registry, which does not exist
# (projects.local is gitignored). Outside any git repository, the
# script's own checkout.
WS_ROOT="$({ git -C "$SCRIPT_DIR" worktree list --porcelain 2>/dev/null | head -n1 | sed 's/^worktree //'; } || true)"
[[ -n "$WS_ROOT" ]] || WS_ROOT="$SCRIPT_DIR/../.."
WS_ROOT="$(cd "$WS_ROOT" && pwd -P)"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"

usage() {
    echo "usage: session_root.sh [--dir <dir>] [--type workspace|project [--project <name>]]" >&2
    exit 2
}

DIR="$PWD"
TYPE=""
PROJECT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dir)     [[ $# -ge 2 && -n "$2" ]] || usage; DIR="$2"; shift 2 ;;
        --type)    [[ $# -ge 2 && -n "$2" ]] || usage; TYPE="$2"; shift 2 ;;
        --project) [[ $# -ge 2 && -n "$2" ]] || usage; PROJECT="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,/^set -uo pipefail/p' "${BASH_SOURCE[0]}" | sed '$d'
            exit 0 ;;
        *) usage ;;
    esac
done
case "$TYPE" in
    ""|workspace|project) ;;
    *) usage ;;
esac
[[ -n "$PROJECT" && "$TYPE" != "project" ]] && usage

phys() { (cd "$1" 2>/dev/null && pwd -P); }

# The pwd -P form of the git common dir <dir> belongs to (shared by a
# repository's main worktree, its linked worktrees and every plain
# directory in it); empty when <dir> is in no git repository.
common_dir() {  # <dir>
    local c
    c="$(cd "$1" 2>/dev/null && git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 0
    [[ -n "$c" ]] || return 0
    phys "$c"
}
# A linked worktree of the workspace is the workspace's, wherever it lives.
WS_REPO="$(common_dir "$WS_ROOT")"

if ! DIR_PHYS="$(phys "$DIR")"; then
    echo "session_root: $DIR is not a directory" >&2
    exit 1
fi

ENTRIES="$(registry_entries_full "$WS_ROOT")" || {
    echo "session_root: cannot parse $(registry_file "$WS_ROOT")" >&2
    exit 2
}

# root_of <abs dir>: prints "<type>US<name>US<root abs>" (US = the unit
# separator, not whitespace, so an empty name survives `read`) for the root
# that owns <dir>, or returns 1.
US=$'\x1f'
root_of() {
    local d="$1" entry rc=0 name _type path rp best=""
    entry="$(registry_resolve_session_dir "$WS_ROOT" "$d")" || rc=$?
    [[ $rc -eq 2 ]] && return 2
    if [[ $rc -eq 0 ]]; then
        IFS=$'\t' read -r name _type path <<< "$entry"
        rp="$(phys "$path")" && best="project${US}${name}${US}${rp}"
    fi
    if [[ -z "$best" ]] && { [[ "$d" == "$WS_ROOT" || "$d" == "$WS_ROOT"/* ]] \
            || [[ -n "$WS_REPO" && "$(common_dir "$d")" == "$WS_REPO" ]]; }; then
        best="workspace${US}${US}${WS_ROOT}"
    fi
    [[ -n "$best" ]] || return 1
    printf '%s\n' "$best"
}

if ! SESSION="$(root_of "$DIR_PHYS")"; then
    echo "session_root: $DIR_PHYS is neither in the workspace checkout ($WS_ROOT) nor under a registered project root ($(registry_file "$WS_ROOT")), so it is no session's root -- start the session in the workspace checkout or a registered project root" >&2
    exit 1
fi
IFS="$US" read -r S_TYPE S_NAME S_ROOT <<< "$SESSION"

# The refusals of the header, each with its own reason. A directory in
# the root's git repository (a plain directory, or a worktree) is the
# root's; so is the root itself when it is in no git repository.
S_REPO="$(common_dir "$S_ROOT")"
D_REPO="$(common_dir "$DIR_PHYS")"
NESTED_WHY="it is a git repository of its own ($(git -C "$DIR_PHYS" rev-parse --show-toplevel 2>/dev/null)), and a multi-repo project's root is its registered hosting directory, never a package repository nested in it"
if [[ -n "$S_REPO" && "$D_REPO" != "$S_REPO" ]]; then
    if [[ -n "$D_REPO" ]]; then
        why="$NESTED_WHY"
    else
        why="it is in no git repository, so a session there reads the settings of its own directory, and the root's .claude/settings.json and .claude/settings.local.json (its hooks and permission rules) never reach it"
    fi
    echo "session_root: $DIR_PHYS lies under the root $S_ROOT, but $why -- start the session at $S_ROOT or a worktree of it" >&2
    exit 1
fi
SUBDIR=""
if [[ -z "$S_REPO" && "$DIR_PHYS" != "$S_ROOT" ]]; then
    # The worktrees directory first, so a directory in it (a package
    # repository there included, or a worktrees= directory inside another
    # repository) is refused for that reason, not as a nested repository.
    WT_DIR=""
    if [[ -n "$S_NAME" ]]; then
        rc=0
        wt="$(registry_worktree_dir "$WS_ROOT" "$S_NAME" 2>/dev/null)" || rc=$?
        [[ $rc -eq 2 ]] && { echo "session_root: cannot parse $(registry_file "$WS_ROOT")" >&2; exit 2; }
        [[ $rc -eq 0 && -n "$wt" ]] && WT_DIR="$(phys "$wt")" || WT_DIR=""
    fi
    if [[ -n "$WT_DIR" ]] && [[ "$DIR_PHYS" == "$WT_DIR" || "$DIR_PHYS" == "$WT_DIR"/* ]]; then
        echo "session_root: $DIR_PHYS is in the worktrees directory ($WT_DIR) of the root $S_ROOT, which is in no git repository; a session is not started there -- start the session at $S_ROOT and enter the worktree from it" >&2
        exit 1
    fi
    if [[ -n "$D_REPO" ]]; then
        echo "session_root: $DIR_PHYS lies under the root $S_ROOT, but $NESTED_WHY -- start the session at $S_ROOT" >&2
        exit 1
    fi
    if [[ "$DIR_PHYS" != "$S_ROOT"/* ]]; then
        # Not under the root and not in its worktrees directory: no rule
        # accepts it (root_of found it some other way).
        echo "session_root: $DIR_PHYS is not under the root $S_ROOT -- start the session at $S_ROOT" >&2
        exit 1
    fi
    rel="${DIR_PHYS#"$S_ROOT"/}"
    first="${rel%%/*}"
    if [[ "$first" == .* ]]; then
        echo "session_root: $DIR_PHYS is in $S_ROOT/$first, a dot-directory of the root $S_ROOT (the root's own records or tooling, not a directory to work in); a session is not started there -- start the session at $S_ROOT or in a plain directory under it" >&2
        exit 1
    fi
    # The root and every directory between it and <dir> (not <dir> itself,
    # whose settings a session there reads): a .claude or .mcp.json in any
    # of them would never reach the session.
    found=()
    d="$S_ROOT"
    rest="$rel"
    while :; do
        [[ -e "$d/.claude" || -L "$d/.claude" ]] && found+=("$d/.claude/")
        [[ -e "$d/.mcp.json" || -L "$d/.mcp.json" ]] && found+=("$d/.mcp.json")
        [[ "$rest" == */* ]] || break
        d="$d/${rest%%/*}"
        rest="${rest#*/}"
    done
    if [[ ${#found[@]} -gt 0 ]]; then
        what="${found[0]}"
        for ((i = 1; i < ${#found[@]}; i++)); do
            if (( i == ${#found[@]} - 1 )); then what="$what and ${found[i]}"; else what="$what, ${found[i]}"; fi
        done
        echo "session_root: $DIR_PHYS lies under the root $S_ROOT, which is in no git repository, and from the root down to it there is $what: a session started outside git reads the settings of its own directory only, so what a directory above it holds (hooks, permission rules, MCP servers) would never reach a session started in $DIR_PHYS -- move or remove $what, or put a rule you want in every session in ~/.claude/settings.json, or start the session at $S_ROOT" >&2
        exit 1
    fi
    SUBDIR="$first"
fi

report() {
    echo "root=$S_ROOT"
    echo "type=$S_TYPE"
    echo "project=$S_NAME"
    [[ -z "$SUBDIR" ]] || echo "subdir=$SUBDIR"
}

if [[ -z "$TYPE" ]]; then
    report
    exit 0
fi

# --- the issue's root ------------------------------------------------------
[[ "$TYPE" == "project" && -z "$PROJECT" && "$S_TYPE" == "project" ]] && PROJECT="$S_NAME"
if [[ "$TYPE" == "workspace" ]]; then
    ISSUE_DIR="$WS_ROOT"
    ISSUE_WHAT="a workspace issue"
elif [[ -n "$PROJECT" ]]; then
    rc=0
    entry="$(registry_lookup "$WS_ROOT" "$PROJECT")" || rc=$?
    if [[ $rc -ne 0 ]]; then
        [[ $rc -eq 2 ]] && exit 2
        echo "session_root: project '$PROJECT' is not registered in $(registry_file "$WS_ROOT")" >&2
        exit 1
    fi
    name="$(registry_resolve_project_arg "$WS_ROOT" "$PROJECT")" || exit 1
    entry="$(registry_lookup "$WS_ROOT" "$name")" || exit 1
    ISSUE_DIR="$(cut -f2 <<< "$entry")"
    ISSUE_WHAT="an issue of project '$name'"
else
    # The single registered project, as worktree_create.sh picks it (issue
    # #265 part 4 retired the project/ step); none or several refuse.
    singles="$(awk -F'\t' -v p="$REGISTRY_PARENT_TYPE" 'NF && $2 != p' <<< "$ENTRIES")"
    count=0
    [[ -n "$singles" ]] && count="$(wc -l <<< "$singles")"
    if [[ "$count" -ne 1 ]]; then
        echo "session_root: --type project names no project: $(registry_no_project_message "$WS_ROOT" "$(phys "$DIR" || echo "$DIR")")" >&2
        exit 1
    fi
    ISSUE_DIR="$(cut -f3 <<< "$singles")"
    ISSUE_WHAT="an issue of project '$(cut -f1 <<< "$singles")'"
fi

if ! ISSUE_PHYS="$(phys "$ISSUE_DIR")" || ! ISSUE="$(root_of "$ISSUE_PHYS")"; then
    echo "session_root: the checkout for $ISSUE_WHAT ($ISSUE_DIR) is not on disk" >&2
    exit 1
fi
IFS="$US" read -r I_TYPE I_NAME I_ROOT <<< "$ISSUE"

if [[ "$I_ROOT" == "$S_ROOT" ]]; then
    report
    exit 0
fi
# A parent root owns its instances.
if [[ "$S_TYPE" == "project" && "$I_TYPE" == "project" ]] \
        && [[ "$(registry_field "$WS_ROOT" "$I_NAME" parent 2>/dev/null)" == "$S_NAME" ]]; then
    report
    exit 0
fi

echo "session_root: $ISSUE_WHAT belongs to the root $I_ROOT, but this session's root is $S_ROOT. A session works only under the root it was launched in: start a session in $I_ROOT for this issue, or open an issue (or an inbox line) there instead of fixing it from here." >&2
exit 1
