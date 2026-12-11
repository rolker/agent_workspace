#!/bin/bash
# .agent/scripts/_resolve_work_plans_dir.sh
# Summary: Resolve an issue's work-plans directory, the records gate (records_path, records_dir) every records read and write passes, and which project owns a directory and its home repository (records_owner, records_home_root), and a read-only copy of an issue's records from a ref of origin (records_ref_file)
# Sourced: yes
#
# Source this file from other scripts:
#   source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"
#
# Exposes: resolve_work_plans_dir <issue-number>
#   On success: echoes the resolved work-plans directory path on stdout.
#               If $WORK_PLANS_DIR_OVERRIDE is set, that value is echoed
#               as-is (may be relative, not normalized). Otherwise the
#               returned path is absolute. No trailing slash either way.
#   On failure: prints error to stderr and returns 1.
#
# Resolution rules (in order):
#   1. If $WORK_PLANS_DIR_OVERRIDE is set (callers export this after parsing
#      --work-plans-dir), return it verbatim (no normalization), once
#      records_path (below) has let it through.
#   2. Else if $WORKTREE_ISSUE equals the requested issue number, return
#      records_dir <N> $PWD (the records lookup's base, today the current
#      git toplevel, + /.agent/work-plans/issue-<N>).
#   2b. Else if $WORKTREE_ISSUE is UNSET (not merely different) and the
#       current git toplevel is issue <N>'s checkout by
#       _wpd_checkout_is_issue (below: not the default branch; a branch
#       "feature/issue-<M>[-<description>]", case-insensitive, decides by
#       M = N; otherwise the folder "issue-*-<N>" decides), return the same
#       records_dir <N> $PWD. This covers EnterWorktree-based sessions
#       (issue #224) where the cwd is inside the correct worktree but
#       worktree_enter.sh was never sourced. A set-but-mismatched
#       $WORKTREE_ISSUE never takes this fallback.
#   3. Else abort with remediation guidance pointing at worktree_enter.sh.
#
# Every rule's answer passes records_path, so none returns a directory
# inside a package worktree that is not the issue's own checkout (issue 429).
#
# THE records gate (issue 429, ADR-0012 package worktrees). Every script
# that reads or writes an issue's records reaches the path through one of
# these two, and both end in the same check:
#   records_path [--write] <path> [<from-dir>]
#     <path> is a file or directory at or under
#     <repo>/.agent/work-plans/issue-<N>/ (relative to $PWD; it need not
#     exist yet). Prints <path> unchanged when the repository holding it
#     may hold issue <N>'s records, and refuses (stderr, naming the right
#     checkout, return 1) when it may not: inside a package worktree (a
#     .worktree-repos manifest encloses the path's repository, the path
#     itself, or <from-dir> when that shares the path's git toplevel), only
#     the manifest's issue checkout may (issue_checkout_of). A sibling
#     checkout with the same issue number and the worktree's top folder
#     (whose git toplevel is some other repository, the workspace's main
#     checkout, say) are refused for reads and writes alike. No manifest:
#     a no-op, so workspace issues and single-repo project worktrees are
#     unchanged, from wherever the command runs.
#     The shape `(^|/).agent/work-plans/issue-<N>(/|$)` is matched twice:
#     on <path> as given, and on its physical location (every symlink
#     resolved, by cd -P / pwd -P / readlink, no GNU-only option). Each
#     match is judged where it lies: the given one at the directory that
#     holds the named .agent (so a records folder that is a symlink is
#     judged where the link sits, not only where it points), the physical
#     one where it resolves. Two different issue numbers refuse, and so
#     does a path that cannot be resolved (a dangling symlink included).
#     Neither matching: no timeline, printed unchanged (a --no-progress
#     temp dir, a test fixture).
#     --write (issue 437): <path> is the file the caller will change (append
#     and commit, tick a box), never its folder. The write rule, in one
#     statement: the file's fully resolved physical path (every symlink in
#     the path and the file itself resolved) sits in issue <N>'s own
#     checkout by _wpd_checkout_is_issue, at the place <path> names, so the
#     checkout the caller's `git commit` runs in is the one the file is in.
#     "At the place it names" compares two paths computed the same way, not
#     text: <path> made absolute (from $PWD) and lexically normalised with
#     no symlink resolved (".", "..", repeated and trailing slashes gone),
#     and <path> fully resolved. Below the checkout root they must be equal,
#     and the named part above it must resolve to that root (a worktree
#     reached through a linked parent folder, or -C through a link, passes).
#     The issue number comes from either path, so a bare progress.md run
#     inside the records folder is judged too. A main checkout on its
#     default branch, another issue's worktree, a path in no git checkout,
#     or a symlink anywhere inside the checkout on the way to the file is
#     refused (stderr naming the issue's worktree, or the command that
#     creates it; return 1). Without --write nothing changes: reads are
#     never refused by this rule.
#   records_root <N> [<dir>]
#     THE records lookup (issue 393): the base B whose
#     .agent/work-plans/issue-<N>/ holds issue <N>'s records, for a session
#     in <dir> (default .). Today B is <dir>'s git toplevel for every
#     project, the only records combination stored being (location,
#     tracking) = (project, project); honouring the other settings
#     (registry read, records outside the checkout) changes this function
#     alone. Refuses (stderr, return 1) a non-numeric <N> or a <dir> in no
#     git checkout.
#   records_dir <N> [<dir>]
#     records_root + /.agent/work-plans/issue-<N>, through records_path
#     with <dir> as <from-dir>. A read: a writer passes the file itself to
#     records_path --write. On a backport branch (issue 520),
#     feature/issue-<N>-backport-<base> (prefix case ignored), the answer
#     is the subfolder issue-<N>/backport-<slug> (records_backport_sub:
#     <base> in lower case, every / as ~): a backport keeps its own
#     timeline there, so every writer still writes progress.md and nothing
#     collides with the source branch's issue-<N>/progress.md when one
#     branch merges into the other. A symbolic link on the way from the
#     checkout's top folder to that folder is refused (stderr, return 1):
#     a backport folder linked to the issue's own folder would read as the
#     source timeline (_wpd_refuse_link_on_way, the rule the merge gate
#     applies too).
#   records_backport_sub <N> <branch>
#     "/backport-<slug>" for a backport branch name, nothing for any other
#     (the name alone, no git call). The form is reserved: an ordinary
#     branch description must not start with backport-.
#   records_issue_dir <N> [<dir>]
#     records_root + /.agent/work-plans/issue-<N> on any branch: where the
#     source branch keeps the timeline. Only records_ref_file uses it.
#   records_file <N> plan|progress [<dir>]
#     records_dir + /plan.md or /progress.md, through records_path; a
#     symlinked file is refused as a symlinked folder is.
#   records_ref_file <N> plan|progress --into <dir> [<from-dir>]
#     The records fallback (issue 520): a read-only copy of the file from a
#     ref of origin, for a caller that asks for it. Nothing calls it by
#     default; records_file and its callers are unchanged. One output
#     shape on success (exit 0), one line "<source><TAB><path>":
#       - the checkout at <from-dir> (default .) has the file:
#         "local<TAB><records_file's path>", nothing fetched or copied;
#       - otherwise issue_repo.sh <N> names the repository that owns the
#         issue, and origin must be that repository (case ignored), or
#         nothing is read (exit 1: a fork's branches are not its records).
#         Then origin is asked now: ls-remote --symref names its default
#         branch and that branch's tip, the one branch is fetched by name
#         with wt_bounded_git (the clone's own refspec decides which
#         origin/* refs that updates), and the file is read at the tip
#         ls-remote gave, never at a local origin/<ref>. Not there: GitHub
#         is asked (gh api graphql, bounded by wt_fetch_limit) for the
#         issue's closedByPullRequestsReferences; the newest merged one of
#         that repository gives a base, whose tip ls-remote gives and which
#         is fetched by name and read the same way. Found:
#         "origin/<ref><TAB><copy>", the copy at
#         <into>/.agent/work-plans/issue-<N>/<kind>.md (mode 0444) beside
#         a marker <into>/.agent/records-ref ("issue=<N>
#         repo=<owner/repo|origin-<hash>> ref=origin/<ref> commit=<sha>",
#         mode 0444; repo= is the repository issue_repo.sh named, or when
#         the checkout names no GitHub repository origin-<hash>, git's
#         hash of origin's URL, binding the copy to that origin), each
#         written whole. The
#         local answer is records_file's (on a backport branch its
#         backport folder); on origin's refs the file is read in the
#         issue's own folder (records_issue_dir).
#     <into> is required and is the caller's: made by mktemp -d, in no git
#     checkout and in no package worktree (refused otherwise), removed in
#     the caller's own EXIT trap; this function removes nothing it did
#     not make. An <into> that is not empty (a copy already there, or an
#     .agent that is a symbolic link) is refused.
#     Exit 3, a normal outcome (a new issue's records are on no ref): the
#     file is on none of the refs tried, which the message on stderr
#     names (no merged closing pull request, its base is the default
#     branch, or origin has no such branch, or GitHub answers that the
#     repository it names has no such issue: nameWithOwner equal to the
#     repository and every error the issue-level NOT_FOUND, path
#     ["repository","issue"], gh exiting 1 with that body); also when this checkout
#     names no GitHub repository (issue_repo.sh exit 4), so only the
#     default branch was searched, and the message says so. Exit 4, loud:
#     no origin remote, origin cannot be reached or fetched (timed out
#     included), origin names no default branch or moves a branch while it
#     is read, gh cannot say which repository owns the issue
#     (issue_repo.sh exit 5 or timed out: nothing is read, origin may be a
#     fork), the GraphQL call fails or answers with unexpected JSON, or
#     more than 100 pull requests are linked to the issue (a further page
#     is not read as complete). A caller that routes takes 3 as "no
#     records" and 4 as a stop, never as "no records". Exit 1: usage, a
#     bad --into, <from-dir> in no git checkout, the records gate refusing
#     <from-dir>, issue_repo.sh refusing the checkout, an origin that
#     is not the issue's repository (a fork), or the file on a ref being a
#     symbolic link or a submodule rather than a regular file.
#     The copy's path shape keeps the readers' path-derived issue checks
#     (review_progress.sh sources), and issue_checkout_guard accepts it
#     from a package worktree by its marker when the marker's repo= is the
#     manifest's repository (a repo=none marker, an origin-<hash> one and
#     a marker with no repo= are refused there); records_path --write refuses it (it is in no git
#     checkout). records_ref_file.sh wraps it.
#   records_ref_check <copy> <N> [<from-dir>]
#     Whether <copy> is records_ref_file's copy of issue <N>'s plan.md or
#     progress.md, for the repository a session in <from-dir> keeps
#     records for (the package worktree's manifest, else origin's GitHub
#     slug, else origin's origin-<hash> binding; no gh call): its folder is <root>/.agent/work-
#     plans/issue-<N> and <root>'s marker names issue <N> and that
#     repository. Prints the marker's origin/<ref>; refuses (1, stderr)
#     otherwise. dispatch_phase.sh next --read-from uses it.
#   records_owner [<dir>]
#     THE ownership step (issue 726): which project, if any, owns <dir>
#     (default .). The workspace is the scripts folder's grandparent (as
#     the adapter dispatcher finds it, no git needed) and its registry is
#     read from registry_main_checkout. In order:
#       - <dir> under a registered root or its worktrees= folder
#         (registry_resolve_session_dir; registered roots first, so a root
#         inside the workspace tree, git or not, is the project's):
#         prints "project\t<name>\t<type>\t<path>";
#       - <dir> in a checkout sharing the scripts' git common dir:
#         "workspace\t<dir's git top>";
#       - a linked worktree whose main checkout git does not name
#         (registry_main_checkout_fallback): refuses (1), saying no registry
#         was found from it;
#       - otherwise "none\t<dir's git top>" (not registered); refuses (1)
#         when <dir> is not a directory or is in no git repository.
#     Returns 2 when the registry has errors or its helpers are not loaded.
#   records_home_root [<dir>]
#     THE home lookup (issue 726): the checkout that holds project-wide
#     records (a research digest, say) for <dir>. workspace or none: the
#     git top records_owner printed. project: a parent root goes to its
#     default instance (registry_default_instance, as the dispatcher does);
#     the instance's home_repo setting (project_file_get) is resolved
#     through `<main>/.agent/scripts/adapter --project <instance> --from
#     <dir> repos` (--from the instance's root when <dir> belongs to the
#     parent root: its path, a folder under it, or its worktrees= folder,
#     so every such call gets the same answer): the one line of that
#     name. A root of several distros uses the calling directory's
#     checkout (from the root itself the adapter refuses, and so does
#     this). Unset home_repo: the
#     instance's path when it is the top of a git repository and not a
#     linked worktree. A listed path that is not the top of its own
#     repository (a plain folder) is not counted. Refuses (1,
#     stderr naming home_repo and `project_setting.sh set <instance>
#     home_repo=<repo>`), never falling back to the root: unset and the
#     root not the top of a git repository, or a linked worktree (a
#     single_project root there is told to register the repository's main
#     checkout, since it never reads home_repo); the adapter fails; no
#     line or several lines have the name; the path is not the top of its
#     own repository (several such folders are each named); the adapter
#     prints the name with no path;
#     the path resolves (symbolic links followed) outside the root, or
#     the root itself cannot be resolved for that comparison; the
#     path is a linked worktree, not the repository's main checkout. When
#     the adapter fails, its stderr is passed on and its first ERROR line
#     is repeated in the refusal. The adapter run is the main checkout's
#     (as background_checks.sh runs it), so a change made on a branch to
#     an adapter (the settings it accepts included) is seen by this lookup
#     only once it is merged into the main checkout.
#     Returns 2 when the registry or the settings file is unreadable.
#     The per-issue records_root is unchanged by it.
#   Both run in a subshell with GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and
#   GIT_COMMON_DIR unset (as _project_document_git does), so an inherited
#   one does not redirect their git calls or the adapter run, and with
#   CDPATH unset, so an exported one does not turn a relative <dir> into
#   a folder elsewhere.
# Callers: resolve_work_plans_dir (rules 2 and 2b), progress_append.sh,
# review_progress.sh (round and persist build the path; sources, findings,
# check, plan-sha and cold-read gate the path they are given),
# dispatch_phase.sh (resolve_issue_dir, the handoff's implement task and
# exit contract, the review-code round count, --check-exit and `next`),
# worktree_create.sh's --workflow scaffold, records_ref_file (records_file
# for the local answer, records_issue_dir for the path on origin's refs;
# records_ref_file.sh wraps it), records_file.sh (records_file, for skills),
# cross_model_review.sh --work-dir (records_dir), dispatch_phase.sh next
# --read-from (records_ref_check), and merge_pr.sh's gate lookup
# (records_dir for the timeline's repository-relative path, then
# records_path; it reads the committed copy by that path, so it meets only
# records inside the PR's own checkout).
# The ones that change a timeline pass the file to records_path --write:
# progress_append.sh, review_progress.sh persist (compatibility mode;
# strict mode writes through progress_append.sh) and review_progress.sh
# check.
# tests/test_records_write_gate.sh fails when a script commits a
# work-plans path without records_path --write.
#
# Also exposes:
#   owning_branch_of <worktree-dir> <N>
#     The branch of a manifest's issue checkout: feature/issue-<N>, or
#     feature/issue-<N>-backport-<base> when the header records
#     backport=<base> (issue 520).
#   issue_checkout_of <worktree-dir> <N>
#     The directory issue <N>'s work and records happen in. A worktree with
#     no .worktree-repos manifest is that directory itself (workspace and
#     single-repo project worktrees write none). A manifest's issue checkout
#     is the entry on owning_branch_of's branch (or a lone "." entry, the
#     worktree itself): the owning repository, by the adapter's branch rule
#     (ros2_colcon worktree_repos names every sibling
#     feature/<repo>-issue-<N>). Refuses (stderr, return 1) when the
#     manifest's header names another issue number or no single entry is on
#     that branch. dispatch_phase.sh decides the working directory with it.
#   issue_checkout_guard <dir> <N> [<from-dir>]
#     The check records_path runs; callers use records_path or records_dir,
#     never this directly. Looks for the manifest enclosing <dir>'s
#     toplevel, then <dir>, then <from-dir> (default $PWD), the last only
#     when <dir> is in no repository or <from-dir> has the same toplevel:
#     an unrelated repository's checkout says nothing about <dir>. A <dir>
#     in no repository and under no manifest that lies in a copy
#     records_ref_file made for issue <N> (its .agent/records-ref marker)
#     is accepted without the <from-dir> look: a read of that copy from a
#     package worktree is allowed (issue 520).
#   _wpd_checkout_is_issue <toplevel> <N>
#     Whether the checkout at <toplevel> is issue <N>'s: refused on its
#     default branch (origin/HEAD's, else main or master); on a branch
#     "feature/issue-<M>[-<description>]" (case-insensitive) the branch
#     decides (M = N; an issue-*-20 folder on feature/issue-21 is issue
#     21's); for a detached HEAD or any other branch name the folder
#     decides ("issue-*-<N>", exact trailing number; a backport worktree's
#     folder, "issue-*-<M>-backport-<slug>", is refused, issue 520). No package-manifest
#     shortcut: records_path's manifest check runs before it. Returns 0 or
#     1, prints nothing; on 1 sets _WPD_WHY to the reason. Shared by rule
#     2b and records_path --write, so the two cannot drift.
#
# Caller-gotcha: prefer a bare assignment (`WORK_PLANS_DIR=$(resolve ... )
# || exit 4`) over `local WORK_PLANS_DIR=$(resolve ... )`. The `local`
# builtin's own exit status masks the command substitution's, so the
# `|| exit` never fires on failure.
#
# Rationale: see issue #147. Using `git rev-parse --show-toplevel` without a
# worktree check lets scripts silently write per-issue artifacts into `main`
# when invoked from the wrong tree. Callers source this helper to fail loudly
# instead.
# user-tier: inert -- this file only defines functions and environment
# variables; it performs no repo-affecting action, so it needs no
# registry_require_root guard (#265 PR 3, ADR-0016).

