#!/usr/bin/env bash
# .agent/scripts/project_setting.sh
# Summary: Read and write a registered project's settings file `.agent/projects.d/<name>` (get, set, unset, list, check, doc)
#
# Read and write a registered project's settings file,
# .agent/projects.d/<name> (issue #332). The grammar and the keys are in the
# header of _project_registry.sh and in .agent/projects.local.example.
#
# Usage:
#   project_setting.sh get   <name> <key>          print the stored value
#   project_setting.sh set   <name> <key=value>... set keys (validated as
#                                                   the whole resulting file)
#   project_setting.sh unset <name> <key>...        remove keys (also an
#                                                   unknown key the file
#                                                   holds, e.g. a misspelt one)
#   project_setting.sh list  <name>                 stored keys, then the
#                                                   resolved records settings
#                                                   and home repository
#   project_setting.sh check <name>                 validate the file and its
#                                                   records settings
#   project_setting.sh doc   <name> <goals|design|roadmap>
#                                                   where the project keeps
#                                                   that document, one line:
#                                                   `set <path>[#<heading>]`,
#                                                   `fallback <path>` (unset;
#                                                   the first candidate that
#                                                   exists) or `none`
#
# Document keys (goals, design, roadmap; issue #551) take 'none' or a path
# inside the project, relative to its root, optionally #<heading> (not on
# roadmap); unset, readers use the candidates docs/roadmap.md,
# docs/ROADMAP.md, ROADMAP.md (roadmap) and docs/design.md (design); goals
# has none. Paths outside the project, URLs and repositories are refused,
# and so is a path character other than an ASCII letter, a digit, '.', '_',
# '-' or '/' (the characters every reader handles), named in the refusal.
#
# ci_wait (issue 550) takes 'wait' or 'never': whether merge_pr.sh waits for
# CI on the project's pull requests; absent is 'wait'. ci_wait.sh prints the
# value in use.
#
# background_checks (issue #644) names the background checks the runner,
# background_checks.sh, runs for the project: check names separated by
# blanks (quote the argument: `set <name> "background_checks=a b"`), or
# 'none'.
#
# private_folder (issue 729) names the project's private research folder:
# an absolute or ~/ path (a relative one is refused); unset, it is
# ~/.local/share/agent_workspace/private/<name>/ (private_folder.sh). A
# parent root's is the private_folder= field of its registry line: `get`
# prints it, `set` and `unset` refuse and say where it goes.
#
# pytest_timeout and test_layer_timeout (issue 643, ros2_colcon only) take a
# positive whole number of seconds, at most 31536000 (365 days), or
# 'none': the limit of one pytest test
# and of one layer's colcon test under `adapter test`; absent is the
# adapter's default (1200 and 14400).
#
# test_suite_command, test_suite_repo, test_suite_branch, test_suite_timeout
# and test_suite_grace (issue 694) set what the nightly test_suite check runs
# for the project: its command (quote the argument, `set <name>
# "test_suite_command=tools/nightly.sh all"`; the first word a relative path
# inside the project), the owner/repo on github.com it is cloned from, the
# branch, the timeout (1 to 86400 s, absent 3600; with no more than 2 x grace +
# 50 s left the run is skipped) and the seconds the command
# gets after TERM (1 to 70, absent 10). Unset test_suite_command skips the
# project; the contract is in .agent/knowledge/background_checks.md.
#
# home_repo (issue 726) names the project's home repository, which holds its
# project-wide records: the repository's folder name as `adapter --project
# <name> repos` lists it (never owner/repo or a URL). `set` checks the form
# only, since the repositories may not be cloned yet; `list` prints the
# resolved path (`# home_repo: <path>`) or why it is not resolved
# (records_home_root in _resolve_work_plans_dir.sh). `list` resolves from
# the project's root, so on a root of several distros the line cannot
# resolve (the adapter refuses there, whatever the name) and a second line
# points to the check from inside one distro's folder, as onboard-project
# runs it. Set per instance under a parent root; a single_project project
# never reads it.
#
# Records keys (location, location_path, tracking) are set and removed
# together, e.g. `set <name> location=project tracking=project`. Until the
# records lookup lands (#393) only the default combination (project,
# project) is stored: `set` refuses any other, and `check` flags a
# hand-written one as "not yet honoured".
#
# The registry and the settings files are per machine and gitignored, so a
# linked worktree of the workspace has none of its own: run from one, this
# script reads the main checkout's files (get, list, check) and refuses to
# write (set, unset) — run the main checkout's copy instead.
#
# It is promoted to the user tier (#332 PR 3), so a session at a project
# root can run it. Reads work from anywhere. A write first passes the
# registry_require_root guard (the cwd is in the workspace checkout or a
# registered root, else "refusing to run"), and from a project root it
# writes only that project's file (or, at a parent root, an instance's).
#
# Exit codes:
#   0  done; for check: valid, and honoured today
#   1  usage error, unknown project, absent key (get), or a refused write
#   2  the settings file is invalid (malformed, or records settings refused:
#      a records repository must not be a workspace), or (get, check, list)
#      the project is a parent root that has one, which nothing reads; or the
#      registry
#      .agent/projects.local is malformed (every command, before the
#      project is looked up)
#   3  check only: valid, but records settings not yet honoured (#393)
# doc: 0 an answer printed; 1 nothing to read (goals unset, no candidate
# exists, or the file a set key names is missing; the reason on stderr);
# 2 the registry is invalid, or the key itself is unusable (set twice, an
# invalid value, a roadmap that is a symbolic link) or its path resolves
# outside the project root (a settings file invalid only in other lines
# gives a warning and the key as written, or the candidates when unset);
# 3 a usage error or an unknown project.
#
# A key the project's type never reads (the type's
# .agent/project_types/<type>/unused_settings) is refused at set and fails
# check. Every key and its rules are in the header of _project_registry.sh;
# the keys this header does not describe are build, test, install,
# bootstrap_url, source, source_ref, source_path and instructions.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"
# records_home_root, for list's home_repo line (issue 726).
# shellcheck source=_resolve_work_plans_dir.sh
source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"

