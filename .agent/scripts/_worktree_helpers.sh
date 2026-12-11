#!/bin/bash
# .agent/scripts/_worktree_helpers.sh
# Summary: Shared helpers for the worktree scripts: main-checkout root, worktree lookup, manifests, branch bases
# Sourced: yes
#
# Source this file from other worktree scripts:
#   source "$SCRIPT_DIR/_worktree_helpers.sh"
#
# Sources _project_registry.sh. Holds the skill worktree allowlist
# (is_allowed_skill, skill_worktree_types, skill_worktree_type_ok,
# skill_uses_home_repo, wt_home_lookup_dir), wt_main_root (the main checkout
# git names for a script's location, issue 585), worktree lookup
# (find_worktree, find_worktree_by_issue, find_worktree_by_skill,
# wt_find_skill_worktree; backport worktrees, issue 520:
# find_backport_worktree, wt_backport_base_of, wt_backport_slug), the
# .worktree-repos manifest (wt_write_manifest, wt_read_manifest,
# wt_set_manifest_base, wt_is_package_worktree), branch checks and bounded
# fetches (wt_valid_branch_name, wt_check_named_base, wt_fetch_named_branch,
# wt_add_new_branch).

# Registry helpers (registry_worktree_dir, registry_entries_full,
# REGISTRY_PARENT_TYPE, ...) are used throughout this file, so pull them
# in here rather than requiring every caller to source both files in the
# right order.
_WT_HELPERS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_project_registry.sh
source "$_WT_HELPERS_DIR/_project_registry.sh"
unset _WT_HELPERS_DIR

