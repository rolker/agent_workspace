#!/usr/bin/env bash
# .agent/scripts/private_folder.sh
# Summary: The private research folder of a session's root: its path, its private list, and the read-only scan for private sources (issue 729)
#
# Each root (the workspace and every registered project) has a private
# folder for research and inspiration material that must not reach a
# repository (docs/design.md, "Research and inspiration";
# .agent/knowledge/private_research.md). This script is the one place its
# path and its list are worked out.
#
# Usage:
#   private_folder.sh path       [--dir <d>]
#       Print the private folder of the session root of <d> (default: the
#       current directory), creating it (umask 077) when missing.
#   private_folder.sh is-private [--dir <d>] <name>
#       Exit 0 when <name> is on the root's private list (as a source or a
#       topic, letter case ignored), 3 when the list records it as public
#       (a `public` entry: the owner answered public, so it is not asked
#       about again), 1 when the list has no entry for it. Private wins
#       over public. Prints nothing and creates nothing.
#   private_folder.sh is-private [--dir <d>] --within <text>
#       As above, and exit 0 also when a source or topic of the list is
#       contained anywhere in <text>: the check of a search term
#       (inspiration_sources.sh searchable). Both are compared after
#       Unicode NFKC and case folding (the same in any locale) with every
#       character that is no letter or digit removed, so any separator
#       between a topic's words, or none, still matches; an entry that
#       folds to nothing is skipped. Exit 2 when python3 cannot run.
#   private_folder.sh add        [--dir <d>] source|topic|public <name>
#       Put `source <name>`, `topic <name>` or `public <name>` on the root's
#       list, once (a second add of the same entry changes nothing; a
#       list whose last line has no newline gets one first).
#       `public` records the owner's public answer; it is refused for a
#       name the list holds as private. Creates the folder and the list
#       (umask 077). Prints nothing. Refuses a list that is a symbolic link
#       (it could point into a checkout). One add runs at a time (a flock
#       on <folder>/.private_list.lock, waiting PRIVATE_LIST_LOCK_WAIT
#       seconds, default 10; unlocked where flock is missing).
#   private_folder.sh scan
#       Read text on stdin and exit 1 when a line names a `source` entry of
#       any root's list on this machine (the workspace's and every
#       registered root's; letter case ignored, and a match is one no letter
#       or digit touches), printing `line <n>` for each such line and
#       never the entry. Read-only: creates nothing, needs no session root,
#       and passes (exit 0) when there is no list (CI, a fresh machine).
#       Topics and public entries are not matched (the rule for topics
#       is prose). A registry
#       with errors fails the scan (exit 2, the registry's errors on
#       stderr): the lists of its broken lines cannot be found. A root whose setting cannot be read,
#       a list that exists but cannot be read, or a list whose folder (or
#       a parent of it) cannot be searched, fails the scan (exit 2),
#       as does an error of grep or of building its patterns. The names
#       reach grep in a temporary file (mode 600, removed on exit), never
#       on its command line.
# No subcommand prints the list.
#
# Where the folder is: the `private_folder` setting of the root, else
# ~/.local/share/agent_workspace/private/<root name>/, where the root name
# is `workspace` for the workspace and the registered name for a project.
# The workspace's setting is in .agent/settings.local (_settings.sh; a
# linked worktree reads the main checkout's), a project's in
# .agent/projects.d/<name> (project_setting.sh set <name>
# private_folder=<path>), a parent root's in the private_folder= field of
# its line in .agent/projects.local (a parent has no projects.d file). The
# value is an absolute path or starts with ~/; a relative value is refused
# from every place. A project or parent root named `workspace` must set
# the key (its default would be the workspace's folder). `path` and `add`
# refuse a folder that is another root's folder too (by its path, or by
# pwd -P when both exist): two roots would share one list.
#
# The folder must not lie in the workspace's repository or a registered
# project's: `path` and `add` refuse a folder that resolves (pwd -P on its
# nearest existing ancestor) under the workspace's top level or a
# registered root's folder, or whose nearest existing ancestor is in the
# same repository as the workspace or a registered root (git's common dir
# compared, so a worktree of either, wherever it lives, is refused too; a
# root registered as a subfolder of a repository is compared with that
# repository), or that lies in a worktree of their repositories (a
# separate repository nested in one included). A symbolic link inside the
# folder whose target lies in such a place is refused by the same rules
# (the target resolved fully, a link to a folder that holds a checkout of
# one refused, and a link to an outside folder followed, so
# a chain of links into a checkout is refused too; a folder reached
# through a link that cannot be listed is skipped with a warning, while
# every folder in the private folder itself must be listable). A folder that
# holds the workspace, a registered root's folder or a worktree of their
# repositories is refused as well (a write in it could land in that
# checkout); a clone under clones/ that is no registered root is not one.
# A folder that is a git
# repository of its own, a private one for example, or that is inside an
# unrelated repository, is accepted. A separate repository nested inside
# the workspace's work tree is refused by the path rule (`git add -A` there
# would record it as a gitlink, naming the folder).
#
# The list, <folder>/private_list: one `source <name>`, `topic <text>` or
# `public <text>` per line; blank lines and lines starting with `#` are
# ignored. Any other
# line is ignored with a warning on stderr that names the list and the line
# number, never the line.
#
# Exit codes:
#   0  done (path printed; is-private: listed; scan: no private source)
#   1  is-private: no entry; scan: a line names a private source
#   2  usage error, no session root, an unusable setting, a refused
#      folder, or a private list that exists but cannot be read or whose
#      folder (or a parent) cannot be searched (the reason on stderr;
#      is-private and scan never pass on one)
#   3  is-private: recorded as public
#
# user-tier: path and add call registry_require_root before they create
# anything; is-private and scan only read.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# The main checkout, as session_root.sh finds it: a worktree has no
# registry or settings of its own (both are gitignored).
WS_ROOT="$({ git -C "$SCRIPT_DIR" worktree list --porcelain 2>/dev/null | head -n1 | sed 's/^worktree //'; } || true)"
[[ -n "$WS_ROOT" ]] || WS_ROOT="$SCRIPT_DIR/../.."
WS_ROOT="$(cd "$WS_ROOT" && pwd -P)"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"
# shellcheck source=_settings.sh
source "$SCRIPT_DIR/_settings.sh"