# Nearest directory at or above <dir> that holds a .worktree-repos manifest.
# Prints it and returns 0; returns 1 when there is none up to /.
_wpd_enclosing_manifest() {
    local p
    p=$(cd "$1" 2>/dev/null && pwd -P) || return 1
    while :; do
        if [ -f "$p/.worktree-repos" ]; then
            echo "$p"
            return 0
        fi
        [ "$p" = "/" ] && return 1
        p=$(dirname "$p")
    done
}

# owning_branch_of <worktree-dir> <N>: the branch issue <N>'s owning
# checkout in <worktree-dir> is on (issue 520): feature/issue-<N>-backport-
# <base> when the .worktree-repos header records backport=<base> (a package
# backport worktree), else feature/issue-<N>. The one rule issue_checkout_of
# and merge_pr.sh's package lookup and recorded-base check take the branch
# from, so the three cannot drift. A header whose backport= differs from its
# base= is refused (stderr, return 1), as by every reader of the header.
owning_branch_of() {
    local wt="${1:-}" issue="${2:-}" header bp base
    if [ -z "$wt" ] || ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: owning_branch_of: <worktree-dir> and a numeric <N> are required" >&2
        return 1
    fi
    if [ -f "$wt/.worktree-repos" ]; then
        header=$(head -n1 "$wt/.worktree-repos")
        bp=$(sed -n 's/.* backport=\([^ ]*\).*/\1/p' <<< "$header")
        if [ -n "$bp" ]; then
            base=$(sed -n 's/.* base=\([^ ]*\).*/\1/p' <<< "$header")
            if [ "$base" != "$bp" ]; then
                echo "ERROR: $wt/.worktree-repos records backport=$bp but base=${base:-(none)}; a backport's branch starts from and targets its base, so the two must agree. Remove this worktree and make the backport again with backport.sh." >&2
                return 1
            fi
            printf 'feature/issue-%s-backport-%s\n' "$issue" "$bp"
            return 0
        fi
    fi
    printf 'feature/issue-%s\n' "$issue"
}

issue_checkout_of() {
    local wt="${1:-}" issue="${2:-}" manifest header ref num own
    if [ -z "$wt" ] || ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: issue_checkout_of: <worktree-dir> and a numeric <N> are required" >&2
        return 1
    fi
    manifest="$wt/.worktree-repos"
    if [ ! -f "$manifest" ]; then
        echo "$wt"
        return 0
    fi
    header=$(head -n1 "$manifest")
    ref=$(sed -n 's/.* issue=\([^ ]*\).*/\1/p' <<< "$header")
    num="${ref##*#}"
    if [ -n "$num" ] && [ "$num" != "$issue" ]; then
        echo "ERROR: $wt is the package worktree for ${ref}, not for issue #${issue}." >&2
        return 1
    fi
    own=$(owning_branch_of "$wt" "$issue") || return 1
    local -a rels=() branches=()
    local _origin rel branch
    while IFS=$'\t' read -r _origin rel branch; do
        [ -z "$rel" ] && continue
        rels+=("$rel")
        branches+=("$branch")
    done < <(tail -n +2 "$manifest")
    # A lone "." entry (a legacy single-repo manifest) is the worktree
    # itself. Any other single entry still has to be on feature/issue-<N>: a
    # package worktree made with only a sibling repository has no owning
    # checkout, and taking its one entry would commit into the sibling.
    local pick="" i n=0
    if [ "${#rels[@]}" -eq 1 ] && [ "${rels[0]}" = "." ]; then
        pick="."
    else
        for i in "${!rels[@]}"; do
            if [ "${branches[$i]}" = "$own" ]; then
                pick="${rels[$i]}"
                n=$((n + 1))
            fi
        done
        if [ "$n" -ne 1 ]; then
            {
                echo "ERROR: the package worktree $wt (${ref:-issue #$issue}) has $n entries on $own, so its issue checkout is undecided. Entries:"
                for i in "${!rels[@]}"; do
                    echo "  ${rels[$i]} (${branches[$i]})"
                done
            } >&2
            return 1
        fi
    fi
    if [ "$pick" = "." ]; then
        echo "$wt"
    else
        echo "$wt/$pick"
    fi
}

issue_checkout_guard() {
    local dir="${1:-.}" issue="${2:-}" other="${3:-$PWD}" top="" wt="" want ref
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || top=""
    if [ -n "$top" ]; then
        wt=$(_wpd_enclosing_manifest "$top") || wt=""
    fi
    if [ -z "$wt" ]; then
        wt=$(_wpd_enclosing_manifest "$dir") || wt=""
    fi
    # A read-only copy records_ref_file made for this issue (issue 520) is
    # in no checkout, so the caller's package worktree says nothing about
    # it. Writes stay refused by records_path --write (no git checkout).
    # From a package worktree, the marker must also name the manifest's
    # repository: another repository's issue with the same number is not
    # this one's (issue 520).
    local croot=""
    if [ -z "$wt" ] && [ -z "$top" ] && croot=$(_wpd_ref_copy_root "$dir" "$issue"); then
        if _wpd_ref_marker_repo_ok "$croot" "$other" 1; then
            return 0
        fi
        echo "ERROR: refusing to read issue #${issue}'s records in the copy at $croot: $_WPD_WHY." >&2
        return 1
    fi
    if [ -z "$wt" ]; then
        local otop=""
        otop=$(git -C "$other" rev-parse --show-toplevel 2>/dev/null) || otop=""
        if [ -z "$top" ] || { [ -n "$otop" ] \
            && [ "$(cd "$otop" 2>/dev/null && pwd -P)" = "$(cd "$top" 2>/dev/null && pwd -P)" ]; }; then
            wt=$(_wpd_enclosing_manifest "$other") || wt=""
        fi
    fi
    [ -z "$wt" ] && return 0
    ref=$(head -n1 "$wt/.worktree-repos" | sed -n 's/.* issue=\([^ ]*\).*/\1/p')
    want=$(issue_checkout_of "$wt" "$issue") || {
        echo "ERROR: refusing to read or write issue #${issue}'s records inside $wt (see above)." >&2
        return 1
    }
    want=$(cd "$want" 2>/dev/null && pwd -P) || {
        echo "ERROR: refusing to read or write issue #${issue}'s records: its checkout $want (from $wt/.worktree-repos) does not exist." >&2
        return 1
    }
    if [ -n "$top" ] && [ "$(cd "$top" && pwd -P)" = "$want" ]; then
        return 0
    fi
    {
        echo "ERROR: refusing to read or write issue #${issue}'s records in ${top:-$dir}."
        echo "  That is not the issue's checkout in the package worktree for ${ref:-issue #$issue}"
        echo "  ($wt). Its records go in $want. Run from that checkout:"
        echo "    cd $want"
    } >&2
    return 1
}