# --- Skill worktree allowlist (the one list) ---
# Skills allowed to create worktrees without a GitHub issue
# (onboard-project: a project's onboarding branch when it uses no issues).
# worktree_create.sh enforces it when a skill worktree is made, and
# merge_pr.sh takes a skill/<name>-... branch as a skill PR only for a name
# on it (issue 478), so a hand-named skill branch is not merged as one.
ALLOWED_SKILLS=("research" "inspiration-tracker" "onboard-project")
# The worktree types each is for (issue 728): research and
# inspiration-tracker keep the documents of the root they run for, so they
# make workspace worktrees for the workspace and project worktrees for a
# project; onboard-project changes a project's repository only.
# skill_worktree_types <name>: the types, space-separated, for messages.
skill_worktree_types() {
    case "$1" in
        onboard-project) echo project ;;
        *) echo "workspace project" ;;
    esac
}
# skill_worktree_type_ok <name> <type>: succeeds when <name> makes <type>
# worktrees.
skill_worktree_type_ok() {
    case " $(skill_worktree_types "$1") " in
        *" $2 "*) return 0 ;;
    esac
    return 1
}
# skill_uses_home_repo <name>: succeeds for a skill whose project worktree
# is of the project's home repository (records_home_root, issue 726; the
# root's own repository when the root is one and home_repo names no
# other), issue 728: research and inspiration-tracker, whose digests are
# project-wide records. onboard-project's is always of the root's own
# repository.
skill_uses_home_repo() {
    case "$1" in
        research|inspiration-tracker) return 0 ;;
    esac
    return 1
}
# wt_home_lookup_dir <root> <caller dir>: the directory a project's home
# lookup (records_home_root) is asked from, printed: the caller's directory
# when it is under <root> and belongs to <root>'s own project (a root of
# several distros answers for the caller's distro there; from the root
# itself the lookup refuses), else <root>. A caller inside a separately
# registered project under <root> gets <root>, so an explicit --project
# naming the outer root keeps its answer (issue 728). Needs records_owner
# (_resolve_work_plans_dir.sh) loaded.
wt_home_lookup_dir() {
    local root="$1" caller="$2" rootp callerp owner opath
    rootp="$(cd "$root" 2>/dev/null && pwd -P)" || rootp=""
    callerp="$(cd "$caller" 2>/dev/null && pwd -P)" || callerp=""
    if [ -n "$rootp" ] && [ -n "$callerp" ]; then
        case "$callerp/" in
            "$rootp"/*)
                owner="$(records_owner "$callerp" 2>/dev/null)" || owner=""
                if [ "${owner%%$'\t'*}" = project ]; then
                    opath="$(cut -f4 <<< "$owner")"
                    if [ "$(cd "$opath" 2>/dev/null && pwd -P)" = "$rootp" ]; then
                        printf '%s\n' "$caller"
                        return 0
                    fi
                fi
                ;;
        esac
    fi
    printf '%s\n' "$root"
}
# is_allowed_skill <name>: succeeds when <name> is on ALLOWED_SKILLS.
is_allowed_skill() {
    local allowed
    for allowed in "${ALLOWED_SKILLS[@]}"; do
        [ "$allowed" = "$1" ] && return 0
    done
    return 1
}

# --- The workspace root of the worktree scripts (issue 585) ---
# Print the main checkout of the workspace whose scripts are in
# <script_dir> (the caller's own SCRIPT_DIR), physical, one line. A copy
# run from inside a linked worktree of the workspace (worktrees/workspace/
# issue-...) gets the main checkout too, so it makes, finds and removes
# worktrees where the main checkout keeps them and reads the main
# checkout's registry (.agent/projects.local, gitignored, so only there).
# Only the script's location counts: never the cwd, never the user-tier
# file (~/.claude/agent-workspace-root; ADR-0016, design.md "Sessions and
# roots").
# Refuses (nothing on stdout, one ERROR: line on stderr naming <name> and
# the directory, return 1) when the checkout above <script_dir>:
#   - is not the top level of its own git checkout (not a git checkout,
#     git itself failed, whose own error line is quoted, or a plain
#     directory inside another repository, which must not borrow it);
#   - is a linked worktree whose main checkout git does not name (one of a
#     checkout made with `git clone --separate-git-dir`);
#   - is taken for its own main checkout, but git cannot confirm it (its
#     git dir and common dir cannot be read, or differ), git's own error
#     line quoted when there is one;
#   - has a main checkout that holds no .agent/scripts/_worktree_helpers.sh
#     (not a workspace checkout).
# The caller stops on a refusal before any git write, cd or delete; there
# is no fallback to the copy's own checkout and no override.
# Every git call here, the registry_main_checkout* ones included, runs with
# GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and GIT_COMMON_DIR unset (_wt_git,
# and a subshell for the registry calls), since any of them exported would
# make `git -C <dir>` answer for another repository; the caller's own
# environment is left as it was.
# Usage: ROOT_DIR="$(wt_main_root "$SCRIPT_DIR" worktree_list.sh)" || exit 1
_wt_git() {
    env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR git "$@"
}
wt_main_root() {
    local script_dir="$1" name="${2:-worktree script}" own top err main gitdir common
    # The logical grandparent of the scripts directory, then made physical:
    # `cd -P <dir>/../..` would resolve a symlinked .agent/scripts first
    # and land beside the link's target instead.
    own="$(cd "$(dirname "$(dirname "$script_dir")")" 2>/dev/null && pwd -P)" || {
        echo "ERROR: $name: cannot find the workspace checkout above $script_dir; run the copy in the workspace's main checkout." >&2
        return 1
    }
    if ! top="$(_wt_git -C "$own" rev-parse --show-toplevel 2>/dev/null)"; then
        err="$(_wt_git -C "$own" rev-parse --show-toplevel 2>&1 >/dev/null | head -n1)"
        echo "ERROR: $name: $own is not a git checkout (git: ${err:-no message}), so it has no workspace root; run the copy in the workspace's main checkout." >&2
        return 1
    fi
    top="$(cd "$top" 2>/dev/null && pwd -P)" || top=""
    if [ "$top" != "$own" ]; then
        echo "ERROR: $name: $own is not the top level of a git checkout (it is inside ${top:-another checkout}), so it is not a workspace checkout; run the copy in the workspace's main checkout." >&2
        return 1
    fi
    if (unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR; registry_main_checkout_fallback "$own"); then
        echo "ERROR: $name: $own is a linked worktree whose main checkout git does not name (git worktree list does not start with a checkout), so the workspace root is unknown; run the copy in the workspace's main checkout." >&2
        return 1
    fi
    main="$(unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR; registry_main_checkout "$own")"
    # An empty answer stays empty: `cd ""` succeeds in the cwd.
    main="$([ -n "$main" ] && cd "$main" 2>/dev/null && pwd -P)" || main=""
    # registry_main_checkout answers with the folder itself both for a main
    # checkout and when a git call inside it failed (git older than 2.31
    # has no --path-format, or any failure after --show-toplevel), so that
    # answer is confirmed here: <own> is the main checkout only when its git
    # dir is its common dir. Plain --git-dir/--git-common-dir (git 2.5 on),
    # resolved from <own>, so an older git still confirms a main checkout.
    # Could not tell is a refusal, never a yes.
    if [ -n "$main" ] && [ "$main" = "$own" ]; then
        if ! gitdir="$(_wt_git -C "$own" rev-parse --git-dir 2>/dev/null)" \
           || ! common="$(_wt_git -C "$own" rev-parse --git-common-dir 2>/dev/null)"; then
            err="$( { _wt_git -C "$own" rev-parse --git-dir >/dev/null && _wt_git -C "$own" rev-parse --git-common-dir >/dev/null; } 2>&1 | head -n1)"
            echo "ERROR: $name: cannot confirm that $own is the main checkout of its repository (git: ${err:-no message}), so the workspace root is unknown; run the copy in the workspace's main checkout." >&2
            return 1
        fi
        # A relative answer is relative to <own> (git -C); made absolute
        # first, so CDPATH plays no part.
        [[ "$gitdir" == /* ]] || gitdir="$own/$gitdir"
        [[ "$common" == /* ]] || common="$own/$common"
        gitdir="$(cd "$gitdir" 2>/dev/null && pwd -P)" || gitdir=""
        common="$(cd "$common" 2>/dev/null && pwd -P)" || common=""
        if [ -z "$gitdir" ] || [ -z "$common" ]; then
            echo "ERROR: $name: cannot confirm that $own is the main checkout of its repository (git names a git dir or common dir that is not a directory), so the workspace root is unknown; run the copy in the workspace's main checkout." >&2
            return 1
        fi
        if [ "$gitdir" != "$common" ]; then
            echo "ERROR: $name: $own is a linked worktree (git dir $gitdir, common dir $common) whose main checkout could not be confirmed, so the workspace root is unknown; run the copy in the workspace's main checkout." >&2
            return 1
        fi
    fi
    if [ -z "$main" ] || [ ! -f "$main/.agent/scripts/_worktree_helpers.sh" ]; then
        echo "ERROR: $name: the main checkout of $own (${main:-unknown}) holds no .agent/scripts/_worktree_helpers.sh, so it is not a workspace checkout; run the copy in the workspace's main checkout." >&2
        return 1
    fi
    printf '%s\n' "$main"
}

# --- Worktree base directory helpers ---
# Worktrees live under whichever root owns them (issue #265):
#   worktrees/workspace/                — workspace worktrees (unchanged)
#   <registered_root>/worktrees/        — project worktrees, one dir per
#                                        registered root (registry_worktree_dir;
#                                        honors a worktrees= override)
# Only registered projects have worktrees. Issue #265 part 4 retired the
# worktrees/project/<name>/ fallback for an unregistered project and the
# older .workspace-worktrees/ and project/worktrees/ shapes: nothing finds
# a worktree there any more (validate_workspace.py reports one).

# Resolve the workspace worktree base directory.
# Usage: dir=$(wt_workspace_base "$root_dir")
wt_workspace_base() {
    echo "$1/worktrees/workspace"
}

# Resolve the project worktree base directory for a registered project.
# Delegates entirely to registry_worktree_dir (#265): a registered name
# resolves under its own root (or its worktrees= override); an
# unregistered name is refused (return 1, message on stderr).
# Usage: dir=$(wt_project_base "$root_dir" "$repo_name")
wt_project_base() {
    local root_dir="$1"
    local repo_name="$2"

    if [[ -z "$repo_name" ]]; then
        echo "Error: repo name must not be empty." >&2
        return 1
    fi
    registry_worktree_dir "$root_dir" "$repo_name"
}

# Enumerate every registered non-parent project's worktree directory that
# currently exists on disk, as "<name>\t<worktree_dir>" (one per line).
# Parent roots are skipped (#265): they have no worktrees of their own —
# their instances do. Registry parse errors are reported on stderr; the
# return code follows registry_entries_full (0 clean, 2 on parse errors —
# valid entries still print).
# Usage: while IFS=$'\t' read -r name dir; do ...; done < <(wt_registry_worktree_dirs "$root")
wt_registry_worktree_dirs() {
    local root_dir="$1" entries name type path fields wtdir rc=0
    entries="$(registry_entries_full "$root_dir")" || rc=$?
    [ -n "$entries" ] || return $rc
    # shellcheck disable=SC2034  # fields is unused here; the loop only needs name/type
    while IFS=$'\t' read -r name type path fields; do
        [ -z "$name" ] && continue
        [ "$type" = "$REGISTRY_PARENT_TYPE" ] && continue
        wtdir="$(registry_worktree_dir "$root_dir" "$name")" || continue
        [ -d "$wtdir" ] || continue
        printf '%s\t%s\n' "$name" "$wtdir"
    done <<< "$entries"
    return $rc
}

# Count every existing project worktree (issue/skill subdirectory) across
# every registered non-parent root's worktree dir.
# Usage: n=$(wt_count_project_worktrees "$root_dir")
wt_count_project_worktrees() {
    local root_dir="$1" total=0 name dir
    while IFS=$'\t' read -r name dir; do
        [ -z "$dir" ] && continue
        total=$((total + $(find "$dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)))
    done < <(wt_registry_worktree_dirs "$root_dir" 2>/dev/null)
    echo "$total"
}

# Resolve the project checkout root for --type project scripts that need
# the repo itself (not just its worktree dir) — e.g. merge_pr.sh's PR/
# branch resolution. Precedence matches worktree_create.sh (#265):
#   1. an explicit registered name (a parent root resolves to its
#      default/only instance); an unregistered name is refused
#   2. the registered root the cwd is in, by its hosting dir or its
#      worktrees= dir (registry_resolve_session_dir; an instance's own
#      root; a parent root resolves like 1)
#   3. the single registered non-parent project, if there is exactly one
# Issue #265 part 4 retired the project/ symlink step. Prints the absolute
# path on success. Returns 1 (registry_no_project_message on stderr) when
# nothing names a project and the registry holds none or several
# candidates; 2 on registry parse errors.
# Usage: dir=$(wt_resolve_project_repo_root "$root_dir" ["$name"])
wt_resolve_project_repo_root() {
    local root_dir="$1" name="${2:-}" entry rc=0
    if [ -z "$name" ]; then
        entry="$(registry_resolve_session_dir "$root_dir" "$PWD")" || rc=$?
        [ "$rc" -eq 2 ] && return 2
        [ "$rc" -eq 0 ] && name="$(cut -f1 <<< "$entry")"
    fi
    if [ -n "$name" ]; then
        name="$(registry_resolve_project_arg "$root_dir" "$name")" || return $?
        entry="$(registry_lookup "$root_dir" "$name")" || return $?
        cut -f2 <<< "$entry"
        return 0
    fi
    local entries count
    entries="$(registry_entries "$root_dir")" || return $?
    [ -n "$entries" ] && entries="$(awk -F'\t' -v p="$REGISTRY_PARENT_TYPE" '$2 != p' <<< "$entries")"
    count=0
    [ -n "$entries" ] && count="$(wc -l <<< "$entries")"
    if [ "$count" -eq 1 ]; then
        cut -f3 <<< "$entries"
        return 0
    fi
    echo "ERROR: $(registry_no_project_message "$root_dir" "$PWD")" >&2
    return 1
}

# Ensure a registered project's worktree directory is excluded from that
# root's own git status. Type-specific markers (a ros2_colcon root's
# COLCON_IGNORE) are the adapter's job — its worktree_env verb writes them
# — never a type check here (ADR-0012). Idempotent; never touches a
# tracked file. A no-op for:
#   - an unregistered project (it has no worktree dir)
#   - a worktree dir that lies outside the project's own root (a
#     worktrees= override pointed at the workspace root instead — the
#     registry parser already requires one or the other)
# Writes:
#   - <epath>/.git/info/exclude gains the worktree dir's path relative to
#     <epath> (with a trailing '/'), if <epath> is a git repo and the
#     line is not already present.
# Usage: wt_ensure_exclusion "$root_dir" "$project_name"
wt_ensure_exclusion() {
    local root_dir="$1" name="$2" entry etype epath wtdir rel exclude_file
    entry="$(registry_lookup "$root_dir" "$name")" || return 0
    etype="$(cut -f1 <<< "$entry")"
    epath="$(cut -f2 <<< "$entry")"
    [ "$etype" = "$REGISTRY_PARENT_TYPE" ] && return 0
    wtdir="$(registry_worktree_dir "$root_dir" "$name")" || return 0
    if [ "$wtdir" = "$epath" ] || [[ "$wtdir" == "$epath/"* ]]; then
        rel="${wtdir#"$epath"/}"
        if git -C "$epath" rev-parse --git-dir >/dev/null 2>&1; then
            exclude_file="$(git -C "$epath" rev-parse --path-format=absolute --git-path info/exclude 2>/dev/null || true)"
            if [ -n "$exclude_file" ]; then
                mkdir -p "$(dirname "$exclude_file")"
                touch "$exclude_file"
                if ! grep -qxF "$rel/" "$exclude_file" 2>/dev/null; then
                    echo "$rel/" >> "$exclude_file"
                fi
            fi
        fi
    fi
}

# --- Backport worktrees (issue 520) ---
# A backport worktree carries issue <N>'s merged fix to a second branch
# <base> of the same repository. Branch feature/issue-<N>-backport-<base>
# (the form is reserved for it), started from origin/<base>; directory the
# issue's ordinary directory name plus -backport-<slug>; made only by
# backport.sh, through worktree_create.sh --backport <base>. A package
# backport worktree's .worktree-repos header records backport=<base>
# beside base=<base>.
#
# Whether a worktree is a backport one is decided by its state, never by
# its name (a repository slug may contain "backport"): the header's
# backport= field, else the checked-out branch of the directory, when the
# directory is the top of its own checkout.

# wt_backport_slug <base>: <base> in ASCII lower case with every / written
# ~, the rule records_backport_sub (_resolve_work_plans_dir.sh) names the
# records folder by, so the directory and the records folder agree
# (test_backport.sh checks the two give the same slug).
wt_backport_slug() {
    local s
    s=$(LC_ALL=C tr 'A-Z' 'a-z' <<< "${1:-}")
    printf '%s\n' "${s//\//\~}"
}

# wt_backport_fold_clash <repo> <N> <base>: a local backport branch of
# issue <N> whose base differs from <base> but folds to the same slug (so
# the two would share a worktree directory and a records folder), printed;
# 1 when there is none.
wt_backport_fold_clash() {
    local repo="$1" n="$2" bp="$3" slug ref other
    slug=$(wt_backport_slug "$bp")
    while IFS= read -r ref; do
        [ -n "$ref" ] || continue
        other=$(wt_branch_backport_base "$ref") || continue
        [[ "$ref" =~ ^[Ff][Ee][Aa][Tt][Uu][Rr][Ee]/[Ii][Ss][Ss][Uu][Ee]-${n}-[Bb][Aa][Cc][Kk][Pp][Oo][Rr][Tt]- ]] || continue
        if [ "$other" != "$bp" ] && [ "$(wt_backport_slug "$other")" = "$slug" ]; then
            printf '%s\n' "$ref"
            return 0
        fi
    done < <(git -C "$repo" for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null)
    return 1
}

# wt_backport_branch <N> <base>: the backport branch's name.
wt_backport_branch() {
    printf 'feature/issue-%s-backport-%s\n' "$1" "$2"
}

# wt_branch_backport_base <branch>: the <base> of a backport branch name
# (feature/issue-<N>-backport-<base>, the prefix matched without regard to
# ASCII case, as records_backport_sub does), printed; 1 for any other name.
wt_branch_backport_base() {
    local branch="${1:-}" lower
    lower=$(LC_ALL=C tr 'A-Z' 'a-z' <<< "$branch")
    if [[ "$lower" =~ ^feature/issue-[0-9]+-backport-. ]]; then
        local head="${BASH_REMATCH[0]}"
        printf '%s\n' "${branch:$((${#head} - 1))}"
        return 0
    fi
    return 1
}

# wt_backport_base_of <dir>: the backport base of the worktree at <dir>,
# printed. Status: 0 a backport worktree; 1 not one; 2 a .worktree-repos
# header whose backport= differs from its base= (every reader refuses it:
# a backport's owning branch starts from and targets its base), the reason
# on stderr.
wt_backport_base_of() {
    local dir="${1:-}" header bp base top phys branch
    if [ -f "$dir/.worktree-repos" ]; then
        header=$(head -n1 "$dir/.worktree-repos")
        bp=$(sed -n 's/.* backport=\([^ ]*\).*/\1/p' <<< "$header")
        if [ -n "$bp" ]; then
            base=$(sed -n 's/.* base=\([^ ]*\).*/\1/p' <<< "$header")
            if [ "$base" != "$bp" ]; then
                echo "ERROR: $dir/.worktree-repos records backport=$bp but base=${base:-(none)}; a backport's branch starts from and targets its base, so the two must agree. Remove this worktree and make the backport again with backport.sh." >&2
                return 2
            fi
            printf '%s\n' "$bp"
            return 0
        fi
    fi
    # The directory's own branch, only when it is the top of a checkout: a
    # package worktree's top folder is none, and git would answer for an
    # enclosing repository.
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 1
    top=$(cd "$top" 2>/dev/null && pwd -P) || return 1
    phys=$(cd "$dir" 2>/dev/null && pwd -P) || return 1
    [ "$top" = "$phys" ] || return 1
    branch=$(git -C "$dir" symbolic-ref -q --short HEAD 2>/dev/null) || return 1
    wt_branch_backport_base "$branch"
}

