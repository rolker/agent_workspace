#!/usr/bin/env bash
# .agent/scripts/tests/test_records_sandbox.sh
# Issue 393, Part 2: the shared records sandbox (_records_sandbox.sh), and
# the guard that keeps every suite off the real scripts folder for the
# records scripts.
#
# The records scripts find the workspace they serve as their scripts
# folder's grandparent and read its registry (.agent/projects.local,
# .agent/projects.d/). Run in place from this tree they read the
# developer's own registry. This suite checks:
#   1. the sandbox rs_make builds is a workspace of its own: records_owner
#      in it answers `workspace`, a registry error written in it is seen
#      there, and a project registered only in it resolves; rs_settings and
#      rs_worktree do what the helper says; the trap removes $RS_ROOT, a
#      failed or empty `mktemp -d` stops the suite, and the trap removes
#      nothing outside the temporary parent; the helper drops
#      inherited GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE, GIT_COMMON_DIR,
#      GIT_OBJECT_DIRECTORY, GIT_ALTERNATE_OBJECT_DIRECTORIES and GIT_PREFIX;
#      rs_register, rs_settings and rs_worktree refuse a folder outside
#      $RS_ROOT, the real root included;
#   2. no suite (every test_*.sh and test_*.py here, and every helper here)
#      names a records script through the real scripts folder, except to
#      copy it (`cp`; only the copy command is exempt, not a run later on
#      the same line, and not a cp that holds a command substitution or
#      that a `)` closes before more words). The records scripts are the list below and every
#      script in .agent/scripts that calls a records lookup function
#      (records_root, records_dir, records_issue_dir, records_file, records_owner,
#      records_home_root, records_path, records_ref_file, records_ref_check,
#      resolve_work_plans_dir), so a new
#      caller is covered without an edit here;
#   3. each suite moved onto the sandbox sources the helper;
#   4. the scan itself, on synthetic lines.
#
# The scan reads text, as test_script_tests_hook_scope.sh does: a line
# whose first non-blank character is `#` is a comment; a single-quoted
# string outside double quotes that stands as a word of its own is literal
# text and is dropped before matching (one glued to an unquoted character,
# `"$D"/'../x.sh'`, keeps its text as part of the path); double quotes do
# not split a path; the real scripts folder is `../` from this directory,
# `$(cd "<dir>/.." && pwd)`, $RS_REAL_ROOT or $RS_REAL_SCRIPTS, or any
# variable assigned from one of those (or from `dirname "$(dirname ...`).
# Known limits: a path built at runtime with no such text (a name held in
# a variable, or a path spread over lines) is not seen, and a records
# script's name written in a single-quoted word of its own is read as text.
#
# Hermetic: reads this directory and .agent/scripts; writes only under its
# own $RS_ROOT.
# Run: bash .agent/scripts/tests/test_records_sandbox.sh
#
# Selection declaration for run_script_tests.sh --files: the scan reads
# every suite here and every script in .agent/scripts.
# scans: .agent/scripts/

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/_records_sandbox.sh"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT GIT_DIR GIT_WORK_TREE

# records <ws> <dir> <fn> [args...]: run one records lookup function from
# the sandbox's own copy of the lookup, in <dir>.
records() {
    local ws="$1" dir="$2"
    shift 2
    (cd "$dir" && bash -c 'source "$1/.agent/scripts/_resolve_work_plans_dir.sh" && shift && "$@"' _ "$ws" "$@")
}