# Physical absolute form of <path>: every existing component resolved,
# symlinks included (a symlinked last component too), and a missing tail
# appended as written. Fails on a "." or ".." in the missing tail, on a
# symlink chain longer than 40, on a dangling symlink (one whose target does
# not exist), or when a directory cannot be entered.
# POSIX tools only (cd -P, pwd -P, readlink with no option), so it behaves
# the same where GNU realpath -m does not exist.
_wpd_physical() {
    local p="${1:-}" rest="" base d target hops=0
    [ -n "$p" ] || return 1
    case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
    while :; do
        while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
        if [ -L "$p" ]; then
            hops=$((hops + 1))
            [ "$hops" -le 40 ] || return 1
            target=$(readlink "$p") || return 1
            case "$target" in
                /*) p="$target" ;;
                *) p="$(dirname "$p")/$target" ;;
            esac
            # A dangling link (its target does not exist) cannot be resolved.
            [ -e "$p" ] || [ -L "$p" ] || return 1
            continue
        fi
        if [ -d "$p" ]; then
            d=$(cd -P "$p" 2>/dev/null && pwd -P) || return 1
            break
        fi
        base=$(basename "$p")
        case "$base" in .|..) return 1 ;; esac
        rest="/$base$rest"
        p=$(dirname "$p")
    done
    if [ "$d" = "/" ]; then
        printf '%s\n' "${rest:-/}"
    else
        printf '%s%s\n' "$d" "$rest"
    fi
}

# Lexical absolute form of <path>: relative to $PWD, with ".", "..",
# repeated and trailing slashes removed by text alone, no symlink resolved
# (the counterpart _wpd_physical is compared against).
_wpd_lexical() {
    local p="${1:-}" part out=""
    local -a parts=() stack=()
    case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
    IFS=/ read -r -a parts <<< "$p"
    for part in "${parts[@]}"; do
        case "$part" in
            ""|.) ;;
            ..) [ "${#stack[@]}" -gt 0 ] && unset 'stack[${#stack[@]}-1]' ;;
            *) stack+=("$part") ;;
        esac
    done
    for part in "${stack[@]}"; do out="$out/$part"; done
    printf '%s\n' "${out:-/}"
}

# Nearest existing directory at or above <path> (an absolute path).
_wpd_existing_dir() {
    local p="$1"
    while [ ! -d "$p" ] && [ "$p" != "/" ]; do
        p=$(dirname "$p")
    done
    printf '%s\n' "$p"
}

# The workspace's own scripts folder, for the refusal below to tell a
# workspace issue's worktree command from a project issue's. CDPATH is
# unset for the cd: with it exported, a relative source path could go to a
# folder of that name elsewhere, and cd would print it into the capture.
_WPD_SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

# The registry helpers, for records_owner and records_home_root (issue 726).
# Sourced only when not loaded yet (the guard _ci_wait_setting.sh uses), so
# a caller that already sourced them does not read them twice; a copy of
# this file without its neighbour (a test sandbox) still loads, and the two
# functions then refuse.
if ! declare -F registry_resolve_session_dir >/dev/null 2>&1 \
        && [ -f "$_WPD_SCRIPT_DIR/_project_registry.sh" ]; then
    # shellcheck source=_project_registry.sh
    source "$_WPD_SCRIPT_DIR/_project_registry.sh"
fi

_wpd_checkout_is_issue() {
    local top="${1:-}" issue="${2:-}" branch="" def=""
    _WPD_WHY=""
    if [ -z "$top" ] || ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        _WPD_WHY="no checkout to judge"
        return 1
    fi
    branch=$(git -C "$top" branch --show-current 2>/dev/null) || branch=""
    if [ -n "$branch" ]; then
        def=$(git -C "$top" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null) || def=""
        def="${def#origin/}"
        if { [ -n "$def" ] && [ "$branch" = "$def" ]; } \
            || { [ -z "$def" ] && { [ "$branch" = main ] || [ "$branch" = master ]; }; }; then
            _WPD_WHY="it is on its default branch '$branch'"
            return 1
        fi
        # (-|$) anchors the number so feature/issue-2244 is not issue 224's.
        if [[ "${branch,,}" =~ ^feature/issue-([0-9]+)(-|$) ]]; then
            [ "${BASH_REMATCH[1]}" = "$issue" ] && return 0
            _WPD_WHY="its branch '$branch' is issue #${BASH_REMATCH[1]}'s"
            return 1
        fi
    fi
    # Worktree directory naming: issue-<slug>-<N> (worktree_create.sh). The
    # trailing -<N> match is exact, so issue-x-2244 is not issue 224's. A
    # backport worktree's folder (issue-<slug>-<M>-backport-<base-slug>,
    # issue 520) is never taken by its name: one for issue 5 and base v1-12
    # ends in -12, and a write there must not go to issue 12. Its branch,
    # matched above, is how it is the issue's.
    case "$(basename "$top")" in
        issue-*-[0-9]*-backport-*)
            if [[ "$(basename "$top")" =~ -[0-9]+-backport-.+$ ]]; then
                if [ -n "$branch" ]; then
                    _WPD_WHY="its branch '$branch' is not feature/issue-${issue}, and its folder is a backport worktree's, which is judged by its branch alone"
                else
                    _WPD_WHY="it is on a detached HEAD in a backport worktree's folder, which is judged by its branch alone"
                fi
                return 1
            fi
            ;;
    esac
    case "$(basename "$top")" in
        issue-*-"$issue") return 0 ;;
    esac
    if [ -n "$branch" ]; then
        _WPD_WHY="its branch '$branch' is not feature/issue-${issue} and its folder is not issue-*-${issue}"
    else
        _WPD_WHY="it is on a detached HEAD in a folder not named issue-*-${issue}"
    fi
    return 1
}

# The write rule of records_path --write, for the checkout holding <dir>.
_wpd_write_guard() {
    local dir="${1:-}" issue="${2:-}" top="" wt="" wt_kind="" line cur="" common="" scommon="" type="project"
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || top=""
    if [ -z "$top" ]; then
        {
            echo "ERROR: refusing to write issue #${issue}'s records in $dir: it is in no git checkout."
            echo "  A write that changes a timeline happens only in the issue's own checkout"
            echo "  (branch feature/issue-${issue}); reads are not refused."
        } >&2
        return 1
    fi
    _wpd_checkout_is_issue "$top" "$issue" && return 0
    # The issue's worktree in the same repository, when there is one.
    while IFS= read -r line; do
        case "$line" in
            "worktree "*) cur="${line#worktree }" ;;
            "branch "*)
                # The worktree on exactly feature/issue-<N> is preferred; a
                # backport one (issue 520) is named as a backport, and
                # another description only when nothing better is found.
                if [[ "${line,,}" == "branch refs/heads/feature/issue-${issue}" ]]; then
                    wt="$cur"
                    wt_kind=""
                    break
                elif [[ "${line,,}" =~ ^branch\ refs/heads/feature/issue-${issue}-backport- ]]; then
                    [ -z "$wt" ] && { wt="$cur"; wt_kind="backport"; }
                elif [[ "${line,,}" =~ ^branch\ refs/heads/feature/issue-${issue}(-|$) ]]; then
                    [ -z "$wt" ] && { wt="$cur"; wt_kind=""; }
                fi
                ;;
        esac
    done < <(git -C "$top" worktree list --porcelain 2>/dev/null)
    {
        echo "ERROR: refusing to write issue #${issue}'s records in $top: $_WPD_WHY."
        echo "  A write that changes a timeline (an entry, a commit, a ticked box) happens only in"
        echo "  the issue's own checkout: branch feature/issue-${issue}, or for a detached HEAD or"
        echo "  another branch name a folder issue-*-${issue}. Reads are not refused."
        if [ -n "$wt" ] && [ "$wt_kind" = backport ]; then
            echo "  The issue's backport worktree is $wt (its own timeline, in its backport folder)."
            echo "  Run from it, or point -C at it, when the write is for the backport:"
            echo "    cd $wt"
        elif [ -n "$wt" ]; then
            echo "  The issue's worktree is $wt. Run from it, or point -C at it:"
            echo "    cd $wt"
        else
            common=$(cd "$top" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd -P) || common=""
            if [ -n "$_WPD_SCRIPT_DIR" ]; then
                scommon=$(cd "$_WPD_SCRIPT_DIR" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd -P) || scommon=""
            fi
            [ -n "$common" ] && [ "$common" = "$scommon" ] && type="workspace"
            echo "  No worktree of this repository is on feature/issue-${issue}. Create it from the root:"
            echo "    .agent/scripts/worktree_create.sh --issue ${issue} --type ${type}"
            if [ "$type" = project ]; then
                echo "  (for an issue of a package repository in a multi-repository project:"
                echo "    --issue <owner>/<repo>#${issue})"
            fi
        fi
    } >&2
    return 1
}

records_path() {
    local write=0
    if [ "${1:-}" = "--write" ]; then
        write=1
        shift
    fi
    local path="${1:-}" from="${2:-$PWD}" gn="" gprefix="" rn="" phys gloc="" named="" top="" rel=""
    local re='^(.*/)?\.agent/work-plans/issue-([0-9]+)(/.*)?$'
    if [ -z "$path" ]; then
        echo "ERROR: records_path: a path is required" >&2
        return 1
    fi
    if [[ "$path" =~ $re ]]; then
        gn="${BASH_REMATCH[2]}"
        gprefix="${BASH_REMATCH[1]:-./}"
    fi
    phys=$(_wpd_physical "$path") || {
        echo "ERROR: refusing to use $path as an issue's records: it cannot be resolved to a physical location." >&2
        return 1
    }
    if [[ "$phys" =~ $re ]]; then
        rn="${BASH_REMATCH[2]}"
    fi
    if [ -z "$gn" ] && [ -z "$rn" ]; then
        printf '%s\n' "$path"
        return 0
    fi
    if [ -n "$gn" ] && [ -n "$rn" ] && [ "$gn" != "$rn" ]; then
        echo "ERROR: refusing to use $path: it names issue #${gn}'s records but resolves to issue #${rn}'s ($phys)." >&2
        return 1
    fi
    # Where the named records folder sits: the directory that holds its .agent.
    if [ -n "$gn" ]; then
        gloc=$(_wpd_physical "$gprefix") || {
            echo "ERROR: refusing to use $path as issue #${gn}'s records: ${gprefix} cannot be resolved." >&2
            return 1
        }
        issue_checkout_guard "$(_wpd_existing_dir "$gloc")" "$gn" "$from" || return 1
    fi
    # Where it resolves to.
    issue_checkout_guard "$(_wpd_existing_dir "$phys")" "${gn:-$rn}" "$from" || return 1
    # The write rule (issue 437), one statement: the physical file sits in
    # issue <N>'s own checkout, at the place the path names. "At the place
    # it names": inside that checkout, the path as named (made absolute and
    # lexically normalised, no symlink resolved) and the path fully resolved
    # are the same, and the named part above it resolves to the checkout.
    if [ "$write" = 1 ]; then
        _wpd_write_guard "$(_wpd_existing_dir "$phys")" "${gn:-$rn}" || return 1
        named=$(_wpd_lexical "$path")
        top=$(git -C "$(_wpd_existing_dir "$phys")" rev-parse --show-toplevel 2>/dev/null) || top=""
        [ -n "$top" ] && top=$(cd -P "$top" 2>/dev/null && pwd -P) || top=""
        rel="${phys#"$top"/}"
        if [ -z "$top" ] || [ "$rel" = "$phys" ] || [ "${named%/"$rel"}" = "$named" ] \
            || [ "$(_wpd_physical "${named%/"$rel"}")" != "$top" ]; then
            {
                echo "ERROR: refusing to write issue #${gn:-$rn}'s records through $path: it resolves to"
                echo "  $phys, not to the place it names ($named)."
                echo "  A write that changes a timeline goes to the file at the place its path names, in"
                echo "  the issue's own checkout: a symlink on the way would put the write in one place"
                echo "  and the commit in another. Reads are not refused."
            } >&2
            return 1
        fi
    fi
    printf '%s\n' "$path"
}