# _wt_is_backport <dir>: succeeds when <dir> is a backport worktree (or a
# refused one, rc 2 above): the ordinary issue lookups skip both.
_wt_is_backport() {
    local rc=0
    wt_backport_base_of "$1" >/dev/null 2>&1 || rc=$?
    [ "$rc" -ne 1 ]
}

# _wt_backport_issue_is <dir> <owner/repo#N>: succeeds when the backport
# worktree <dir> is that qualified issue's. With a .worktree-repos header
# naming issue=, that field must be the ref exactly (a package worktree).
# Without one (a workspace or single-repository backport, which records no
# issue= of its own), the worktree's origin must be that repository, case
# aside, as backport.sh checked when it made it: a backport made with the
# qualified form is found again by it. An origin that names no GitHub
# repository never matches.
_wt_backport_issue_is() {
    local dir="$1" ref="$2" field origin_slug want
    field="$(_wt_manifest_issue_field "$dir")"
    if [ -n "$field" ]; then
        [ "$field" = "$ref" ]
        return
    fi
    if ! declare -F extract_gh_slug >/dev/null; then
        # shellcheck source=_issue_helpers.sh
        source "$(dirname "${BASH_SOURCE[0]}")/_issue_helpers.sh" || return 1
    fi
    origin_slug="$(extract_gh_slug "$(git -C "$dir" remote get-url origin 2>/dev/null)")"
    want="${ref%#*}"
    [ -n "$origin_slug" ] && [ "${origin_slug,,}" = "${want,,}" ]
}