LIST_NAME="private_list"
KEY="private_folder"

usage() {
    sed -n '/^# Usage:/,/^# No subcommand/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
    exit 2
}
die() { echo "private_folder: $1" >&2; exit 2; }

# is-private --within, in python3 -I: stdin is the text, a NUL, then the
# list as read_list prints it (`<kind><TAB><name>` lines). Exit 0 when a
# source or topic, folded, is in the folded text; 1 when none is. Folding
# is NFKC, case folding (locale-independent) and NFKC again, then removing
# every character that is no letter or digit; the bytes are read as UTF-8
# whatever the locale (an invalid byte folds to nothing).
WITHIN_PY='
import sys, unicodedata
def fold(s):
    s = unicodedata.normalize("NFKC", unicodedata.normalize("NFKC", s).casefold())
    return "".join(c for c in s if c.isalnum())
data = sys.stdin.buffer.read().decode("utf-8", "surrogateescape")
text, _, entries = data.partition("\0")
text = fold(text)
for line in entries.split("\n"):
    kind, _, name = line.partition("\t")
    if kind not in ("source", "topic"):
        continue
    name = fold(name)
    if name and name in text:
        sys.exit(0)
sys.exit(1)
'

phys() { (cd "$1" 2>/dev/null && pwd -P); }

# The pwd -P form of the git common dir <dir> is in; empty outside git.
common_of() {
    local c
    c="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 0
    [[ -n "$c" ]] || return 0
    phys "$c"
}