# THE records lookup (issue 393): the one place that says where issue <N>'s
# records live for a session in <dir>. Every caller that builds the path
# asks it, through records_dir / records_file (or resolve_work_plans_dir),
# never by writing out <top>/.agent/work-plans/issue-<N> itself.
records_root() {
    local issue="${1:-}" dir="${2:-.}" top
    if ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: records_root: a numeric issue number is required (got '${issue}')" >&2
        return 1
    fi
    # Today the answer is <dir>'s git toplevel for every project: the only
    # records combination stored is (location, tracking) = (project,
    # project) (_project_registry.sh refuses the others until the settings
    # are honoured). Reading a project's records settings from the registry
    # comes with honouring them (issue 393, second pull request), here and
    # nowhere else.
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || {
        echo "ERROR: records_root: '$dir' is not inside a git repository" >&2
        return 1
    }
    printf '%s\n' "$top"
}

# records_backport_sub <N> <branch>: the backport subfolder a branch's
# timeline lives in, from the branch name alone (no git call), printed as
# "/backport-<slug>", or nothing for every other branch (issue 520). The
# backport form is feature/issue-<N>-backport-<base> with a non-empty
# <base>; the prefix is matched without regard to ASCII case (as
# feature/ISSUE-<N>-... is), at its fixed length. The form is reserved: an
# ordinary branch description must not start with backport-.
# <slug> is <base> in ASCII lower case with every / written ~, so the
# folder is the same on every file system (a case-insensitive one would
# merge Jazzy and jazzy anyway) and two bases never share one: git allows
# no ~ in a branch name, so ros/jazzy (backport-ros~jazzy) and ros-jazzy
# (backport-ros-jazzy) stay apart. records_dir and merge_pr.sh's gate both
# take the folder from here.
records_backport_sub() {
    local issue="${1:-}" branch="${2:-}" prefix base
    [[ "$issue" =~ ^[0-9]+$ ]] || return 0
    prefix="feature/issue-${issue}-backport-"
    [ "${#branch}" -gt "${#prefix}" ] || return 0
    [ "$(LC_ALL=C tr 'A-Z' 'a-z' <<< "${branch:0:${#prefix}}")" = "$prefix" ] || return 0
    base=$(LC_ALL=C tr 'A-Z' 'a-z' <<< "${branch:${#prefix}}")
    printf '/backport-%s\n' "${base//\//\~}"
}

records_dir() {
    local issue="${1:-}" dir="${2:-.}" root branch="" sub=""
    if ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: records_dir: a numeric issue number is required (got '${issue}')" >&2
        return 1
    fi
    root=$(records_root "$issue" "$dir") || return 1
    # A backport branch (issue 520), feature/issue-<N>-backport-<base>,
    # keeps its own timeline in a subfolder of the issue's folder
    # (records_backport_sub names it): every writer keeps writing
    # progress.md, and the file cannot collide with the source branch's
    # issue-<N>/progress.md when one branch later merges into the other.
    # Every other branch (a detached HEAD included): the issue's folder
    # itself.
    branch=$(git -C "$root" branch --show-current 2>/dev/null) || branch=""
    sub=$(records_backport_sub "$issue" "$branch")
    _wpd_refuse_link_on_way records_dir "$issue" "$root" "$root/.agent/work-plans/issue-$issue$sub" || return 1
    records_path "$root/.agent/work-plans/issue-$issue$sub" "$dir"
}

# The issue's own folder, issue-<N>, on any branch (a backport branch
# included): where the source branch keeps the timeline a backport is made
# from. records_ref_file reads origin's refs at this path; every timeline
# read and write of the session's own branch goes through records_dir.
records_issue_dir() {
    local issue="${1:-}" dir="${2:-.}" root
    if ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: records_issue_dir: a numeric issue number is required (got '${issue}')" >&2
        return 1
    fi
    root=$(records_root "$issue" "$dir") || return 1
    records_path "$root/.agent/work-plans/issue-$issue" "$dir"
}

records_file() {
    local issue="${1:-}" kind="${2:-}" dir="${3:-.}" rdir root
    case "$kind" in
        plan|progress) ;;
        *)
            echo "ERROR: records_file: the kind must be plan or progress (got '${kind}')" >&2
            return 1
            ;;
    esac
    rdir=$(records_dir "$issue" "$dir") || return 1
    root=$(records_root "$issue" "$dir") || return 1
    _wpd_refuse_link_on_way records_file "$issue" "$root" "$rdir/$kind.md" || return 1
    records_path "$rdir/$kind.md" "$dir"
}

# The records fallback (issue 520): a read-only copy of issue <N>'s plan or
# progress file from a ref of origin, for a caller that asks for it. No
# default read goes through it: records_file and every caller of it are
# unchanged. Runs in a subshell with git's location variables and CDPATH
# unset, as records_owner does.
records_ref_file() (
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR CDPATH
    _wpd_records_ref_file "$@"
)

# The marker a copy's root holds, so the records gate can tell a copy made
# here from a stray folder (issue_checkout_guard reads it).
_WPD_REF_MARKER=".agent/records-ref"

# The first symbolic link on the way from <top> to <path> under it (each
# folder below <top>, then the file), printed relative to <top>. Returns 1
# when there is none or <path> is not under <top>.
_wpd_link_on_way() {
    local top="${1:-}" path="${2:-}" rel acc="" part
    case "$path" in
        "$top"/*) rel="${path#"$top"/}" ;;
        *) return 1 ;;
    esac
    local -a parts
    IFS=/ read -ra parts <<< "$rel"
    for part in "${parts[@]}"; do
        [ -n "$part" ] || continue
        acc+="${acc:+/}$part"
        if [ -L "$top/$acc" ]; then
            printf '%s\n' "$acc"
            return 0
        fi
    done
    return 1
}

# The one symlink rule of the records lookup (issue 520): issue <N>'s
# timeline is read and written at the place its path names in the
# checkout, so a symbolic link on the way from the checkout's top folder
# <top> to <path> (the .agent folders, the issue's or backport folder, the
# file) is refused: a backport-<slug> folder linked to the issue's own
# folder would otherwise route the backport by its source timeline.
# records_dir, records_file (so records_file.sh, resolve_work_plans_dir and
# records_ref_file's local step) and merge_pr.sh's gate all apply it here.
# Prints the refusal on stderr (prefixed with <who>) and returns 1.
_wpd_refuse_link_on_way() {
    local who="${1:-}" issue="${2:-}" top="${3:-}" path="${4:-}" link
    link=$(_wpd_link_on_way "$top" "$path") || return 0
    {
        echo "ERROR: $who: $link in $top is a symlink, so issue #${issue}'s timeline is not read or written through it."
        echo "  A timeline is read and written at the place its path names in the checkout, never through a"
        echo "  link (a backport folder linked to the issue's folder would read as the source timeline)."
        echo "  Replace the link with the folder or file itself."
    } >&2
    return 1
}

# The root of a copy made by records_ref_file for issue <N> that encloses
# <dir> (a directory in no git checkout): the nearest directory at or above
# it holding the marker, whose issue field is <N>, when <dir> is that root
# itself or its .agent/work-plans/issue-<N> or below. Prints it, or
# returns 1.
_wpd_ref_copy_root() {
    local p d issue="${2:-}" line
    d=$(cd -- "${1:-}" 2>/dev/null && pwd -P) || return 1
    p="$d"
    while :; do
        if [ -f "$p/$_WPD_REF_MARKER" ]; then
            line=$(head -n1 "$p/$_WPD_REF_MARKER" 2>/dev/null) || return 1
            # Only the issue's own records folder under the copy's root.
            case " $line " in
                *" issue=$issue "*)
                    case "$d/" in
                        "$p/" | "$p/.agent/work-plans/issue-$issue/"*) echo "$p"; return 0 ;;
                    esac ;;
            esac
            return 1
        fi
        [ "$p" = "/" ] && return 1
        p=$(dirname "$p")
    done
}

# Origin's URL as the binding hashes it (issue 520): the user and password
# part of a <scheme>://<userinfo>@<host> URL dropped (a token in an https
# URL is not part of which repository it is), and a local path (no colon,
# or a slash before the first colon, as git reads it) made absolute against
# the checkout's top folder, where git resolves it; an existing folder is
# taken with its symbolic links resolved. Anything else is kept as written.
_wpd_origin_url_key() {
    local dir="${1:-.}" url="${2:-}" top rest abs
    case "$url" in
        *://*@*)
            rest="${url#*://}"
            case "${rest%%/*}" in
                *@*) url="${url%%://*}://${rest#*@}" ;;
            esac
            printf '%s\n' "$url"
            return 0 ;;
        *://*) printf '%s\n' "$url"; return 0 ;;
    esac
    case "${url%%:*}" in
        "$url" | */*) ;;            # no colon, or a slash before it: a path
        *) printf '%s\n' "$url"; return 0 ;;   # host:path (scp form)
    esac
    case "$url" in
        /*) printf '%s\n' "$url"; return 0 ;;
    esac
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) \
        || top=$(cd -- "$dir" 2>/dev/null && pwd -P) || top="$dir"
    if abs=$(cd -- "$top" 2>/dev/null && cd -- "$url" 2>/dev/null && pwd -P); then
        printf '%s\n' "$abs"
    else
        printf '%s/%s\n' "$top" "$url"
    fi
}

# The SHA-256 of stdin in hex, whatever the repository's object format
# (sha256sum, else shasum -a 256). Returns 1 when neither is installed.
_wpd_sha256() {
    local h
    if command -v sha256sum >/dev/null 2>&1; then
        h=$(sha256sum) || return 1
    elif command -v shasum >/dev/null 2>&1; then
        h=$(shasum -a 256) || return 1
    else
        return 1
    fi
    printf '%s\n' "${h%% *}"
}

# The binding a copy's marker carries for an origin that names no GitHub
# repository (issue 520): "origin-" and the SHA-256 of origin's URL as
# _wpd_origin_url_key gives it, so a copy made from one such origin never
# passes for another's issue of the same number, and the same origin gives
# the same binding with or without a token, from any folder of the
# checkout and in a repository of either object format. "none" with no
# origin remote. Returns 1 when no SHA-256 tool is installed.
_wpd_origin_binding() {
    local url key h
    url=$(git -C "${1:-.}" remote get-url origin 2>/dev/null) || url=""
    if [ -z "$url" ]; then
        echo none
        return 0
    fi
    key=$(_wpd_origin_url_key "${1:-.}" "$url")
    h=$(printf '%s' "$key" | _wpd_sha256) || {
        echo "ERROR: neither sha256sum nor shasum is installed, so origin's URL cannot be hashed for a records copy's binding." >&2
        return 1
    }
    printf 'origin-%s\n' "$h"
}

# The repository whose records a session in <dir> keeps, asked of no
# service: the enclosing package worktree's manifest header
# (issue=<owner/repo>#<N>), else origin's GitHub slug, else origin's
# binding (_wpd_origin_binding), else "none" (no origin). Sets _WPD_REPO
# to it and _WPD_REPO_FROM to "manifest <path>", "origin", "origin (no
# GitHub repository)" or "none" (for messages); prints nothing.
_wpd_records_repo() {
    local dir="${1:-.}" wt="" hdr="" url="" slug=""
    _WPD_REPO="none"
    _WPD_REPO_FROM="none"
    if wt=$(_wpd_enclosing_manifest "$dir"); then
        _WPD_REPO_FROM="manifest $wt/.worktree-repos"
        hdr=$(head -n1 "$wt/.worktree-repos" 2>/dev/null | sed -n 's/.* issue=\([^ ]*\).*/\1/p')
        case "$hdr" in
            */*#*) _WPD_REPO="${hdr%#*}" ;;
        esac
        return 0
    fi
    url=$(git -C "$dir" remote get-url origin 2>/dev/null) || url=""
    if [ -n "$url" ] && [ -f "$_WPD_SCRIPT_DIR/_issue_helpers.sh" ]; then
        # shellcheck source=_issue_helpers.sh
        slug=$(source "$_WPD_SCRIPT_DIR/_issue_helpers.sh" && extract_gh_slug "$url") || slug=""
    fi
    if [ -n "$slug" ]; then
        _WPD_REPO="$slug"
        _WPD_REPO_FROM="origin"
    elif [ -n "$url" ]; then
        _WPD_REPO=$(_wpd_origin_binding "$dir")
        _WPD_REPO_FROM="origin (no GitHub repository)"
    fi
}

# Whether the marker at <copy-root> names the repository a session in
# <from-dir> keeps records for (issue 520). The marker's repo= field must
# equal _wpd_records_repo (case ignored); from a package worktree, a marker
# with repo=none or with no repo= field (the first marker form) is refused,
# since nothing then ties the copy to the manifest's repository. With
# <pkg-only> 1 (the records gate's reads) a <from-dir> in no package
# worktree is not judged: a read from any other checkout is allowed, as
# before. With 0 (next --read-from) it is: the marker must name origin's
# repository, or origin's binding when origin names no GitHub repository.
# repo=none (bound to nothing) is refused either way.
# Returns 0, or 1 with the reason in _WPD_WHY.
_wpd_ref_marker_repo_ok() {
    local root="${1:-}" from="${2:-.}" pkgonly="${3:-0}" line mrepo="" want pkg=0
    _WPD_WHY=""
    line=$(head -n1 "$root/$_WPD_REF_MARKER" 2>/dev/null) || line=""
    case " $line " in
        *" repo="*) mrepo=$(sed -n 's/.* repo=\([^ ]*\).*/\1/p' <<< " $line ") ;;
    esac
    _wpd_records_repo "$from"
    want="$_WPD_REPO"
    case "$_WPD_REPO_FROM" in manifest*) pkg=1 ;; esac
    [ "$pkg" = 0 ] && [ "$pkgonly" = 1 ] && return 0
    if [ -z "$mrepo" ]; then
        _WPD_WHY="its marker $root/$_WPD_REF_MARKER names no repository (repo=), so it cannot be tied to ${want} (from $_WPD_REPO_FROM); make a new copy with records_ref_file"
        return 1
    fi
    if [ "${mrepo,,}" = none ]; then
        _WPD_WHY="its marker is bound to no repository or origin (repo=none), so it cannot be tied to ${want} (from $_WPD_REPO_FROM); make a new copy with records_ref_file"
        return 1
    fi
    if [ "${mrepo,,}" != "${want,,}" ]; then
        _WPD_WHY="its marker names repository $mrepo, but this checkout's records are ${want}'s (from $_WPD_REPO_FROM)"
        return 1
    fi
    return 0
}