# find_backport_worktree <base_dir> <issue_ref> <backport_base> [<repo_slug>]:
# issue <N>'s backport worktree for <backport_base>: a directory named
# issue-*-<N>-backport-<slug> (issue-<repo_slug>-<N>-backport-<slug> with
# <repo_slug>) that is a backport worktree for that base by its state
# (wt_backport_base_of, the recorded base equal to <backport_base>
# exactly). A directory whose recorded base differs from <backport_base>
# only in case (both fold to one slug, so one directory and one records
# folder) is not taken: when no worktree matches exactly, it is refused,
# naming its base, since two bases never share a backport worktree. A
# qualified <issue_ref> (owner/repo#N) also needs to be the worktree's
# issue (_wt_backport_issue_is: the header's issue= exactly, or, with no
# issue= recorded, origin's repository), checked before the case: another
# repository's backport of the same issue number is never a clash. Same contract as find_worktree:
# the path on stdout, else 1 with any guidance on stderr (a header refused
# by wt_backport_base_of, or two matches).
find_backport_worktree() {
    local base_dir="$1" issue_ref="$2" bp="$3" repo_slug="${4:-}"
    local num slug path got rc
    if [[ "$issue_ref" == *#* ]]; then
        num="${issue_ref##*#}"
    else
        num="$issue_ref"
    fi
    slug=$(wt_backport_slug "$bp")
    local -a cands=() matches=() clashes=()
    if [ -n "$repo_slug" ]; then
        cands=( "$base_dir/issue-${repo_slug}-${num}-backport-${slug}" )
    else
        for path in "$base_dir"/issue-*-"${num}-backport-${slug}"; do
            cands+=( "$path" )
        done
    fi
    for path in "${cands[@]}"; do
        [ -d "$path" ] || continue
        rc=0
        got=$(wt_backport_base_of "$path") || rc=$?
        if [ "$rc" -eq 2 ]; then
            wt_backport_base_of "$path" >/dev/null || true
            return 1
        fi
        [ "$rc" -eq 0 ] || continue
        [ "$(wt_backport_slug "$got")" = "$slug" ] || continue
        # The issue first: another repository's backport of the same
        # issue number is no clash with this one, whatever its base.
        if [[ "$issue_ref" == *#* ]] && ! _wt_backport_issue_is "$path" "$issue_ref"; then
            continue
        fi
        if [ "$got" != "$bp" ]; then
            clashes+=( "$path"$'\t'"$got" )
            continue
        fi
        matches+=( "$path" )
    done
    if [ "${#matches[@]}" -eq 0 ] && [ "${#clashes[@]}" -gt 0 ]; then
        path="${clashes[0]%%$'\t'*}"
        got="${clashes[0]#*$'\t'}"
        echo "Error: the backport worktree $(basename "$path") is for base '$got', and '$bp' differs from it only in case: the two would share one worktree and one records folder (backport-$slug), so it is not taken for '$bp'. Use --backport '$got' for that one." >&2
        return 1
    fi
    if [ "${#matches[@]}" -eq 1 ]; then
        echo "${matches[0]}"
        return 0
    elif [ "${#matches[@]}" -gt 1 ]; then
        echo "Error: multiple backport worktrees found for issue ${issue_ref} and base ${bp}:" >&2
        for path in "${matches[@]}"; do
            echo "  - $(basename "$path")" >&2
        done
        echo "Use the qualified --issue owner/repo#N form, or --repo-slug, to name one." >&2
        return 1
    fi
    return 1
}

# Find an issue worktree in a given base directory.
# Returns the path if found, returns 1 if not found.
# On multiple matches, prints disambiguation help to stderr and returns 1.
# A backport worktree (wt_backport_base_of) is never an issue's ordinary
# worktree: it is skipped here and found by find_backport_worktree.
# Usage: path=$(find_worktree "$base_dir" "$issue_num" "$repo_slug")
find_worktree() {
    local base_dir="$1"
    local issue_num="$2"
    local repo_slug="$3"

    if [ -n "$repo_slug" ]; then
        local exact_path="$base_dir/issue-${repo_slug}-${issue_num}"
        if [ -d "$exact_path" ] && ! _wt_is_backport "$exact_path"; then
            echo "$exact_path"
            return 0
        fi
        return 1
    fi

    local matches=()
    for path in "$base_dir"/issue-*-"${issue_num}"; do
        if [ -d "$path" ] && [ "$path" != "$base_dir/issue-*-${issue_num}" ] \
            && ! _wt_is_backport "$path"; then
            matches+=( "$path" )
        fi
    done

    # Legacy format: issue-{NUMBER}
    local legacy_path="$base_dir/issue-${issue_num}"
    if [ -d "$legacy_path" ] && ! _wt_is_backport "$legacy_path"; then
        matches+=( "$legacy_path" )
    fi

    if [ "${#matches[@]}" -eq 1 ]; then
        echo "${matches[0]}"
        return 0
    elif [ "${#matches[@]}" -gt 1 ]; then
        echo "Error: Multiple worktrees found for issue ${issue_num}:" >&2
        for path in "${matches[@]}"; do
            echo "  - $(basename "$path")" >&2
        done
        echo "" >&2
        echo "Use --repo-slug to specify which one:" >&2
        for path in "${matches[@]}"; do
            local slug
            slug=$(basename "$path" | sed -E 's/^issue-(.+)-[0-9]+$/\1/')
            echo "  --issue ${issue_num} --repo-slug ${slug}" >&2
        done
        return 1
    fi

    return 1
}

# Read the issue= field from a worktree's .worktree-repos header, if any.
# Empty stdout (not an error) when no manifest file exists.
# Usage: ref=$(_wt_manifest_issue_field "$worktree_dir")
_wt_manifest_issue_field() {
    local dir="$1" manifest header
    manifest="$dir/.worktree-repos"
    [ -f "$manifest" ] || { echo ""; return 0; }
    header="$(head -n1 "$manifest")"
    sed -n 's/.* issue=\([^ ]*\).*/\1/p' <<< "$header"
}

# Find a --type project worktree by issue reference — a bare number, or a
# qualified owner/repo#N (ADR-0012 package worktree). Returns the path on
# stdout, same disambiguation-failure contract as find_worktree (nonzero,
# guidance on stderr).
#
# - Qualified ref: only a directory whose .worktree-repos header's `issue=`
#   field is *exactly* that ref is a match — the directory name (and its
#   trailing number) is never trusted alone for this shape. No manifest, or
#   a mismatched one, is not a match; this never falls back to "any
#   directory with that trailing number" for a qualified ref, because that
#   would defeat the whole point of qualifying it.
# - Bare number: identical to find_worktree, except that when more than one
#   directory matches AND at least one of them carries a manifest (i.e. the
#   ambiguity is between package worktrees for different repos, which
#   --repo-slug cannot resolve — --repo-slug disambiguates *registered
#   projects*, not sibling package repos within the same project), the
#   error instead lists the qualified `--issue owner/repo#N` refs to use.
#
# Usage: path=$(find_worktree_by_issue "$base_dir" "$issue_ref" "$repo_slug")
find_worktree_by_issue() {
    local base_dir="$1" issue_ref="$2" repo_slug="$3"
    local issue_num
    if [[ "$issue_ref" == *#* ]]; then
        issue_num="${issue_ref##*#}"
    else
        issue_num="$issue_ref"
    fi

    if [ -n "$repo_slug" ]; then
        local exact_path="$base_dir/issue-${repo_slug}-${issue_num}"
        if [ -d "$exact_path" ] && ! _wt_is_backport "$exact_path"; then
            if [[ "$issue_ref" == *#* ]] && [ "$(_wt_manifest_issue_field "$exact_path")" != "$issue_ref" ]; then
                return 1
            fi
            echo "$exact_path"
            return 0
        fi
        return 1
    fi

    # A backport worktree is skipped, as in find_worktree.
    local matches=()
    for path in "$base_dir"/issue-*-"${issue_num}"; do
        if [ -d "$path" ] && [ "$path" != "$base_dir/issue-*-${issue_num}" ] \
            && ! _wt_is_backport "$path"; then
            matches+=( "$path" )
        fi
    done
    local legacy_path="$base_dir/issue-${issue_num}"
    [ -d "$legacy_path" ] && ! _wt_is_backport "$legacy_path" && matches+=( "$legacy_path" )

    if [[ "$issue_ref" == *#* ]]; then
        # Qualified: manifest-exact matches only.
        local filtered=() path hdr
        for path in "${matches[@]}"; do
            hdr="$(_wt_manifest_issue_field "$path")"
            [ -n "$hdr" ] && [ "$hdr" = "$issue_ref" ] && filtered+=( "$path" )
        done
        if [ "${#filtered[@]}" -eq 1 ]; then
            echo "${filtered[0]}"
            return 0
        elif [ "${#filtered[@]}" -gt 1 ]; then
            echo "Error: multiple worktrees found matching issue '${issue_ref}':" >&2
            for path in "${filtered[@]}"; do
                echo "  - $(basename "$path")" >&2
            done
            return 1
        fi
        return 1
    fi

    # Bare number.
    if [ "${#matches[@]}" -eq 1 ]; then
        echo "${matches[0]}"
        return 0
    elif [ "${#matches[@]}" -gt 1 ]; then
        local -a manifest_refs=()
        local path hdr
        for path in "${matches[@]}"; do
            hdr="$(_wt_manifest_issue_field "$path")"
            [ -n "$hdr" ] && manifest_refs+=( "$hdr" )
        done
        echo "Error: Multiple worktrees found for issue ${issue_num}:" >&2
        for path in "${matches[@]}"; do
            echo "  - $(basename "$path")" >&2
        done
        echo "" >&2
        if [ "${#manifest_refs[@]}" -gt 0 ]; then
            echo "These include package worktrees for different repos — --repo-slug cannot" >&2
            echo "disambiguate them. Use the qualified --issue form instead:" >&2
            for hdr in "${manifest_refs[@]}"; do
                echo "  --issue ${hdr}" >&2
            done
        else
            echo "Use --repo-slug to specify which one:" >&2
            for path in "${matches[@]}"; do
                local slug
                slug=$(basename "$path" | sed -E 's/^issue-(.+)-[0-9]+$/\1/')
                echo "  --issue ${issue_num} --repo-slug ${slug}" >&2
            done
        fi
        return 1
    fi

    return 1
}

# --- Per-worktree repo manifest (.worktree-repos, ADR-0012) ---
#
# A package worktree (multiple git worktrees composed under one aggregate
# directory) records a manifest at <worktree_dir>/.worktree-repos:
#   # project=<name> issue=<owner/repo#N|N> layer=<l>[ base=<branch>][ distro=<d>][ backport=<branch>]
#   <origin_repo_abs_path>\t<rel_path_in_worktree>\t<branch>
#   ...
# Every worktree script reads this file (never the adapter, never the
# directory name) to learn which repos compose the worktree. A worktree
# without this file is a legacy single-repo worktree: wt_read_manifest
# falls back to one synthetic entry (the worktree root itself).
# base= (issue 429) is the branch the owning repository's pull request
# targets and its feature/issue-<N> branch started from (the project's pin,
# adapter repo_pin, or worktree_create.sh --base). It describes the owning
# entry only; a header without it is a worktree made before the field
# existed (dispatch_phase.sh base writes it on resume, wt_set_manifest_base).
# distro= (issue 503 part 3) is the distro the directory worktree_create.sh
# was called from chose (`adapter session_distro`); a type with no distro
# prints nothing and the header has no distro=. ros2_colcon's tool route
# reads it from inside the worktree (its adapter header, rule 1a).
# Header fields are read unanchored and in any order after layer= (a base=
# recorded later by wt_set_manifest_base goes after distro=), so a reader
# ignores fields it does not know.

# Write the manifest. Entry lines (worktree_repos output) are read from
# stdin. <base>, <distro> and <backport> are optional; without one the
# header has no base=, distro= or backport= field (pass "" for those before
# the one given). <backport> (issue 520) marks a backport worktree and is
# always its <base>; wt_backport_base_of refuses a header where they differ.
# Usage:
#   printf '%s\n' "$repo_lines" | wt_write_manifest "$dir" "$project" "$issue" "$layer" ["$base"] ["$distro"] ["$backport"]
wt_write_manifest() {
    local worktree_dir="$1" project="$2" issue="$3" layer="$4" base="${5:-}" distro="${6:-}" backport="${7:-}"
    {
        printf '# project=%s issue=%s layer=%s%s%s%s\n' "$project" "$issue" "$layer" "${base:+ base=$base}" "${distro:+ distro=$distro}" "${backport:+ backport=$backport}"
        cat
    } > "$worktree_dir/.worktree-repos"
}

# Record <base> as the base= field of an existing manifest's header, for a
# worktree made before the field existed (issue 429). The entry lines are
# kept byte for byte; the file is replaced in one rename, so a reader never
# sees half a header. A header that already records the same base is left
# as it is; one that records another base is refused, since the base a
# branch started from is not changed after the fact. The caller checks the
# branch on origin first (dispatch_phase.sh base).
# Status: 0 recorded (or already so); 1 refused or failed, a message on
# stderr, the manifest unchanged.
# Usage: wt_set_manifest_base <worktree_dir> <base>
wt_set_manifest_base() {
    local worktree_dir="$1" base="$2" manifest header have tmp
    manifest="$worktree_dir/.worktree-repos"
    if [ ! -f "$manifest" ]; then
        echo "ERROR: $worktree_dir has no .worktree-repos manifest to record a base in" >&2
        return 1
    fi
    if [ -z "$base" ] || [[ "$base" == *[[:space:]]* ]]; then
        echo "ERROR: wt_set_manifest_base: '$base' is not a branch name a manifest header can hold" >&2
        return 1
    fi
    header="$(head -n1 "$manifest")"
    if [[ "$header" != "# project="* ]]; then
        echo "ERROR: the first line of $manifest is not a manifest header: $header" >&2
        return 1
    fi
    have="$(sed -n 's/.* base=\([^ ]*\).*/\1/p' <<< "$header")"
    if [ -n "$have" ]; then
        [ "$have" = "$base" ] && return 0
        echo "ERROR: $manifest already records base=$have; not changed to $base" >&2
        return 1
    fi
    tmp="$(mktemp "$manifest.XXXXXX")" || {
        echo "ERROR: could not create a temporary file beside $manifest" >&2
        return 1
    }
    if { printf '%s base=%s\n' "$header" "$base"; tail -n +2 "$manifest"; } > "$tmp" \
        && mv -f "$tmp" "$manifest"; then
        return 0
    fi
    rm -f "$tmp"
    echo "ERROR: could not rewrite $manifest" >&2
    return 1
}

# Whether a branch name is one this workspace takes as a base (issue 429):
# not empty, valid as a branch to git (`check-ref-format --branch`, which
# refuses "HEAD" and a leading "-") and as refs/heads/<name> (which refuses
# the @{-N} shorthand --branch alone would expand).
# Usage: wt_valid_branch_name <name> && ...
wt_valid_branch_name() {
    [ -n "${1:-}" ] \
        && git check-ref-format --branch "$1" >/dev/null 2>&1 \
        && git check-ref-format "refs/heads/$1" >/dev/null 2>&1
}

# The two checks before a NAMED base (--base) is recorded for a branch this
# workspace did not start from it (issue 429): a worktree made before base=
# existed, on resume (dispatch_phase.sh base), or an owning branch that
# already existed at creation (worktree_create.sh). Where such a branch
# started cannot be known, so nothing is inferred from the pin; the owner
# names the base, and only what can be checked is checked:
#   1. origin has the branch <base> (wt_fetch_named_branch, bounded; it
#      fetches origin/<base>);
#   2. <branch> has a common ancestor with origin/<base>, so a pull request
#      from one to the other can exist.
# Sets WT_BASE_CHECK_REASON (one line, no final period) when not 0.
# Returns 0 both hold; 1 <checkout> has no branch <branch>; 2 origin has no
# branch <base>; 3 origin could not be asked (offline, timed out); 4 no
# common ancestor.
# Usage: wt_check_named_base <checkout> <branch> <base>
# shellcheck disable=SC2034  # WT_BASE_CHECK_REASON is read by callers
wt_check_named_base() {
    local checkout="$1" branch="$2" base="$3" tip
    WT_BASE_CHECK_REASON=""
    tip="$(git -C "$checkout" rev-parse --verify --quiet "refs/heads/$branch^{commit}" 2>/dev/null)" || tip=""
    if [ -z "$tip" ]; then
        WT_BASE_CHECK_REASON="$checkout has no branch '$branch'"
        return 1
    fi
    wt_fetch_named_branch "$checkout" "$base" || true
    case "$WT_FETCH_OUTCOME" in
        present) ;;
        absent) WT_BASE_CHECK_REASON="$WT_FETCH_REASON"; return 2 ;;
        *) WT_BASE_CHECK_REASON="$WT_FETCH_REASON"; return 3 ;;
    esac
    if [ -z "$(git -C "$checkout" merge-base "$tip" "refs/remotes/origin/$base" 2>/dev/null)" ]; then
        WT_BASE_CHECK_REASON="'$branch' has no commit in common with origin's '$base'"
        return 4
    fi
    return 0
}

# Read the manifest for a worktree dir. Prints entry lines (without the
# header) to stdout, and sets WT_MANIFEST_PROJECT / WT_MANIFEST_ISSUE /
# WT_MANIFEST_LAYER / WT_MANIFEST_BASE / WT_MANIFEST_DISTRO from the header.
# Legacy fallback (no manifest file): one entry — the worktree root itself,
# "." , current branch — and all five header variables empty. Every field is read
# unanchored, so a field added after it (base=, after layer=) leaves the
# others readable.
# Usage: entries=$(wt_read_manifest "$worktree_dir")
wt_read_manifest() {
    local worktree_dir="$1" manifest header
    manifest="$worktree_dir/.worktree-repos"
    WT_MANIFEST_PROJECT=""
    WT_MANIFEST_ISSUE=""
    WT_MANIFEST_LAYER=""
    WT_MANIFEST_BASE=""
    WT_MANIFEST_DISTRO=""
    if [ -f "$manifest" ]; then
        header="$(head -n1 "$manifest")"
        # Read by callers (worktree_list.sh, dashboard.sh, etc.), not this file.
        # shellcheck disable=SC2034
        WT_MANIFEST_PROJECT="$(sed -n 's/^# project=\([^ ]*\).*/\1/p' <<< "$header")"
        # shellcheck disable=SC2034
        WT_MANIFEST_ISSUE="$(sed -n 's/.* issue=\([^ ]*\).*/\1/p' <<< "$header")"
        # shellcheck disable=SC2034
        WT_MANIFEST_LAYER="$(sed -n 's/.* layer=\([^ ]*\).*/\1/p' <<< "$header")"
        # shellcheck disable=SC2034
        WT_MANIFEST_BASE="$(sed -n 's/.* base=\([^ ]*\).*/\1/p' <<< "$header")"
        # shellcheck disable=SC2034
        WT_MANIFEST_DISTRO="$(sed -n 's/.* distro=\([^ ]*\).*/\1/p' <<< "$header")"
        tail -n +2 "$manifest"
    else
        local branch
        branch="$(git -C "$worktree_dir" branch --show-current 2>/dev/null)"
        printf '%s\t.\t%s\n' "$worktree_dir" "$branch"
    fi
}

# True (0) if a worktree dir has a .worktree-repos manifest with more than
# one entry (a real multi-repo package worktree, not a legacy/single-repo
# one whose manifest — if any — has exactly one "." entry).
# Usage: if wt_is_package_worktree "$worktree_dir"; then ...
wt_is_package_worktree() {
    local worktree_dir="$1" count
    [ -f "$worktree_dir/.worktree-repos" ] || return 1
    count="$(wt_read_manifest "$worktree_dir" | wc -l)"
    [ "$count" -gt 1 ]
}

# Every git call worktree creation makes to origin runs through this
# (#323): GIT_TERMINAL_PROMPT=0 stops git asking for HTTPS credentials (a
# credential helper still answers), and `timeout` (when installed) ends it
# after WT_FETCH_TIMEOUT seconds (default 60), which also bounds an SSH
# passphrase or host-key prompt. The exit status is git's, or 124 (137
# after the -k grace) when the limit ended it.
# Usage: wt_bounded_git -C <repo> fetch ...
wt_fetch_limit() {  # prints the validated WT_FETCH_TIMEOUT
    local limit="${WT_FETCH_TIMEOUT:-60}"
    [[ "$limit" =~ ^[1-9][0-9]*$ ]] || limit=60
    echo "$limit"
}
wt_bounded_git() {
    local -a bound=()
    if command -v timeout >/dev/null 2>&1; then
        bound=(timeout -k 5 "$(wt_fetch_limit)")
    fi
    GIT_TERMINAL_PROMPT=0 ${bound[@]+"${bound[@]}"} git "$@"
}
# A one-line reason for a failed wt_bounded_git call: the timeout, or the
# first non-blank line of its stderr (no pipe: a `| sed q` under pipefail
# can fail the assignment and so the caller's set -e).
# Usage: why=$(wt_fetch_why <rc> "<stderr>")
wt_fetch_why() {
    local rc="$1" err="$2" why
    if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
        echo "timed out after $(wt_fetch_limit)s"
        return 0
    fi
    why="${err#"${err%%[![:space:]]*}"}"
    why="${why%%$'\n'*}"
    echo "${why:-git fetch exited $rc}"
}

# Look up one named branch (an issue's or a parent's) on origin, every
# probe bounded by wt_bounded_git (#323), and sort the result into one of
# three outcomes. It prints nothing: it sets WT_FETCH_OUTCOME (present,
# absent or unknown) and WT_FETCH_REASON (one line, no final period) and
# returns 0, 1 or 2 to match, so each caller words its own message.
#
# The fetch names an explicit refspec, +refs/heads/<b>:refs/remotes/origin/<b>,
# and the outcome is decided by the ref the callers use, never by the
# fetch's exit code alone: a --single-branch or --depth clone narrows the
# configured refspec, and a plain `git fetch origin <b>` there exits 0
# having written FETCH_HEAD only. Any timeout (124, or 137 after the -k
# grace) or failure at any probe is "unknown", never "absent".
#
#   probes                                              outcome  reason
#   no origin remote                                    absent   there is no origin remote
#   fetch 0, origin/<b> verifies                        present  fetched
#   fetch 0, origin/<b> missing                         unknown  the fetch exited 0 but wrote no origin/<b>
#   fetch timed out                                     unknown  fetching '<b>' timed out after Ns
#   fetch failed, ls-remote 2 (origin lacks <b>)        absent   origin has no branch '<b>'
#   fetch failed, ls-remote 0 (origin has <b>)          unknown  origin has '<b>', but fetching it failed (<git's line>)
#   fetch failed, ls-remote timed out                   unknown  fetching '<b>' failed (<line>), and asking origin for it timed out after Ns
#   fetch failed, ls-remote failed, origin/<b> from     unknown  fetching '<b>' failed (<line>), and origin could not be asked; it had '<b>' at the last fetch (origin/<b>)
#     an earlier fetch
#   fetch failed, ls-remote failed, no origin/<b>       unknown  fetching '<b>' failed (<line>), and origin could not be asked whether it has '<b>'
#
# What each caller does with it:
#   - The issue branch, with no local branch of that name
#     (worktree_create.sh fetch_remote_branch; _wt_add_repo's target),
#     through wt_lookup_for_new_branch: present, check out origin/<b> with
#     its upstream set (wt_set_upstream), and a failure there is an error,
#     not a fresh branch; absent, start the branch afresh; unknown, stop.
#     A skill worktree's branch, minted this run with a timestamp
#     (WT_MINTED_BRANCH), is not looked up: origin cannot have it.
#   - A sub-issue's parent, when the sub-issue branch is new (the same two
#     scripts, through wt_lookup_for_new_branch): present, start the
#     sub-issue branch from origin/<parent>; absent, from the default
#     branch, with a warning; unknown, stop.
#   - A stop makes nothing in that repository. In a project worktree of
#     several repositories, those already added this run are rolled back
#     (their worktrees and the branches made for them) and the worktree
#     directory is removed.
#   - With --allow-unverified-branch (WT_ALLOW_UNVERIFIED_BRANCH=true),
#     "unknown" is treated as absent by those two, with a warning that
#     names the reason. Nothing else turns "unknown" into a fresh branch.
#   - A package worktree's base branch (worktree_create.sh --base, the
#     owning entry's new branch; _wt_add_repo's strict start path, issue
#     429): present, start the branch from origin/<base> with no upstream;
#     absent or unknown, stop having made nothing, also with
#     --allow-unverified-branch.
#   - An existing branch's parent (worktree_create.sh
#     check_existing_branch_parent, workspace and project types): only
#     the draft PR's base depends on it. present, the draft PR targets the
#     parent; absent or unknown, a warning names the reason and
#     `gh pr edit --base <parent>`, and the PR targets the default branch.
# Only the default-branch lookup (_wt_default_start_point) falls back to a
# local ref on a failed fetch: it never decides whether a branch exists.
# Usage: wt_fetch_named_branch <repo> <branch> || true; case "$WT_FETCH_OUTCOME" in ...
wt_fetch_named_branch() {
    local repo="$1" branch="$2" err="" rc=0 lrc=0 why=""
    WT_FETCH_OUTCOME=unknown
    WT_FETCH_REASON=""
    if ! git -C "$repo" remote get-url origin >/dev/null 2>&1; then
        WT_FETCH_OUTCOME=absent
        WT_FETCH_REASON="there is no origin remote"
        return 1
    fi
    err="$(wt_bounded_git -C "$repo" fetch --quiet origin -- \
        "+refs/heads/$branch:refs/remotes/origin/$branch" 2>&1 >/dev/null)" || rc=$?
    if [ "$rc" -eq 0 ]; then
        if git -C "$repo" rev-parse --verify --quiet "refs/remotes/origin/$branch^{commit}" >/dev/null; then
            WT_FETCH_OUTCOME=present
            WT_FETCH_REASON="fetched"
            return 0
        fi
        WT_FETCH_REASON="the fetch exited 0 but wrote no origin/$branch"
        return 2
    fi
    why="$(wt_fetch_why "$rc" "$err")"
    if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
        WT_FETCH_REASON="fetching '$branch' $why"
        return 2
    fi
    wt_bounded_git -C "$repo" ls-remote --exit-code --heads origin "refs/heads/$branch" >/dev/null 2>&1 || lrc=$?
    case "$lrc" in
        2)
            WT_FETCH_OUTCOME=absent
            WT_FETCH_REASON="origin has no branch '$branch'"
            return 1
            ;;
        0)
            WT_FETCH_REASON="origin has '$branch', but fetching it failed ($why)"
            ;;
        124|137)
            WT_FETCH_REASON="fetching '$branch' failed ($why), and asking origin for it $(wt_fetch_why "$lrc" "")"
            ;;
        *)
            if git -C "$repo" rev-parse --verify --quiet "refs/remotes/origin/$branch^{commit}" >/dev/null; then
                WT_FETCH_REASON="fetching '$branch' failed ($why), and origin could not be asked; it had '$branch' at the last fetch (origin/$branch)"
            else
                WT_FETCH_REASON="fetching '$branch' failed ($why), and origin could not be asked whether it has '$branch'"
            fi
            ;;
    esac
    return 2
}

# The policy for a branch that does not exist locally and is about to be
# made (worktree_create.sh's workspace path and _wt_add_repo): look <want>
# up with wt_fetch_named_branch, where <want> is the new branch itself or
# the parent it would start from, and word the outcome for <new>.
#   0  present: origin/<want> is current, use it;
#   1  absent (or unknown with WT_ALLOW_UNVERIFIED_BRANCH=true, warned):
#      start without it;
#   2  unknown: an error naming the reason is on stderr; the caller stops
#      without making anything in <repo> (and worktree_create.sh rolls back
#      the repositories it already added this run), since a branch started
#      now could diverge from one origin has.
# WT_FETCH_OUTCOME and WT_FETCH_REASON are left as the lookup set them.
# Usage: wt_lookup_for_new_branch <repo> <want> <new>; rc=$?
wt_lookup_for_new_branch() {
    local repo="$1" want="$2" new="$3" rc=0 what="" instead=""
    wt_fetch_named_branch "$repo" "$want" || rc=$?
    [ "$rc" -ne 2 ] && return "$rc"
    if [ "$want" = "$new" ]; then
        what="cannot tell whether origin has '$new' (in $repo): $WT_FETCH_REASON"
        instead="a new '$new' is not started, since it would diverge from one origin may have"
    else
        what="cannot tell whether origin has the parent branch '$want' of '$new' (in $repo): $WT_FETCH_REASON"
        instead="'$new' is not started from the default branch in its place, since origin may have the parent"
    fi
    if [ "${WT_ALLOW_UNVERIFIED_BRANCH:-false}" = true ]; then
        if [ "$want" = "$new" ]; then
            echo "WARNING: $what. --allow-unverified-branch was given, so '$new' is started afresh; if origin has it, its first push is rejected." >&2
        else
            echo "WARNING: $what. --allow-unverified-branch was given, so '$new' starts from the default branch." >&2
        fi
        return 1
    fi
    echo "ERROR: $what; $instead. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now $(wt_fetch_limit)s), or pass --allow-unverified-branch to start it anyway." >&2
    return 2
}

# Set <branch>'s upstream to origin/<branch> by writing only that
# branch's own settings (branch.<b>.remote, branch.<b>.merge), which is
# what `--track` writes. `--track` itself is not used: in a --single-branch
# or --depth clone no fetch refspec maps origin/<b>, and git refuses it;
# and origin's fetch refspecs are left as they were found, since one added
# for <b> would outlive the branch and fail every plain `git fetch` there
# once origin deletes it. In such a clone `<b>@{upstream}` does not
# resolve (no remote-tracking ref is mapped), but `git pull` and
# `git push` read these settings.
# Usage: wt_set_upstream <repo> <branch>
wt_set_upstream() {
    git -C "$1" config "branch.$2.remote" origin \
        && git -C "$1" config "branch.$2.merge" "refs/heads/$2"
}

# The start point for a new branch in <repo> that has no parent branch
# (issue #323): the repo's default branch as origin has it, never the
# invoking checkout's HEAD, so a worktree created from inside a feature
# worktree does not inherit that feature's commits.
#   - The ref resolve_default_branch returns (`main` or `origin/main`) is
#     reduced to its name and fetched quietly into origin/<name>.
#   - Fetched: prints `origin/<name>`.
#   - The fetch never prompts and never hangs (wt_bounded_git).
#   - Origin unreachable, the fetch timed out, or the ref missing there:
#     prints the local `<name>` (else a stale `origin/<name>`) with a
#     warning on stderr that names why (the timeout, or git's first error
#     line).
#   - Nothing resolves: an error with the `git remote set-head origin -a`
#     hint, and returns 1 (never a silent HEAD).
# Callers create the branch with `git worktree add --no-track`, so it stays
# untracked until its first `push -u`, as before.
# _resolve_default_branch.sh is sourced here, at call time, not when this
# file is sourced, so callers that never create a branch do not need it.
# Usage: start=$(_wt_default_start_point <repo>) || exit 1
_wt_default_start_point() {
    local repo="$1" ref="" name="" helper=""
    if ! declare -F resolve_default_branch >/dev/null; then
        helper="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_resolve_default_branch.sh"
        if [ ! -f "$helper" ]; then
            echo "ERROR: cannot pick a start point for a new branch: $helper is missing" >&2
            return 1
        fi
        # shellcheck source=_resolve_default_branch.sh
        source "$helper"
    fi
    if ! ref="$(resolve_default_branch "$repo")" || [ -z "$ref" ]; then
        echo "ERROR: cannot resolve the default branch of $repo, so a new branch has no start point." >&2
        echo "  Run: git -C $repo remote set-head origin -a" >&2
        return 1
    fi
    name="${ref#origin/}"
    local err="" rc=0 why=""
    err="$(wt_bounded_git -C "$repo" fetch --quiet origin -- "+refs/heads/$name:refs/remotes/origin/$name" 2>&1 >/dev/null)" \
        || rc=$?
    if [ "$rc" -eq 0 ] \
       && git -C "$repo" rev-parse --verify --quiet "refs/remotes/origin/$name^{commit}" >/dev/null; then
        echo "origin/$name"
        return 0
    fi
    why="$(wt_fetch_why "$rc" "$err")"
    if git -C "$repo" rev-parse --verify --quiet "refs/heads/$name^{commit}" >/dev/null; then
        echo "WARNING: could not fetch '$name' from origin in $repo ($why); starting the new branch from the local '$name', which may be behind origin" >&2
        echo "$name"
        return 0
    fi
    if git -C "$repo" rev-parse --verify --quiet "refs/remotes/origin/$name^{commit}" >/dev/null; then
        echo "WARNING: could not fetch '$name' from origin in $repo ($why); starting the new branch from the last fetched 'origin/$name'" >&2
        echo "origin/$name"
        return 0
    fi
    echo "ERROR: the default branch '$name' of $repo is neither on origin nor local, so a new branch has no start point." >&2
    echo "  Run: git -C $repo remote set-head origin -a" >&2
    return 1
}

# Make the new branch <branch> at <start> in <repo> and check it out at
# <dest> (#323), in two steps so that a failure undoes only what this run
# made. `git branch` either makes <branch> or refuses, never taking over
# one that exists, so its success is the proof that the branch is this
# run's; only then does `git worktree add` check it out. It runs right
# before the checkout, after the origin lookup (which can take
# WT_FETCH_TIMEOUT): a '<branch>' that another run created in the meantime
# is refused here, with nothing made and nothing to undo. <option>s go to
# `git branch` (e.g. --no-track). git's output is printed, never swallowed.
# Status: 0 checked out; 1 failed after this run made <branch> (the caller
# undoes it, with any worktree the checkout left on it); 2 failed having
# made nothing (the caller undoes nothing).
# Usage: wt_add_new_branch <repo> <dest> <branch> <start> [<option>...]
wt_add_new_branch() {
    local repo="$1" dest="$2" branch="$3" start="$4"
    shift 4
    if ! git -C "$repo" branch "$@" "$branch" "$start"; then
        if git -C "$repo" show-ref --verify --quiet "refs/heads/$branch"; then
            echo "ERROR: another run created the branch '$branch' in $repo while this run was asking origin about it; this run made nothing and removes nothing." >&2
        fi
        return 2
    fi
    git -C "$repo" worktree add "$dest" "$branch" || return 1
    return 0
}

# Create one repo's git worktree from the first of: the target branch
# locally, the target branch on origin (tracked), the parent branch
# (locally then on origin) as the base for a new target branch, or a brand
# new untracked branch off the repo's default branch (_wt_default_start_point,
# never HEAD). A branch or parent found but failing to check out is an
# error, never a reason to start from the default instead. The failing
# git command's output is printed — never swallowed with 2>/dev/null.
# When origin cannot tell whether it has the target or the parent branch
# (wt_fetch_named_branch's "unknown"), it returns 1 having made nothing in
# <origin_repo>, unless WT_ALLOW_UNVERIFIED_BRANCH=true (worktree_create.sh's
# --allow-unverified-branch). A branch it makes for a checkout that then
# fails is removed again, with any worktree that checkout left; a branch
# another run created during the origin lookup is refused, never removed.
# It sets WT_ADD_PARENT_LOOKED_UP=true when it asked origin about <parent_branch>.
# Never falls back to a symlink (ADR-0012's structural no-symlink rule).
#
# <base_branch> (issue 429; worktree_create.sh --base, the owning entry of a
# package worktree only, never with <parent_branch>) is the strict start
# path: a NEW '$branch' (neither local nor on origin) starts at origin's
# <base_branch>, fetched now, with no upstream (--no-track). Origin lacking
# it, or not answering, stops here having made nothing, whatever
# WT_ALLOW_UNVERIFIED_BRANCH says: a branch started on a base nobody
# verified would open a pull request against history the base does not
# have. The local <base_branch> is never used (a vcs-imported checkout can
# hold unpushed or stale commits there), nor the default branch in its
# place. A '$branch' that already exists locally or on origin is checked
# out as without a base. WT_ADD_STARTED_FROM_BASE is true after a success
# only when this call started '$branch' at origin's <base_branch>, and
# WT_ADD_STARTED_FROM_PARENT only when it started '$branch' from
# <parent_branch>: the caller records base= from these, and for an
# existing branch only a named base after wt_check_named_base.
# Usage: _wt_add_repo <origin_repo> <dest_dir> <branch> [<parent_branch>] [<base_branch>]
_wt_add_repo() {
    local origin="$1" dest="$2" branch="$3" parent_branch="${4:-}" base_branch="${5:-}"
    local out="" rc=1 made_branch=false started_from_base=false started_from_parent=false
    WT_ADD_PARENT_LOOKED_UP=false
    WT_ADD_STARTED_FROM_BASE=false
    WT_ADD_STARTED_FROM_PARENT=false

    if git -C "$origin" show-ref --verify --quiet "refs/heads/$branch"; then
        out="$(git -C "$origin" worktree add "$dest" "$branch" 2>&1)"; rc=$?
    else
        # Every add below makes '$branch' (wt_add_new_branch): made_branch
        # is true only once this run has made it, and only then is a
        # failure undone at the end. wt_lookup_for_new_branch has printed
        # the reason for a stop (2).
        local frc=0 prc=0 arc=0 base="" start=""
        if [ -n "${WT_MINTED_BRANCH:-}" ] && [ "$branch" = "$WT_MINTED_BRANCH" ]; then
            frc=1   # minted this run: origin cannot have it, so it is not asked
        else
            wt_lookup_for_new_branch "$origin" "$branch" "$branch" || frc=$?
        fi
        if [ "$frc" -eq 2 ]; then
            return 1
        elif [ "$frc" -eq 0 ]; then
            # origin has the branch: check it out with its upstream set, or
            # fail; never start another '$branch' in its place.
            out="$(wt_add_new_branch "$origin" "$dest" "$branch" "origin/$branch" --no-track 2>&1)" || arc=$?
            rc=$arc; if [ "$arc" -ne 2 ]; then made_branch=true; fi
            if [ "$rc" -eq 0 ] && ! wt_set_upstream "$origin" "$branch"; then
                out="could not set the upstream of '$branch' to origin/$branch"; rc=1
            fi
        elif [ -n "$base_branch" ]; then
            # The strict start path: origin's base, fetched now, or nothing.
            wt_fetch_named_branch "$origin" "$base_branch" || true
            case "$WT_FETCH_OUTCOME" in
                present)
                    out="$(wt_add_new_branch "$origin" "$dest" "$branch" "origin/$base_branch" --no-track 2>&1)" || arc=$?
                    rc=$arc; if [ "$arc" -ne 2 ]; then made_branch=true; fi
                    started_from_base=true
                    ;;
                absent)
                    echo "ERROR: '$branch' starts from its base branch '$base_branch' as origin has it, and origin does not have it (in $origin): $WT_FETCH_REASON. Nothing was made here; '$branch' is not started from the local '$base_branch' or the default branch in its place. Push '$base_branch' to origin, or pass --base with a branch origin has." >&2
                    return 1
                    ;;
                *)
                    echo "ERROR: cannot tell whether origin has the base branch '$base_branch' of '$branch' (in $origin): $WT_FETCH_REASON. Nothing was made here; a branch started on a base origin did not confirm can diverge from it, so --allow-unverified-branch does not apply to a base. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now $(wt_fetch_limit)s)." >&2
                    return 1
                    ;;
            esac
        else
            if [ -n "$parent_branch" ]; then
                if git -C "$origin" show-ref --verify --quiet "refs/heads/$parent_branch"; then
                    base="$parent_branch"
                else
                    # shellcheck disable=SC2034  # read by worktree_create.sh
                    WT_ADD_PARENT_LOOKED_UP=true
                    wt_lookup_for_new_branch "$origin" "$parent_branch" "$branch" || prc=$?
                    if [ "$prc" -eq 2 ]; then
                        return 1
                    elif [ "$prc" -eq 0 ]; then
                        base="origin/$parent_branch"
                    elif [ "$WT_FETCH_OUTCOME" = absent ]; then
                        echo "WARNING: parent branch '$parent_branch' is not in $origin ($WT_FETCH_REASON); starting '$branch' from the default branch" >&2
                    fi
                fi
            fi
            # A parent that was found is the base or the error; the default
            # branch is the start only when there is no parent to use.
            if [ -n "$base" ]; then
                out="$(wt_add_new_branch "$origin" "$dest" "$branch" "$base" 2>&1)" || arc=$?
                rc=$arc; if [ "$arc" -ne 2 ]; then made_branch=true; fi
                started_from_parent=true
            elif start="$(_wt_default_start_point "$origin")"; then
                out="$(wt_add_new_branch "$origin" "$dest" "$branch" "$start" --no-track 2>&1)" || arc=$?
                rc=$arc; if [ "$arc" -ne 2 ]; then made_branch=true; fi
            else
                out=""; rc=1
            fi
        fi
    fi

    if [ "$rc" -eq 0 ]; then
        # shellcheck disable=SC2034  # read by worktree_create.sh
        WT_ADD_STARTED_FROM_BASE="$started_from_base"
        # shellcheck disable=SC2034  # read by worktree_create.sh
        WT_ADD_STARTED_FROM_PARENT="$started_from_parent"
        return 0
    fi
    echo "ERROR: could not create a worktree for $origin at $dest (branch '$branch')" >&2
    [ -n "$out" ] && echo "$out" >&2
    # A failed checkout leaves the branch this run made and, when the
    # checkout itself failed, a registered worktree: remove both, so a
    # retry asks origin again instead of taking the left-behind branch as
    # the local one. A branch this run did not make (made_branch=false:
    # it existed, or another run created it) is never touched.
    if [ "$made_branch" = true ] \
       && git -C "$origin" show-ref --verify --quiet "refs/heads/$branch"; then
        # Only a worktree on the branch this run made is ours to remove.
        if [ "$(git -C "$dest" symbolic-ref -q HEAD 2>/dev/null)" = "refs/heads/$branch" ]; then
            git -C "$origin" worktree remove --force "$dest" >/dev/null 2>&1 || true
        fi
        if git -C "$origin" branch -D "$branch" >/dev/null 2>&1; then
            echo "  The branch '$branch' made for it was removed again." >&2
        else
            echo "  WARNING: the branch '$branch' made for it is left in $origin; remove it with: git -C $origin branch -D $branch" >&2
        fi
    fi
    return 1
}