echo "TEST: rs_make builds a workspace of its own"
WS="$(rs_make)"; rc=$?
if [[ "$rc" -eq 0 && -d "$WS/.git" && "$WS" == "$RS_ROOT"/* ]]; then
    pass "rs_make: a git repository under \$RS_ROOT"
else
    fail "rs_make: a git repository under \$RS_ROOT (rc=$rc ws=$WS)"
fi
[[ "$(git -C "$WS" branch --show-current)" == main && "$(git -C "$WS" rev-list --count HEAD)" == 1 ]] \
    && pass "rs_make: on main with one commit" || fail "rs_make: on main with one commit"
missing=""
for f in progress_append.sh review_progress.sh dispatch_phase.sh merge_pr.sh cross_model_review.sh \
        worktree_create.sh _resolve_work_plans_dir.sh _project_registry.sh progress_read.py pr_start.py lib; do
    [[ -e "$WS/.agent/scripts/$f" ]] || missing+=" $f"
done
[[ -z "$missing" ]] && pass "rs_make: the scripts, the Python helpers and lib/ are copied" \
    || fail "rs_make: missing from the copy:$missing"
[[ -x "$WS/.agent/scripts/progress_append.sh" ]] && pass "rs_make: the copies keep their execute bit" \
    || fail "rs_make: progress_append.sh copy is not executable"
[[ ! -e "$WS/.agent/scripts/tests" ]] && pass "rs_make: tests/ is not copied" || fail "rs_make: tests/ was copied"
[[ -f "$WS/.agent/project_types/single_project/adapter.sh" && -d "$WS/.agent/project_types/ros2_colcon" ]] \
    && pass "rs_make: .agent/project_types/ is copied" || fail "rs_make: .agent/project_types/ not copied whole"
[[ -f "$WS/.agent/projects.local" && ! -s "$WS/.agent/projects.local" && -d "$WS/.agent/projects.d" ]] \
    && [[ -z "$(ls -A "$WS/.agent/projects.d")" ]] \
    && pass "rs_make: an empty registry and an empty projects.d/" || fail "rs_make: registry not empty, or projects.d/ missing"
WS2="$(rs_make "$RS_ROOT/named/ws")"; rc=$?
[[ "$rc" -eq 0 && "$WS2" == "$RS_ROOT/named/ws" && -f "$WS2/.agent/projects.local" ]] \
    && pass "rs_make <dir>: builds the sandbox at the folder named" || fail "rs_make <dir> (rc=$rc ws=$WS2)"
out="$(rs_make "$WS2" 2>&1)"; rc=$?
[[ "$rc" -ne 0 && "$out" == *"already holds"* ]] && pass "rs_make <dir>: refuses a folder that holds a sandbox already" \
    || fail "rs_make on an existing sandbox (rc=$rc out=$out)"

echo "TEST: the lookup in the sandbox answers for the sandbox"
WSP="$(cd "$WS" && pwd -P)"
out="$(records "$WS" "$WS" records_owner . 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "workspace"$'\t'"$WSP" ]] && pass "records_owner: the sandbox is the workspace" \
    || fail "records_owner in the sandbox (rc=$rc out=$out)"
WT="$(rs_worktree "$WS" 5)"; rc=$?
[[ "$rc" -eq 0 && "$WT" == "$WS/worktrees/workspace/issue-workspace-5" \
        && "$(git -C "$WT" branch --show-current)" == feature/issue-5 ]] \
    && pass "rs_worktree: worktrees/workspace/issue-workspace-5 on feature/issue-5" || fail "rs_worktree (rc=$rc wt=$WT)"
out="$(records "$WS" "$WT" records_owner . 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "workspace"$'\t'"$(cd "$WT" && pwd -P)" ]] \
    && pass "records_owner: the sandbox's worktree is the workspace's" || fail "records_owner in the worktree (rc=$rc out=$out)"
out="$(records "$WS" "$WT" records_dir 5 . 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "$(cd "$WT" && pwd -P)/.agent/work-plans/issue-5" ]] \
    && pass "records_dir: issue 5's records are in its worktree" || fail "records_dir in the worktree (rc=$rc out=$out)"
out="$(rs_worktree "$WS" five 2>&1)"; rc=$?
[[ "$rc" -ne 0 && "$out" == *"numeric issue"* ]] && pass "rs_worktree: refuses an issue that is not a number" \
    || fail "rs_worktree non-numeric (rc=$rc out=$out)"

echo "TEST: a project registered only in the sandbox resolves there"
PROJ="$RS_ROOT/roots/demo"
mkdir -p "$PROJ"
git -C "$PROJ" init -q -b main
git -C "$PROJ" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
out="$(records "$WS" "$PROJ" records_owner . 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "none"$'\t'"$PROJ" ]] && pass "records_owner: an unregistered repository is no project's" \
    || fail "records_owner before registering (rc=$rc out=$out)"
rs_register "$WS" demo single_project "$PROJ"; rc=$?
[[ "$rc" -eq 0 && "$(cat "$WS/.agent/projects.local")" == "demo single_project $PROJ" ]] \
    && pass "rs_register: writes one registry line" || fail "rs_register (rc=$rc file=$(cat "$WS/.agent/projects.local"))"
out="$(records "$WS" "$PROJ" records_owner . 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "project"$'\t'"demo"$'\t'"single_project"$'\t'"$PROJ" ]] \
    && pass "records_owner: the project registered in the sandbox owns its root" || fail "records_owner after registering (rc=$rc out=$out)"
rs_settings "$WS" demo build=none "test=make test"; rc=$?
[[ "$rc" -eq 0 && "$(cat "$WS/.agent/projects.d/demo")" == $'build=none\ntest=make test' ]] \
    && pass "rs_settings: writes the settings file" || fail "rs_settings (rc=$rc)"
out="$(cd "$WS" && bash .agent/scripts/project_setting.sh get demo test 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == "make test" ]] && pass "rs_settings: the sandbox's project_setting.sh reads what it wrote" \
    || fail "project_setting.sh get in the sandbox (rc=$rc out=$out)"
out="$(rs_settings "$WS" demo justakey 2>&1)"; rc=$?
[[ "$rc" -ne 0 && "$out" == *"not key=value"* ]] && pass "rs_settings: refuses a value that is not key=value" \
    || fail "rs_settings bad value (rc=$rc out=$out)"
for fn in rs_register rs_settings rs_worktree; do
    out="$("$fn" "$RS_ROOT/not-a-sandbox" x y z 2>&1)"; rc=$?
    [[ "$rc" -ne 0 && "$out" == *"not a sandbox workspace"* ]] && pass "$fn: refuses a folder rs_make did not build" \
        || fail "$fn outside a sandbox (rc=$rc out=$out)"
done

echo "TEST: a registry error written in the sandbox is seen there"
cp "$WS/.agent/projects.local" "$RS_ROOT/projects.local.good"
echo '!bad single_project /nowhere' >> "$WS/.agent/projects.local"
out="$(records "$WS" "$PROJ" records_owner . 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *"$WS/.agent/projects.local"* ]] \
    && pass "records_owner: rc 2 naming the sandbox's registry" || fail "records_owner on a broken sandbox registry (rc=$rc out=$out)"
cp "$RS_ROOT/projects.local.good" "$WS/.agent/projects.local"

echo "TEST: the trap removes \$RS_ROOT"
child_root="$(bash -c 'source "$1/_records_sandbox.sh"; rs_make >/dev/null; printf "%s\n" "$RS_ROOT"' _ "$SCRIPT_DIR")"
[[ -n "$child_root" && ! -e "$child_root" ]] && pass "a suite's \$RS_ROOT is gone when it exits" \
    || fail "\$RS_ROOT left behind: $child_root"

echo "TEST: a failed mktemp -d stops the suite and removes nothing"
# Stand-ins for mktemp: one fails, one prints nothing and succeeds, one
# prints `.` (the current directory). Each runs in a folder holding a marker
# file, with TMPDIR set elsewhere, so a helper that took the current
# directory as RS_ROOT would remove the marker in its trap.
FAKEBIN="$RS_ROOT/fakebin"
FAKETMP="$RS_ROOT/faketmp"
mkdir -p "$FAKEBIN" "$FAKETMP"
for mode in fail empty dot; do
    case "$mode" in
        fail)  body='exit 1' ;;
        empty) body='exit 0' ;;
        dot)   body='echo .' ;;
    esac
    printf '#!/usr/bin/env bash\n%s\n' "$body" > "$FAKEBIN/mktemp"
    chmod +x "$FAKEBIN/mktemp"
    cwd="$RS_ROOT/cwd-$mode"
    mkdir -p "$cwd"
    : > "$cwd/marker"
    out="$(cd "$cwd" && PATH="$FAKEBIN:$PATH" TMPDIR="$FAKETMP" \
        bash -c 'source "$1/_records_sandbox.sh"; echo reached' _ "$SCRIPT_DIR" 2>&1)"; rc=$?
    if [[ "$rc" -eq 1 && "$out" == *"mktemp -d gave no new folder"* && "$out" != *reached* \
            && -f "$cwd/marker" ]]; then
        pass "mktemp stand-in ($mode): the suite stops and the current directory is untouched"
    else
        fail "mktemp stand-in ($mode) (rc=$rc out=$out marker=$([[ -f "$cwd/marker" ]] && echo kept || echo GONE))"
    fi
done
rm -f "$FAKEBIN/mktemp"

echo "TEST: the trap removes only a folder below the temporary parent"
keep="$RS_ROOT/keep-me"
mkdir -p "$keep"
: > "$keep/marker"
TMPDIR="$FAKETMP" bash -c 'source "$1/_records_sandbox.sh"; RS_ROOT="$2"' _ "$SCRIPT_DIR" "$keep"
[[ -f "$keep/marker" ]] && pass "trap: an RS_ROOT moved outside the temporary parent is not removed" \
    || fail "trap removed $keep, which is outside the temporary parent"
: > "$FAKETMP/marker"
mkdir -p "$FAKETMP/sub"
for bad in "$FAKETMP" "$FAKETMP/sub/.." ""; do
    TMPDIR="$FAKETMP" bash -c 'source "$1/_records_sandbox.sh"; RS_ROOT="$2"' _ "$SCRIPT_DIR" "$bad" 2>/dev/null
    [[ -f "$FAKETMP/marker" && -d "$FAKETMP/sub" ]] \
        && pass "trap: RS_ROOT set to '${bad#"$RS_ROOT"/}' removes nothing" \
        || fail "trap with RS_ROOT='$bad' removed the temporary parent's contents"
done
rm -rf "$FAKETMP/sub" "$FAKETMP/marker"
leftover="$(TMPDIR="$FAKETMP" bash -c 'source "$1/_records_sandbox.sh"; printf "%s\n" "$RS_ROOT"' _ "$SCRIPT_DIR")"
[[ "$leftover" == "$(cd "$FAKETMP" && pwd -P)"/* && ! -e "$leftover" ]] \
    && pass "trap: RS_ROOT is made under \$TMPDIR and removed at exit" || fail "trap under TMPDIR (root=$leftover)"

echo "TEST: the helper drops an inherited git repository"
HOST="$RS_ROOT/host-repo"
git init -q -b main "$HOST"
git -C "$HOST" -c user.name=t -c user.email=t@t commit -q --allow-empty -m host
host_objects="$(find "$HOST/.git/objects" -type f | sort | cksum)"
out="$(GIT_DIR="$HOST/.git" GIT_WORK_TREE="$HOST" GIT_INDEX_FILE="$HOST/.git/index" GIT_COMMON_DIR="$HOST/.git" \
    GIT_OBJECT_DIRECTORY="$HOST/.git/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$HOST/.git/objects" GIT_PREFIX=sub/ \
    bash -c 'source "$1/_records_sandbox.sh"
        printf "vars:%s|%s|%s|%s|%s|%s|%s\n" "${GIT_DIR-unset}" "${GIT_WORK_TREE-unset}" "${GIT_INDEX_FILE-unset}" \
            "${GIT_COMMON_DIR-unset}" "${GIT_OBJECT_DIRECTORY-unset}" "${GIT_ALTERNATE_OBJECT_DIRECTORIES-unset}" "${GIT_PREFIX-unset}"
        ws="$(rs_make)" || exit 3
        wt="$(rs_worktree "$ws" 7)" || exit 4
        printf "top:%s\n" "$(git -C "$ws" rev-parse --show-toplevel)"
        printf "ws:%s\n" "$ws"' _ "$SCRIPT_DIR" 2>&1)"; rc=$?
ws_line="$(grep '^ws:' <<< "$out")"
[[ "$rc" -eq 0 && "$out" == *"vars:unset|unset|unset|unset|unset|unset|unset"* ]] \
    && pass "GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE, GIT_COMMON_DIR, GIT_OBJECT_DIRECTORY, GIT_ALTERNATE_OBJECT_DIRECTORIES and GIT_PREFIX are unset" \
    || fail "inherited git variables (rc=$rc out=$out)"
[[ -n "$ws_line" && "$out" == *"top:${ws_line#ws:}"* ]] \
    && pass "rs_make with inherited git variables builds its own repository" || fail "rs_make's repository (out=$out)"
[[ "$(git -C "$HOST" rev-list --count HEAD)" == 1 && -z "$(git -C "$HOST" branch --list feature/issue-7)" \
        && -z "$(git -C "$HOST" worktree list | sed 1d)" \
        && "$(find "$HOST/.git/objects" -type f | sort | cksum)" == "$host_objects" ]] \
    && pass "the inherited repository gets no commit, branch, worktree or object" \
    || fail "the inherited repository was changed: $(git -C "$HOST" log --oneline | head -3)"

echo "TEST: the registry helpers refuse a folder outside \$RS_ROOT"
before=""
[[ -f "$RS_REAL_ROOT/.agent/projects.local" ]] && before="$(cksum < "$RS_REAL_ROOT/.agent/projects.local")"
out="$(rs_register "$RS_REAL_ROOT" x single_project /nowhere 2>&1)"; rc=$?
after=""
[[ -f "$RS_REAL_ROOT/.agent/projects.local" ]] && after="$(cksum < "$RS_REAL_ROOT/.agent/projects.local")"
[[ "$rc" -ne 0 && "$out" == *"not a sandbox workspace"* && "$before" == "$after" ]] \
    && pass "rs_register: refuses the real root and leaves its registry as it was" \
    || fail "rs_register on the real root (rc=$rc out=$out)"
# A folder shaped like a sandbox (it has .agent/projects.local) but outside
# the calling suite's $RS_ROOT: this suite's, seen from a child's helper.
OUTSIDE="$(rs_make "$RS_ROOT/outside/ws")"
out="$(bash -c 'source "$1/_records_sandbox.sh"
    rs_register "$2" x single_project /nowhere; echo "rc_reg=$?"
    rs_settings "$2" x a=b; echo "rc_set=$?"
    rs_worktree "$2" 9; echo "rc_wt=$?"' _ "$SCRIPT_DIR" "$OUTSIDE" 2>&1)"
[[ "$out" == *"rc_reg=1"* && "$out" == *"rc_set=1"* && "$out" == *"rc_wt=1"* \
        && ! -s "$OUTSIDE/.agent/projects.local" && ! -e "$OUTSIDE/.agent/projects.d/x" \
        && ! -e "$OUTSIDE/worktrees/workspace/issue-workspace-9" ]] \
    && pass "rs_register, rs_settings, rs_worktree: refuse a sandbox-shaped folder outside \$RS_ROOT" \
    || fail "registry helpers outside \$RS_ROOT (out=$out)"
out="$(rs_register "$RS_ROOT/outside/ws/../ws" x single_project /nowhere 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$(cat "$OUTSIDE/.agent/projects.local")" == "x single_project /nowhere" ]] \
    && pass "rs_register: a path with .. that resolves under \$RS_ROOT is accepted" \
    || fail "rs_register with a .. path (rc=$rc out=$out)"

# ------------------------------------------------------------------ scan ---
# The records scripts: the plan's list, and every script that calls a
# records lookup function (outside a comment).
STATIC=(progress_append.sh review_progress.sh dispatch_phase.sh merge_pr.sh _resolve_work_plans_dir.sh
    cross_model_review.sh worktree_create.sh project_setting.sh register_project.sh dashboard.sh
    registration_verify.sh project_integration_audit.sh)
LOOKUP_RE='(^|[^A-Za-z0-9_])(records_root|records_dir|records_issue_dir|records_file|records_owner|records_home_root|records_path|records_ref_file|records_ref_check|resolve_work_plans_dir)([^A-Za-z0-9_]|$)'

echo "TEST: the records scripts"
for s in "${STATIC[@]}"; do
    [[ -f "$RS_REAL_SCRIPTS/$s" ]] || fail "listed records script $s does not exist (renamed? update STATIC)"
done
DYN=()
shopt -s nullglob
for f in "$RS_REAL_SCRIPTS"/*.sh "$RS_REAL_SCRIPTS"/*.py "$RS_REAL_SCRIPTS"/lib/*.py; do
    if awk '!/^[[:space:]]*#/' "$f" | grep -qE "$LOOKUP_RE"; then
        DYN+=("$(basename "$f")")
    fi
done
shopt -u nullglob
dyn_ok=1
for s in progress_append.sh review_progress.sh dispatch_phase.sh worktree_create.sh cross_model_review.sh _resolve_work_plans_dir.sh; do
    [[ " ${DYN[*]} " == *" $s "* ]] || dyn_ok=0
done
[[ "$dyn_ok" -eq 1 ]] && pass "the lookup-caller scan finds the known callers (${#DYN[@]}: ${DYN[*]})" \
    || fail "the lookup-caller scan missed a known caller (found: ${DYN[*]})"
mapfile -t NAMES < <(printf '%s\n' "${STATIC[@]}" "${DYN[@]}" | sort -u)
pass "the guard covers ${#NAMES[@]} records scripts: ${NAMES[*]}"

# scan_text <names-file> <file>...: print `<file>:<line>: <text>` for each
# line that names a records script through the real scripts folder. Exits
# non-zero (awk's own status) when it cannot read a file, or 2 when the
# names file is unreadable or empty, so a failed read is never a clean scan.
scan_text() {
    local names="$1"
    shift
    awk -v names_file="$names" '
        function esc(s) { gsub(/\./, "[.]", s); return s }
        function word_after(s, i) { return substr(s, i, 1) ~ /[A-Za-z0-9_]/ }
        # the text holds $v or ${v} (not a longer name that starts with v)
        function has_var(s, v,   i, rest) {
            rest = s
            while ((i = index(rest, "$" v)) > 0) {
                if (!word_after(rest, i + 1 + length(v))) return 1
                rest = substr(rest, i + 1)
            }
            return index(s, "${" v "}") > 0
        }
        # strip_sq: drop each single-quoted string that stands as a word of
        # its own (quoted text, such as a message), but only outside a
        # double-quoted string, where an apostrophe is just a character.
        # A piece glued to an unquoted character of a word (`"$D"/'../x.sh'`)
        # is part of a path: its quotes go and its text stays. One glued only
        # to a double quote (the '"'"' idiom) is still quoted text.
        function strip_sq(s,   out, i, j, n, c, dq, prev, nxt, piece) {
            n = length(s); dq = 0; out = ""
            for (i = 1; i <= n; i++) {
                c = substr(s, i, 1)
                if (c == "\\" && i < n) { out = out c substr(s, i + 1, 1); i++; continue }
                if (c == "\"") dq = !dq
                else if (c == "\047" && !dq) {
                    j = index(substr(s, i + 1), "\047")
                    if (j == 0) { out = out substr(s, i); break }
                    piece = substr(s, i + 1, j - 1)
                    prev = (i > 1) ? substr(s, i - 1, 1) : ""
                    nxt = substr(s, i + j + 1, 1)
                    if ((prev != "" && prev !~ /[[:space:]=("]/) || (nxt != "" && nxt !~ /[[:space:];|&)"]/))
                        out = out piece
                    i += j
                    continue
                }
                out = out c
            }
            return out
        }
        function real_rhs(s,   v) {
            if (s ~ /[.][.]\//) return 1
            if (s ~ /[.][.]"?[[:space:]]*&&[[:space:]]*pwd\)/) return 1
            if (s ~ /dirname "[$][(]dirname/) return 1
            for (v in real) if (has_var(s, v)) return 1
            return 0
        }
        BEGIN {
            while ((r = (getline n < names_file)) > 0) if (n != "") alt = alt (alt == "" ? "" : "|") esc(n)
            if (r < 0 || alt == "") {
                print "scan_text: cannot read a records script name from " names_file > "/dev/stderr"
                exit 2
            }
            tail = "(" alt ")([^A-Za-z0-9_.]|$)"
            path = "([^[:space:]\"]*/)?"
        }
        FNR == 1 { delete real; real["RS_REAL_ROOT"] = 1; real["RS_REAL_SCRIPTS"] = 1 }
        /^[[:space:]]*#/ { next }
        {
            l = $0
            l = strip_sq(l)
            if (match(l, /^[[:space:]]*((local|export|readonly)[[:space:]]+|declare[[:space:]]+(-[A-Za-z]+[[:space:]]+)?)?[A-Za-z_][A-Za-z0-9_]*=/)) {
                a = substr(l, RSTART, RLENGTH)
                sub(/=$/, "", a)
                sub(/^.*[[:space:]]/, "", a)
                if (real_rhs(substr(l, RSTART + RLENGTH))) real[a] = 1
            }
            # A copy (`cp`) is exempt, and only the copy: the line is cut
            # into commands at ; & | (&& and || included) and each command
            # that is a cp is dropped, so a run on the same line is seen.
            # A cp command that holds a command substitution (`$(` or a
            # backquote) in its words, or that a `)` closes before more
            # words (`x=$(cp a b) bash ...`), is kept: it can run something.
            # `$(cd "<dir>/.." && pwd)` is kept whole as `..@PWD)` and is not
            # such a run.
            gsub(/[.][.]"?[[:space:]]*&&[[:space:]]*pwd[)]/, "..@PWD)", l)
            n = split(l, seg, /[;&|]/)
            l = ""
            for (k = 1; k <= n; k++) {
                if (match(seg[k], /^[[:space:]]*(([A-Za-z_][A-Za-z0-9_]*="?)?[$]?[(][[:space:]]*|([{]|!|if|then|else|elif|do|while|until)[[:space:]]+)*cp[[:space:]]/)) {
                    rest = substr(seg[k], RLENGTH + 1)
                    gsub(/[$][(]cd[[:space:]][^()]*@PWD[)]/, "", rest)
                    if (rest !~ /[$][(]|`|[)]"?[[:space:]]+[^[:space:]]/) continue
                }
                l = l " ; " seg[k]
            }
            # Double quotes do not split a word: `"$D"/x.sh` is `$D/x.sh`.
            gsub(/"/, "", l)
            hit = 0
            if (l ~ ("[.][.]/" path tail)) hit = 1
            else if (l ~ ("[.][.]@PWD[)]/" tail)) hit = 1
            else for (v in real) {
                if (l ~ ("[$]" v "/" path tail) || l ~ ("[$][{]" v "[}]/" path tail)) { hit = 1; break }
            }
            if (hit) print FILENAME ":" FNR ": " $0
        }
    ' "$@"
}

NAMES_FILE="$RS_ROOT/records_names"
printf '%s\n' "${NAMES[@]}" > "$NAMES_FILE"

echo "TEST: the scan, on synthetic lines"
SYN="$RS_ROOT/synthetic"
mkdir -p "$SYN"
# flagged: each line names a records script through the real folder
printf '%s\n' \
    'PA="$SCRIPT_DIR/../progress_append.sh"' \
    'out=$(bash "${SCRIPT_DIR}/../dispatch_phase.sh" next)' \
    'H="$(cd "$SCRIPT_DIR/.." && pwd)/merge_pr.sh"' \
    'bash "$RS_REAL_SCRIPTS/worktree_create.sh" --issue 1' \
    'source "$RS_REAL_ROOT/.agent/scripts/_resolve_work_plans_dir.sh"' \
    'ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"' \
    'bash "$ROOT/.agent/scripts/cross_model_review.sh"' \
    'local top="$RS_REAL_ROOT"' \
    'sed -n 1p "${top}/.agent/scripts/review_progress.sh"' \
    'WS_REAL="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"' \
    'bash "$WS_REAL/.agent/scripts/project_setting.sh" list x' \
    'cp a b && bash "$SCRIPT_DIR/../progress_append.sh"' \
    'cp "$SCRIPT_DIR/../merge_pr.sh" "$sb/"; bash "$RS_REAL_SCRIPTS/merge_pr.sh"' \
    'if cp x y; then source "$RS_REAL_ROOT/.agent/scripts/_resolve_work_plans_dir.sh"; fi' \
    'cp a b || bash "${SCRIPT_DIR}/../dispatch_phase.sh" | tee log' \
    'fail "can'"'"'t"; bash "$SCRIPT_DIR/../progress_append.sh" || fail "won'"'"'t run"' \
    'echo "it'"'"'s"; source "$RS_REAL_SCRIPTS/_resolve_work_plans_dir.sh"; echo "that'"'"'s it"' \
    'msg="don'"'"'t \"stop\" here"; bash "${SCRIPT_DIR}/../merge_pr.sh" --pr 1; msg="won'"'"'t"' \
    'cp "$(bash "$SCRIPT_DIR/../progress_append.sh")" x' \
    'x=$(cp a b) bash "$SCRIPT_DIR/../progress_append.sh"' \
    'cp `bash "$RS_REAL_SCRIPTS/merge_pr.sh"` x' \
    'bash "$SCRIPT_DIR"/'"'"'../progress_append.sh'"'"'' \
    'bash "$RS_REAL_SCRIPTS"/'"'"'dispatch_phase.sh'"'"' next' \
    > "$SYN/flagged.sh"
# clean: comments, copies, sandbox copies, quoted text, other scripts
printf '%s\n' \
    '# bash "$SCRIPT_DIR/../progress_append.sh"' \
    '    cp "$SCRIPT_DIR/../merge_pr.sh" "$sb/.agent/scripts/"' \
    'cp "$RS_REAL_SCRIPTS/dispatch_phase.sh" "$sb/.agent/scripts/"' \
    'bash "$RS_WS/.agent/scripts/progress_append.sh"' \
    'bash "$sb/.agent/scripts/merge_pr.sh" --pr 1' \
    'echo '"'"'run $SCRIPT_DIR/../dispatch_phase.sh by hand'"'"'' \
    'bash "$SCRIPT_DIR/../_bookkeeping.sh" --review' \
    'bash "$SCRIPT_DIR/../merge_pr_helper.sh"' \
    'RS_REAL_ROOTS=x; bash "$RS_REAL_ROOTS/progress_append.sh"' \
    'cp "$SCRIPT_DIR/../merge_pr.sh" "$sb/" && bash "$sb/.agent/scripts/merge_pr.sh"' \
    'mkdir -p d; cp "$RS_REAL_SCRIPTS/progress_append.sh" d/ && chmod +x d/progress_append.sh' \
    'if cp "$SCRIPT_DIR/../review_progress.sh" "$sb/"; then echo ok; fi' \
    'x="$(cp "$RS_REAL_SCRIPTS/dispatch_phase.sh" "$sb/" 2>&1)"' \
    'cp "$(cd "$SCRIPT_DIR/.." && pwd)/merge_pr.sh" "$sb/"' \
    'echo "it'"'"'s" '"'"'run $SCRIPT_DIR/../dispatch_phase.sh'"'"' "that'"'"'s all"' \
    > "$SYN/clean.sh"
raw="$(scan_text "$NAMES_FILE" "$SYN/flagged.sh")" || fail "scan: scan_text failed on flagged.sh"
got="$(sed -E 's/^[^:]*:([0-9]+):.*/\1/' <<< "$raw" | tr '\n' ' ')"
want="1 2 3 4 5 7 9 11 12 13 14 15 16 17 18 19 20 21 22 23 "
[[ "$got" == "$want" ]] && pass "scan: flags every real-folder call (lines $want)" \
    || fail "scan: flagged lines '$got', expected '$want'"
got="$(scan_text "$NAMES_FILE" "$SYN/clean.sh")"; rc=$?
[[ "$rc" -eq 0 && -z "$got" ]] && pass "scan: comments, copies, sandbox copies, quoted text and other scripts are not flagged" \
    || fail "scan: flagged clean lines: $got"

out="$(scan_text "$NAMES_FILE" "$SYN/clean.sh" "$SYN/no-such-file.sh" 2>&1)"; rc=$?
[[ "$rc" -ne 0 ]] && pass "scan: an unreadable suite file makes scan_text fail (rc=$rc)" \
    || fail "scan: scan_text passed with an unreadable file (out=$out)"
out="$(scan_text "$RS_ROOT/no-such-names" "$SYN/flagged.sh" 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *"cannot read a records script name"* ]] \
    && pass "scan: a missing names file makes scan_text fail" || fail "scan: missing names file (rc=$rc out=$out)"
: > "$RS_ROOT/empty-names"
out="$(scan_text "$RS_ROOT/empty-names" "$SYN/flagged.sh" 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *"cannot read a records script name"* ]] \
    && pass "scan: an empty names file makes scan_text fail" || fail "scan: empty names file (rc=$rc out=$out)"

echo "TEST: no suite runs a records script through the real scripts folder"
shopt -s nullglob
SCANNED=("$SCRIPT_DIR"/test_*.sh "$SCRIPT_DIR"/test_*.py "$SCRIPT_DIR"/_*.sh)
shopt -u nullglob
if [[ ${#SCANNED[@]} -lt 50 ]]; then
    fail "scan: only ${#SCANNED[@]} files found in $SCRIPT_DIR -- the glob is broken"
fi
# Text reads: a suite may read a records script's words through the real
# folder (a pin on its text), never run it. Each entry is
# <suite>:<line>, the whole line of that suite that reads the script, as
# the file holds it. A hit is exempt only when its line, leading and
# trailing blanks aside, is equal to an entry of its own suite; any other
# line naming a records script is flagged. An entry that matches no line
# is stale, and one that matches more than one line is doubled; both fail.
# A line scan sees one line only: what a `for` list line feeds into the
# loop body on the lines after it is not checked, so the dispatch_phase.sh
# entry exempts its list line and nothing more.
TEXT_READS=(
    # The nightly-check wording pin (issue 696) greps the real
    # dispatch_phase.sh with other documents in one `for f in` list.
    'test_skill_paths.sh:for f in "$RI" "$AF" "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "$WS_ROOT/docs/design.md" "$WS_ROOT/.agent/scripts/dispatch_phase.sh" "$WS_ROOT/.agent/scripts/ci_wait.sh" "$SKILLS/onboard-project/SKILL.md"; do'
    # Issue 596 part 1 pins the audit's evidence phrase for a root that
    # is not a repository through the real project_integration_audit.sh.
    'test_skill_paths.sh:has "$WS_ROOT/.agent/scripts/project_integration_audit.sh" "project_integration_audit.sh: the github fact'"'"'s evidence for a root that is not a repository is the phrase design-discussion keys on" \'
)
# text_read_of <suite> <line>: print the TEXT_READS entry equal to <line>
# of <suite>, leading and trailing blanks aside, or fail when none is.
# <line> is the file's own line (scan_text prints $0, not its stripped
# copy), so the comparison is on the text as written.
text_read_of() {
    local base="$1" text="$2" e
    text="${text#"${text%%[![:space:]]*}"}"
    text="${text%"${text##*[![:space:]]}"}"
    for e in "${TEXT_READS[@]}"; do
        [[ "$e" == "$base:$text" ]] && { printf '%s\n' "$e"; return 0; }
    done
    return 1
}
# match_text_reads <suite> <hits>: count each exempt hit in TEXT_READ_USED
# and leave the hits that are not exempt in TR_LEFT (globals, not output:
# a command substitution would drop the counts with its subshell).
match_text_reads() {
    local base="$1" h e
    TR_LEFT=""
    while IFS= read -r h; do
        [[ -z "$h" ]] && continue
        if e="$(text_read_of "$base" "${h#*:*: }")"; then
            TEXT_READ_USED[$e]=$(( ${TEXT_READ_USED[$e]:-0} + 1 ))
        else
            TR_LEFT+="$h"$'\n'
        fi
    done <<< "$2"
}
# text_read_problem <entry>: print why the entry's count is wrong (stale
# or doubled), or fail when it matched exactly one line.
text_read_problem() {
    local c="${TEXT_READ_USED[$1]:-0}"
    [[ "$c" -eq 0 ]] && { echo "matches no line any more: stale entry in TEXT_READS"; return 0; }
    [[ "$c" -gt 1 ]] && { echo "matches $c lines: a doubled read, or another line equal to it"; return 0; }
    return 1
}

echo "TEST: the text-read exemption, on synthetic lines"
TR_HAS="${TEXT_READS[1]#test_skill_paths.sh:}"
TR_FOR="${TEXT_READS[0]#test_skill_paths.sh:}"
for t in "    $TR_HAS" "$TR_FOR" "$TR_FOR   "; do
    text_read_of test_skill_paths.sh "$t" > /dev/null && pass "exemption: the genuine line is a read: ${t:0:60}" \
        || fail "exemption: the genuine line was not exempt: $t"
done
for t in \
    "${TR_HAS% \\}"' && "$WS_ROOT/.agent/scripts/"project_integration_audit.sh --format text' \
    "$TR_FOR"' "$f" --help; done' \
    'has "$WS_ROOT/.agent/scripts/project_integration_audit.sh" "project_integration_audit.sh: the github fact is another message" \' \
    '"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text' \
    'out="$("$WS_ROOT/.agent/scripts/project_integration_audit.sh")"'; do
    text_read_of test_skill_paths.sh "$t" > /dev/null && fail "exemption: a line other than the read passed: $t" \
        || pass "exemption: not the read: ${t:0:70}"
done
text_read_of test_other.sh "$TR_HAS" > /dev/null && fail "exemption: an entry exempted a line of another suite" \
    || pass "exemption: an entry exempts only a line of its own suite"
declare -A TEXT_READ_USED=()
match_text_reads test_skill_paths.sh "x.sh:1: $TR_HAS"$'\n'"x.sh:2: $TR_HAS"$'\n'"x.sh:3: $TR_FOR"
[[ -z "$TR_LEFT" ]] && msg="$(text_read_problem "${TEXT_READS[1]}")" && [[ "$msg" == *"matches 2 lines"* ]] \
    && pass "exemption: an entry that matches two lines is reported doubled" \
    || fail "exemption: a doubled line was not reported (left=$TR_LEFT msg=${msg:-})"
text_read_problem "${TEXT_READS[0]}" > /dev/null && fail "exemption: an entry matching one line was reported" \
    || pass "exemption: an entry that matches one line is not reported"
TEXT_READ_USED=()
msg="$(text_read_problem "${TEXT_READS[0]}")" && [[ "$msg" == *"stale entry"* ]] \
    && pass "exemption: an entry that matches no line is reported stale" \
    || fail "exemption: a stale entry was not reported (msg=${msg:-})"

TEXT_READ_USED=()
for f in "${SCANNED[@]}"; do
    base="$(basename "$f")"
    hits="$(scan_text "$NAMES_FILE" "$f" 2>&1)"; rc=$?
    if [[ "$rc" -ne 0 ]]; then
        fail "$base: the scan could not read it (rc=$rc): $hits"
        continue
    fi
    match_text_reads "$base" "$hits"
    if [[ -z "$TR_LEFT" ]]; then
        pass "$base"
    else
        fail "$base names a records script through the real scripts folder (run it from an rs_make sandbox):"$'\n'"${TR_LEFT%$'\n'}"
    fi
done
for e in "${TEXT_READS[@]}"; do
    if msg="$(text_read_problem "$e")"; then
        fail "text read ${e:0:80}... $msg"
    else
        pass "text read ${e:0:80}... matches its one line"
    fi
done

echo "TEST: the suites moved onto the sandbox source the helper"
MOVED=(test_progress_append.sh test_plan_correlation.sh test_address_findings.sh test_review_code_convergence.sh
    test_triage_reviews_integration.sh test_records_write_gate.sh test_resolve_work_plans_dir.sh test_merge_pr.sh
    test_merge_pr_gate.sh test_package_issue_loop.sh test_worktree_create.sh test_cross_model_review.sh
    test_project_integration_audit.sh test_dispatch_phase.sh test_merge_pr_skill.sh test_issue_review_entry.sh)
for s in "${MOVED[@]}"; do
    if [[ ! -f "$SCRIPT_DIR/$s" ]]; then
        fail "$s: not found (renamed? update MOVED)"
    elif grep -qE '^source "\$SCRIPT_DIR/_records_sandbox\.sh"$' "$SCRIPT_DIR/$s"; then
        pass "$s sources _records_sandbox.sh"
    else
        fail "$s does not source _records_sandbox.sh at the top level"
    fi
done

echo ""
echo "test_records_sandbox: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