# records_ref_check <copy> <N> [<from-dir>]: whether <copy> is a copy
# records_ref_file made of issue <N>'s plan.md or progress.md for the
# repository a session in <from-dir> (default .) keeps records for: a
# regular file at <root>/.agent/work-plans/issue-<N>/<kind>.md whose
# <root>'s marker names issue <N> and that repository
# (_wpd_ref_marker_repo_ok, strict). Prints the marker's ref
# (origin/<ref>) and returns 0, or returns 1 with the reason on stderr.
# No gh call and no fetch: dispatch_phase.sh next --read-from uses it.
records_ref_check() {
    local copy="${1:-}" issue="${2:-}" from="${3:-.}" d root line ref
    if [ -z "$copy" ] || ! [[ "$issue" =~ ^[0-9]+$ ]]; then
        echo "ERROR: records_ref_check: usage: records_ref_check <copy> <N> [<from-dir>]" >&2
        return 1
    fi
    if [ ! -f "$copy" ] || [ -L "$copy" ]; then
        echo "ERROR: $copy is not a copy of issue #${issue}'s records: no such regular file." >&2
        return 1
    fi
    d=$(cd -- "$(dirname "$copy")" 2>/dev/null && pwd -P) || {
        echo "ERROR: $copy is not a copy of issue #${issue}'s records: its folder cannot be entered." >&2
        return 1
    }
    if ! root=$(_wpd_ref_copy_root "$d" "$issue") \
        || [ "$d" != "$root/.agent/work-plans/issue-$issue" ]; then
        echo "ERROR: $copy is not a copy records_ref_file made of issue #${issue}'s records (no marker for issue #${issue} at the root of its .agent/work-plans/issue-${issue} folder)." >&2
        return 1
    fi
    case "$(basename "$copy")" in
        plan.md|progress.md) ;;
        *)
            echo "ERROR: $copy is not issue #${issue}'s plan.md or progress.md." >&2
            return 1 ;;
    esac
    if ! _wpd_ref_marker_repo_ok "$root" "$from" 0; then
        echo "ERROR: refusing the copy $copy of issue #${issue}'s records: $_WPD_WHY." >&2
        return 1
    fi
    line=$(head -n1 "$root/$_WPD_REF_MARKER")
    ref=$(sed -n 's/.* ref=\(origin\/[^ ][^ ]*\).*/\1/p' <<< " $line ")
    if [ -z "$ref" ]; then
        echo "ERROR: the marker of the copy $copy names no ref (ref=origin/<branch>, with a branch)." >&2
        return 1
    fi
    printf '%s\n' "$ref"
}

_wpd_rrf_usage() {
    echo "ERROR: records_ref_file: usage: records_ref_file <N> plan|progress --into <dir> [<from-dir>]${1:+ ($1)}" >&2
    return 1
}

