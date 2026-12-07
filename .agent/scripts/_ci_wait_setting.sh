#!/bin/bash
# .agent/scripts/_ci_wait_setting.sh
# Summary: The one reader of each root's ci_wait setting (ci_wait_for, ci_wait_project_of_root)
# Sourced: yes
#
# Whether a root's pull-request merges wait for CI (issue 550): the
# setting `ci_wait`, value `wait` (the default) or `never`. One reader for
# both stores, so merge_pr.sh and ci_wait.sh (the loop's command) resolve
# the same value the same way:
#
#   - the workspace: the tracked file .agent/workspace_settings in the
#     MAIN checkout <root_dir>. Tracked, so every machine has the same value
#     after a pull. Never read from beside a running script: a copy inside
#     a pull request's own worktree would otherwise let the branch under
#     review set its own merge's wait.
#   - a project: the key ci_wait in .agent/projects.d/<name> (per machine,
#     gitignored, written by project_setting.sh), read through the
#     registry's own parser, so a malformed file is refused as it is for
#     every other reader.
#
# .agent/workspace_settings has the grammar of a projects.d file (split at
# the first '='; blank lines and lines whose first non-blank character is
# '#' ignored; surrounding blanks and a trailing CR stripped) and one key,
# ci_wait, checked by the same value check as the project key
# (_project_file_value_error). An unknown key, a duplicate, an empty value
# or any value but `wait` or `never` is an error naming the file and the
# line: never a silent fall back to `wait`, since a typo meant to skip the
# wait must be seen. An absent file or key is the default `wait`.
#
# Source this file; it sources _project_registry.sh when that is not
# already loaded.
#
# Usage:
#   out=$(ci_wait_for "$root_dir" workspace)          || rc=$?
#   out=$(ci_wait_for "$root_dir" project "$name")    || rc=$?
# Prints one line "<value>\t<source>": <value> is `wait` or `never`,
# <source> says where it came from, e.g. "default: no ci_wait key in
# .agent/projects.d/<name>" or ".agent/workspace_settings in the main
# checkout". Returns 2, with the reasons on stderr and nothing on stdout,
# when the store is invalid or the arguments are wrong.

_CI_WAIT_SETTING_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! declare -F _project_file_parse >/dev/null 2>&1; then
    # shellcheck source=_project_registry.sh
    source "$_CI_WAIT_SETTING_DIR/_project_registry.sh"
fi

# Keys .agent/workspace_settings accepts.
_WORKSPACE_SETTINGS_KEYS=" ci_wait "
# The value when nothing is set: the safe side.
CI_WAIT_DEFAULT="wait"

# Usage: f=$(workspace_settings_path "$root_dir")
workspace_settings_path() {
    echo "$1/.agent/workspace_settings"
}