# _wt_common_dir <path>: the physical git common dir of the checkout at
# <path> (the repository it is a worktree of), printed; empty when git
# cannot tell.
_wt_common_dir() {
    local d
    d="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 0
    [ -n "$d" ] && (cd "$d" 2>/dev/null && pwd -P) || true
}

# Find the most recent skill worktree matching a skill name.
# Skill worktree dirs are named: skill-{REPO_SLUG}-{SKILL}-{TIMESTAMP}
# Usage: path=$(find_worktree_by_skill "$base_dir" "$skill_name" ["$repo_slug"] ["$common_dir"])
# Optional repo_slug filters to a specific repository. Optional common_dir
# (a physical git common dir) keeps only the worktrees of that repository
# (wt_find_skill_worktree, issue 728).
find_worktree_by_skill() {
    local base_dir="$1"
    local skill="$2"
    local repo_slug="${3:-}"
    local want_common="${4:-}"

    local matches=()
    # Use an array for the glob to avoid word-splitting issues
    local -a glob_patterns
    if [ -n "$repo_slug" ]; then
        glob_patterns=( "$base_dir"/skill-"${repo_slug}"-"${skill}"-* )
    else
        glob_patterns=( "$base_dir"/skill-*-"${skill}"-* )
    fi
    for path in "${glob_patterns[@]}"; do
        # When glob doesn't match, bash returns the literal pattern
        if [ -d "$path" ]; then
            if [ -n "$want_common" ] && [ "$(_wt_common_dir "$path")" != "$want_common" ]; then
                continue
            fi
            matches+=( "$path" )
        fi
    done

    if [ "${#matches[@]}" -eq 0 ]; then
        return 1
    fi

    if [ "${#matches[@]}" -gt 1 ]; then
        echo "Warning: multiple skill worktrees found for '$skill'; using most recent" >&2
    fi

    # Find the most recent by comparing the timestamp suffix in the basename,
    # not the full path (which includes repo_slug and can sort incorrectly)
    local latest_path="" latest_ts=""
    for path in "${matches[@]}"; do
        local basename="${path##*/}"
        # Basename format: skill-{REPO_SLUG}-{SKILL}-{TIMESTAMP}
        # Extract timestamp: everything after the last occurrence of -{skill}-
        local ts="${basename##*-"${skill}"-}"
        if [ -z "$latest_ts" ] || [[ "$ts" > "$latest_ts" ]]; then
            latest_ts="$ts"
            latest_path="$path"
        fi
    done

    echo "$latest_path"
    return 0
}