_wpd_records_ref_file() {
    local issue="" kind="" into="" from="." pos=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --into)
                [ $# -ge 2 ] || { _wpd_rrf_usage "--into needs a directory"; return 1; }
                into="$2"; shift 2 ;;
            -*) _wpd_rrf_usage "unknown option $1"; return 1 ;;
            *)
                pos=$((pos + 1))
                case "$pos" in
                    1) issue="$1" ;;
                    2) kind="$1" ;;
                    3) from="$1" ;;
                    *) _wpd_rrf_usage "too many arguments"; return 1 ;;
                esac
                shift ;;
        esac
    done
    [[ "$issue" =~ ^[1-9][0-9]*$ ]] || { _wpd_rrf_usage "a numeric issue number is required (got '$issue')"; return 1; }
    case "$kind" in
        plan|progress) ;;
        *) _wpd_rrf_usage "the kind must be plan or progress (got '$kind')"; return 1 ;;
    esac
    [ -n "$into" ] || { _wpd_rrf_usage "--into <dir> is required: the caller makes it (mktemp -d) and removes it"; return 1; }
    into=$(cd -- "$into" 2>/dev/null && pwd -P) || {
        echo "ERROR: records_ref_file: --into '$into' is not a directory" >&2
        return 1
    }
    if git -C "$into" rev-parse --show-toplevel >/dev/null 2>&1; then
        echo "ERROR: records_ref_file: --into $into is inside a git checkout; a copy there would read as that checkout's records. Use a folder made by mktemp -d." >&2
        return 1
    fi
    local wtroot=""
    if wtroot=$(_wpd_enclosing_manifest "$into"); then
        echo "ERROR: records_ref_file: --into $into is inside the package worktree $wtroot; the records gate would refuse every read of a copy there. Use a folder made by mktemp -d." >&2
        return 1
    fi
    local rel="" idir="" local_path top
    # An empty folder only: anything already there (a copy, or an .agent
    # that is a symbolic link) could be written through or read as the copy.
    if [ -n "$(ls -A -- "$into" 2>/dev/null)" ] || [ ! -r "$into" ]; then
        echo "ERROR: records_ref_file: --into $into is not an empty folder (it may already hold a copy); pass a new folder (mktemp -d)." >&2
        return 1
    fi

    # 1. This checkout's own timeline (records_file: on a backport branch,
    # its backport-<slug> folder) has the file: nothing is fetched.
    # A symbolic link on the way from the checkout's top folder (the .agent
    # folders, the issue's or backport folder, the file) could put another
    # timeline there, such as a backport folder linked to the issue's own
    # folder and its source timeline: refused, as the merge gate refuses it.
    # records_file refuses it (_wpd_refuse_link_on_way).
    local_path=$(records_file "$issue" "$kind" "$from") || return 1
    if [ -f "$local_path" ]; then
        printf 'local\t%s\n' "$local_path"
        return 0
    fi
    top=$(git -C "$from" rev-parse --show-toplevel 2>/dev/null) || {
        echo "ERROR: records_ref_file: $from is in no git checkout, so there is no origin to read issue #${issue}'s $kind.md from." >&2
        return 1
    }
    # On origin's refs the file is read where the source branch keeps it:
    # the issue's own folder (records_issue_dir), never a backport folder.
    idir=$(records_issue_dir "$issue" "$from") || return 1
    rel="${idir#"$top"/}/$kind.md"
    if [ "$rel" != ".agent/work-plans/issue-$issue/$kind.md" ]; then
        echo "ERROR: records_ref_file: issue #${issue}'s records folder $idir is not .agent/work-plans/issue-${issue} under $top, so no ref's path for it is known." >&2
        return 1
    fi

    if ! declare -F wt_bounded_git >/dev/null 2>&1; then
        if [ ! -f "$_WPD_SCRIPT_DIR/_worktree_helpers.sh" ]; then
            echo "ERROR: records_ref_file: $_WPD_SCRIPT_DIR/_worktree_helpers.sh is missing" >&2
            return 1
        fi
        # shellcheck source=_worktree_helpers.sh
        source "$_WPD_SCRIPT_DIR/_worktree_helpers.sh"
    fi

    # 2. Origin, asked now: ls-remote names its default branch and that
    # branch's tip, the one branch is fetched by name (no other branch, so
    # the clone's own refspec decides which origin/* refs a fetch updates),
    # and the file is read at the tip ls-remote gave, never at a local
    # origin/<ref>, which may be stale or name a branch origin deleted.
    # Unreachable is exit 4, never "not found".
    local url="" err="" rc=0 why="" def="" defsha="" line
    url=$(git -C "$top" remote get-url origin 2>/dev/null) || url=""
    # Shown in messages: a URL's user and password part (an HTTPS token) is
    # dropped. extract_gh_slug reads the slug without it.
    url=$(printf '%s' "$url" | sed -E 's#^([A-Za-z][A-Za-z0-9+.-]*://)[^/@]*@#\1#')
    if [ -z "$url" ]; then
        echo "ERROR: records_ref_file: issue #${issue}'s $kind.md is not in $top, and there is no origin remote to read it from." >&2
        return 4
    fi
    # The repository that owns issue <N>, from issue_repo.sh, asked before
    # anything is read: in a package worktree it is the manifest's
    # repository, which origin may only be a fork of, and a fork's branches
    # are not that repository's records. Origin must be it (case ignored),
    # or nothing is read. No GitHub repository (exit 4): the default branch
    # is still read, and step 3 says why it stops there. gh not answering
    # (exit 5, which happens exactly when gh must tell which repository
    # this is, as for a fork origin with an upstream remote) or timing out:
    # nothing is read, since origin may be a fork (exit 4).
    local repo="" irc=0 ierr="" errf oslug="" bind=""
    local -a ibound=()
    command -v timeout >/dev/null 2>&1 && ibound=(timeout -k 5 "$(wt_fetch_limit)")
    errf=$(mktemp) || return 1
    repo=$(cd -- "$top" && ${ibound[@]+"${ibound[@]}"} bash "$_WPD_SCRIPT_DIR/issue_repo.sh" "$issue" 2>"$errf") || irc=$?
    ierr=$(cat "$errf"); rm -f "$errf"
    if [ "$irc" -eq 124 ] || [ "$irc" -eq 137 ]; then
        irc=5
        ierr="issue_repo.sh timed out after $(wt_fetch_limit)s asking gh which repository this checkout is"
    fi
    case "$irc" in
        0)
            # shellcheck source=_issue_helpers.sh
            oslug=$(source "$_WPD_SCRIPT_DIR/_issue_helpers.sh" && extract_gh_slug "$url") || oslug=""
            if [ "${oslug,,}" != "${repo,,}" ]; then
                echo "ERROR: records_ref_file: issue #${issue} belongs to $repo, but this checkout's origin ($url) is ${oslug:-not that repository}; its branches may be a fork's, so issue #${issue}'s $kind.md was not looked up. Run it from a checkout whose origin is $repo." >&2
                return 1
            fi ;;
        4) repo="" ;;
        5)
            echo "ERROR: records_ref_file: GitHub could not be asked which repository owns issue #${issue} (${ierr:-gh gave no answer}); origin ($url) may be a fork's, so issue #${issue}'s $kind.md was not looked up on any ref." >&2
            return 4 ;;
        *)
            [ -n "$ierr" ] && printf '%s\n' "$ierr" >&2
            echo "ERROR: records_ref_file: issue_repo.sh refused (exit $irc), so issue #${issue}'s $kind.md was not looked up." >&2
            return 1 ;;
    esac
    err=$(wt_bounded_git -C "$top" ls-remote --symref origin HEAD 2>&1) || rc=$?
    if [ "$rc" -ne 0 ]; then
        why=$(wt_fetch_why "$rc" "$err")
        echo "ERROR: records_ref_file: origin ($url) could not be reached: $why. Issue #${issue}'s $kind.md was not looked up on any ref." >&2
        return 4
    fi
    while IFS= read -r line; do
        if [[ "$line" =~ ^ref:\ refs/heads/([^[:space:]]+)[[:space:]]+HEAD$ ]]; then
            def="${BASH_REMATCH[1]}"
        elif [[ "$line" =~ ^([0-9a-f]{40,64})[[:space:]]+HEAD$ ]]; then
            defsha="${BASH_REMATCH[1]}"
        fi
    done <<< "$err"
    # No default branch: nothing is fetched.
    if [ -z "$def" ] || [ -z "$defsha" ]; then
        echo "ERROR: records_ref_file: origin ($url) names no default branch (HEAD), so its records were not looked up." >&2
        return 4
    fi
    _wpd_rrf_fetch "$top" "$def" "$defsha" "$url" "$issue" "$kind" || return 4
    local -a tried=("origin/$def")
    local hf=0
    _wpd_rrf_has_file "$top" "$defsha" "$rel" "$def" || hf=$?
    case "$hf" in
        0)
            bind=$(_wpd_rrf_binding "$top" "$repo") || return 4
            _wpd_rrf_copy "$top" "$def" "$defsha" "$rel" "$issue" "$into" "$bind"; return ;;
        2) return 1 ;;
        4) return 4 ;;
    esac

    # 3. The base of issue <N>'s merged pull request, asked of GitHub with
    # the repository issue_repo.sh named. No GitHub repository: only the
    # default branch was searched (exit 3, saying so).
    if [ "$irc" -eq 4 ]; then
        echo "records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}; this checkout names no GitHub repository, so no merged pull request's base was looked up." >&2
        return 3
    fi
    # The pull requests GitHub records as closing issue <N> (a closing
    # keyword or a link in the sidebar), asked of the issue itself, not
    # found by a text search: only a merged one of this repository counts,
    # and the newest merged wins. A list GitHub pages past its first 100 is
    # not read as complete (exit 4).
    local json="" grc=0 gerr="" base="" prc=0
    local -a bound=()
    command -v timeout >/dev/null 2>&1 && bound=(timeout -k 5 "$(wt_fetch_limit)")
    errf=$(mktemp) || return 1
    json=$(GH_PROMPT_DISABLED=1 ${bound[@]+"${bound[@]}"} gh api graphql --hostname github.com \
        -f owner="${repo%%/*}" -f name="${repo#*/}" -F number="$issue" \
        -f query='query($owner: String!, $name: String!, $number: Int!) { repository(owner: $owner, name: $name) { nameWithOwner issue(number: $number) { closedByPullRequestsReferences(first: 100, includeClosedPrs: true) { pageInfo { hasNextPage } nodes { number baseRefName merged mergedAt repository { nameWithOwner } } } } } }' \
        </dev/null 2>"$errf") || grc=$?
    gerr=$(cat "$errf"); rm -f "$errf"
    # A definite "no such issue" (issue 520): GitHub names the repository
    # asked about (nameWithOwner equal to it, case ignored) and every error
    # is the issue-level NOT_FOUND (type NOT_FOUND, path
    # ["repository","issue"]), as for a number that is a pull request or
    # was never used. gh prints that body and exits 1, and only that is
    # read so: gh exiting otherwise, an answer with no "issue" key (null
    # only when GitHub writes it), a repository-level NOT_FOUND, any other
    # error, or an answer that is not that JSON stays exit 4 below.
    if [ "$grc" -eq 1 ] && printf '%s' "$json" | REPO="$repo" python3 -I -c '
import json, os, sys
try:
    doc = json.loads(sys.stdin.read())
except ValueError:
    sys.exit(1)
if not isinstance(doc, dict):
    sys.exit(1)
errs = doc.get("errors")
data = doc.get("data")
if not isinstance(errs, list) or not errs or not isinstance(data, dict):
    sys.exit(1)
repo_obj = data.get("repository")
if not isinstance(repo_obj, dict) or "issue" not in repo_obj or repo_obj["issue"] is not None:
    sys.exit(1)
name = repo_obj.get("nameWithOwner")
if not isinstance(name, str) or name.lower() != os.environ["REPO"].lower():
    sys.exit(1)
for e in errs:
    if not isinstance(e, dict) or e.get("type") != "NOT_FOUND" or e.get("path") != ["repository", "issue"]:
        sys.exit(1)
sys.exit(0)
'; then
        echo "records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}, and GitHub has no issue #${issue} in $repo (NOT_FOUND: a pull request's number, or never used)." >&2
        return 3
    fi
    if [ "$grc" -ne 0 ]; then
        gerr="${gerr%%$'\n'*}"
        echo "ERROR: records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}, and GitHub could not be asked which pull requests of $repo close issue #${issue} (gh exit $grc${gerr:+: $gerr})." >&2
        return 4
    fi
    base=$(printf '%s' "$json" | REPO="$repo" python3 -I -c '
import json, os, sys
repo = os.environ["REPO"].lower()
try:
    doc = json.load(sys.stdin)
except ValueError:
    sys.exit(2)
try:
    refs = doc["data"]["repository"]["issue"]["closedByPullRequestsReferences"]
    nodes = refs["nodes"]
    more = refs["pageInfo"]["hasNextPage"]
except (TypeError, KeyError):
    sys.exit(2)
def node_ok(pr):
    # The fields GitHub always gives: anything else is not its answer.
    if not isinstance(pr, dict):
        return False
    repo_obj = pr.get("repository")
    return (isinstance(pr.get("merged"), bool)
            and isinstance(pr.get("baseRefName"), str)
            and (pr.get("mergedAt") is None or isinstance(pr.get("mergedAt"), str))
            and isinstance(repo_obj, dict)
            and isinstance(repo_obj.get("nameWithOwner"), str))
if not isinstance(nodes, list) or not all(node_ok(pr) for pr in nodes):
    sys.exit(2)
if not isinstance(more, bool):
    sys.exit(2)
if more:
    sys.exit(5)
best = None
for pr in nodes:
    name = pr["repository"]["nameWithOwner"].lower()
    if pr["merged"] and name == repo and pr["baseRefName"]:
        if best is None or (pr["mergedAt"] or "") > (best["mergedAt"] or ""):
            best = pr
if best:
    print(best["baseRefName"])
') || prc=$?
    case "$prc" in
        0) ;;
        5)
            echo "ERROR: records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}, and more than 100 pull requests of $repo are linked to issue #${issue}; the newest merged one cannot be told from the first page." >&2
            return 4 ;;
        *)
            echo "ERROR: records_ref_file: GitHub's answer for issue #${issue}'s closing pull requests in $repo is not the expected JSON (no issue, a pull request without its fields, or no true/false for a further page)." >&2
            return 4 ;;
    esac
    if [ -z "$base" ]; then
        echo "records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}, and no merged pull request of $repo closes issue #${issue}." >&2
        return 3
    fi
    if [ "$base" = "$def" ]; then
        echo "records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}, the base of its newest merged pull request." >&2
        return 3
    fi
    tried+=("origin/$base")
    # The base's tip, asked of origin now: a branch origin deleted is gone
    # (exit 3) even when this clone still holds a stale origin/<base>.
    local basesha="" want="refs/heads/$base"
    rc=0
    err=$(wt_bounded_git -C "$top" ls-remote origin "$want" 2>&1) || rc=$?
    if [ "$rc" -ne 0 ]; then
        why=$(wt_fetch_why "$rc" "$err")
        echo "ERROR: records_ref_file: origin ($url) could not be asked for branch '$base': $why. Issue #${issue}'s $kind.md is not on origin/$def; origin/$base was not looked up." >&2
        return 4
    fi
    while IFS= read -r line; do
        if [[ "$line" =~ ^([0-9a-f]{40,64})[[:space:]]+(.+)$ ]] && [ "${BASH_REMATCH[2]}" = "$want" ]; then
            basesha="${BASH_REMATCH[1]}"
        fi
    done <<< "$err"
    if [ -z "$basesha" ]; then
        echo "records_ref_file: issue #${issue}'s $kind.md is not on origin/$def, and origin has no branch '$base' (the base of its newest merged pull request)." >&2
        return 3
    fi
    _wpd_rrf_fetch "$top" "$base" "$basesha" "$url" "$issue" "$kind" || return 4
    hf=0
    _wpd_rrf_has_file "$top" "$basesha" "$rel" "$base" || hf=$?
    case "$hf" in
        0)
            bind=$(_wpd_rrf_binding "$top" "$repo") || return 4
            _wpd_rrf_copy "$top" "$base" "$basesha" "$rel" "$issue" "$into" "$bind"; return ;;
        2) return 1 ;;
        4) return 4 ;;
    esac
    echo "records_ref_file: issue #${issue}'s $kind.md is not on ${tried[*]}." >&2
    return 3
}