# Parse .agent/workspace_settings <file>. Prints "key<TAB>value" per
# setting. A missing file prints nothing and returns 0. Any error is
# reported on stderr naming the file and line, nothing is printed, and the
# return is 2.
# Usage: entries=$(_workspace_settings_parse "$file") || ...invalid...
_workspace_settings_parse() {
    local file="$1" raw line key value lineno=0 rc=0 seen=" " reason known
    local -a out=()
    if reason="$(_project_file_path_error "$file")"; then
        echo "ERROR: $reason" >&2
        return 2
    fi
    [ -e "$file" ] || return 0
    known="${_WORKSPACE_SETTINGS_KEYS# }"; known="${known% }"
    while IFS= read -r raw || [ -n "$raw" ]; do
        lineno=$((lineno + 1))
        line="$(_project_file_trim "${raw%$'\r'}")"
        [ -z "$line" ] && continue
        [[ "$line" == \#* ]] && continue
        if [[ "$line" != *=* ]]; then
            echo "ERROR: ${file}:${lineno}: expected key=value, got '$line' (known keys: $known)" >&2
            rc=2; continue
        fi
        key="$(_project_file_trim "${line%%=*}")"
        value="$(_project_file_trim "${line#*=}")"
        if ! _project_file_key_in "$key" "$_WORKSPACE_SETTINGS_KEYS"; then
            echo "ERROR: ${file}:${lineno}: unknown key '$key' (known keys: $known)" >&2
            rc=2; continue
        fi
        if [[ "$seen" == *" $key "* ]]; then
            echo "ERROR: ${file}:${lineno}: duplicate key '$key' (keep one line)" >&2
            rc=2; continue
        fi
        seen="$seen$key "
        if [ -z "$value" ]; then
            echo "ERROR: ${file}:${lineno}: empty value for '$key' (remove the line to use the default)" >&2
            rc=2; continue
        fi
        if ! reason="$(_project_file_value_error "$key" "$value")"; then
            echo "ERROR: ${file}:${lineno}: $reason" >&2
            rc=2; continue
        fi
        out+=("$key"$'\t'"$value")
    done < "$file"
    [ "$rc" -eq 0 ] || return 2
    [ "${#out[@]}" -gt 0 ] && printf '%s\n' "${out[@]}"
    return 0
}

# The resolved ci_wait of one root; see the header.
# Usage: out=$(ci_wait_for "$root_dir" workspace | project <name>)
ci_wait_for() {
    local root="${1:-}" kind="${2:-}" name="${3:-}" file entries value
    if [ -z "$root" ]; then
        echo "ERROR: ci_wait_for: no main checkout given" >&2
        return 2
    fi
    case "$kind" in
        workspace)
            file="$(workspace_settings_path "$root")"
            entries="$(_workspace_settings_parse "$file")" || return 2
            if [ ! -e "$file" ]; then
                printf '%s\t%s\n' "$CI_WAIT_DEFAULT" "default: no .agent/workspace_settings in the main checkout"
            elif value="$(_project_file_value_of "$entries" ci_wait)"; then
                printf '%s\t%s\n' "$value" ".agent/workspace_settings in the main checkout"
            else
                printf '%s\t%s\n' "$CI_WAIT_DEFAULT" "default: no ci_wait key in .agent/workspace_settings"
            fi
            ;;
        project)
            if [ -z "$name" ]; then
                echo "ERROR: ci_wait_for: project needs a name" >&2
                return 2
            fi
            file="$(project_file_path "$root" "$name")"
            entries="$(project_file_entries "$root" "$name")" || return 2
            if [ ! -e "$file" ]; then
                printf '%s\t%s\n' "$CI_WAIT_DEFAULT" "default: no .agent/projects.d/$name"
            elif value="$(_project_file_value_of "$entries" ci_wait)"; then
                printf '%s\t%s\n' "$value" ".agent/projects.d/$name"
            else
                printf '%s\t%s\n' "$CI_WAIT_DEFAULT" "default: no ci_wait key in .agent/projects.d/$name"
            fi
            ;;
        *)
            echo "ERROR: ci_wait_for: kind must be 'workspace' or 'project', got '$kind'" >&2
            return 2
            ;;
    esac
}

# The registered project whose root is <dir> (a non-parent entry; the
# registry refuses two entries with the same canonical path). Prints the
# name; returns 1 when no entry has that root, 2 on registry parse errors.
# Never a path's last component: a registry name need not be its folder's.
# Usage: name=$(ci_wait_project_of_root "$root_dir" "$dir")
ci_wait_project_of_root() {
    local root="$1" dir="$2" abs entries ename etype epath eabs
    abs="$(cd "$dir" 2>/dev/null && pwd -P)" || return 1
    entries="$(registry_entries "$root")" || return 2
    while IFS=$'\t' read -r ename etype epath; do
        [ -z "$ename" ] && continue
        [ "$etype" = "$REGISTRY_PARENT_TYPE" ] && continue
        eabs="$(cd "$epath" 2>/dev/null && pwd -P)" || continue
        if [ "$eabs" = "$abs" ]; then
            printf '%s\n' "$ename"
            return 0
        fi
    done <<< "$entries"
    return 1
}