# wt_find_skill_worktree <base_dir> <skill> <repo_slug> <type> <root> <caller dir>:
# the skill worktree worktree_enter.sh and worktree_remove.sh --skill act
# on, printed. A research or inspiration-tracker project worktree is of
# the project's home repository, and a root of several distros has one
# home per distro, each with worktrees in the one worktrees folder (issue
# 728): the newest skill-<project>-<skill>-* folder could be another
# distro's. So only the worktrees of the home that worktree_create.sh
# would use from <caller dir> are taken (wt_home_lookup_dir, then
# records_home_root). When that lookup refuses (asked from the root of
# several distros itself), the worktrees found are taken only when they
# are all of one repository; worktrees of several repositories are
# refused (exit 2, naming each and the lookup's error), never guessed. A
# worktree git cannot read counts as a repository of its own.
# Every other skill and type is find_worktree_by_skill's answer as before.
# Exit 1: none found.
wt_find_skill_worktree() {
    local base="$1" skill="$2" slug="$3" type="$4" root="$5" caller="$6"
    if [ "$type" != project ] || [ -z "$root" ] || ! skill_uses_home_repo "$skill"; then
        find_worktree_by_skill "$base" "$skill" "$slug"
        return
    fi
    local helpers_dir home errf err want path c commons="" n=0 listing=""
    helpers_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    errf="$(mktemp)" || return 1
    # A subshell: worktree_enter.sh is sourced into the caller's shell, so
    # the lookup's helpers are not left behind there.
    if home="$( source "$helpers_dir/_resolve_work_plans_dir.sh" \
            && records_home_root "$(wt_home_lookup_dir "$root" "$caller")" 2>"$errf")" \
        && [ -n "$home" ]; then
        rm -f "$errf"
        want="$(_wt_common_dir "$home")"
        if [ -z "$want" ]; then
            echo "Error: git cannot read the project's home repository $home" >&2
            return 2
        fi
        find_worktree_by_skill "$base" "$skill" "$slug" "$want"
        return
    fi
    err="$(cat "$errf")"
    rm -f "$errf"
    local -a glob_patterns
    if [ -n "$slug" ]; then
        glob_patterns=( "$base"/skill-"${slug}"-"${skill}"-* )
    else
        glob_patterns=( "$base"/skill-*-"${skill}"-* )
    fi
    for path in "${glob_patterns[@]}"; do
        [ -d "$path" ] || continue
        c="$(_wt_common_dir "$path")"
        listing="$listing"$'\n'"    $path (${c:-repository unknown})"
        # A worktree git cannot read counts as a repository of its own
        # (a sentinel no common dir can equal), so it is never taken for
        # another candidate's repository and the refusal is not skipped.
        [ -n "$c" ] || c="?unreadable:$path"
        case $'\n'"$commons"$'\n' in
            *$'\n'"$c"$'\n'*) ;;
            *) commons="$commons${commons:+$'\n'}$c"; n=$((n + 1)) ;;
        esac
    done
    if [ "$n" -gt 1 ]; then
        {
            echo "Error: the $skill worktrees of this project are of $n repositories, and the project's home"
            echo "  repository could not be resolved from here, so which one is meant cannot be told:$listing"
            sed 's/^/    /' <<< "$err"
            echo "  Run from inside the distro (or home repository) whose worktree is meant, or use --path."
        } >&2
        return 2
    fi
    find_worktree_by_skill "$base" "$skill" "$slug"
}