# Fetch origin's branch <branch> by name, so the commit <sha> ls-remote
# gave is here to read. No destination is given: the clone's own refspec
# decides whether a remote-tracking ref is updated (a single-branch clone
# gains no origin/* ref for another branch). Returns 1 with the reason on
# stderr when the fetch fails or <sha> is still missing (origin moved the
# branch to a commit that does not hold it, between the two asks).
_wpd_rrf_fetch() {
    local top="$1" branch="$2" sha="$3" url="$4" issue="$5" kind="$6" err rc=0 why
    err=$(wt_bounded_git -C "$top" fetch --quiet --no-tags origin "refs/heads/$branch" 2>&1 >/dev/null) || rc=$?
    if [ "$rc" -ne 0 ]; then
        why=$(wt_fetch_why "$rc" "$err")
        echo "ERROR: records_ref_file: fetching branch '$branch' from origin ($url) failed: $why. Issue #${issue}'s $kind.md was not looked up on origin/$branch." >&2
        return 1
    fi
    if ! GIT_NO_REPLACE_OBJECTS=1 git -C "$top" cat-file -e "$sha^{commit}" 2>/dev/null; then
        echo "ERROR: records_ref_file: origin's branch '$branch' moved while it was read (commit $sha is no longer on it); try again." >&2
        return 1
    fi
}

# The repo= binding a copy's marker carries: <repo> (the repository
# issue_repo.sh named) when given, else origin's binding
# (_wpd_origin_binding). Returns 1, with the missing tool named on stderr,
# when origin's URL cannot be hashed, so the caller writes nothing rather
# than a copy bound to "none".
_wpd_rrf_binding() {
    local top="$1" repo="$2" bind
    if [ -n "$repo" ]; then
        printf '%s\n' "$repo"
        return 0
    fi
    bind=$(_wpd_origin_binding "$top") || {
        echo "ERROR: records_ref_file: the copy was not written, since its marker could not be bound to origin (install sha256sum or shasum)." >&2
        return 1
    }
    printf '%s\n' "$bind"
}

# Write the copy at <into>/<rel> from commit <sha> of origin/<ref>,
# read-only, with the marker at <into> ("issue=<N> repo=<binding>
# ref=origin/<ref> commit=<sha>": the repository issue_repo.sh named, or
# origin's binding (_wpd_origin_binding) when the checkout names no GitHub
# repository), and print
# "origin/<ref><TAB><copy>".
# Refuses an <into> that already holds one (checked empty up front; this
# check stays for a folder filled since).
_wpd_rrf_copy() {
    local top="$1" ref="$2" sha="$3" rel="$4" issue="$5" into="$6" repo="${7:-none}" dest
    dest="$into/$rel"
    if [ -e "$dest" ] || [ -e "$into/$_WPD_REF_MARKER" ]; then
        echo "ERROR: records_ref_file: $into already holds a copy; pass a new folder (mktemp -d)." >&2
        return 1
    fi
    mkdir -p "$(dirname "$dest")" || return 1
    # Each file is written beside its place and moved there whole, the
    # copy before the marker the records gate trusts, and a failure removes
    # what it made, so <into> is empty again and a retry into it is not
    # refused.
    # The object reads here and in _wpd_rrf_fetch and _wpd_rrf_has_file set
    # GIT_NO_REPLACE_OBJECTS=1: a local refs/replace/* ref must not swap in
    # content that is not in the commit the marker names.
    local tmp="$dest.part.$$" mtmp="$into/$_WPD_REF_MARKER.part.$$"
    if ! GIT_NO_REPLACE_OBJECTS=1 git -C "$top" show "$sha:$rel" > "$tmp" \
        || ! printf 'issue=%s repo=%s ref=origin/%s commit=%s\n' "$issue" "$repo" "$ref" "$sha" > "$mtmp" \
        || ! chmod 0444 "$tmp" "$mtmp" \
        || ! mv -f "$tmp" "$dest" \
        || ! mv -f "$mtmp" "$into/$_WPD_REF_MARKER"; then
        rm -f "$tmp" "$mtmp" "$dest"
        # <into> was empty, so the folders mkdir made are this call's.
        rmdir "$(dirname "$dest")" "$into/.agent/work-plans" "$into/.agent" 2>/dev/null
        echo "ERROR: records_ref_file: writing the copy of $rel at $sha into $into failed." >&2
        return 1
    fi
    printf 'origin/%s\t%s\n' "$ref" "$dest"
}

# Whether <rel> is a regular file at commit <sha> of origin/<ref>, by its
# tree entry's mode: 0 a file (100644 or 100755), 1 none (or a folder),
# 2 a symbolic link (120000) or a submodule, refused with the reason on
# stderr rather than copied as the file its target names, 4 the tree could
# not be read (a missing or corrupt object): never read as "none", which
# would end in exit 3, the answer for a file confirmed absent.
_wpd_rrf_has_file() {
    local entry mode err rc=0
    entry=$(GIT_NO_REPLACE_OBJECTS=1 git -C "$1" ls-tree "$2" -- "$3" 2>/dev/null) || rc=$?
    if [ "$rc" -ne 0 ]; then
        err=$(GIT_NO_REPLACE_OBJECTS=1 git -C "$1" ls-tree "$2" -- "$3" 2>&1 >/dev/null) || true
        echo "ERROR: records_ref_file: the tree of origin/$4 at $2 could not be read (git ls-tree exit $rc${err:+: ${err%%$'\n'*}}), so whether it holds $3 is unknown." >&2
        return 4
    fi
    [ -n "$entry" ] || return 1
    mode="${entry%% *}"
    case "$mode" in
        100644|100755) return 0 ;;
        040000) return 1 ;;
    esac
    echo "ERROR: records_ref_file: $3 on origin/$4 is not a regular file (mode $mode, a symbolic link or a submodule), so it was not copied." >&2
    return 2
}

# The workspace checkout these scripts belong to, found the way the adapter
# dispatcher finds it (the scripts folder's grandparent, no git needed), and
# the checkout that holds its registry (registry_main_checkout: the main
# checkout of a linked worktree).
_wpd_workspace_root() {
    dirname "$(dirname "$_WPD_SCRIPT_DIR")"
}

# The two lookups below run with git's location variables cleared, as
# _project_document_git does: an inherited GIT_DIR or GIT_WORK_TREE (set in
# a git hook, say) would make every git call answer for that repository, and
# records_owner would then say "workspace". Each runs in a subshell that
# unsets them (GIT_INDEX_FILE and GIT_COMMON_DIR too), so the registry
# helpers' git calls and the adapter run see none either; neither sets a
# variable its caller reads. CDPATH is unset there too: with it exported,
# `cd <relative dir>` can go to a folder of that name elsewhere and print
# its path, which would land in the physical path captured from it.

# THE ownership step (issue 726): which project, if any, owns <dir>.
records_owner() (
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR CDPATH
    _wpd_records_owner "$@"
)

_wpd_records_owner() {
    local dir="${1:-.}" abs ws main entry rc=0 fallback=0 top common scommon
    if ! declare -F registry_resolve_session_dir >/dev/null 2>&1; then
        echo "ERROR: records_owner: the registry helpers ($_WPD_SCRIPT_DIR/_project_registry.sh) are not loaded" >&2
        return 2
    fi
    abs=$(cd "$dir" 2>/dev/null && pwd -P) || {
        echo "ERROR: records_owner: '$dir' is not a directory" >&2
        return 1
    }
    ws=$(_wpd_workspace_root)
    main=$(registry_main_checkout "$ws")
    registry_main_checkout_fallback "$ws" && fallback=1
    # Registered roots first, as registry_derive_type_from_dir orders them:
    # a root (git or not) inside the workspace tree is the project's.
    if [ "$fallback" -eq 0 ]; then
        entry=$(registry_resolve_session_dir "$main" "$abs") || rc=$?
        if [ "$rc" -eq 2 ]; then
            echo "ERROR: records_owner: the registry $(registry_file "$main") has errors (above); fix it first" >&2
            return 2
        fi
        if [ "$rc" -eq 0 ]; then
            printf 'project\t%s\n' "$entry"
            return 0
        fi
    fi
    top=$(git -C "$abs" rev-parse --show-toplevel 2>/dev/null) || top=""
    if [ -n "$top" ]; then
        # An empty answer (git failed) is no common dir, never `cd ""`,
        # which succeeds and stays put.
        common=$(cd "$abs" && c=$(git rev-parse --git-common-dir 2>/dev/null) && [ -n "$c" ] && cd "$c" 2>/dev/null && pwd -P) || common=""
        scommon=$(cd "$_WPD_SCRIPT_DIR" && c=$(git rev-parse --git-common-dir 2>/dev/null) && [ -n "$c" ] && cd "$c" 2>/dev/null && pwd -P) || scommon=""
        if [ -n "$common" ] && [ "$common" = "$scommon" ]; then
            printf 'workspace\t%s\n' "$top"
            return 0
        fi
    fi
    if [ "$fallback" -eq 1 ]; then
        {
            echo "ERROR: records_owner: no registry was found from this linked worktree ($ws): git names no main checkout for it (a linked worktree of a checkout made with git clone --separate-git-dir), so which project owns $abs cannot be told."
            echo "  Run from the workspace's main checkout."
        } >&2
        return 1
    fi
    if [ -z "$top" ]; then
        echo "ERROR: records_owner: '$abs' is under no registered project root, not in the workspace, and in no git repository" >&2
        return 1
    fi
    printf 'none\t%s\n' "$top"
}

# The refusal records_home_root prints: what went wrong, then how to set it.
_wpd_home_refuse() {
    local inst="$1"
    shift
    {
        echo "ERROR: records_home_root: $*"
        echo "  Name the project's home repository (the folder name \`adapter --project $inst repos\` lists):"
        echo "    .agent/scripts/project_setting.sh set $inst home_repo=<repo>"
    } >&2
    return 1
}

# Whether <path> is the top of its own git repository (physical paths).
_wpd_is_git_top() {
    local p top
    p=$(cd "$1" 2>/dev/null && pwd -P) || return 1
    top=$(git -C "$p" rev-parse --show-toplevel 2>/dev/null) || return 1
    top=$(cd "$top" 2>/dev/null && pwd -P) || return 1
    [ "$top" = "$p" ]
}

# Whether <path> is a linked worktree: its git dir is not its common dir
# (physical paths). A main checkout, also one made with
# `git clone --separate-git-dir`, is not. 0 linked, 1 not linked, 2 when
# git cannot tell (a caller refuses then: a failure never reads as "not
# linked"). The two dirs are resolved from inside <path> without
# --path-format, which git older than 2.31 lacks: either may print
# relative to <path>. An empty answer is a failure, never `cd ""`.
_wpd_is_linked_worktree() {
    local gitdir common
    gitdir=$(cd "$1" 2>/dev/null && git rev-parse --git-dir 2>/dev/null) && [ -n "$gitdir" ] &&
        gitdir=$(cd "$1" && cd "$gitdir" 2>/dev/null && pwd -P) &&
        common=$(cd "$1" && git rev-parse --git-common-dir 2>/dev/null) && [ -n "$common" ] &&
        common=$(cd "$1" && cd "$common" 2>/dev/null && pwd -P) || return 2
    [ "$gitdir" != "$common" ]
}

# THE home lookup (issue 726): the checkout that holds project-wide records.
records_home_root() (
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR CDPATH
    _wpd_records_home_root "$@"
)