# folder_of <workspace|project|parent> <name>: print the root's folder (an
# absolute, normalized path), or print the reason on stderr and return 1.
folder_of() {
    local kind="$1" name="$2" value="" src cand rc=0
    case "$kind" in
        workspace)
            # The first settings file that exists is the one in use; one
            # that exists but cannot be read is an error, never "no
            # setting" (settings_get returns 1 for both).
            src=""
            while IFS= read -r cand; do
                [[ -e "$cand" || -L "$cand" ]] || continue
                src="$cand"
                break
            done < <(settings_candidates "$WS_ROOT")
            if [[ -n "$src" ]] && ! { [[ -f "$src" ]] && : < "$src"; } 2>/dev/null; then
                echo "private_folder: cannot read the setting of the workspace: $src cannot be read" >&2
                return 1
            fi
            [[ -n "$src" ]] || src="$WS_ROOT/.agent/settings.local"
            value="$(settings_get "$WS_ROOT" "$KEY")" || value=""
            ;;
        project)
            src="$(project_file_path "$WS_ROOT" "$name")"
            value="$(project_file_get "$WS_ROOT" "$name" "$KEY" 2>/dev/null)" || rc=$?
            if [[ "$rc" -eq 2 ]]; then
                echo "private_folder: cannot read the setting of '$name': $src is invalid (run: project_setting.sh check $name)" >&2
                return 1
            fi
            [[ "$rc" -eq 0 ]] || value=""
            # project_file_get returns the text as written.
            # shellcheck disable=SC2088  # a literal "~/" prefix is what we look for
            [[ "$value" == "~/"* ]] && value="$HOME/${value#\~/}"
            ;;
        parent)
            # A parent root has no .agent/projects.d file; its per-machine
            # setting is the private_folder= field of its registry line.
            # Read from the valid lines even when other lines have errors
            # (scan warns about those); a line with a bad value is not
            # valid, so it is not a root here at all.
            src="the registry line of '$name' in $(registry_file "$WS_ROOT")"
            value="$(_registry_field_of "$(registry_entries_full "$WS_ROOT" 2>/dev/null \
                | awk -F'\t' -v n="$name" '$1 == n { print $4; exit }')" "$KEY")" || value=""
            # shellcheck disable=SC2088  # a literal "~/" prefix is what we look for
            [[ "$value" == "~/"* ]] && value="$HOME/${value#\~/}"
            ;;
    esac
    if [[ -n "$value" ]]; then
        if [[ "$value" != /* ]]; then
            echo "private_folder: the $KEY setting in $src must be an absolute path or start with ~/, got '$value'" >&2
            return 1
        fi
        _registry_normpath "$value"
        return 0
    fi
    if [[ "$kind" != workspace && "$name" == workspace ]]; then
        if [[ "$kind" == parent ]]; then
            echo "private_folder: the parent root named 'workspace' would share the workspace's default folder; set its own: add $KEY=<path> to its line in $(registry_file "$WS_ROOT")" >&2
        else
            echo "private_folder: the project named 'workspace' would share the workspace's default folder; set its own: project_setting.sh set workspace $KEY=<path>" >&2
        fi
        return 1
    fi
    _registry_normpath "$HOME/.local/share/agent_workspace/private/$name"
}

# Every root on this machine, one per line: "<kind>\t<name>\t<abs path>".
# Returns 1 when the registry has errors (after printing the roots it could
# read: the workspace and every valid line).
all_roots() {
    local entries name type path rc=0
    printf 'workspace\tworkspace\t%s\n' "$WS_ROOT"
    entries="$(registry_entries "$WS_ROOT" 2>/dev/null)" || rc=1
    [[ -n "$entries" ]] || return "$rc"
    while IFS=$'\t' read -r name type path; do
        [[ -n "$name" ]] || continue
        if [[ "$type" == "$REGISTRY_PARENT_TYPE" ]]; then
            printf 'parent\t%s\t%s\n' "$name" "$path"
        else
            printf 'project\t%s\t%s\n' "$name" "$path"
        fi
    done <<< "$entries"
    return "$rc"
}

# The session root of <dir>: sets S_KIND and S_NAME, or dies.
session_of() {
    local out type project
    out="$(bash "$SCRIPT_DIR/session_root.sh" --dir "$1")" || die "no session root for $1 (above)"
    type="$(sed -n 's/^type=//p' <<< "$out")"
    project="$(sed -n 's/^project=//p' <<< "$out")"
    if [[ "$type" == workspace ]]; then
        S_KIND=workspace; S_NAME=workspace
    else
        S_NAME="$project"
        S_KIND=project
        [[ "$(registry_lookup "$WS_ROOT" "$project" 2>/dev/null | cut -f1)" == "$REGISTRY_PARENT_TYPE" ]] && S_KIND=parent
    fi
}

# <path> equals <base> or lies beneath it; both already normalized (pwd -P,
# readlink -m or _registry_normpath output), so no '..' is left to escape.
under() { [[ "$1" == "$2" || "$1" == "${2%/}/"* ]]; }

# The roots and every work tree of their repositories, read once per run
# (load_trees), so a check of many link targets reads the registry and runs
# git on each root once, not once per target.
#
# ROOT_LABEL, ROOT_RP, ROOT_COMMON: per root, the label used in refusals,
# its folder (pwd -P, or normalized when missing) and the pwd -P form of
# its git common dir (empty outside git or when missing).
#
# TREES, one per line: "<label>\t<pwd -P path>": each root's own folder
# (labelled as the root), then each worktree of its repository that lies
# elsewhere (git worktree list; one that is missing is left out).
#
# ANC_CACHE, COMMON_CACHE: per folder check_location looked up, its pwd -P
# form and its common dir, so links into one folder run git there once.
TREES=""
TREES_LOADED=""
ROOT_LABEL=()
ROOT_RP=()
ROOT_COMMON=()
declare -A ANC_CACHE=()
declare -A COMMON_CACHE=()
load_trees() {
    local roots kind name path rp label wt
    [[ -z "$TREES_LOADED" ]] || return 0
    roots="$(all_roots)" || die "cannot parse $(registry_file "$WS_ROOT")"
    while IFS=$'\t' read -r kind name path; do
        [[ -n "$kind" ]] || continue
        rp="$(phys "$path")" || rp="$(_registry_normpath "$path")"
        label="the workspace ($rp)"
        [[ "$kind" == workspace ]] || label="the registered root '$name' ($rp)"
        ROOT_LABEL+=("$label")
        ROOT_RP+=("$rp")
        if [[ -d "$rp" ]]; then
            ROOT_COMMON+=("$(common_of "$rp")")
        else
            ROOT_COMMON+=("")
        fi
        TREES+="$label"$'\t'"$rp"$'\n'
        [[ -d "$rp" ]] || continue
        while IFS= read -r wt; do
            wt="$(phys "$wt")" || continue
            [[ "$wt" == "$rp" ]] || TREES+="a work tree of the repository of $label"$'\t'"$wt"$'\n'
        done < <(git -C "$rp" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')
    done <<< "$roots"
    TREES_LOADED=1
}

# Refuse a folder in the workspace's or a registered root's repository.
# check_location <path> [<subject> <remedy>]: <subject> names what is
# refused (default: the private folder <path, resolved>), <remedy> what to
# do instead. The roots come from load_trees's cache.
check_location() {
    local folder="$1" anc pa rest="" resolved acommon subject remedy label tree top note i
    # The nearest existing ancestor (<folder> is absolute: a setting or a
    # readlink -m target).
    anc="$folder"
    while [[ ! -d "$anc" ]]; do
        anc="${anc%/}"
        rest="/${anc##*/}$rest"
        anc="${anc%/*}"
        [[ -n "$anc" ]] || anc=/
    done
    # A folder that cannot be searched has no pwd -P; readlink -m resolves
    # it from its parents. Both forms and the common dir are kept per
    # ancestor, so many links into one folder look it up once.
    if [[ -z "${ANC_CACHE[$anc]+set}" ]]; then
        pa="$(phys "$anc" || readlink -m -- "$anc")" || die "cannot resolve $folder"
        ANC_CACHE[$anc]="$pa"
        COMMON_CACHE[$anc]="$(common_of "$pa")"
    fi
    pa="${ANC_CACHE[$anc]}"
    acommon="${COMMON_CACHE[$anc]}"
    resolved="${pa%/}$rest"
    # A '.', '..' or empty part left in the missing part is resolved too.
    if [[ "$rest" == */.* || "$rest" == *//* ]]; then
        resolved="$(_registry_normpath "$resolved")"
    fi
    [[ -n "$resolved" ]] || resolved=/
    subject="${2:-the private folder $resolved}"
    remedy="${3:-set $KEY to a folder outside every repository of the workspace and its projects}"
    load_trees
    for i in "${!ROOT_RP[@]}"; do
        label="${ROOT_LABEL[$i]}"
        if under "$resolved" "${ROOT_RP[$i]}"; then
            die "refusing $subject: it lies inside $label, where a 'git add' could pick it up; $remedy"
        fi
        # A root registered as a subfolder of a repository is compared
        # too: its files are committed in that repository, from any of
        # its worktrees. A root that is no repository of its own but lies
        # in one (a repository at the home folder, say) takes that whole
        # repository with it, so the refusal says so.
        if [[ -n "$acommon" && "${ROOT_COMMON[$i]}" == "$acommon" ]]; then
            note=""
            top="$(git -C "${ROOT_RP[$i]}" rev-parse --show-toplevel 2>/dev/null)" && top="$(phys "$top")" || top=""
            if [[ -n "$top" && "$top" != "${ROOT_RP[$i]}" ]]; then
                note=" ($label is not a repository of its own: it lies in the repository at $top, so every folder in that repository is refused, all of the home folder when that repository is at the home folder; choose a folder outside $top)"
            fi
            die "refusing $subject: it is in the repository of $label (a worktree of it, for example); $remedy$note"
        fi
    done
    # A separate repository nested in a worktree of a root's repository
    # that lies outside the root has a common dir of its own, so the test
    # above misses it; a 'git add -A' in that worktree would record it.
    while IFS=$'\t' read -r label tree; do
        [[ -n "$tree" ]] || continue
        if under "$resolved" "$tree"; then
            die "refusing $subject: it lies inside $label at $tree, where a 'git add' could pick it up; $remedy"
        fi
    done <<< "$TREES"
}

# Refuse a private folder that holds a checkout: the folder of the
# workspace or a registered root, or a worktree of one of their
# repositories. Notes written in it, or through a link in it, could land in
# that checkout, where a 'git add' picks them up; it is the rule a link
# target that holds a checkout meets in check_links, and it keeps that
# walk's pass over links into the private folder safe. A repository that
# is no registered root (a private source's clone under clones/, say) is
# accepted. Run once per run, from load_trees's cache, after the folder
# exists.
check_holds() {
    local folder="$1" pfolder label tree
    load_trees
    pfolder="$(phys "$folder")" || die "cannot resolve $folder to check what it holds"
    while IFS=$'\t' read -r label tree; do
        [[ -n "$tree" ]] || continue
        if under "$tree" "$pfolder"; then
            die "refusing the private folder $folder: it holds $label at $tree, where notes written in it could land and a 'git add' pick them up; set $KEY to a folder that holds no checkout of the workspace or its projects"
        fi
    done <<< "$TREES"
}

# Refuse a symbolic link inside <folder> that points into the workspace's
# or a registered root's repository: material written through it (a digest,
# a clone) would land in a checkout, past check_location, which checks the
# folder only. A link's target is resolved fully (readlink -m: a link to a
# link is followed to its end). A link to a folder that holds the folder
# of a root, or a worktree of a root's repository, is refused (a link to
# ~/src holding a project, say). A link to a folder outside every checkout
# is followed, and the links in that folder are checked the same way, so a
# chain of links through outside folders into a checkout is refused too;
# each folder is read once (by its pwd -P path), so a loop of links ends.
# The walk reads every folder below a linked one, so a large linked tree
# makes each call slower. A folder reached through a link that cannot be
# listed, or a subfolder of one (a root-owned lost+found on a data drive,
# say), is skipped with a warning: a checkout in a folder the user cannot
# read is not one the user can commit from. The private folder itself, and
# every folder in it, must be listable. The folder itself may be a
# symbolic link (-H follows it, and only it). A link whose target lies in
# the private folder itself is passed over: the private folder passed
# check_location and check_holds already (it lies in no checkout and holds
# none), and the first find lists every link in it.
# The roots and their repositories are read once (load_trees), so each
# link costs a readlink and a few string compares, plus one git call per
# folder outside the private folder that links lead into.
check_links() {
    local folder="$1" dir pdir pfolder link target rel work rc label tree i=0
    local -a queue=("$folder")
    local -A visited=()
    load_trees
    pfolder="$(phys "$folder")" || die "cannot resolve $folder to check its symbolic links"
    work="$(umask 077 && mktemp -d)" || die "cannot create a temporary folder"
    # A refusal exits from check_location (die); the trap removes the
    # temporary folder then. It is cleared on return.
    # shellcheck disable=SC2064  # $work is expanded now, on purpose
    trap "rm -rf '$work'" EXIT
    while [[ "$i" -lt "${#queue[@]}" ]]; do
        dir="${queue[$i]}"
        i=$((i + 1))
        pdir="$(phys "$dir" || readlink -m -- "$dir")" || { rm -rf "$work"; die "cannot resolve $dir to check its symbolic links"; }
        [[ -z "${visited[$pdir]:-}" ]] || continue
        visited[$pdir]=1
        # find's status is checked: a folder it cannot list is not taken
        # for one with no links. find goes on past a subfolder it cannot
        # list, so the links it did print are still checked.
        rc=0
        find -H "$dir" -mindepth 1 -type l -print0 > "$work/links" 2> "$work/errors" || rc=$?
        if [[ "$rc" -ne 0 ]]; then
            if [[ "$dir" == "$folder" ]]; then
                sed 's/^/  /' "$work/errors" >&2
                rm -rf "$work"
                die "cannot list $folder, or a folder in it, to check its symbolic links (find's errors are above)"
            fi
            echo "private_folder: warning: skipped what could not be listed in $dir (reached through a symbolic link in the private folder $folder):" >&2
            sed 's/^/  /' "$work/errors" >&2
        fi
        while IFS= read -r -d '' link; do
            target="$(readlink -m -- "$link")" || { rm -rf "$work"; die "cannot resolve the link $link"; }
            under "$target" "$pfolder" && continue
            if [[ "$link" == "$folder"/* ]]; then
                rel="${link#"$folder"/}"
            else
                rel="$link (reached through a linked folder)"
            fi
            check_location "$target" "the private folder $folder: its symbolic link $rel points to $target" \
                "remove the link, or point it outside every repository of the workspace and its projects"
            [[ -d "$target" ]] || continue
            # A folder that holds a checkout is refused outright, never
            # walked into: a write through the link could land in it.
            while IFS=$'\t' read -r label tree; do
                [[ -n "$tree" ]] || continue
                if under "$tree" "$target"; then
                    rm -rf "$work"
                    die "refusing the private folder $folder: its symbolic link $rel points to $target, which holds $label at $tree; remove the link, or point it at a folder that holds no checkout of the workspace or its projects"
                fi
            done <<< "$TREES"
            queue+=("$target")
        done < "$work/links"
    done
    rm -rf "$work"
    trap - EXIT
}

# Refuse a folder that is another root's private folder too: two roots
# sharing one folder would share one list and its public answers. A root
# whose folder cannot be worked out is passed over (its own runs report it).
check_shared() {
    local folder="$1" roots kind name _path other label
    roots="$(all_roots)" || die "cannot parse $(registry_file "$WS_ROOT")"
    while IFS=$'\t' read -r kind name _path; do
        [[ -n "$kind" ]] || continue
        [[ "$kind" == "$S_KIND" && "$name" == "$S_NAME" ]] && continue
        other="$(folder_of "$kind" "$name" 2>/dev/null)" || continue
        if [[ "$other" == "$folder" ]] \
            || { [[ -d "$other" && -d "$folder" ]] && [[ "$(phys "$other")" == "$(phys "$folder")" ]]; }; then
            label="the workspace"
            [[ "$kind" == workspace ]] || label="the registered root '$name'"
            die "refusing the private folder $folder: it is the private folder of $label too, and two roots sharing one folder share one private list and its public answers; give each root a $KEY of its own"
        fi
    done <<< "$roots"
}

# Print the entries of <list> as "<kind>\t<name>", warning on bad lines.
# No list is no entries; a list that exists but cannot be read returns 2
# (the reason on stderr), so no caller takes it for an empty one. A test
# for the list fails alike when it is missing and when its folder or a
# parent cannot be searched, so each folder on the way is checked from the
# top: "no list" only where a folder that can be searched lacks the next
# name.
read_list() {
    local file="$1" n=0 line kind rest dir part
    local -a parts=()
    dir="${file%/*}"
    IFS=/ read -r -a parts <<< "${dir#/}"
    dir=""
    for part in "${parts[@]}"; do
        [[ -n "$part" ]] || continue
        dir="$dir/$part"
        if [[ -d "$dir" ]]; then
            if [[ ! -x "$dir" ]]; then
                echo "private_folder: cannot read the private list $file: the folder $dir cannot be searched" >&2
                return 2
            fi
        else
            # Missing, or not a folder: there is no list below it.
            return 0
        fi
    done
    [[ -e "$file" || -L "$file" ]] || return 0
    if [[ ! -f "$file" || ! -r "$file" ]]; then
        echo "private_folder: cannot read the private list $file" >&2
        return 2
    fi
    while IFS= read -r line || [[ -n "$line" ]]; do
        n=$((n + 1))
        line="${line%$'\r'}"
        line="$(_project_file_trim "$line")"
        [[ -z "$line" || "$line" == \#* ]] && continue
        kind="${line%%[[:blank:]]*}"
        rest="$(_project_file_trim "${line#"$kind"}")"
        if [[ ( "$kind" == source || "$kind" == topic || "$kind" == public ) && -n "$rest" ]]; then
            printf '%s\t%s\n' "$kind" "$rest"
        else
            echo "private_folder: $file line $n is not 'source <name>', 'topic <text>' or 'public <text>' (ignored)" >&2
        fi
    done < "$file"
}

CMD="${1:-}"
[[ -n "$CMD" ]] || usage
shift
DIR="$PWD"
if [[ "$CMD" != scan ]]; then
    while [[ $# -gt 0 && "$1" == --dir ]]; do
        [[ $# -ge 2 && -n "$2" ]] || usage
        DIR="$2"; shift 2
    done
fi

case "$CMD" in
    path)
        [[ $# -eq 0 ]] || usage
        registry_require_root "$WS_ROOT" "$DIR" >/dev/null || exit 2
        session_of "$DIR"
        folder="$(folder_of "$S_KIND" "$S_NAME")" || exit 2
        check_location "$folder"
        check_shared "$folder"
        (umask 077 && mkdir -p "$folder") || die "cannot create $folder"
        check_holds "$folder"
        check_links "$folder"
        printf '%s\n' "$folder"
        ;;
    is-private)
        within=0
        if [[ "${1:-}" == --within ]]; then within=1; shift; fi
        [[ $# -eq 1 && -n "$1" ]] || usage
        session_of "$DIR"
        folder="$(folder_of "$S_KIND" "$S_NAME")" || exit 2
        want="${1,,}"
        entries="$(read_list "$folder/$LIST_NAME")" || exit 2
        # --within: a private entry anywhere in the text makes it private;
        # public still needs the whole. Both sides are compared folded
        # (NFKC, case folded, the same in any locale) and with every
        # character that is no letter or digit removed, so a topic matches
        # whatever separates its words (blanks, a tab, a hyphen, an
        # underscore, a non-breaking space, or nothing) and fails closed. An
        # entry that folds to nothing is skipped. The list reaches python3
        # on stdin, never on its command line or in its environment.
        if [[ $within -eq 1 ]]; then
            # python3 missing or failing: one line naming python3 (never any
            # list content: the interpreter's own stderr is dropped), exit 2.
            if ! command -v python3 > /dev/null 2>&1; then
                echo "private_folder.sh: python3 is not available: cannot check --within" >&2
                exit 2
            fi
            rc=0
            printf '%s\0%s' "$1" "$entries" | python3 -I -c "$WITHIN_PY" 2>/dev/null || rc=$?
            case "$rc" in
                0) exit 0 ;;
                1) ;;
                *) echo "private_folder.sh: python3 failed (exit $rc): cannot check --within" >&2; exit 2 ;;
            esac
        fi
        answer=1
        while IFS=$'\t' read -r kind name; do
            [[ -n "$name" ]] || continue
            [[ "${name,,}" == "$want" ]] || continue
            [[ "$kind" == public ]] || exit 0
            answer=3
        done <<< "$entries"
        exit "$answer"
        ;;
    add)
        [[ $# -eq 2 ]] || usage
        kind="$1"; name="$(_project_file_trim "$2")"
        case "$kind" in source|topic|public) ;; *) usage ;; esac
        [[ -n "$name" ]] || die "add $kind needs a name"
        [[ "$name" != *[[:cntrl:]]* ]] || die "an entry must not contain control characters"
        [[ "$name" != \#* ]] || die "an entry must not start with '#' (it would be read as a comment)"
        if [[ "$kind" == source && "$name" == *[[:space:]]* ]]; then
            die "a source is one word (its registry name), with no blanks"
        fi
        registry_require_root "$WS_ROOT" "$DIR" >/dev/null || exit 2
        session_of "$DIR"
        folder="$(folder_of "$S_KIND" "$S_NAME")" || exit 2
        check_location "$folder"
        check_shared "$folder"
        (umask 077 && mkdir -p "$folder") || die "cannot create $folder"
        check_holds "$folder"
        check_links "$folder"
        # One add runs at a time: the read, the duplicate check and the
        # append hold an exclusive flock on $folder/.private_list.lock (fd
        # 9, released on exit), so two adds of one entry write it once. It
        # waits PRIVATE_LIST_LOCK_WAIT seconds (default 10), then refuses
        # having written nothing. Without flock (macOS by default) the add
        # is unlocked. The lock file is never removed: removing it while
        # another add has it open would let a third lock a new file.
        lock="$folder/.private_list.lock"
        if command -v flock >/dev/null 2>&1; then
            [[ ! -L "$lock" ]] \
                || die "refusing to use $lock: it is a symbolic link (remove it)"
            (umask 077 && : >> "$lock") 2>/dev/null || die "cannot open the lock $lock"
            exec 9>>"$lock" || die "cannot open the lock $lock"
            flock -x -w "${PRIVATE_LIST_LOCK_WAIT:-10}" 9 \
                || die "another add holds the lock $lock; try again"
        fi
        # A link could point the list into a checkout, past check_location.
        [[ ! -L "$folder/$LIST_NAME" ]] \
            || die "refusing to write $folder/$LIST_NAME: it is a symbolic link (make it a plain file in the private folder)"
        entries="$(read_list "$folder/$LIST_NAME" 2>/dev/null)" \
            || die "cannot read $folder/$LIST_NAME"
        while IFS=$'\t' read -r k n; do
            [[ "${n,,}" == "${name,,}" ]] || continue
            [[ "$k" == "$kind" ]] && exit 0
            if [[ "$kind" == public && "$k" != public ]]; then
                die "refusing to record as public a name the list holds as private"
            fi
        done <<< "$entries"
        # A list edited by hand may end without a newline; appending to it
        # as is would join two entries into one line that matches neither.
        nl=""
        if [[ -s "$folder/$LIST_NAME" && -n "$(tail -c 1 "$folder/$LIST_NAME")" ]]; then
            nl=$'\n'
        fi
        (umask 077 && printf '%s%s %s\n' "$nl" "$kind" "$name" >> "$folder/$LIST_NAME") \
            || die "cannot write $folder/$LIST_NAME"
        ;;
    scan)
        [[ $# -eq 0 ]] || usage
        # A registry with errors fails the scan: the private lists of its
        # broken lines cannot be found, so a pass would not mean the text
        # is clean (and a pre-commit hook hides a passing run's warning).
        if ! roots="$(all_roots)"; then
            registry_entries "$WS_ROOT" >/dev/null
            die "$(registry_file "$WS_ROOT") has errors (above), so the private lists of its broken lines cannot be found and the text was not checked; fix those lines"
        fi
        sources=()
        declare -A seen_folder=()
        while IFS=$'\t' read -r kind name _path; do
            [[ -n "$kind" ]] || continue
            if ! folder="$(folder_of "$kind" "$name" 2>/dev/null)"; then
                # A root named 'workspace' with no setting would share the
                # workspace's folder, which is read anyway.
                if [[ "$kind" != workspace && "$name" == workspace ]]; then
                    get_rc=0
                    project_file_get "$WS_ROOT" workspace "$KEY" >/dev/null 2>&1 || get_rc=$?
                    [[ "$kind" == parent || "$get_rc" -eq 1 ]] && continue
                fi
                folder_of "$kind" "$name" >/dev/null
                exit 2
            fi
            [[ -n "${seen_folder[$folder]:-}" ]] && continue
            seen_folder[$folder]=1
            entries="$(read_list "$folder/$LIST_NAME")" || exit 2
            while IFS=$'\t' read -r k n; do
                [[ "$k" == source ]] && sources+=("$n")
            done <<< "$entries"
        done <<< "$roots"
        if [[ ${#sources[@]} -eq 0 ]]; then
            cat > /dev/null
            exit 0
        fi
        # A name matches where no letter or digit touches it on either side
        # ('_', '-', '.' and '/' are boundaries, so a digest file named
        # inspiration_<name>_digest.md is caught; a longer word is not).
        # The patterns reach grep through a file only (mode 600, removed
        # on every exit), never its command line, which any local user
        # can read in the process list. An error is never read as clean:
        # the patterns are built first (pipefail keeps sed's status), and
        # grep's 1 (no match) is told from its 2 (an error).
        pat_file="$(umask 077 && mktemp)" || die "cannot create a temporary file for the patterns"
        trap 'rm -f "$pat_file"' EXIT
        trap 'exit 2' HUP INT TERM
        printf '%s\n' "${sources[@]}" \
            | sed -e 's/[][\.*^$+?(){}|]/\\&/g' -e 's/^/(^|[^[:alnum:]])(/' -e 's/$/)($|[^[:alnum:]])/' \
            > "$pat_file" \
            && [[ -s "$pat_file" ]] \
            || die "cannot build the patterns of the private sources"
        grep_rc=0
        hits="$(LC_ALL=C grep -a -n -i -E -f "$pat_file")" || grep_rc=$?
        case "$grep_rc" in
            0) ;;
            1) exit 0 ;;
            *) die "grep failed (status $grep_rc), so the text was not checked" ;;
        esac
        cut -d: -f1 <<< "$hits" | sed 's/^/line /'
        exit 1
        ;;
    -h|--help) usage ;;
    *) usage ;;
esac
exit 0