usage() {
    sed -n '/^# Usage:/,/^# Records keys/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
}

# The workspace checkout this copy belongs to, and the main checkout when
# it is a linked worktree (the parent of git's common dir).
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
MAIN_ROOT="$ROOT"
_GITDIR="$(cd "$ROOT" && cd "$(git rev-parse --git-dir 2>/dev/null)" 2>/dev/null && pwd -P)" || _GITDIR=""
_COMMON="$(cd "$ROOT" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd -P)" || _COMMON=""
IN_WORKTREE=0
if [ -n "$_GITDIR" ] && [ -n "$_COMMON" ] && [ "$_GITDIR" != "$_COMMON" ]; then
    IN_WORKTREE=1
    MAIN_ROOT="$(dirname "$_COMMON")"
fi

[ $# -ge 1 ] || { usage; exit 1; }
CMD="$1"
shift
case "$CMD" in
    -h|--help) usage; exit 0 ;;
    get|set|unset|list|check|doc) ;;
    *) echo "ERROR: unknown command '$CMD'" >&2; usage; exit 1 ;;
esac
# doc's usage errors (and an unknown project) exit 3, apart from its exit 1
# "nothing to read"; the other commands keep 1.
_USAGE_RC=1
[ "$CMD" = doc ] && _USAGE_RC=3
[ $# -ge 1 ] || { echo "ERROR: $CMD needs a project name" >&2; usage; exit "$_USAGE_RC"; }
NAME="$1"
shift

# Writes, from the main checkout's copy: the user-tier root guard first
# (this script is promoted, #332 PR 3), then the session-root rule. A
# session in the workspace checkout may write any project's file; a
# session at a project root writes only its own project's (or, at a
# parent root, one of its instances'): that file is per-machine workspace
# configuration the project's onboarding owns, the one thing a project
# session writes outside its root (docs/design.md, Sessions and roots).
if [ "$IN_WORKTREE" -eq 0 ] && { [ "$CMD" = "set" ] || [ "$CMD" = "unset" ]; }; then
    registry_broken() {
        echo "ERROR: the registry $(registry_file "$MAIN_ROOT") has errors (above); fix it first" >&2
        exit 2
    }
    _RC=0
    registry_require_root "$MAIN_ROOT" || _RC=$?
    [ "$_RC" -eq 2 ] && registry_broken
    [ "$_RC" -eq 0 ] || exit 1
    _RC=0
    _SESSION="$(registry_resolve_session_dir "$MAIN_ROOT" "$PWD")" || _RC=$?
    [ "$_RC" -eq 2 ] && registry_broken
    if [ "$_RC" -eq 0 ]; then
        _SNAME="$(cut -f1 <<< "$_SESSION")"
        if [ "$NAME" != "$_SNAME" ] \
                && [ "$(registry_field "$MAIN_ROOT" "$NAME" parent 2>/dev/null)" != "$_SNAME" ]; then
            echo "ERROR: refusing to $CMD '$NAME' from $PWD: a session at the root of '$_SNAME' writes only the settings of '$_SNAME'. Run it from that project's root, or from the workspace checkout ($MAIN_ROOT)" >&2
            exit 1
        fi
    fi
fi

# The project must be registered (in the main checkout's registry).
_RC=0
ENTRY="$(registry_lookup "$MAIN_ROOT" "$NAME")" || _RC=$?
if [ "$_RC" -eq 2 ]; then
    echo "ERROR: the registry $(registry_file "$MAIN_ROOT") has errors (above); fix it first" >&2
    exit 2
fi
if [ "$_RC" -ne 0 ]; then
    echo "ERROR: project '$NAME' is not registered in $(registry_file "$MAIN_ROOT")" >&2
    exit "$_USAGE_RC"
fi
FILE="$(project_file_path "$MAIN_ROOT" "$NAME")"

# A parent root has no adapter of its own: the dispatcher resolves it to an
# instance first, so nothing reads a settings file under its name (set
# refuses to write one). get, check and list say so instead of reporting
# it as the parent's settings.
IS_PARENT=0
[ "$(cut -f1 <<< "$ENTRY")" = "$REGISTRY_PARENT_TYPE" ] && IS_PARENT=1
parent_instances() {
    registry_instances "$MAIN_ROOT" "$NAME" 2>/dev/null | tr '\n' ' ' | sed 's/ $//'
}
parent_has_file() { [ -e "$FILE" ] || [ -L "$FILE" ]; }
parent_invalid() {
    echo "INVALID: $FILE: '$NAME' is a parent root (no adapter of its own), so nothing reads this file; settings belong to its instances (${1:-none registered}): set them there and remove this file" >&2
}
parent_note() {
    local inst
    inst="$(parent_instances)"
    if parent_has_file; then
        parent_invalid "$inst"
        return 2
    fi
    echo "OK: '$NAME' is a parent root and has no settings file; settings belong to its instances (${inst:-none registered})"
    return 0
}

case "$CMD" in
    get)
        [ $# -eq 1 ] || { echo "ERROR: get takes one key" >&2; exit 1; }
        if [ "$IS_PARENT" -eq 1 ]; then
            if parent_has_file; then
                parent_invalid "$(parent_instances)"
                exit 2
            fi
            # A parent's own private folder (issue 729) is a field of its
            # registry line, not a settings-file key.
            if [ "$1" = private_folder ]; then
                _RC=0
                registry_field "$MAIN_ROOT" "$NAME" private_folder || _RC=$?
                [ "$_RC" -eq 1 ] && echo "(private_folder is not set on the line of '$NAME' in $(registry_file "$MAIN_ROOT"))" >&2
                exit "$_RC"
            fi
            _inst="$(parent_instances)"
            echo "($1 is not set: '$NAME' is a parent root; settings belong to its instances (${_inst:-none registered}))" >&2
            exit 1
        fi
        ENTRIES="$(project_file_entries "$MAIN_ROOT" "$NAME")" || exit 2
        # The records settings are checked as check and list check them: a
        # file they refuse (a records repository that is a workspace) is
        # invalid, whichever key is asked for. Not yet honoured (3) is
        # still a valid file, so get answers.
        _RC=0
        _ERR="$(_project_records_check_entries "$MAIN_ROOT" "$NAME" "$ENTRIES" 2>&1 >/dev/null)" || _RC=$?
        if [ "$_RC" -eq 2 ]; then
            printf '%s\n' "$_ERR" >&2
            echo "INVALID: $FILE: records settings refused (run: project_setting.sh check $NAME)" >&2
            exit 2
        fi
        _RC=0
        _project_file_value_of "$ENTRIES" "$1" || _RC=$?
        [ "$_RC" -eq 1 ] && echo "($1 is not set in $FILE)" >&2
        exit "$_RC"
        ;;
    set|unset)
        if [ "$IN_WORKTREE" -eq 1 ]; then
            echo "ERROR: refusing to write from a linked worktree ($ROOT): the settings files are per machine and live in the main checkout. Run: $MAIN_ROOT/.agent/scripts/project_setting.sh $CMD $NAME $*" >&2
            exit 1
        fi
        [ $# -ge 1 ] || { echo "ERROR: $CMD needs at least one key" >&2; exit 1; }
        if [ "$CMD" = "set" ]; then
            for _arg in "$@"; do
                if [[ "$_arg" != *=* ]]; then
                    echo "ERROR: set takes key=value arguments, got '$_arg' (to remove a key: unset $NAME $_arg)" >&2
                    exit 1
                fi
            done
            project_file_set "$MAIN_ROOT" "$NAME" "$@"
        else
            for _arg in "$@"; do
                if [[ "$_arg" == *=* ]]; then
                    echo "ERROR: unset takes key names, got '$_arg'" >&2
                    exit 1
                fi
            done
            project_file_unset "$MAIN_ROOT" "$NAME" "$@"
        fi
        ;;
    list)
        [ $# -eq 0 ] || { echo "ERROR: list takes no arguments" >&2; exit 1; }
        if [ "$IS_PARENT" -eq 1 ]; then
            _RC=0; parent_note || _RC=$?
            exit "$_RC"
        fi
        ENTRIES="$(project_file_entries "$MAIN_ROOT" "$NAME")" || exit 2
        echo "# $FILE"
        if [ -n "$ENTRIES" ]; then
            while IFS=$'\t' read -r _k _v; do
                printf '%s=%s\n' "$_k" "$_v"
            done <<< "$ENTRIES"
        else
            echo "# (no settings stored; every setting at its default)"
        fi
        _RC=0
        _REC="$(_project_records_check_entries "$MAIN_ROOT" "$NAME" "$ENTRIES" 2>/dev/null)" || _RC=$?
        [ "$_RC" -eq 2 ] && { echo "# records: refused (run: project_setting.sh check $NAME)"; exit 2; }
        IFS=$'\t' read -r _loc _track _lpath <<< "$_REC"
        _note=""
        _project_file_value_of "$ENTRIES" location >/dev/null || _note=" (location: default, provisional)"
        _project_file_value_of "$ENTRIES" tracking >/dev/null || _note="$_note (tracking: default, provisional)"
        echo "# records: location=$_loc tracking=$_track${_lpath:+ location_path=$_lpath}$_note"
        [ "$_RC" -eq 3 ] && echo "# records: not yet honoured ($PROJECT_RECORDS_LOOKUP_ISSUE)"
        # The home repository, resolved from the project's own folder: its
        # path, or why it cannot be resolved (the lookup's own refusal line,
        # else the first line it printed). One run: stdout, stderr and the
        # status are all taken from it.
        _RC=0
        _PDIR="$(cut -f2 <<< "$ENTRY")"
        _ERRF="$(mktemp)" || { echo "ERROR: list: cannot make a temporary file" >&2; exit 2; }
        _HOME="$(records_home_root "$_PDIR" 2>"$_ERRF")" || _RC=$?
        _ERRS="$(cat "$_ERRF")"
        rm -f "$_ERRF"
        if [ "$_RC" -eq 0 ]; then
            echo "# home_repo: $_HOME"
        else
            _WHY="$(grep -m1 '^ERROR: records_home_root: ' <<< "$_ERRS" || head -n1 <<< "$_ERRS")"
            _WHY="${_WHY#ERROR: records_home_root: }"
            echo "# home_repo: not resolved: ${_WHY#ERROR: }"
            # From the root of several distros the adapter refuses whatever
            # home_repo says, so the line above says nothing about the name:
            # point to the check from inside one distro's folder.
            # The match is on the ros2_colcon adapter's refusal text, not a
            # status of its own, and that is enough: ros2_colcon is the only
            # project type with distros, so no other adapter refuses this
            # way; the hint is an extra line, and a miss only drops it (the
            # line above still says why); and test_ros2_colcon.sh runs list
            # with the real adapter on a root of two distros, so a change to
            # that wording fails there. A distinct exit status would need the
            # adapter contract (ADR-0011) and records_home_root to carry it.
            if grep -q 'holds several distros' <<< "$_ERRS"; then
                echo "# home_repo: list resolves from the root, which holds several distros, so this line cannot resolve here; check from inside one distro's folder (as onboard-project does): (source .agent/scripts/_resolve_work_plans_dir.sh && cd $_PDIR/<distro> && records_home_root)"
            fi
        fi
        exit 0
        ;;
    doc)
        [ $# -eq 1 ] || { echo "ERROR: doc takes one document: goals, design or roadmap" >&2; exit 3; }
        case "$1" in goals|design|roadmap) ;; *)
            echo "ERROR: doc: unknown document '$1' (goals, design or roadmap)" >&2; exit 3 ;;
        esac
        # The answer only on success: on exit 1 the lookup also prints the
        # missing file a set key names, which is not an answer here.
        _RC=0
        _OUT="$(project_document_path "$MAIN_ROOT" "$NAME" "$1")" || _RC=$?
        [ "$_RC" -eq 0 ] && printf '%s\n' "$_OUT"
        exit "$_RC"
        ;;
    check)
        [ $# -eq 0 ] || { echo "ERROR: check takes no arguments" >&2; exit 1; }
        if [ "$IS_PARENT" -eq 1 ]; then
            _RC=0; parent_note || _RC=$?
            exit "$_RC"
        fi
        ENTRIES="$(project_file_entries "$MAIN_ROOT" "$NAME")" || {
            echo "INVALID: $FILE" >&2
            exit 2
        }
        _RC=0
        _REC="$(_project_records_check_entries "$MAIN_ROOT" "$NAME" "$ENTRIES")" || _RC=$?
        if [ "$_RC" -eq 2 ]; then
            echo "INVALID: $FILE" >&2
            exit 2
        fi
        IFS=$'\t' read -r _loc _track _lpath <<< "$_REC"
        if [ -f "$FILE" ]; then
            echo "OK: $FILE"
        else
            echo "OK: no settings file for '$NAME' ($FILE); every setting at its default"
        fi
        echo "records: location=$_loc tracking=$_track${_lpath:+ location_path=$_lpath}"
        exit "$_RC"
        ;;
esac