_wpd_records_home_root() {
    local dir="${1:-.}" owner kind name type path abs ws main inst ientry rc=0
    local repo out line lname lpath names="" paths="" count=0 hit="" plain="" nplain=0
    local errf err why hitp rootp lrc from
    owner=$(_wpd_records_owner "$dir") || return $?
    kind=${owner%%$'\t'*}
    if [ "$kind" != project ]; then
        printf '%s\n' "${owner#*$'\t'}"
        return 0
    fi
    IFS=$'\t' read -r kind name type path <<< "$owner"
    abs=$(cd "$dir" 2>/dev/null && pwd -P) || abs="$dir"
    ws=$(_wpd_workspace_root)
    main=$(registry_main_checkout "$ws")
    # A parent root goes to its default instance, as the dispatcher does.
    inst=$(registry_default_instance "$main" "$name") || return $?
    if [ "$inst" != "$name" ]; then
        ientry=$(registry_lookup "$main" "$inst") || rc=$?
        [ "$rc" -eq 2 ] && return 2
        [ "$rc" -eq 0 ] || { echo "ERROR: records_home_root: instance '$inst' of '$name' is not registered" >&2; return 1; }
        type=$(cut -f1 <<< "$ientry")
        path=$(cut -f2 <<< "$ientry")
    fi
    rc=0
    repo=$(project_file_get "$main" "$inst" home_repo) || rc=$?
    if [ "$rc" -eq 2 ]; then
        echo "ERROR: records_home_root: the settings file $(project_file_path "$main" "$inst") is invalid (run: project_setting.sh check $inst)" >&2
        return 2
    fi
    if [ "$rc" -ne 0 ]; then
        # Unset, the root stands in when it is a repository's main
        # checkout: the top of a git repository and not a linked worktree
        # (the home is never a linked worktree, whether home_repo names it
        # or the root stands in for it).
        if _wpd_is_git_top "$path"; then
            lrc=0
            _wpd_is_linked_worktree "$path" || lrc=$?
            if [ "$lrc" -eq 1 ]; then
                printf '%s\n' "$path"
                return 0
            fi
            if [ "$lrc" -eq 2 ]; then
                echo "ERROR: records_home_root: git could not tell whether the root $path of '$inst' is a linked worktree (git rev-parse --git-dir / --git-common-dir failed there), so it cannot stand in as the home repository" >&2
                return 1
            fi
            # A single_project project never reads home_repo (and set
            # refuses it there), so its refusal says what it can do instead.
            if [ "$type" = single_project ]; then
                echo "ERROR: records_home_root: '$inst' is registered at $path, a linked worktree; a single_project project's home is its own checkout, and it must be the repository's main checkout. home_repo is not read for a single_project project: register the project at its main checkout instead." >&2
                return 1
            fi
            _wpd_home_refuse "$inst" "'$inst' sets no home_repo, and its root $path is a linked worktree, not the repository's main checkout, so it cannot stand in as the home repository"
            return
        fi
        if [ "$type" = single_project ]; then
            echo "ERROR: records_home_root: '$inst' is registered at $path, which is not the top of a git repository; a single_project project's home is its own checkout, and it must be a repository's main checkout. home_repo is not read for a single_project project: register the project at the top of its git repository instead (or make $path one with git init)." >&2
            return 1
        fi
        _wpd_home_refuse "$inst" "'$inst' sets no home_repo, and its root $path is not the top of a git repository, so it has no home repository"
        return
    fi
    # Name to path through the adapter's repos verb (the layout is the
    # adapter's), run from the main checkout as background_checks.sh does,
    # with --from the calling directory: a root of several distros uses
    # the calling directory's, and from the root itself the adapter
    # refuses. Called from any folder that belongs to a parent root (its
    # path, a folder under it outside every instance, or its worktrees=
    # folder: records_owner named the parent, not an instance), --from is
    # the default instance's root instead, so every such call gets the
    # answer for the instance this lookup went to. The adapter's own guard
    # (registry_require_root) would not refuse a worktrees= folder under
    # the workspace, so the switch is what keeps that answer the
    # instance's. The adapter's stderr is
    # passed on, and its first ERROR line is repeated in the refusal, so a
    # caller that keeps only the refusal (project_setting.sh list) still
    # says what went wrong. It is the main checkout's adapter: a change to
    # the adapter on a branch is seen here only after it is merged.
    errf=$(mktemp) || { echo "ERROR: records_home_root: cannot make a temporary file" >&2; return 2; }
    rc=0
    from=$abs
    # inst differs from name only when records_owner named a parent root.
    # A folder inside an instance's registered path never switches: paths
    # are matched first, and the longest wins. An instance's worktrees=
    # folder that lies inside the parent's path is named the parent, so it
    # switches too: registry_resolve_session_dir matches registered paths
    # before any worktrees= folder. That order is the registry's, older
    # than this lookup.
    if [ "$inst" != "$name" ]; then
        from=$path
    fi
    out=$("$main/.agent/scripts/adapter" --project "$inst" --from "$from" repos 2>"$errf") || rc=$?
    err=$(cat "$errf")
    rm -f "$errf"
    [ -z "$err" ] || printf '%s\n' "$err" >&2
    if [ "$rc" -ne 0 ]; then
        why=$(grep -m1 '^ERROR: ' <<< "$err" || grep -m1 . <<< "$err" || true)
        why=${why#ERROR: }
        _wpd_home_refuse "$inst" "home_repo=$repo, but \`adapter --project $inst repos\` failed (exit $rc), so the repository cannot be found: ${why:-it printed no reason}"
        return
    fi
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        lname=${line%%:*}
        lpath=${line#*:}
        names="$names $lname"
        [ "$lname" = "$repo" ] || continue
        # A line of that name with no path (no ':' or nothing after it) is
        # a malformed adapter answer: refused, never checked as the current
        # directory (_wpd_is_git_top "" would inspect it).
        if [[ "$line" != *:* ]] || [ -z "$lpath" ]; then
            _wpd_home_refuse "$inst" "home_repo=$repo, but \`adapter --project $inst repos\` printed the line '$line', which gives no path for it"
            return
        fi
        # A listed path that is not the top of its own repository (a plain
        # folder, which repos lists in a git-backed root) is not counted, so
        # a plain pkg_a in one layer and a real pkg_a in another is the real
        # one, not "names 2".
        if ! _wpd_is_git_top "$lpath"; then
            nplain=$((nplain + 1))
            plain="$plain"$'\n'"    $lpath"
            continue
        fi
        count=$((count + 1))
        hit=$lpath
        paths="$paths"$'\n'"    $lpath"
    done <<< "$out"
    if [ "$count" -eq 0 ] && [ "$nplain" -eq 1 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo resolves to ${plain#$'\n'    }, which is not the top of its own git repository"
        return
    fi
    if [ "$count" -eq 0 ] && [ "$nplain" -gt 1 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo names $nplain folders, and none is the top of its own git repository:$plain"
        return
    fi
    if [ "$count" -eq 0 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo is not among the repositories \`adapter --project $inst repos\` lists:${names:- none}. A folder git does not see as a repository is not listed"
        return
    fi
    if [ "$count" -gt 1 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo names $count repositories, so which one is the home cannot be told:$paths"
        return
    fi
    # The home is a checkout under the root: a symbolic link in a layer's
    # src that leads elsewhere is refused, compared on physical paths.
    hitp=$(cd "$hit" 2>/dev/null && pwd -P) || hitp=""
    rootp=$(cd "$path" 2>/dev/null && pwd -P) || rootp=""
    # An unresolvable root would make the pattern "/*", which every
    # absolute path matches.
    if [ -z "$rootp" ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo resolves to $hit, but the root $path cannot be resolved (gone, or not readable), so whether the repository lies under it cannot be told"
        return
    fi
    case "$hitp" in
        "$rootp"/*) ;;
        *)
            _wpd_home_refuse "$inst" "home_repo=$repo resolves to $hit, which lies at ${hitp:-an unresolvable path}, outside the root $path (a symbolic link?); the home repository is a checkout under the root"
            return
            ;;
    esac
    # The home is the repository's main checkout, never a linked worktree.
    lrc=0
    _wpd_is_linked_worktree "$hit" || lrc=$?
    if [ "$lrc" -eq 0 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo resolves to $hit, which is a linked worktree; the home repository is the repository's main checkout"
        return
    fi
    if [ "$lrc" -eq 2 ]; then
        _wpd_home_refuse "$inst" "home_repo=$repo resolves to $hit, but git could not tell whether it is a linked worktree (git rev-parse --git-dir / --git-common-dir failed there)"
        return
    fi
    printf '%s\n' "$hit"
}

resolve_work_plans_dir() {
    # Use "${1:-}" so callers running under `set -u` (e.g.
    # cross_model_review.sh runs with set -euo pipefail) don't trigger
    # "unbound variable" before the explicit empty-string check below.
    local issue="${1:-}"

    if [ -z "$issue" ]; then
        echo "ERROR: resolve_work_plans_dir: issue number required" >&2
        return 1
    fi

    # Rule 1: explicit override wins.
    if [ -n "${WORK_PLANS_DIR_OVERRIDE:-}" ]; then
        records_path "$WORK_PLANS_DIR_OVERRIDE" "$PWD" >/dev/null || return 1
        echo "$WORK_PLANS_DIR_OVERRIDE"
        return 0
    fi

    # Rule 2: WORKTREE_ISSUE must match.
    if [ -n "${WORKTREE_ISSUE:-}" ] && [ "$WORKTREE_ISSUE" = "$issue" ]; then
        git rev-parse --show-toplevel >/dev/null 2>&1 || {
            echo "ERROR: resolve_work_plans_dir: not inside a git repository" >&2
            return 1
        }
        records_dir "$issue" "$PWD"
        return
    fi

    # Rule 2b: WORKTREE_ISSUE unset — derive the issue from the worktree
    # path or branch name (issue #224). Sessions entered via the native
    # EnterWorktree tool switch cwd without sourcing worktree_enter.sh, so
    # the env var is never exported even though the session is inside the
    # correct worktree. The worktree basename (issue-<slug>-<N>) and branch
    # (feature/issue-<N>[-<description>]) already encode the fact the env
    # var asserts, so trusting them keeps the #147 guard's purpose intact:
    # the main tree (default branch) still refuses, and a set-but-mismatched
    # WORKTREE_ISSUE never reaches this fallback. The branch-and-folder test
    # is _wpd_checkout_is_issue, the same one records_path --write applies
    # (issue 437), so the resolver and the commit gate cannot disagree.
    if [ -z "${WORKTREE_ISSUE:-}" ] && [[ "$issue" =~ ^[0-9]+$ ]]; then
        local toplevel
        toplevel=$(git rev-parse --show-toplevel 2>/dev/null) || toplevel=""
        if [ -n "$toplevel" ] && _wpd_checkout_is_issue "$toplevel" "$issue"; then
            records_dir "$issue" "$PWD"
            return
        fi
    fi

    # Rule 3: abort.
    {
        echo "ERROR: refusing to resolve work-plans dir for issue #${issue} outside its worktree."
        echo ""
        if [ -n "${WORKTREE_ISSUE:-}" ]; then
            echo "  Current \$WORKTREE_ISSUE is '${WORKTREE_ISSUE}', not '${issue}'."
        else
            echo "  \$WORKTREE_ISSUE is not set, and neither the current worktree path nor"
            echo "  the branch name encodes issue ${issue} — you're likely in the main tree"
            echo "  or a shell that didn't source worktree_enter.sh."
        fi
        echo ""
        echo "  Enter the matching worktree first (pick workspace or project by issue):"
        echo "    source .agent/scripts/worktree_enter.sh --issue ${issue} --type workspace"
        echo "    source .agent/scripts/worktree_enter.sh --issue ${issue} --type project"
        echo "  For the issue's backport to a second branch <base>, add --backport <base>."
        echo ""
        echo "  Or pass --work-plans-dir <path> (sets \$WORK_PLANS_DIR_OVERRIDE) to"
        echo "  override explicitly."
    } >&2
    return 1
}

# Warn if the file is executed directly — it only defines a function and
# must be sourced.
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    echo "ERROR: _resolve_work_plans_dir.sh must be sourced, not executed directly." >&2
    echo "Usage: source .agent/scripts/_resolve_work_plans_dir.sh" >&2
    exit 1
fi
