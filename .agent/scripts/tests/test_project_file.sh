#!/usr/bin/env bash
# Tests for the per-project settings file .agent/projects.d/<name>
# (issue #332, PR 1): its grammar and keys (_project_registry.sh), the one
# writer and project_setting.sh, the records combinations and the refusal
# of a records repository that is a workspace, the provisional defaults
# (asserted through project_records_default, never as literals), the
# dispatcher and adapters reading the keys and nothing else (issue #265
# part 4 retired the legacy projects.d/<name>.sh and the shared
# project_config.sh), and
# validate/dashboard reporting a malformed file.
#
# Every fixture is synthetic, built in a sandbox workspace under $TMPDIR
# (a git repository of its own, with copies of the real scripts); no test
# touches the real workspace, its registry or a real project checkout.
#
# Run: bash .agent/scripts/tests/test_project_file.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): the
# registry reads it by a path built from the project's type.
# covers: .agent/project_types/single_project/unused_settings

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"

PASS=0
FAIL=0

# Wait up to 10 s for a lock test's marker file. A marker that never
# appears is a failure naming it, so a slow machine fails here, loudly,
# and not at a later assertion that depends on it.
wait_for_marker() {  # <file> <what it marks>
    local _i
    for _i in $(seq 1 100); do [ -e "$1" ] && return 0; sleep 0.1; done
    assert_eq "marker appeared within 10 s: $2 ($1)" "present" "absent"
}

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    expected: ${expected}"
        echo "    actual:   ${actual}"
        FAIL=$((FAIL + 1))
    fi
}

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    needle:   ${needle}"
        echo "    haystack: ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    unexpected needle: ${needle}"
        echo "    haystack:          ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

# ---- Sandbox helpers ----

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# A sandbox workspace: a git repository with copies of the real scripts and
# adapters committed, an origin remote, and NO workspace marker files (so a
# clone of it is caught by the path check alone).
make_sandbox() {
    local sb
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/project_types"
    cp -r "$REAL_ROOT/.agent/scripts" "$sb/.agent/scripts"
    rm -rf "$sb/.agent/scripts/tests"
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$REAL_ROOT/.agent/project_types/ros2_colcon" \
        "$sb/.agent/project_types/"
    printf '.agent/projects.local\n.agent/projects.d/\n.agent/project_config.sh\n.agent/scratchpad/\n' > "$sb/.gitignore"
    gitq -C "$sb" init --quiet
    gitq -C "$sb" add -A
    gitq -C "$sb" commit --quiet -m sandbox
    gitq -C "$sb" remote add origin "git@github.com:example/ws-sandbox.git"
    echo "$sb"
}

# A synthetic project shaped like the Target's acceptance case: a
# single-repository web app, no remote (no GitHub issues or pull requests).
# make_project <sb> <name> → prints its path; registers it.
make_project() {
    local sb="$1" name="$2" dir
    dir="$(mktemp -d -p "$SANDBOX")/$name"
    mkdir -p "$dir/src"
    echo '{"name": "webapp"}' > "$dir/package.json"
    echo "<html></html>" > "$dir/src/index.html"
    gitq -C "$dir" init --quiet
    gitq -C "$dir" add -A
    gitq -C "$dir" commit --quiet -m init
    echo "$name single_project $dir" >> "$sb/.agent/projects.local"
    echo "$dir"
}

# A stub command that prints where it ran and its arguments.
make_stub() {
    local sb="$1" name="$2" rc="${3:-0}"
    mkdir -p "$sb/bin"
    cat > "$sb/bin/$name" <<EOF
#!/usr/bin/env bash
echo "STUB_${name}_RAN_IN:\$(pwd -P) args:\$*"
exit $rc
EOF
    chmod +x "$sb/bin/$name"
    echo "$sb/bin/$name"
}

pfile() { echo "$1/.agent/projects.d/$2"; }

write_pfile() {
    local sb="$1" name="$2"
    mkdir -p "$sb/.agent/projects.d"
    cat > "$(pfile "$sb" "$name")"
}

# Run a registry function inside the sandbox (sourcing its copy).
reg() {
    local sb="$1"
    shift
    bash -c 'source "$1/.agent/scripts/_project_registry.sh"; shift; "$@"' _ "$sb" "$@"
}

ps_run() {
    local sb="$1"
    shift
    (cd "$sb" && "$sb/.agent/scripts/project_setting.sh" "$@")
}

# A git repository at <dir> with an origin remote <url> (empty: none).
make_records_repo() {
    local dir="$1" url="${2:-}"
    mkdir -p "$dir"
    gitq -C "$dir" init --quiet
    echo "records" > "$dir/README"
    gitq -C "$dir" add -A
    gitq -C "$dir" commit --quiet -m init
    [ -n "$url" ] && gitq -C "$dir" remote add origin "$url"
    return 0
}

# ---- Grammar ----

test_no_file_is_all_defaults() {
    echo "TEST: no settings file: valid, every setting at its default"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "check exits 0" "0" "$rc"
    assert_contains "says there is no file" "no settings file for 'alpha'" "$out"
    rc=0
    out="$(ps_run "$sb" get alpha build 2>&1)" || rc=$?
    assert_eq "get of an absent key exits 1" "1" "$rc"
}

test_grammar_comments_blanks_crlf() {
    echo "TEST: comments, blank lines, surrounding blanks and CRLF; '#' inside a command is kept"
    local sb out
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf '# a comment\r\n\r\n   build = make all#target \r\n  # indented comment\ntest=make check\n' \
        | write_pfile "$sb" alpha
    out="$(ps_run "$sb" get alpha build)"
    assert_eq "build value trimmed, '#' kept" "make all#target" "$out"
    out="$(ps_run "$sb" get alpha test)"
    assert_eq "test value read" "make check" "$out"
}

test_grammar_errors() {
    echo "TEST: unknown key, duplicate key, empty value, no '=' and bad values are errors naming file and line"
    local sb out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    local f
    f="$(pfile "$sb" alpha)"

    printf 'build=make\nbuld=make\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "unknown key: exit 2" "2" "$rc"
    assert_contains "unknown key named with file:line" "$f:2: unknown key 'buld'" "$out"
    assert_contains "known keys listed" "known keys: build test install bootstrap_url source source_ref source_path location location_path tracking instructions goals design roadmap ci_wait background_checks private_folder pytest_timeout test_layer_timeout test_suite_command test_suite_repo test_suite_branch test_suite_timeout test_suite_grace home_repo" "$out"

    printf 'build=make\nbuild=make all\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "duplicate key: exit 2" "2" "$rc"
    assert_contains "duplicate named" "$f:2: duplicate key 'build'" "$out"

    printf 'test=\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "empty value: exit 2" "2" "$rc"
    assert_contains "empty value named" "$f:1: empty value for 'test'" "$out"

    printf 'just words\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "no '=': exit 2" "2" "$rc"
    assert_contains "no '=' named" "$f:1: expected key=value" "$out"

    printf 'location=elsewhere\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "bad location: exit 2" "2" "$rc"
    assert_contains "bad location named" "location must be 'project' or 'outside'" "$out"

    printf 'location=outside\nlocation_path=relative/dir\ntracking=untracked\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "relative location_path: exit 2" "2" "$rc"
    assert_contains "absolute path required" "location_path must be an absolute path" "$out"

    printf 'bootstrap_url=ftp://host/bootstrap.yaml\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "bad bootstrap_url: exit 2" "2" "$rc"

    printf 'instructions=maybe\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "bad instructions: exit 2" "2" "$rc"
}

test_command_shell_syntax_refused() {
    echo "TEST: a command with shell syntax is refused with 'point the key at a script'"
    local sb out rc v
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    for v in 'cmake -S . -B build && cmake --build build' 'make | tee log' 'echo "hi"' "echo 'hi'" \
        'make $TARGET' 'make; make test' 'make > log' 'run (x)' 'make `x`' 'a\b'; do
        printf 'build=%s\n' "$v" | write_pfile "$sb" alpha
        rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
        assert_eq "refused: $v" "2" "$rc"
        assert_contains "points at a script: $v" "point the key at a script" "$out"
    done
    printf 'build=none\ntest=./scripts/test.sh --fast\ninstall=/opt/tools/deploy *.whl\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "none, a relative script and a glob-looking word are accepted" "0" "$rc"
}

test_command_env_assignment_refused() {
    echo "TEST: a command whose first word is VAR=value is refused (it would run as a command of that name); a later VAR=value argument is fine"
    local sb f out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    printf 'build=CC=gcc make\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "check exits 2" "2" "$rc"
    assert_contains "named with file:line" "$f:1: 'build' starts with an environment assignment 'CC=gcc'" "$out"
    assert_contains "points at a script" "point the key at a script that sets the variable instead (build=./scripts/build.sh" "$out"
    rm -f "$f"
    rc=0; out="$(ps_run "$sb" set alpha "test=LANG=C make test" 2>&1)" || rc=$?
    assert_eq "set refuses it: exit 2" "2" "$rc"
    assert_contains "set names it" "'test' starts with an environment assignment 'LANG=C'" "$out"
    assert_eq "set wrote nothing" "no" "$([ -e "$f" ] && echo yes || echo no)"
    rc=0; ps_run "$sb" set alpha "build=make CC=gcc" >/dev/null 2>&1 || rc=$?
    assert_eq "VAR=value after the first word is an argument: set exits 0" "0" "$rc"
}

test_command_tilde_word_refused() {
    echo "TEST: a command word starting with '~' is refused (no shell expands it); '~' inside a word and glob characters are literal and accepted"
    local sb f out rc v
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    # The tildes are meant literally: these are the values the check refuses.
    # shellcheck disable=SC2088
    for v in '~/bin/build' '~' 'make -C ~/src' 'make DEST=x ~other/y'; do
        printf 'build=%s\n' "$v" | write_pfile "$sb" alpha
        rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
        assert_eq "check refuses: $v" "2" "$rc"
        assert_contains "names the word and points at a script: $v" "has a word starting with '~'" "$out"
        assert_contains "hint: $v" "point the key at a script or an absolute path" "$out"
        rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || rc=$?
        assert_eq "the adapter stops: $v" "yes" "$([ "$rc" -ne 0 ] && echo yes || echo no)"
    done
    rm -f "$f"
    rc=0; out="$(ps_run "$sb" set alpha "test=~/bin/test" 2>&1)" || rc=$?
    assert_eq "set refuses it: exit 2" "2" "$rc"
    assert_contains "set names it" "'test' has a word starting with '~' ('~/bin/test')" "$out"
    assert_eq "set wrote nothing" "no" "$([ -e "$f" ] && echo yes || echo no)"
    rc=0; ps_run "$sb" set alpha "build=git log HEAD~1" "test=./run *.py [ab]?" >/dev/null 2>&1 || rc=$?
    assert_eq "a '~' inside a word and glob characters are accepted: set exits 0" "0" "$rc"
    assert_eq "stored literally" "./run *.py [ab]?" "$(ps_run "$sb" get alpha test 2>/dev/null)"
}

test_registry_refuses_dot_sh_name() {
    echo "TEST: a registry name ending in .sh is refused (it would collide with a legacy file)"
    local sb out rc=0
    sb="$(make_sandbox)"
    mkdir -p "$sb/proj"
    echo "tools.sh single_project $sb/proj" > "$sb/.agent/projects.local"
    out="$(reg "$sb" registry_entries "$sb" 2>&1)" || rc=$?
    assert_eq "parse fails" "2" "$rc"
    assert_contains "says why" "may not end in '.sh'" "$out"
}

# ---- Records combinations and defaults ----

test_absent_pair_resolves_to_default() {
    echo "TEST: an absent location/tracking pair resolves to the accepts-footprint default, (project, project)"
    local sb out dflt dloc dtrack rec
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf 'build=make\n' | write_pfile "$sb" alpha
    dflt="$(reg "$sb" project_records_default "$sb" alpha accepts-footprint)"
    IFS=$'\t' read -r dloc dtrack _ <<< "$dflt"
    rec="$(reg "$sb" project_records_check "$sb" alpha 2>/dev/null)"
    assert_eq "resolved pair equals project_records_default's" "$dloc	$dtrack	" "$rec"
    assert_eq "and that default is (project, project)" "project	project" "$dloc	$dtrack"
    # The zero-footprint mode never resolves a file: no file says it.
    out="$(reg "$sb" project_records_default "$sb" alpha zero-footprint)"
    assert_contains "zero-footprint mode is marked provisional" "provisional" "$out"
    assert_contains "accepts-footprint default is marked provisional" "provisional" "$dflt"
}

test_default_outside_layout_comes_from_the_function() {
    echo "TEST: location=outside without location_path uses project_records_default's layout"
    local sb out layout rec
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf 'location=outside\ntracking=untracked\n' | write_pfile "$sb" alpha
    layout="$(reg "$sb" project_records_default "$sb" alpha zero-footprint | cut -f3)"
    rec="$(reg "$sb" project_records_check "$sb" alpha 2>/dev/null || true)"
    assert_eq "location_path filled from the function" "outside	untracked	$layout" "$rec"
    out="$(reg "$sb" project_records_check "$sb" alpha 2>&1 >/dev/null || true)"
    assert_contains "said to be the provisional default" "provisional default" "$out"
}

test_valid_combinations_on_acceptance_shape() {
    echo "TEST: the acceptance shape (no-remote web app) validates with every valid combination"
    local sb out rc dir recs
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" webapp)"
    recs="$(mktemp -d -p "$SANDBOX")"

    printf 'location=project\ntracking=project\n' | write_pfile "$sb" webapp
    rc=0; out="$(ps_run "$sb" check webapp 2>&1)" || rc=$?
    assert_eq "(project, project): valid and honoured, exit 0" "0" "$rc"

    printf 'location=project\ntracking=untracked\n' | write_pfile "$sb" webapp
    rc=0; out="$(ps_run "$sb" check webapp 2>&1)" || rc=$?
    assert_eq "(project, untracked): valid, not yet honoured, exit 3" "3" "$rc"
    assert_contains "flagged not yet honoured, citing the lookup issue" "not yet honoured" "$out"
    assert_contains "cites #393" "#393" "$out"

    printf 'location=outside\nlocation_path=%s/untracked\ntracking=untracked\n' "$recs" | write_pfile "$sb" webapp
    rc=0; out="$(ps_run "$sb" check webapp 2>&1)" || rc=$?
    assert_eq "(outside, untracked): exit 3" "3" "$rc"

    make_records_repo "$recs/repo" "git@example.org:someone/webapp-records.git"
    printf 'location=outside\nlocation_path=%s/repo\ntracking=repo\n' "$recs" | write_pfile "$sb" webapp
    rc=0; out="$(ps_run "$sb" check webapp 2>&1)" || rc=$?
    assert_eq "(outside, repo) with a separate records repository: exit 3" "3" "$rc"

    printf 'location=outside\nlocation_path=%s/not-yet\ntracking=repo\n' "$recs" | write_pfile "$sb" webapp
    rc=0; out="$(ps_run "$sb" check webapp 2>&1)" || rc=$?
    assert_eq "(outside, repo) not cloned yet: valid, exit 3" "3" "$rc"
    assert_contains "unverifiable until cloned" "unverifiable until cloned" "$out"
    [ -n "$dir" ]
}

test_refused_combinations() {
    echo "TEST: refused combinations stop check and the dispatcher"
    local sb out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null

    printf 'location=outside\nlocation_path=/srv/r\ntracking=project\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "(outside, project) refused" "2" "$rc"

    printf 'tracking=repo\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "(project, repo) refused" "2" "$rc"
    assert_contains "says repo needs outside" "needs location=outside" "$out"

    printf 'location_path=/srv/r\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "location_path without outside refused" "2" "$rc"

    printf 'location=outside\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "outside without tracking refused" "2" "$rc"

    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha project_root 2>&1)" || rc=$?
    assert_eq "dispatcher stops on a refused combination" "1" "$rc"
}

# ---- A records repository must not be a workspace ----

refuse_case() {
    local label="$1" sb="$2" recdir="$3" needle="$4" out rc=0
    printf 'location=outside\nlocation_path=%s\ntracking=repo\n' "$recdir" | write_pfile "$sb" alpha
    out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "$label: refused (exit 2)" "2" "$rc"
    assert_contains "$label: plain rule stated" "a records repository must not be a workspace" "$out"
    assert_contains "$label: names the check" "$needle" "$out"
}

test_records_repo_workspace_by_remote_url() {
    echo "TEST: records repository whose remote is the workspace's (another URL form) is refused"
    local sb recs
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"
    make_records_repo "$recs/r1" "https://GitHub.com/Example/ws-sandbox.git/"
    refuse_case "https form of the scp remote" "$sb" "$recs/r1" "is the workspace's remote 'origin'"
    make_records_repo "$recs/r2" "ssh://git@github.com:22/example/ws-sandbox"
    refuse_case "ssh form with a port" "$sb" "$recs/r2" "is the workspace's remote 'origin'"
}

test_no_bash4_case_conversion() {
    echo "TEST: the settings-file code uses no bash 4 case conversion (bash 3.2 would leave the remote-URL comparison empty and skip the refusal)"
    local f hits sample re
    # The operator right after a parameter name (subscript allowed, and an
    # optional '!' for indirect expansion), so the pattern form ${x,,[A-Z]}
    # and the indirect ${!x,,} are caught, and legal bash 3.2 that merely
    # contains ',' or '^' (${x:-,}, ${x%^}) or plain ${!x} is not.
    re='\$\{!?([A-Za-z_][A-Za-z_0-9]*|[0-9]+|[@*])(\[[^]]*\])?(,,?|\^\^?)'
    # Self-check, so the pattern cannot regress silently.
    for sample in '${1,,}' '${x^^}' '${arr[0],,}' '${x,,[A-Z]}' '${x,}' '${@^^}' '${!x,,}' '${!x^^}'; do
        assert_eq "the pattern catches $sample" "yes" "$(printf '%s\n' "$sample" | grep -qE "$re" && echo yes || echo no)"
    done
    for sample in '${x:-,}' '${x%^}' '${x//,/ }' '${x#^}' '${!x}'; do
        assert_eq "the pattern skips legal $sample" "no" "$(printf '%s\n' "$sample" | grep -qE "$re" && echo yes || echo no)"
    done
    for f in _project_registry.sh project_setting.sh; do
        hits="$(grep -nE "$re" "$REAL_ROOT/.agent/scripts/$f" | grep -vE '^[0-9]+:[[:space:]]*#' || true)"
        assert_eq "$f: no \${x,,} or \${x^^}" "" "$hits"
    done
}

test_records_repo_workspace_by_local_path() {
    echo "TEST: records repository whose remote is a local path or file:// URL at the workspace or a worktree is refused"
    local sb recs wt
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$sb" "$recs/clone"
    refuse_case "git clone of the workspace checkout" "$sb" "$recs/clone" "is the workspace checkout or one of its worktrees"
    make_records_repo "$recs/fileurl" "file://$sb"
    refuse_case "file:// URL" "$sb" "$recs/fileurl" "is the workspace checkout or one of its worktrees"
    wt="$(mktemp -d -p "$SANDBOX")/wt"
    gitq -C "$sb" worktree add --quiet -b wt-branch "$wt"
    make_records_repo "$recs/towt" "$wt"
    refuse_case "a remote at a workspace worktree" "$sb" "$recs/towt" "is the workspace checkout or one of its worktrees"
}

test_records_repo_workspace_by_contents() {
    echo "TEST: records repository containing the workspace marker files is refused, whatever its remote"
    local sb recs
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"

    make_records_repo "$recs/fork1" "git@other-host.example:someone-else/renamed-fork.git"
    mkdir -p "$recs/fork1/.agent"
    echo "# list" > "$recs/fork1/.agent/user_tier_scripts.txt"
    refuse_case "user_tier_scripts.txt in the working tree" "$sb" "$recs/fork1" ".agent/user_tier_scripts.txt"

    make_records_repo "$recs/fork2" "https://example.org/x/y.git"
    mkdir -p "$recs/fork2/.claude-plugin"
    printf '{\n  "name": "agent-workspace",\n  "skills": []\n}\n' > "$recs/fork2/.claude-plugin/plugin.json"
    refuse_case "plugin.json naming the workspace plugin" "$sb" "$recs/fork2" ".claude-plugin/plugin.json"

    make_records_repo "$recs/fork3" ""
    mkdir -p "$recs/fork3/.agent"
    echo "# list" > "$recs/fork3/.agent/user_tier_scripts.txt"
    gitq -C "$recs/fork3" add -A
    gitq -C "$recs/fork3" commit --quiet -m markers
    rm "$recs/fork3/.agent/user_tier_scripts.txt"
    refuse_case "a marker only in HEAD" "$sb" "$recs/fork3" "in its HEAD commit"

    # Another plugin's manifest is not a marker.
    local out rc=0
    make_records_repo "$recs/other" "https://example.org/x/records.git"
    mkdir -p "$recs/other/.claude-plugin"
    printf '{"name": "some-other-plugin"}\n' > "$recs/other/.claude-plugin/plugin.json"
    printf 'location=outside\nlocation_path=%s\ntracking=repo\n' "$recs/other" | write_pfile "$sb" alpha
    out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "another plugin's manifest: valid (exit 3)" "3" "$rc"
}

test_records_path_inside_another_repo_is_unverifiable() {
    echo "TEST: tracking=repo at a location_path that is not itself a clone but lies inside another repository is unverifiable until cloned, not checked as that repository; one inside a workspace copy is still refused"
    local sb recs top out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"
    make_records_repo "$recs/dotfiles" "https://example.org/me/dotfiles.git"
    mkdir -p "$recs/dotfiles/records"
    top="$(cd "$recs/dotfiles" && pwd -P)"
    printf 'location=outside\nlocation_path=%s\ntracking=repo\n' "$recs/dotfiles/records" | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "inside another repository: valid, not yet honoured (exit 3)" "3" "$rc"
    assert_contains "inside another repository: unverifiable until cloned, saying why" \
        "records repository $recs/dotfiles/records is unverifiable until cloned ($recs/dotfiles/records is not the top of a clone: it lies inside the repository at $top)" "$out"

    make_records_repo "$recs/dotfiles/records" "https://example.org/me/records.git"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "once cloned there: valid, not yet honoured (exit 3)" "3" "$rc"
    assert_not_contains "once cloned there: verified, no longer unverifiable" "unverifiable until cloned" "$out"

    printf 'location=outside\nlocation_path=%s\ntracking=repo\n' "$recs/absent" | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_contains "no directory: unverifiable, saying why" "unverifiable until cloned (no directory there yet)" "$out"

    make_records_repo "$recs/fork" "git@other-host.example:someone/fork.git"
    mkdir -p "$recs/fork/.agent" "$recs/fork/records"
    echo "# list" > "$recs/fork/.agent/user_tier_scripts.txt"
    refuse_case "inside a workspace copy, not itself a clone" "$sb" "$recs/fork/records" ".agent/user_tier_scripts.txt"
}

test_records_dir_inside_workspace_repo() {
    echo "TEST: tracking=repo inside the workspace's own repository is refused; untracked records under its scratchpad validate"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    mkdir -p "$sb/.agent/scratchpad/records"
    refuse_case "a directory of the workspace repository" "$sb" "$sb/.agent/scratchpad/records" "in the workspace's own repository"
    printf 'location=outside\nlocation_path=%s\ntracking=untracked\n' "$sb/.agent/scratchpad/records" | write_pfile "$sb" alpha
    out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "untracked records under the scratchpad: valid (exit 3)" "3" "$rc"
    assert_not_contains "not refused" "must not be a workspace" "$out"
}

test_get_runs_the_records_check() {
    echo "TEST: get refuses (exit 2) a file whose records repository is a workspace, as check and list do; a valid file not yet honoured still answers"
    local sb out rc recs
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$sb" "$recs/clone"
    printf 'build=make\nlocation=outside\nlocation_path=%s\ntracking=repo\n' "$recs/clone" | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "check refuses it (exit 2)" "2" "$rc"
    rc=0; out="$(ps_run "$sb" list alpha 2>&1)" || rc=$?
    assert_eq "list refuses it (exit 2)" "2" "$rc"
    rc=0; out="$(ps_run "$sb" get alpha build 2>/dev/null)" || rc=$?
    assert_eq "get of an unrelated key refuses it (exit 2)" "2" "$rc"
    assert_eq "get prints no value on stdout" "" "$out"
    rc=0; out="$(ps_run "$sb" get alpha build 2>&1 >/dev/null)" || rc=$?
    assert_contains "get says why" "a records repository must not be a workspace" "$out"
    assert_contains "get names the file" "INVALID: $(pfile "$sb" alpha): records settings refused" "$out"
    rc=0; out="$(ps_run "$sb" get alpha nosuchkey 2>/dev/null)" || rc=$?
    assert_eq "get of an absent key refuses it too (exit 2, not 1)" "2" "$rc"

    # Valid but not yet honoured (check exits 3): get answers.
    printf 'build=make\nlocation=outside\nlocation_path=%s\ntracking=untracked\n' "$sb/.agent/scratchpad/records" | write_pfile "$sb" alpha
    mkdir -p "$sb/.agent/scratchpad/records"
    rc=0; ps_run "$sb" check alpha >/dev/null 2>&1 || rc=$?
    assert_eq "untracked records: check exits 3" "3" "$rc"
    rc=0; out="$(ps_run "$sb" get alpha build 2>&1)" || rc=$?
    assert_eq "untracked records: get exits 0" "0" "$rc"
    assert_eq "untracked records: get prints only the value" "make" "$out"
    rc=0; ps_run "$sb" get alpha install >/dev/null 2>&1 || rc=$?
    assert_eq "untracked records: absent key still exit 1" "1" "$rc"
}

test_dispatcher_refuses_workspace_records_repo() {
    echo "TEST: the dispatcher stops when the records repository is a workspace"
    local sb out rc=0 recs
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    recs="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$sb" "$recs/clone"
    printf 'location=outside\nlocation_path=%s\ntracking=repo\n' "$recs/clone" | write_pfile "$sb" alpha
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha project_root 2>&1)" || rc=$?
    assert_eq "exits 1" "1" "$rc"
    assert_contains "says why" "a records repository must not be a workspace" "$out"
}

# ---- The writer and project_setting.sh ----

test_set_get_list_idempotent() {
    echo "TEST: set writes, get reads, list shows; an identical second set changes no byte"
    local sb out f before
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    out="$(ps_run "$sb" set alpha build=./scripts/build.sh "test=make check" instructions=none)"
    assert_contains "reports the write" "updated $f" "$out"
    assert_eq "file content" "build=./scripts/build.sh
test=make check
instructions=none" "$(cat "$f")"
    assert_eq "get" "make check" "$(ps_run "$sb" get alpha test)"
    out="$(ps_run "$sb" list alpha)"
    assert_contains "list shows a key" "build=./scripts/build.sh" "$out"
    assert_contains "list shows the records default as provisional" "location=project tracking=project (location: default, provisional)" "$out"
    before="$(cksum < "$f")"
    out="$(ps_run "$sb" set alpha build=./scripts/build.sh "test=make check")"
    assert_contains "second identical set says unchanged" "unchanged $f" "$out"
    assert_eq "no byte changed" "$before" "$(cksum < "$f")"
}

test_set_keeps_comments_and_order() {
    echo "TEST: set replaces a key in place and keeps comments; unset removes; last unset removes the file"
    local sb f out
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    printf '# commands\nbuild=make\n# tests next\ntest=make test\n' | write_pfile "$sb" alpha
    ps_run "$sb" set alpha build=./b.sh install=none >/dev/null
    assert_eq "in place, comments kept, new key appended" "# commands
build=./b.sh
# tests next
test=make test
install=none" "$(cat "$f")"
    ps_run "$sb" unset alpha test >/dev/null
    assert_not_contains "test removed" "test=" "$(cat "$f")"
    printf 'build=make\n' | write_pfile "$sb" alpha
    out="$(ps_run "$sb" unset alpha build)"
    assert_contains "last key removed: file removed" "removed $f" "$out"
    assert_eq "file gone" "no" "$([ -e "$f" ] && echo yes || echo no)"
}

test_set_stops_on_a_failed_write_inside_a_condition() {
    echo "TEST: a failed write of the temporary file stops the writer even when it is called from a condition (where bash turns set -e off)"
    local sb f before out rc fail_on case args
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    # One case per printf of the writer: a kept line, a replaced line and
    # an appended key. printf is shadowed so it fails on exactly that line.
    for case in "kept line|test=make test|build=./b.sh" \
                "replaced line|test=make fail|test=make fail" \
                "appended key|install=none|install=none"; do
        IFS='|' read -r case fail_on args <<< "$case"
        printf 'build=make\ntest=make test\n' | write_pfile "$sb" alpha
        before="$(cksum < "$f")"
        rc=0
        out="$(bash -c 'source "$1/.agent/scripts/_project_registry.sh"
            _fail_on="$2"
            printf() { [ "${2-}" = "$_fail_on" ] && return 1; builtin printf "$@"; }
            if project_file_set "$1" alpha "$3"; then exit 0; else exit $?; fi' \
            _ "$sb" "$fail_on" "$args" 2>&1)" || rc=$?
        assert_eq "$case: non-zero exit" "yes" "$([ "$rc" -ne 0 ] && echo yes || echo no)"
        assert_not_contains "$case: no write reported" "updated $f" "$out"
        assert_eq "$case: settings file unchanged" "$before" "$(cksum < "$f")"
        assert_eq "$case: no temporary file left" "" "$(find "$sb/.agent/projects.d" -name '.alpha.*')"
    done
}

test_composite_keys_refused() {
    echo "TEST: a key made of several known keys ('build test', 'location location_path') is unknown, in the parser and the writer"
    local sb f out rc ck
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    for ck in "build test" "location location_path" "test install" "tracking instructions"; do
        printf '%s=foo\n' "$ck" | write_pfile "$sb" alpha
        rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
        assert_eq "parser, '$ck': check exits 2" "2" "$rc"
        assert_contains "parser, '$ck': named as an unknown key" "$f:1: unknown key '$ck'" "$out"
        rc=0; out="$(ps_run "$sb" get alpha build 2>&1)" || rc=$?
        assert_eq "parser, '$ck': get on the invalid file exits 2" "2" "$rc"
        rm -f "$f"

        rc=0; out="$(ps_run "$sb" set alpha "$ck=foo" 2>&1)" || rc=$?
        assert_eq "writer, '$ck': set exits 1" "1" "$rc"
        assert_contains "writer, '$ck': named as an unknown key" "unknown key '$ck'" "$out"
        assert_eq "writer, '$ck': no file written" "no" "$([ -e "$f" ] && echo yes || echo no)"
        rc=0; out="$(ps_run "$sb" unset alpha "$ck" 2>&1)" || rc=$?
        assert_eq "writer, '$ck': unset exits 1" "1" "$rc"
    done
    assert_eq "no temporary file left" "" "$(find "$sb/.agent/projects.d" -name '.alpha.*' 2>/dev/null)"
}

# A file's permission bits in octal (GNU stat, else BSD stat).
fmode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

test_set_keeps_mode_and_symlink() {
    echo "TEST: set keeps an existing file's mode and a symlinked file's link; a new file is 644"
    local sb f out rc target
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    make_project "$sb" beta >/dev/null
    f="$(pfile "$sb" alpha)"

    ps_run "$sb" set alpha build=make >/dev/null
    assert_eq "new file is 644" "644" "$(fmode "$f")"
    chmod 600 "$f"
    ps_run "$sb" set alpha "test=make check" >/dev/null
    assert_eq "mode 600 kept after set" "600" "$(fmode "$f")"
    ps_run "$sb" unset alpha test >/dev/null
    assert_eq "mode 600 kept after unset" "600" "$(fmode "$f")"
    assert_eq "content right" "build=make" "$(cat "$f")"

    target="$(mktemp -d -p "$SANDBOX")/beta.settings"
    printf '# kept elsewhere\nbuild=make\n' > "$target"
    chmod 640 "$target"
    ln -s "$target" "$(pfile "$sb" beta)"
    rc=0; out="$(ps_run "$sb" set beta "test=make check" 2>&1)" || rc=$?
    assert_eq "set through a symlink: exit 0" "0" "$rc"
    assert_eq "still a symlink" "yes" "$([ -L "$(pfile "$sb" beta)" ] && echo yes || echo no)"
    assert_eq "link still points at the target" "$target" "$(readlink "$(pfile "$sb" beta)")"
    assert_eq "target rewritten, comment kept" "$(printf '# kept elsewhere\nbuild=make\ntest=make check')" "$(cat "$target")"
    assert_eq "target mode 640 kept" "640" "$(fmode "$target")"
    assert_eq "get reads through the link" "make check" "$(ps_run "$sb" get beta test)"
    assert_eq "no temporary file left beside the target" "" "$(find "$(dirname "$target")" -name '.beta.*')"

    printf 'build=make\n' > "$target"
    rc=0; out="$(ps_run "$sb" unset beta build 2>&1)" || rc=$?
    assert_eq "unset of the last key through a symlink: exit 0" "0" "$rc"
    assert_eq "link kept when nothing is left" "yes" "$([ -L "$(pfile "$sb" beta)" ] && echo yes || echo no)"
    assert_eq "target emptied" "" "$(cat "$target")"
    assert_eq "target still exists" "yes" "$([ -f "$target" ] && echo yes || echo no)"
    rc=0; ps_run "$sb" check beta >/dev/null 2>&1 || rc=$?
    assert_eq "an empty target checks valid" "0" "$rc"
}

test_set_refuses_unusable_path() {
    echo "TEST: set refuses a path that exists but is not a readable regular file, directly or through a symlink"
    local sb f out rc other
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    other="$(mktemp -d -p "$SANDBOX")"

    mkdir -p "$f"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "directory: exit 1" "1" "$rc"
    assert_contains "directory: says why" "$f exists but is not a regular file" "$out"
    assert_eq "directory: nothing moved inside it" "" "$(ls -A "$f")"
    rmdir "$f"

    mkdir -p "$other/dir"
    ln -s "$other/dir" "$f"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "symlink to a directory: exit 1" "1" "$rc"
    assert_contains "symlink to a directory: says why" "is not a regular file" "$out"
    assert_eq "symlink to a directory: nothing moved inside it" "" "$(ls -A "$other/dir")"
    rm -f "$f"

    if [ "$(id -u)" -ne 0 ]; then
        printf 'build=make\ntest=make check\n' | write_pfile "$sb" alpha
        chmod 000 "$f"
        rc=0; out="$(ps_run "$sb" set alpha install=make 2>&1)" || rc=$?
        assert_eq "mode 000 file: exit 1" "1" "$rc"
        assert_contains "mode 000 file: says why" "$f is not readable" "$out"
        chmod 600 "$f"
        assert_eq "mode 000 file: settings kept" "$(printf 'build=make\ntest=make check')" "$(cat "$f")"
        rm -f "$f"

        printf 'build=make\n' > "$other/locked"
        chmod 000 "$other/locked"
        ln -s "$other/locked" "$f"
        rc=0; out="$(ps_run "$sb" set alpha install=make 2>&1)" || rc=$?
        assert_eq "symlink to a mode 000 file: exit 1" "1" "$rc"
        assert_contains "symlink to a mode 000 file: says why" "is not readable" "$out"
        chmod 600 "$other/locked"
        assert_eq "symlink to a mode 000 file: settings kept" "build=make" "$(cat "$other/locked")"
        rm -f "$f"
    else
        echo "  SKIP: mode 000 cases (running as root, which reads any file)"
    fi
    assert_eq "no temporary file left" "" "$(find "$sb/.agent/projects.d" "$other" -name '.alpha.*')"
}

test_symlink_cases() {
    echo "TEST: symlinked settings files: dangling and unresolvable links are errors everywhere; link to link and relative targets work"
    local sb f out rc store
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    store="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/projects.d"

    ln -s "$store/missing" "$f"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "dangling: check exits 2" "2" "$rc"
    assert_contains "dangling: named" "$f is a symlink (to '$store/missing') that does not resolve to an existing file" "$out"
    assert_not_contains "dangling: never 'OK'" "OK:" "$out"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha env 2>&1)" || rc=$?
    assert_eq "dangling: the adapter stops" "1" "$rc"
    assert_contains "dangling: the adapter says why" "does not resolve to an existing file" "$out"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "dangling: set refused" "1" "$rc"
    assert_eq "dangling: no target created" "no" "$([ -e "$store/missing" ] && echo yes || echo no)"
    rm -f "$f"

    ln -s "$store/loop-b" "$store/loop-a"
    ln -s "$store/loop-a" "$store/loop-b"
    ln -s "$store/loop-a" "$f"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "unresolvable (loop): check exits 2" "2" "$rc"
    assert_contains "unresolvable (loop): named" "does not resolve to an existing file" "$out"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "unresolvable (loop): set refused" "1" "$rc"
    rm -f "$f" "$store/loop-a" "$store/loop-b"

    printf 'build=make\n' > "$store/real"
    ln -s "$store/real" "$store/middle"
    ln -s "$store/middle" "$f"
    assert_eq "link to link: get reads the final target" "make" "$(ps_run "$sb" get alpha build)"
    rc=0; ps_run "$sb" set alpha "test=make check" >/dev/null 2>&1 || rc=$?
    assert_eq "link to link: set exits 0" "0" "$rc"
    assert_eq "link to link: final target rewritten" "$(printf 'build=make\ntest=make check')" "$(cat "$store/real")"
    assert_eq "link to link: first link kept" "$store/middle" "$(readlink "$f")"
    assert_eq "link to link: second link kept" "$store/real" "$(readlink "$store/middle")"
    rm -f "$f"

    mkdir -p "$sb/.agent/store"
    printf 'build=make\n' > "$sb/.agent/store/alpha.cfg"
    ln -s ../store/alpha.cfg "$f"
    assert_eq "relative target: get reads it" "make" "$(ps_run "$sb" get alpha build)"
    rc=0; ps_run "$sb" set alpha install=make >/dev/null 2>&1 || rc=$?
    assert_eq "relative target: set exits 0" "0" "$rc"
    assert_eq "relative target: target rewritten" "$(printf 'build=make\ninstall=make')" "$(cat "$sb/.agent/store/alpha.cfg")"
    assert_eq "relative target: link still relative" "../store/alpha.cfg" "$(readlink "$f")"
    assert_eq "no temporary file left" "" "$(find "$sb/.agent" "$store" -name '.alpha.*')"
}

test_unknown_key_repair() {
    echo "TEST: a misspelt key is named with its repair, and unset removes it; set still refuses an unknown key"
    local sb f out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    printf '# mine\nbuld=make\nbuild=make\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "check exits 2" "2" "$rc"
    assert_contains "the error names the unset repair" "remove it with: .agent/scripts/project_setting.sh unset alpha 'buld', or edit the file by hand" "$out"
    rc=0; out="$(ps_run "$sb" set alpha test=make 2>&1)" || rc=$?
    assert_eq "set on the broken file: exit 2" "2" "$rc"
    assert_contains "the replayed error names the project, not the temporary file" "unset alpha 'buld'" "$out"
    rc=0; out="$(ps_run "$sb" set alpha buld=other 2>&1)" || rc=$?
    assert_eq "set of an unknown key: still exit 1" "1" "$rc"
    rc=0; out="$(ps_run "$sb" unset alpha nosuch 2>&1)" || rc=$?
    assert_eq "unset of an unknown key the file lacks: exit 1" "1" "$rc"
    assert_contains "named as unknown" "unknown key 'nosuch'" "$out"
    rc=0; out="$(ps_run "$sb" unset alpha buld 2>&1)" || rc=$?
    assert_eq "unset of the misspelt key: exit 0" "0" "$rc"
    assert_eq "only that line removed, comment kept" "$(printf '# mine\nbuild=make')" "$(cat "$f")"
    rc=0; ps_run "$sb" check alpha >/dev/null 2>&1 || rc=$?
    assert_eq "the repaired file checks valid" "0" "$rc"

    printf 'build=make\nbuild=make all\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_contains "a duplicate names the hand edit" "edit the file by hand to keep one line" "$out"
}

test_set_lock_and_interrupt_cleanup() {
    echo "TEST: concurrent writers of one project lose no update, a held lock refuses after the wait, and TERM removes the temporary file"
    if ! command -v flock >/dev/null 2>&1 || ! command -v setsid >/dev/null 2>&1; then
        echo "  SKIP: needs flock and setsid"
        return 0
    fi
    local sb f out rc round lock holder pid pgid marker
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    lock="$sb/.agent/projects.d/.lock.alpha"

    for round in 1 2 3; do
        rm -f "$f"
        ps_run "$sb" set alpha build=make >/dev/null
        local -a pids=()
        ps_run "$sb" set alpha "test=make check$round" >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set alpha "install=make install$round" >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set alpha location=project tracking=project >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set alpha instructions=none >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" unset alpha build >/dev/null 2>&1 & pids+=($!)
        rc=0
        for pid in "${pids[@]}"; do wait "$pid" || rc=1; done
        assert_eq "round $round: every concurrent writer exits 0" "0" "$rc"
        out="$(sort "$f" | tr '\n' ' ')"
        assert_eq "round $round: every update kept" "install=make install$round instructions=none location=project test=make check$round tracking=project " "$out"
    done

    marker="$(mktemp -u -p "$SANDBOX")"
    # The holder runs in its own session so its whole group (flock, sh and
    # sleep, which all hold the lock's descriptor) can be ended at once.
    setsid flock -x "$lock" -c "touch '$marker'; exec sleep 20" &
    holder=$!
    wait_for_marker "$marker" "the lock holder took the lock"
    rc=0; out="$(cd "$sb" && PROJECT_FILE_LOCK_WAIT=1 "$sb/.agent/scripts/project_setting.sh" set alpha build=other 2>&1)" || rc=$?
    assert_eq "held lock: exit 1" "1" "$rc"
    assert_contains "held lock: says so" "another writer holds its lock $lock (waited 1 s)" "$out"
    assert_not_contains "held lock: file unchanged" "build=other" "$(cat "$f")"
    kill -TERM -- "-$holder" 2>/dev/null || kill -TERM "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -f "$marker"

    # TERM while the temporary file exists: cmp (run after the new file is
    # written and validated) is replaced by a function that waits.
    marker="$(mktemp -u -p "$SANDBOX")"
    setsid bash -c 'source "$1/.agent/scripts/_project_registry.sh"
        _marker="$2"
        cmp() { touch "$_marker"; sleep 30; }
        project_file_set "$1" alpha build=interrupted' _ "$sb" "$marker" >/dev/null 2>&1 &
    pid=$!
    wait_for_marker "$marker" "the writer reached its replaced cmp"
    assert_eq "interrupt: the temporary file exists while it runs" "1" "$(find "$sb/.agent/projects.d" -name '.alpha.*' | wc -l | tr -d ' ')"
    pgid="$(ps -o pgid= -p "$pid" 2>/dev/null | tr -d ' ')" || pgid=""
    kill -TERM -- "-${pgid:-$pid}" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    rc=0; wait "$pid" || rc=$?
    assert_eq "interrupt: ends by TERM" "yes" "$([ "$rc" -ne 0 ] && echo yes || echo no)"
    assert_eq "interrupt: temporary file removed" "" "$(find "$sb/.agent/projects.d" -name '.alpha.*')"
    assert_not_contains "interrupt: file unchanged" "build=interrupted" "$(cat "$f")"
    rm -f "$marker"
}

test_set_lock_follows_shared_symlink_target() {
    echo "TEST: two projects whose settings files link to one target take one lock (named after the target), so their writers serialise; a link repointed while waiting is refused"
    if ! command -v flock >/dev/null 2>&1 || ! command -v setsid >/dev/null 2>&1; then
        echo "  SKIP: needs flock and setsid"
        return 0
    fi
    local sb shared target other lock out rc round holder pid marker real_flock stubdir name
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    make_project "$sb" beta >/dev/null
    shared="$(mktemp -d -p "$SANDBOX")"
    target="$shared/settings"
    : > "$target"
    mkdir -p "$sb/.agent/projects.d"
    ln -s "$target" "$(pfile "$sb" alpha)"
    ln -s "$target" "$(pfile "$sb" beta)"
    lock="$shared/.lock.settings"

    marker="$(mktemp -u -p "$SANDBOX")"
    setsid flock -x "$lock" -c "touch '$marker'; exec sleep 20" &
    holder=$!
    wait_for_marker "$marker" "the lock holder took the lock"
    for name in alpha beta; do
        rc=0; out="$(cd "$sb" && PROJECT_FILE_LOCK_WAIT=1 "$sb/.agent/scripts/project_setting.sh" set "$name" build=held 2>&1)" || rc=$?
        assert_eq "$name: the target's held lock refuses: exit 1" "1" "$rc"
        assert_contains "$name: names the target's lock" "another writer holds its lock $lock (waited 1 s)" "$out"
    done
    assert_eq "target unchanged while held" "" "$(cat "$target")"
    kill -TERM -- "-$holder" 2>/dev/null || kill -TERM "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -f "$marker"
    assert_eq "no per-project lock beside the links" "" "$(find "$sb/.agent/projects.d" -name '.lock.*')"

    for round in 1 2 3; do
        : > "$target"
        local -a pids=()
        ps_run "$sb" set alpha build=make >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set beta "test=make check$round" >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set alpha "install=make install$round" >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set beta instructions=none >/dev/null 2>&1 & pids+=($!)
        ps_run "$sb" set alpha location=project tracking=project >/dev/null 2>&1 & pids+=($!)
        rc=0
        for pid in "${pids[@]}"; do wait "$pid" || rc=1; done
        assert_eq "round $round: every writer through either link exits 0" "0" "$rc"
        assert_eq "round $round: every update kept in the shared target" \
            "build=make install=make install$round instructions=none location=project test=make check$round tracking=project " \
            "$(sort "$target" | tr '\n' ' ')"
        assert_eq "round $round: both names still links" "yes" "$([ -L "$(pfile "$sb" alpha)" ] && [ -L "$(pfile "$sb" beta)" ] && echo yes || echo no)"
    done

    # Repointed while waiting: a flock stub on PATH marks the moment the
    # writer (destination already resolved) starts to wait, then waits.
    other="$shared/other"
    printf 'build=other\n' > "$other"
    : > "$target"
    real_flock="$(command -v flock)"
    stubdir="$(mktemp -d -p "$SANDBOX")"
    marker="$(mktemp -u -p "$SANDBOX")"
    printf '#!/usr/bin/env bash\n[ -n "${WAIT_MARK:-}" ] && touch "$WAIT_MARK"\nexec %s "$@"\n' "$real_flock" > "$stubdir/flock"
    chmod +x "$stubdir/flock"
    local hold_marker
    hold_marker="$(mktemp -u -p "$SANDBOX")"
    setsid "$real_flock" -x "$lock" -c "touch '$hold_marker'; exec sleep 20" &
    holder=$!
    wait_for_marker "$hold_marker" "the lock holder took the lock"
    (cd "$sb" && PATH="$stubdir:$PATH" WAIT_MARK="$marker" PROJECT_FILE_LOCK_WAIT=15 \
        "$sb/.agent/scripts/project_setting.sh" set alpha build=moved > "$shared/out" 2>&1) &
    pid=$!
    wait_for_marker "$marker" "the writer started waiting for the lock"
    ln -sfn "$other" "$(pfile "$sb" alpha)"
    kill -TERM -- "-$holder" 2>/dev/null || kill -TERM "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rc=0; wait "$pid" || rc=$?
    assert_eq "repointed while waiting: exit 1" "1" "$rc"
    assert_contains "repointed while waiting: says so" "it was changed while waiting for the lock $lock (it no longer leads to $target)" "$(cat "$shared/out")"
    assert_eq "repointed: the old target unchanged" "" "$(cat "$target")"
    assert_eq "repointed: the new target unchanged" "build=other" "$(cat "$other")"
    rm -f "$marker" "$hold_marker"
}

test_set_rechecks_the_file_after_the_lock_wait() {
    echo "TEST: a settings file replaced by a directory while the writer waits for the lock is refused, not written inside the directory"
    if ! command -v flock >/dev/null 2>&1 || ! command -v setsid >/dev/null 2>&1; then
        echo "  SKIP: needs flock and setsid"
        return 0
    fi
    local sb f lock out rc holder pid marker hold_marker real_flock stubdir
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    printf 'build=make\n' | write_pfile "$sb" alpha
    lock="$sb/.agent/projects.d/.lock.alpha"
    # A flock stub on PATH marks the moment the writer (its checks done)
    # starts to wait for the lock, then runs the real flock.
    real_flock="$(command -v flock)"
    stubdir="$(mktemp -d -p "$SANDBOX")"
    printf '#!/usr/bin/env bash\n[ -n "${WAIT_MARK:-}" ] && touch "$WAIT_MARK"\nexec %s "$@"\n' "$real_flock" > "$stubdir/flock"
    chmod +x "$stubdir/flock"
    marker="$(mktemp -u -p "$SANDBOX")"
    hold_marker="$(mktemp -u -p "$SANDBOX")"
    setsid "$real_flock" -x "$lock" -c "touch '$hold_marker'; exec sleep 20" &
    holder=$!
    wait_for_marker "$hold_marker" "the lock holder took the lock"
    (cd "$sb" && PATH="$stubdir:$PATH" WAIT_MARK="$marker" PROJECT_FILE_LOCK_WAIT=15 \
        "$sb/.agent/scripts/project_setting.sh" set alpha test=replaced > "$stubdir/out" 2>&1) &
    pid=$!
    wait_for_marker "$marker" "the writer started waiting for the lock"
    rm -f "$f"
    mkdir "$f"
    kill -TERM -- "-$holder" 2>/dev/null || kill -TERM "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rc=0; wait "$pid" || rc=$?
    assert_eq "replaced by a directory while waiting: exit 1" "1" "$rc"
    assert_contains "says it is no longer a regular file" "$f exists but is not a regular file (changed while waiting for the lock $lock" "$(cat "$stubdir/out")"
    assert_eq "nothing written inside the directory" "" "$(find "$f" -mindepth 1)"
    assert_eq "no temporary file left" "" "$(find "$sb/.agent/projects.d" -maxdepth 1 -name '.alpha.*')"
    rm -rf -- "$f"
    rm -f "$marker" "$hold_marker"
}

test_set_writer_orphaned_by_a_killed_caller() {
    echo "TEST: a writer whose caller is killed by PID writes nothing (checked after the lock is taken, and again just before the rename) and leaves no temporary file"
    if ! command -v flock >/dev/null 2>&1 || ! command -v setsid >/dev/null 2>&1; then
        echo "  SKIP: needs flock and setsid"
        return 0
    fi
    local sb f lock out holder pid hold_marker wait_marker done_marker real_flock stubdir freed
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    printf 'build=make\n' | write_pfile "$sb" alpha
    lock="$sb/.agent/projects.d/.lock.alpha"
    # Wait until nothing holds the lock: the orphaned writer holds it from
    # the moment it takes it until it exits.
    lock_freed() {
        local _i
        for _i in $(seq 1 100); do
            "$real_flock" -n "$lock" true 2>/dev/null && { echo yes; return 0; }
            sleep 0.1
        done
        echo no
    }

    # 1. Killed while it waits for the lock. A flock stub on PATH marks the
    # moment the writer starts to wait and the moment the real flock returns.
    real_flock="$(command -v flock)"
    stubdir="$(mktemp -d -p "$SANDBOX")"
    printf '#!/usr/bin/env bash\n[ -n "${WAIT_MARK:-}" ] && touch "$WAIT_MARK"\n%s "$@"; rc=$?\n[ -n "${DONE_MARK:-}" ] && touch "$DONE_MARK"\nexit $rc\n' "$real_flock" > "$stubdir/flock"
    chmod +x "$stubdir/flock"
    hold_marker="$(mktemp -u -p "$SANDBOX")"
    wait_marker="$(mktemp -u -p "$SANDBOX")"
    done_marker="$(mktemp -u -p "$SANDBOX")"
    setsid "$real_flock" -x "$lock" -c "touch '$hold_marker'; exec sleep 20" &
    holder=$!
    wait_for_marker "$hold_marker" "the lock holder took the lock"
    (cd "$sb" && PATH="$stubdir:$PATH" WAIT_MARK="$wait_marker" DONE_MARK="$done_marker" PROJECT_FILE_LOCK_WAIT=15 \
        exec "$sb/.agent/scripts/project_setting.sh" set alpha build=orphan > "$stubdir/out1" 2>&1) &
    pid=$!
    wait_for_marker "$wait_marker" "the writer started waiting for the lock"
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    kill -TERM -- "-$holder" 2>/dev/null || kill -TERM "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    for _ in $(seq 1 150); do [ -e "$done_marker" ] && break; sleep 0.1; done
    assert_eq "killed while waiting: the orphan took the lock" "yes" "$([ -e "$done_marker" ] && echo yes || echo no)"
    freed="$(lock_freed)"
    assert_eq "killed while waiting: the orphan ended" "yes" "$freed"
    assert_eq "killed while waiting: file unchanged" "build=make" "$(cat "$f")"
    assert_contains "killed while waiting: says why" "the process that started this write ($pid) has ended" "$(cat "$stubdir/out1")"
    assert_eq "killed while waiting: no temporary file left" "" "$(find "$sb/.agent/projects.d" -maxdepth 1 -name '.alpha.*')"

    # 2. Killed after the new contents are written and validated: cmp, run
    # just before the rename, is replaced by a function that waits.
    hold_marker="$(mktemp -u -p "$SANDBOX")"
    wait_marker="$(mktemp -u -p "$SANDBOX")"
    bash -c 'source "$1/.agent/scripts/_project_registry.sh"
        _waiting="$2"; _go="$3"
        cmp() { touch "$_waiting"; while [ ! -e "$_go" ]; do sleep 0.1; done; return 1; }
        project_file_set "$1" alpha build=late' _ "$sb" "$wait_marker" "$hold_marker" > "$stubdir/out2" 2>&1 &
    pid=$!
    for _ in $(seq 1 100); do [ -e "$wait_marker" ] && break; sleep 0.1; done
    assert_eq "killed before the rename: the temporary file exists while it waits" "1" "$(find "$sb/.agent/projects.d" -maxdepth 1 -name '.alpha.*' | wc -l | tr -d ' ')"
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    touch "$hold_marker"
    freed="$(lock_freed)"
    assert_eq "killed before the rename: the orphan ended" "yes" "$freed"
    assert_eq "killed before the rename: file unchanged" "build=make" "$(cat "$f")"
    assert_contains "killed before the rename: says why" "the process that started this write ($pid) has ended" "$(cat "$stubdir/out2")"
    assert_eq "killed before the rename: no temporary file left" "" "$(find "$sb/.agent/projects.d" -maxdepth 1 -name '.alpha.*')"
    rm -f "$hold_marker" "$wait_marker" "$done_marker"
    unset -f lock_freed
}

test_set_without_flock_writes_unlocked() {
    echo "TEST: without flock on PATH the writer still writes (unlocked, as its header says) and leaves no lock or temporary file"
    local sb f out rc nolock t
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    # A PATH holding every command of the system directories except flock.
    nolock="$(mktemp -d -p "$SANDBOX")"
    for t in /usr/local/bin/* /usr/bin/* /bin/*; do
        [ -x "$t" ] && [ ! -d "$t" ] || continue
        [ "$(basename "$t")" = "flock" ] && continue
        [ -e "$nolock/$(basename "$t")" ] || ln -s "$t" "$nolock/$(basename "$t")"
    done
    assert_eq "the test PATH has no flock" "none" "$(PATH="$nolock" bash -c 'command -v flock || echo none')"
    rc=0; out="$(cd "$sb" && PATH="$nolock" "$sb/.agent/scripts/project_setting.sh" set alpha build=make 2>&1)" || rc=$?
    assert_eq "set without flock: exit 0" "0" "$rc"
    assert_contains "set without flock: updated" "updated $(cd "$sb" && pwd -P)/.agent/projects.d/alpha" "$out"
    assert_eq "set without flock: written" "build=make" "$(cat "$f")"
    rc=0; out="$(cd "$sb" && PATH="$nolock" "$sb/.agent/scripts/project_setting.sh" unset alpha build 2>&1)" || rc=$?
    assert_eq "unset without flock: exit 0" "0" "$rc"
    assert_eq "unset without flock: file removed" "no" "$([ -e "$f" ] && echo yes || echo no)"
    assert_eq "no lock file without flock" "no" "$([ -e "$sb/.agent/projects.d/.lock.alpha" ] && echo yes || echo no)"
    assert_eq "no temporary file left" "" "$(find "$sb/.agent/projects.d" -name '.alpha.*')"
}

test_outside_without_layout_unregistered() {
    echo "TEST: location=outside without location_path for an unregistered name is refused (empty default layout), not given 'provisional' as a path"
    local sb out rc=0
    sb="$(make_sandbox)"
    out="$(reg "$sb" _project_records_check_entries "$sb" nobody "$(printf 'location\toutside\ntracking\tuntracked')" 2>&1)" || rc=$?
    assert_eq "refused: exit 2" "2" "$rc"
    assert_contains "says there is no default layout" "location=outside without location_path, and no default layout (the project is not registered)" "$out"
    assert_not_contains "never uses 'provisional' as the path" "provisional default provisional" "$out"
}

test_unsearchable_settings_dir_fails_closed() {
    echo "TEST: a projects.d that exists but is not a searchable directory fails closed, never reads as 'no file'"
    local sb d out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    d="$sb/.agent/projects.d"
    rm -rf "$d"

    printf 'build=make\n' > "$d"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a regular file: check exits 2" "2" "$rc"
    assert_contains "a regular file: says why" "the settings directory $d exists but is not a searchable directory" "$out"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha env 2>&1)" || rc=$?
    assert_eq "a regular file: the adapter stops" "1" "$rc"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "a regular file: set refused" "1" "$rc"
    assert_contains "a regular file: set says why" "not writing: the settings directory $d exists but is not a searchable directory" "$out"
    rm -f "$d"

    ln -s "$sb/nowhere" "$d"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a dangling link: check exits 2" "2" "$rc"
    assert_contains "a dangling link: says why" "is not a searchable directory" "$out"
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "a dangling link: set refused" "1" "$rc"
    assert_eq "a dangling link: nothing created at its target" "no" "$([ -e "$sb/nowhere" ] && echo yes || echo no)"
    rm -f "$d"

    if [ "$(id -u)" -ne 0 ]; then
        mkdir -p "$d"
        printf 'build=make\n' > "$d/alpha"
        chmod 600 "$d"
        rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
        assert_eq "no search permission: check exits 2" "2" "$rc"
        assert_contains "no search permission: says why" "is not a searchable directory" "$out"
        rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha env 2>&1)" || rc=$?
        assert_eq "no search permission: the adapter stops" "1" "$rc"
        chmod 755 "$d"
        assert_eq "no search permission: file untouched" "build=make" "$(cat "$d/alpha")"
    else
        echo "  SKIP: no-search-permission case (running as root)"
    fi

    rm -rf "$d"
    rc=0; ps_run "$sb" check alpha >/dev/null 2>&1 || rc=$?
    assert_eq "an absent projects.d is still 'no file'" "0" "$rc"
}

test_malformed_registry_exits_2() {
    echo "TEST: project_setting.sh exits 2 on a malformed registry, for every command, as its header says"
    local sb out rc cmd
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    ps_run "$sb" set alpha build=make >/dev/null
    echo "bad entry with too many words here" >> "$sb/.agent/projects.local"
    for cmd in "get alpha build" "set alpha test=make" "unset alpha build" "list alpha" "check alpha"; do
        rc=0
        # shellcheck disable=SC2086  # the command and its arguments, split on purpose
        out="$(ps_run "$sb" $cmd 2>&1)" || rc=$?
        assert_eq "malformed registry, '$cmd': exit 2" "2" "$rc"
        assert_contains "malformed registry, '$cmd': says so" "has errors (above); fix it first" "$out"
    done
    assert_eq "malformed registry: the settings file is untouched" "build=make" "$(cat "$(pfile "$sb" alpha)")"
}

test_set_refusals() {
    echo "TEST: set refuses invalid results, unknown keys, unregistered names and parent roots, leaving the file as it was"
    local sb f out rc before
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    ps_run "$sb" set alpha build=make >/dev/null
    before="$(cat "$f")"

    rc=0; out="$(ps_run "$sb" set alpha "build=make && make install" 2>&1)" || rc=$?
    assert_eq "shell syntax: exit 2" "2" "$rc"
    assert_contains "names the real file" "$f" "$out"
    assert_not_contains "never names the temporary file" "/.alpha." "$out"
    assert_eq "file unchanged" "$before" "$(cat "$f")"
    assert_eq "no temporary file left" "" "$(find "$sb/.agent/projects.d" -name '.alpha.*')"

    rc=0; out="$(ps_run "$sb" set alpha colour=blue 2>&1)" || rc=$?
    assert_eq "unknown key: exit 1" "1" "$rc"

    rc=0; out="$(ps_run "$sb" set nobody build=make 2>&1)" || rc=$?
    assert_eq "unregistered: exit 1" "1" "$rc"
    assert_contains "says not registered" "not registered" "$out"

    mkdir -p "$sb/parent/inst"
    gitq -C "$sb/parent/inst" init --quiet
    printf 'fam project %s default_instance=fam-a\nfam-a single_project %s parent=fam\n' \
        "$sb/parent" "$sb/parent/inst" >> "$sb/.agent/projects.local"
    rc=0; out="$(ps_run "$sb" set fam build=make 2>&1)" || rc=$?
    assert_eq "parent root: exit 1" "1" "$rc"
    assert_contains "settings belong to instances" "settings belong to its instances" "$out"
    assert_not_contains "build: no private_folder pointer" "its own private_folder" "$out"
    rc=0; out="$(ps_run "$sb" set fam private_folder=/srv/fam-private 2>&1)" || rc=$?
    assert_eq "parent root private_folder: exit 1" "1" "$rc"
    assert_contains "parent root private_folder: points to its registry line" "its own private_folder is a field of its line in $sb/.agent/projects.local" "$out"
    assert_eq "parent root private_folder: no file written" "absent" "$([ -e "$(pfile "$sb" fam)" ] && echo present || echo absent)"
}

test_set_refuses_non_default_records() {
    echo "TEST: set refuses any records combination but the default until the lookup lands (#393)"
    local sb f out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    rc=0; out="$(ps_run "$sb" set alpha location=outside tracking=untracked location_path=/srv/r 2>&1)" || rc=$?
    assert_eq "refused, exit 1" "1" "$rc"
    assert_contains "says not honoured" "not honoured until the records lookup lands" "$out"
    assert_contains "cites the follow-up issue" "#393" "$out"
    assert_eq "nothing written" "no" "$([ -e "$f" ] && echo yes || echo no)"
    rc=0; out="$(ps_run "$sb" set alpha tracking=untracked 2>&1)" || rc=$?
    assert_eq "(project, untracked) refused too" "1" "$rc"
    rc=0; out="$(ps_run "$sb" set alpha location=project tracking=project 2>&1)" || rc=$?
    assert_eq "the default pair is stored" "0" "$rc"
    # A hand-written non-default file: unrelated keys can still be set.
    printf 'location=project\ntracking=untracked\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" set alpha build=make 2>&1)" || rc=$?
    assert_eq "an unrelated key on a hand-written file" "0" "$rc"
    rc=0; out="$(ps_run "$sb" unset alpha location tracking 2>&1)" || rc=$?
    assert_eq "unsetting the pair together returns to the default" "0" "$rc"
}

test_worktree_copy_reads_main_and_refuses_writes() {
    echo "TEST: from a linked worktree, project_setting.sh reads the main checkout's files and refuses to write"
    local sb wt out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    ps_run "$sb" set alpha build=make >/dev/null
    wt="$(mktemp -d -p "$SANDBOX")/wt"
    gitq -C "$sb" worktree add --quiet -b wt-read "$wt"
    out="$(cd "$wt" && "$wt/.agent/scripts/project_setting.sh" get alpha build)"
    assert_eq "get reads the main checkout's file" "make" "$out"
    out="$(cd "$wt" && "$wt/.agent/scripts/project_setting.sh" set alpha build=other 2>&1)" || rc=$?
    assert_eq "set refused" "1" "$rc"
    assert_contains "points at the main checkout's copy" "$sb/.agent/scripts/project_setting.sh set alpha" "$out"
    assert_eq "main file unchanged" "make" "$(ps_run "$sb" get alpha build)"
}

test_run_through_scripts_symlink() {
    echo "TEST: project_setting.sh run through the root 'scripts' symlink finds its own workspace"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    ln -s .agent/scripts "$sb/scripts"
    out="$(cd "$sb" && "$sb/scripts/project_setting.sh" set alpha build=make 2>&1)" || rc=$?
    assert_eq "set through the symlink: exit 0" "0" "$rc"
    assert_contains "writes this workspace's file" "updated $(cd "$sb" && pwd -P)/.agent/projects.d/alpha" "$out"
    rc=0; out="$(cd "$sb" && "$sb/scripts/project_setting.sh" get alpha build 2>&1)" || rc=$?
    assert_eq "get through the symlink: exit 0" "0" "$rc"
    assert_eq "get reads this workspace's file" "make" "$out"
    assert_eq "nothing written beside the sandbox" "no" "$([ -e "$(dirname "$sb")/.agent" ] && echo yes || echo no)"
}

# ---- Dispatcher and adapters ----

test_build_test_install_from_file() {
    echo "TEST: build/test/install come from the settings file first, split into argv, no shell, no globbing"
    local sb dir stub out real
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    real="$(cd "$dir" && pwd -P)"
    stub="$(make_stub "$sb" filecmd)"
    make_stub "$sb" legacycmd >/dev/null
    make_stub "$sb" sharedcmd >/dev/null
    mkdir -p "$sb/.agent/projects.d"
    echo "BUILD_CMD=\"$sb/bin/legacycmd\"" > "$sb/.agent/projects.d/alpha.sh"
    echo "BUILD_CMD=\"$sb/bin/sharedcmd\"" > "$sb/.agent/project_config.sh"
    touch "$dir/a.txt" "$dir/b.txt"
    printf 'build=%s --fast *.txt\ntest=%s t\ninstall=%s i\n' "$stub" "$stub" "$stub" | write_pfile "$sb" alpha
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build extra 2>&1)"
    assert_contains "the file key runs (the retired files are not read), in the root, extra args appended, no globbing" \
        "STUB_filecmd_RAN_IN:$real args:--fast *.txt extra" "$out"
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha test 2>&1)"
    assert_contains "test from the file" "STUB_filecmd_RAN_IN:$real args:t" "$out"
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha install 2>&1)"
    assert_contains "install from the file" "STUB_filecmd_RAN_IN:$real args:i" "$out"
}

test_command_leading_dash_is_the_command() {
    echo "TEST: a command whose first word starts with '-' is run as that command, never read as an exec option"
    local sb dir out rc real stub
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    real="$(cd "$dir" && pwd -P)"
    make_stub "$sb" -dashcmd >/dev/null
    stub="$(make_stub "$sb" plaincmd)"
    printf 'build=-dashcmd x\ntest=-c %s\n' "$stub" | write_pfile "$sb" alpha
    rc=0; out="$(cd "$sb" && PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || rc=$?
    assert_eq "'-dashcmd' runs: exit 0" "0" "$rc"
    assert_contains "'-dashcmd' ran as the command" "STUB_-dashcmd_RAN_IN:$real args:x" "$out"
    rc=0; out="$(cd "$sb" && PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --project alpha test 2>&1)" || rc=$?
    assert_eq "'-c <cmd>': fails, there is no command '-c'" "yes" "$([ "$rc" -ne 0 ] && echo yes || echo no)"
    assert_not_contains "'-c <cmd>': the stub never runs with an empty environment" "STUB_plaincmd_RAN_IN" "$out"
}

test_relative_script_path() {
    echo "TEST: a command whose first word is a relative script path runs from the project root"
    local sb dir out
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    mkdir -p "$dir/scripts"
    printf '#!/usr/bin/env bash\necho "PROJECT_SCRIPT_RAN $*"\n' > "$dir/scripts/build.sh"
    chmod +x "$dir/scripts/build.sh"
    printf 'build=./scripts/build.sh one two\n' | write_pfile "$sb" alpha
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)"
    assert_contains "script ran with its words" "PROJECT_SCRIPT_RAN one two" "$out"
}

test_ci_wait_key() {
    echo "TEST: ci_wait (issue 550): set, get, list, unset; only 'wait' or 'never'; a bad, duplicate or empty value is refused"
    local sb out rc f
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"

    rc=0; out="$(ps_run "$sb" set alpha ci_wait=never 2>&1)" || rc=$?
    assert_eq "set ci_wait=never: exit 0" "0" "$rc"
    rc=0; out="$(ps_run "$sb" get alpha ci_wait 2>&1)" || rc=$?
    assert_eq "get ci_wait: exit 0" "0" "$rc"
    assert_eq "get ci_wait: never" "never" "$out"
    rc=0; out="$(ps_run "$sb" list alpha 2>&1)" || rc=$?
    assert_eq "list: exit 0" "0" "$rc"
    assert_contains "list shows ci_wait" "ci_wait=never" "$out"
    rc=0; out="$(ps_run "$sb" set alpha ci_wait=wait 2>&1)" || rc=$?
    assert_eq "set ci_wait=wait: exit 0" "0" "$rc"
    assert_eq "get after re-set: wait" "wait" "$(ps_run "$sb" get alpha ci_wait 2>&1)"

    rc=0; out="$(ps_run "$sb" set alpha ci_wait=sometimes 2>&1)" || rc=$?
    assert_eq "set ci_wait=sometimes: refused as an invalid result (exit 2)" "2" "$rc"
    assert_contains "set: the allowed values named" "ci_wait must be 'wait' or 'never', got 'sometimes'" "$out"
    assert_eq "refused set leaves the stored value" "wait" "$(ps_run "$sb" get alpha ci_wait 2>&1)"

    rc=0; out="$(ps_run "$sb" unset alpha ci_wait 2>&1)" || rc=$?
    assert_eq "unset ci_wait: exit 0" "0" "$rc"
    rc=0; out="$(ps_run "$sb" get alpha ci_wait 2>&1)" || rc=$?
    assert_eq "get after unset: absent (exit 1)" "1" "$rc"

    printf 'ci_wait=sometimes\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "hand-written bad value: exit 2" "2" "$rc"
    assert_contains "bad value named with file:line" "$f:1: ci_wait must be 'wait' or 'never', got 'sometimes'" "$out"
    printf 'ci_wait=never\nci_wait=wait\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "duplicate ci_wait: exit 2" "2" "$rc"
    assert_contains "duplicate named" "$f:2: duplicate key 'ci_wait'" "$out"
    printf 'ci_wait=\n' | write_pfile "$sb" alpha
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "empty ci_wait: exit 2" "2" "$rc"
    assert_contains "empty value named" "$f:1: empty value for 'ci_wait'" "$out"
}

test_none_values() {
    echo "TEST: build=none, test=none and install=none are recorded no-ops (exit 0)"
    local sb out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    echo 'BUILD_CMD="false"' > "$sb/.agent/project_config.sh"
    printf 'build=none\ntest=none\ninstall=none\n' | write_pfile "$sb" alpha
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || rc=$?
    assert_eq "build=none exits 0" "0" "$rc"
    assert_contains "build=none says so" "nothing to build" "$out"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha test 2>&1)" || rc=$?
    assert_eq "test=none exits 0" "0" "$rc"
    assert_contains "test=none says so" "no tests" "$out"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha install 2>&1)" || rc=$?
    assert_eq "install=none exits 0" "0" "$rc"
    assert_contains "install=none says so" "nothing to install" "$out"
}

test_shared_fallback_is_loud() {
    echo "TEST: a command only in the retired shared config or legacy <name>.sh is not run (issue #265 part 4)"
    local sb dir stub out rc
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    stub="$(make_stub "$sb" sharedcmd)"
    echo "BUILD_CMD=\"$stub\"" > "$sb/.agent/project_config.sh"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || rc=$?
    assert_eq "shared config only: exit 1" "1" "$rc"
    assert_not_contains "shared config only: its command does not run" "STUB_sharedcmd_RAN_IN" "$out"
    assert_contains "shared config only: no build command" "project 'alpha' has no build command" "$out"
    mkdir -p "$sb/.agent/projects.d"
    make_stub "$sb" legacycmd >/dev/null
    echo "BUILD_CMD=\"$sb/bin/legacycmd\"" > "$sb/.agent/projects.d/alpha.sh"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || rc=$?
    assert_eq "legacy .sh: exit 1" "1" "$rc"
    assert_not_contains "legacy .sh: its command does not run" "STUB_legacycmd_RAN_IN" "$out"
    [ -n "$dir" ]
}

test_missing_test_command_names_the_setting() {
    echo "TEST: a registered project with no test command anywhere fails and names project_setting.sh"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf 'build=make\n' | write_pfile "$sb" alpha
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha test 2>&1)" || rc=$?
    assert_eq "exits 1" "1" "$rc"
    assert_contains "guidance" "project_setting.sh set alpha test=<command>" "$out"
}

test_malformed_file_stops_dispatcher() {
    echo "TEST: a malformed settings file stops every verb, naming file and line"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf 'build=make\nbogus=1\n' | write_pfile "$sb" alpha
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha env 2>&1)" || rc=$?
    assert_eq "env exits 1" "1" "$rc"
    assert_contains "names file and line" "$(pfile "$sb" alpha):2: unknown key 'bogus'" "$out"
    rc=0
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project alpha env 2>/dev/null)" || rc=$?
    assert_eq "nothing on stdout for eval'ing callers" "" "$out"
}

test_validate_reports_malformed_file() {
    echo "TEST: make validate (validate_workspace.py) reports a malformed settings file through the adapter"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    printf 'tracking=repo\n' | write_pfile "$sb" alpha
    out="$(cd "$sb" && python3 "$sb/.agent/scripts/validate_workspace.py" 2>&1)" || rc=$?
    assert_eq "validate fails" "1" "$rc"
    assert_contains "names the project" "project 'alpha'" "$out"
    assert_contains "names the settings file" "$(pfile "$sb" alpha)" "$out"
}

test_dashboard_reports_settings_files() {
    echo "TEST: the dashboard fails an invalid settings file, warns a not-yet-honoured one and an orphan"
    local sb out
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    make_project "$sb" beta >/dev/null
    printf 'bogus=1\n' | write_pfile "$sb" alpha
    printf 'location=project\ntracking=untracked\n' | write_pfile "$sb" beta
    printf 'build=make\n' | write_pfile "$sb" ghost
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "invalid file fails" "project 'alpha': settings file .agent/projects.d/alpha is invalid" "$out"
    assert_contains "not-yet-honoured warns" "project 'beta': records settings in .agent/projects.d/beta are valid but not yet honoured (#393)" "$out"
    assert_contains "orphan warns" "settings file .agent/projects.d/ghost belongs to no registered project" "$out"

    # A file name is compared as a fixed string: 'web.app' must not match
    # the registered 'webXapp' (as a regex '.' matches any character), and
    # a file name starting with '-' is a name, not a grep option.
    make_project "$sb" webXapp >/dev/null
    make_project "$sb" dot.name >/dev/null
    printf 'build=make\n' | write_pfile "$sb" web.app
    printf 'build=make\n' | write_pfile "$sb" dot.name
    printf 'build=make\n' | write_pfile "$sb" -x
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "'.' in a file name matches only itself" "settings file .agent/projects.d/web.app belongs to no registered project" "$out"
    assert_not_contains "a dotted registered name's own file is not an orphan" "projects.d/dot.name belongs to no registered project" "$out"
    assert_contains "a leading '-' is a name" "settings file .agent/projects.d/-x belongs to no registered project" "$out"
    assert_not_contains "grep never reads the name as an option" "Usage: grep" "$out"
}

test_parent_root_settings_file_is_flagged() {
    echo "TEST: a settings file under a parent root's name (read by nothing) fails get, check and list and is warned by the dashboard; a parent without one is OK"
    local sb f out rc
    sb="$(make_sandbox)"
    mkdir -p "$sb/parent/inst"
    gitq -C "$sb/parent/inst" init --quiet
    printf 'fam project %s default_instance=fam-a\nfam-a single_project %s parent=fam\n' \
        "$sb/parent" "$sb/parent/inst" >> "$sb/.agent/projects.local"
    f="$(pfile "$sb" fam)"

    rc=0; out="$(ps_run "$sb" check fam 2>&1)" || rc=$?
    assert_eq "no file: check exits 0" "0" "$rc"
    assert_contains "no file: says it is a parent root" "OK: 'fam' is a parent root and has no settings file; settings belong to its instances (fam-a)" "$out"
    rc=0; out="$(ps_run "$sb" list fam 2>&1)" || rc=$?
    assert_eq "no file: list exits 0" "0" "$rc"
    rc=0; out="$(ps_run "$sb" get fam build 2>&1)" || rc=$?
    assert_eq "no file: get exits 1 (not set)" "1" "$rc"
    assert_contains "no file: get says settings belong to the instances" "(build is not set: 'fam' is a parent root; settings belong to its instances (fam-a))" "$out"
    rc=0; out="$(ps_run "$sb" get fam private_folder 2>&1)" || rc=$?
    assert_eq "parent private_folder unset: get exits 1" "1" "$rc"
    assert_contains "parent private_folder unset: names its registry line" "(private_folder is not set on the line of 'fam' in $sb/.agent/projects.local)" "$out"
    sed -i "s|^fam project \(.*\) default_instance=fam-a\$|fam project \1 default_instance=fam-a private_folder=/srv/fam-private|" "$sb/.agent/projects.local"
    rc=0; out="$(ps_run "$sb" get fam private_folder 2>&1)" || rc=$?
    assert_eq "parent private_folder set: get prints the registry field" "0:/srv/fam-private" "$rc:$out"
    sed -i "s| private_folder=/srv/fam-private\$||" "$sb/.agent/projects.local"
    assert_not_contains "no file: list reports no records for a parent" "# records:" "$out"
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_not_contains "no file: the dashboard does not warn" "parent root 'fam' has a settings file" "$out"

    printf 'build=make\n' | write_pfile "$sb" fam
    rc=0; out="$(ps_run "$sb" get fam build 2>/dev/null)" || rc=$?
    assert_eq "with a file: get exits 2" "2" "$rc"
    assert_eq "with a file: get prints no value nothing honours" "" "$out"
    rc=0; out="$(ps_run "$sb" get fam build 2>&1)" || rc=$?
    assert_contains "with a file: get says nothing reads it" "INVALID: $f: 'fam' is a parent root (no adapter of its own), so nothing reads this file" "$out"
    for cmd in check list; do
        rc=0; out="$(ps_run "$sb" "$cmd" fam 2>&1)" || rc=$?
        assert_eq "with a file: $cmd exits 2" "2" "$rc"
        assert_contains "with a file: $cmd says nothing reads it" "INVALID: $f: 'fam' is a parent root (no adapter of its own), so nothing reads this file; settings belong to its instances (fam-a)" "$out"
    done
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "with a file: the dashboard warns" "parent root 'fam' has a settings file .agent/projects.d/fam, which nothing reads: settings belong to its instances (fam-a)" "$out"
    assert_not_contains "with a file: not also an orphan" "projects.d/fam belongs to no registered project" "$out"
    rc=0; ps_run "$sb" check fam-a >/dev/null 2>&1 || rc=$?
    assert_eq "the instance's own check is unaffected" "0" "$rc"
}

test_dashboard_orphans_without_registered_projects() {
    echo "TEST: the dashboard reports an orphan settings file with no project registered, and not when the registry is malformed"
    local sb out
    sb="$(make_sandbox)"
    printf 'build=make\n' | write_pfile "$sb" ghost
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "no registry: orphan warns" "settings file .agent/projects.d/ghost belongs to no registered project" "$out"
    echo "bad entry with too many words here" > "$sb/.agent/projects.local"
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "malformed registry: reported" "projects.local has malformed entries" "$out"
    assert_not_contains "malformed registry: no orphan guess" "belongs to no registered project" "$out"
}

test_dashboard_no_project_pointer() {
    echo "TEST: the dashboard with nothing registered and no project/ points at register_project.sh, not make setup (issue #295)"
    local sb out
    sb="$(make_sandbox)"
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_contains "check line names register_project.sh" \
        "No project is registered. Register one: .agent/scripts/register_project.sh <path>" "$out"
    assert_contains "status line names register_project.sh" \
        "- **Status**: ⚠️ No project is registered. Register one: .agent/scripts/register_project.sh <path>" "$out"
    assert_not_contains "no make setup pointer" "make setup" "$out"
    echo "bad entry with too many words here" > "$sb/.agent/projects.local"
    out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1 || true)"
    assert_not_contains "malformed registry: not called unregistered" "No project is registered" "$out"
    assert_contains "malformed registry: status says so" "- **Status**: ⚠️ projects.local has malformed entries" "$out"
}

test_dashboard_retired_shapes() {
    echo "TEST: the dashboard shows the retired-shape report as warnings; a <name>.sh is not taken for a settings file (issue #265 part 4)"
    local sb out rc
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    mkdir -p "$sb/projects/orphan" "$sb/.agent/projects.d"
    printf 'build=make\ntest=make test\n' | write_pfile "$sb" alpha
    printf 'INSTALL_CMD="make install"\n' > "$sb/.agent/projects.d/alpha.sh"
    rc=0; out="$(cd "$sb" && PATH="$sb/nogh:$PATH" "$sb/.agent/scripts/dashboard.sh" --quick 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "the unowned projects/ directory" "retired shape: projects/orphan is not registered" "$out"
    assert_contains "the per-key line for the .sh" "retired shape: .agent/projects.d/alpha.sh sets INSTALL_CMD=\"make install\", which .agent/projects.d/alpha lacks" "$out"
    assert_not_contains "the .sh is not an orphan settings file" "settings file .agent/projects.d/alpha.sh belongs to no registered project" "$out"
}

test_test_limit_keys() {
    echo "TEST: pytest_timeout and test_layer_timeout (issue 643): a positive whole number or 'none' for ros2_colcon; refused for single_project"
    local sb rc_dir f out rc k v
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    echo "rc ros2_colcon $rc_dir" >> "$sb/.agent/projects.local"
    f="$(pfile "$sb" rc)"
    for k in pytest_timeout test_layer_timeout; do
        for v in 1 1200 none; do
            rc=0; out="$(ps_run "$sb" set rc "$k=$v" 2>&1)" || rc=$?
            assert_eq "set $k=$v: exit 0" "0" "$rc"
            assert_eq "get $k: $v" "$v" "$(ps_run "$sb" get rc "$k" 2>&1)"
        done
        for v in 0 -5 1.5 abc 012 NONE; do
            rc=0; out="$(ps_run "$sb" set rc "$k=$v" 2>&1)" || rc=$?
            assert_eq "set $k='$v': refused (exit 2)" "2" "$rc"
            assert_contains "set $k='$v': the rule named" "$k must be a positive whole number of seconds or 'none'" "$out"
            assert_eq "set $k='$v': stored value kept" "none" "$(ps_run "$sb" get rc "$k" 2>&1)"
        done
        rc=0; out="$(ps_run "$sb" set rc "$k=31536000" 2>&1)" || rc=$?
        assert_eq "set $k=31536000 (the cap): exit 0" "0" "$rc"
        for v in 31536001 99999999999 "1$(printf '0%.0s' $(seq 1 400))"; do
            rc=0; out="$(ps_run "$sb" set rc "$k=$v" 2>&1)" || rc=$?
            assert_eq "set $k=${v:0:12}...: above the cap, refused (exit 2)" "2" "$rc"
            assert_contains "set $k=${v:0:12}...: the cap named" "$k must be at most 31536000 seconds (365 days), or 'none' for no limit" "$out"
            assert_eq "set $k=${v:0:12}...: stored value kept" "31536000" "$(ps_run "$sb" get rc "$k" 2>&1)"
        done
        ps_run "$sb" set rc "$k=none" >/dev/null 2>&1
        rc=0; out="$(ps_run "$sb" set alpha "$k=60" 2>&1)" || rc=$?
        assert_eq "single_project set $k: exit 1" "1" "$rc"
        assert_contains "single_project set $k: says why" "which the workspace runs as given and does not bound" "$out"
    done
    printf 'pytest_timeout=\n' > "$f"
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "empty pytest_timeout: check exits 2" "2" "$rc"
    assert_contains "empty value named" "$f:1: empty value for 'pytest_timeout'" "$out"
}

test_type_unused_settings_refused() {
    echo "TEST: a key the project's type never reads is refused by set, fails check and stops the adapter; ros2_colcon reads install"
    local sb rc_dir f out rc stub real
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    real="$(cd "$rc_dir" && pwd -P)"
    echo "rc ros2_colcon $rc_dir" >> "$sb/.agent/projects.local"
    f="$(pfile "$sb" rc)"

    for k in build test; do
        rc=0; out="$(ps_run "$sb" set rc "$k=make" 2>&1)" || rc=$?
        assert_eq "ros2_colcon set $k: exit 1" "1" "$rc"
        assert_contains "ros2_colcon set $k: says colcon owns it" "not setting '$k' for project 'rc' (type ros2_colcon): colcon owns the" "$out"
        assert_eq "ros2_colcon set $k: no file written" "no" "$([ -e "$f" ] && echo yes || echo no)"
    done
    rc=0; out="$(ps_run "$sb" set alpha bootstrap_url=https://example.invalid/b.yaml 2>&1)" || rc=$?
    assert_eq "single_project set bootstrap_url: exit 1" "1" "$rc"
    assert_contains "single_project set bootstrap_url: says why" "a single_project checkout is cloned by hand" "$out"
    rc=0; ps_run "$sb" set rc bootstrap_url=https://example.invalid/b.yaml >/dev/null 2>&1 || rc=$?
    assert_eq "ros2_colcon set bootstrap_url: exit 0" "0" "$rc"

    stub="$(make_stub "$sb" deploycmd)"
    rc=0; ps_run "$sb" set rc "install=$stub --to staging" >/dev/null 2>&1 || rc=$?
    assert_eq "ros2_colcon set install: exit 0" "0" "$rc"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project rc install extra 2>&1)" || rc=$?
    assert_eq "ros2_colcon install from the settings file: exit 0" "0" "$rc"
    assert_contains "ros2_colcon install runs the settings-file command in the project root" "STUB_deploycmd_RAN_IN:$real args:--to staging extra" "$out"
    assert_not_contains "no fall-through note" "NOTE:" "$out"
    ps_run "$sb" set rc install=none >/dev/null
    out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project rc install 2>&1)"
    assert_contains "ros2_colcon install=none says so" "install=none: project 'rc' records that it has no install step" "$out"

    printf 'build=make\n' >> "$f"
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "hand-written build for ros2_colcon: check exits 2" "2" "$rc"
    assert_contains "named with file:line and the repair" "$f:3: 'build' is not read for project 'rc' (type ros2_colcon): colcon owns the build" "$out"
    assert_contains "repair named" "remove it with: .agent/scripts/project_setting.sh unset rc build" "$out"
    rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project rc install 2>&1)" || rc=$?
    assert_eq "hand-written build for ros2_colcon: the adapter stops" "1" "$rc"
    rc=0; ps_run "$sb" unset rc build >/dev/null 2>&1 || rc=$?
    assert_eq "unset repairs it" "0" "$rc"
    rc=0; ps_run "$sb" check rc >/dev/null 2>&1 || rc=$?
    assert_eq "repaired file checks valid" "0" "$rc"
}

test_unused_settings_list_unreadable_or_crlf() {
    echo "TEST: a type's unused_settings list that cannot be read fails closed; a CRLF list still refuses its keys"
    local sb rc_dir f list out rc
    sb="$(make_sandbox)"
    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    echo "rc ros2_colcon $rc_dir" >> "$sb/.agent/projects.local"
    f="$(pfile "$sb" rc)"
    list="$sb/.agent/project_types/ros2_colcon/unused_settings"

    sed 's/$/\r/' "$list" > "$list.crlf" && mv "$list.crlf" "$list"
    rc=0; out="$(ps_run "$sb" set rc test=make 2>&1)" || rc=$?
    assert_eq "CRLF list: set test still refused" "1" "$rc"
    assert_contains "CRLF list: reason shown without a CR" "colcon owns the tests: \`make test\` runs colcon test over the manifest's layers, so a ros2_colcon project has no test command to set" "$out"
    assert_not_contains "CRLF list: no CR in the message" $'\r' "$out"
    printf 'test=make\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "CRLF list: a hand-written test fails check" "2" "$rc"
    rm -f "$f"
    cp "$list" "$list.keep"
    printf 'install\r\n' > "$list"
    rc=0; ps_run "$sb" set rc install=make >/dev/null 2>&1 || rc=$?
    assert_eq "CRLF list, a key alone on its line: still refused" "1" "$rc"
    mv "$list.keep" "$list"

    if [ "$(id -u)" -ne 0 ]; then
        chmod 000 "$list"
        printf 'install=none\n' | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "unreadable list: check exits 2" "2" "$rc"
        assert_contains "unreadable list: says why" "cannot tell whether 'install' applies to project 'rc': the list of settings project type 'ros2_colcon' never reads, $list, exists but is not a readable file" "$out"
        rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/adapter" --project rc install 2>&1)" || rc=$?
        assert_eq "unreadable list: the adapter stops" "1" "$rc"
        rm -f "$f"
        rc=0; out="$(ps_run "$sb" set rc build=make 2>&1)" || rc=$?
        assert_eq "unreadable list: set refused" "1" "$rc"
        assert_contains "unreadable list: set says why" "exists but is not a readable file" "$out"
        assert_eq "unreadable list: no file written" "no" "$([ -e "$f" ] && echo yes || echo no)"
        chmod 644 "$list"
    else
        echo "  SKIP: unreadable-list case (running as root)"
    fi
}

test_env_inherited_commands_ignored() {
    echo "TEST: BUILD_CMD/INSTALL_CMD inherited from the environment are not honoured (changed with #332, as the headers say)"
    local sb dir rc_dir out
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    make_stub "$sb" envcmd >/dev/null
    out="$(cd "$sb" && BUILD_CMD="$sb/bin/envcmd" "$sb/.agent/scripts/adapter" --project alpha build 2>&1)" || true
    assert_contains "single_project: no build command" "project 'alpha' has no build command" "$out"
    assert_not_contains "single_project: the environment's BUILD_CMD does not run" "STUB_envcmd_RAN_IN" "$out"

    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    echo "rc ros2_colcon $rc_dir" >> "$sb/.agent/projects.local"
    out="$(cd "$sb" && INSTALL_CMD="$sb/bin/envcmd" "$sb/.agent/scripts/adapter" --project rc install 2>&1)"
    assert_contains "ros2_colcon: no install configured" "install not set for project 'rc' — nothing to install" "$out"
    assert_not_contains "ros2_colcon: the environment's INSTALL_CMD does not run" "STUB_envcmd_RAN_IN" "$out"
}

test_settings_command_gets_no_config_environment() {
    echo "TEST: a settings-file command runs without sourcing the retired legacy or shared config, so their exports do not reach it (as the headers say)"
    local sb out
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    mkdir -p "$sb/bin"
    cat > "$sb/bin/showenv" <<'EOF'
#!/usr/bin/env bash
echo "SHOWENV SDK_ROOT=[${SDK_ROOT:-}]"
EOF
    chmod +x "$sb/bin/showenv"
    printf 'export SDK_ROOT=/opt/sdk\nBUILD_CMD="%s"\n' "$sb/bin/showenv" > "$sb/.agent/project_config.sh"
    mkdir -p "$sb/.agent/projects.d"
    printf 'export SDK_ROOT=/opt/legacy-sdk\nBUILD_CMD="%s"\n' "$sb/bin/showenv" > "$sb/.agent/projects.d/alpha.sh"
    printf 'build=%s\n' "$sb/bin/showenv" | write_pfile "$sb" alpha
    out="$(cd "$sb" && unset SDK_ROOT && "$sb/.agent/scripts/adapter" --project alpha build 2>&1)"
    assert_contains "settings file: the command runs" "SHOWENV SDK_ROOT=[]" "$out"
    assert_not_contains "settings file: no config export reaches it" "SDK_ROOT=[/opt" "$out"
}

test_bootstrap_url_precedence() {
    echo "TEST: ros2_colcon bootstrap URL: env, then bootstrap_url; a legacy MANIFEST_BOOTSTRAP_URL is not read (issue #265 part 4)"
    local sb out
    sb="$(make_sandbox)"
    mkdir -p "$sb/.agent/projects.d" "$sb/host"
    echo 'MANIFEST_BOOTSTRAP_URL="https://legacy.example/b.yaml"' > "$sb/.agent/projects.d/p.sh"
    echo 'MANIFEST_BOOTSTRAP_URL="https://shared.example/b.yaml"' > "$sb/.agent/project_config.sh"
    run_url() {
        bash -c '
            WORKSPACE_ROOT="$1"; ACTIVE_PROJECT_NAME=p; ACTIVE_PROJECT_ROOT="$1/host"
            ACTIVE_PROJECT_BOOTSTRAP_URL="$2"
            source "$1/.agent/project_types/ros2_colcon/adapter.sh"
            _rc_bootstrap_url' _ "$sb" "$1"
    }
    out="$(run_url "https://file.example/b.yaml")"
    assert_eq "the settings-file key" "https://file.example/b.yaml" "$out"
    out="$(run_url "")"
    assert_eq "no key: the retired files give nothing" "" "$out"
    out="$(BOOTSTRAP_URL="https://env.example/b.yaml" run_url "https://file.example/b.yaml")"
    assert_eq "environment override first" "https://env.example/b.yaml" "$out"
}

# The background_checks key (issue #644): set and get accept check names or
# none on either type, and each name is checked; a hand-written bad one
# fails check like any invalid value.
test_background_checks_key() {
    echo "TEST: background_checks: names or none accepted on both types, a bad name refused"
    local sb out rc f
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    rc=0; out="$(ps_run "$sb" set alpha "background_checks=done_check other_2" 2>&1)" || rc=$?
    assert_eq "set of two names exits 0" "0" "$rc"
    assert_eq "get returns them" "done_check other_2" "$(ps_run "$sb" get alpha background_checks)"
    rc=0; ps_run "$sb" set alpha background_checks=none >/dev/null 2>&1 || rc=$?
    assert_eq "none accepted" "0" "$rc"
    assert_eq "get none" "none" "$(ps_run "$sb" get alpha background_checks)"
    local v
    for v in "Bad" "1st" "done-check" "../escape" "a/b" "none done_check" "ok \$(x)"; do
        rc=0; out="$(ps_run "$sb" set alpha "background_checks=$v" 2>&1)" || rc=$?
        assert_eq "refused: '$v'" "2" "$rc"
        assert_contains "refusal names the key: '$v'" "background_checks" "$out"
    done
    assert_eq "the refusals left the stored value" "none" "$(ps_run "$sb" get alpha background_checks)"
    printf 'background_checks=Bad_name\n' > "$f"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a hand-written bad name fails check: exit 2" "2" "$rc"
    assert_contains "named with file:line" "$f:1: background_checks must be 'none' or check names" "$out"
    # A ros2_colcon project reads it too (not in its unused_settings).
    echo "beta ros2_colcon $SANDBOX/nowhere-beta" >> "$sb/.agent/projects.local"
    rc=0; out="$(ps_run "$sb" set beta background_checks=done_check 2>&1)" || rc=$?
    assert_eq "ros2_colcon accepts it" "0" "$rc"
}

test_home_repo_key() {
    echo "TEST: home_repo (issue 726): a folder name accepted, any other form refused, single_project refuses it, set and unset alone, list shows where it resolves"
    local sb dir rc_dir out rc kv
    sb="$(make_sandbox)"
    dir="$(make_project "$sb" alpha)"
    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    echo "beta ros2_colcon $rc_dir" >> "$sb/.agent/projects.local"

    rc=0; out="$(ps_run "$sb" set beta home_repo=unh_marine_autonomy 2>&1)" || rc=$?
    assert_eq "a folder name is accepted" "0" "$rc"
    assert_eq "get prints it" "unh_marine_autonomy" "$(ps_run "$sb" get beta home_repo)"
    for kv in "home_repo=a/b" "home_repo=.." "home_repo=pkg..core" "home_repo=a.." "home_repo=.x" "home_repo=owner/repo" \
        "home_repo=https://example.invalid/o/r" "home_repo=a b" "home_repo=a"$'\t'"b" "home_repo=-x"; do
        rc=0; out="$(ps_run "$sb" set beta "$kv" 2>&1)" || rc=$?
        assert_eq "refused: '$kv'" "2" "$rc"
        assert_contains "the refusal names the form: '$kv'" "home_repo must be the repository's folder name" "$out"
    done
    rc=0; out="$(ps_run "$sb" set beta "home_repo= " 2>&1)" || rc=$?
    assert_eq "a blank value is refused" "2" "$rc"
    assert_eq "the refusals left the stored value" "unh_marine_autonomy" "$(ps_run "$sb" get beta home_repo)"

    rc=0; out="$(ps_run "$sb" set alpha home_repo=alpha 2>&1)" || rc=$?
    assert_eq "single_project refuses it: exit 1" "1" "$rc"
    assert_contains "single_project says why" "its own checkout is its home repository" "$out"
    printf 'home_repo=alpha\n' > "$(pfile "$sb" alpha)"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a hand-written one on single_project fails check: exit 2" "2" "$rc"
    assert_contains "check names the key" "home_repo" "$out"
    rm -f "$(pfile "$sb" alpha)"

    # Set and removed alone, apart from the records keys.
    ps_run "$sb" set beta location=project tracking=project >/dev/null
    rc=0; ps_run "$sb" unset beta home_repo >/dev/null 2>&1 || rc=$?
    assert_eq "unset home_repo alone: exit 0" "0" "$rc"
    assert_eq "the records keys stay" "project" "$(ps_run "$sb" get beta location)"
    rc=0; ps_run "$sb" get beta home_repo >/dev/null 2>&1 || rc=$?
    assert_eq "home_repo is gone" "1" "$rc"

    # list: a single_project git root is its own home; a non-git root with
    # it unset says why; a parent root prints no home_repo line.
    out="$(ps_run "$sb" list alpha 2>&1)"
    assert_contains "list alpha: the root is its home" "# home_repo: $dir" "$out"
    out="$(ps_run "$sb" list beta 2>&1)"
    assert_contains "list beta: unset on a non-git root is not resolved" "# home_repo: not resolved: 'beta' sets no home_repo" "$out"
    # list runs the lookup once, the refusal included: a wrapper appended
    # to the sandbox's helper counts the runs.
    local count_log="$sb/.agent/scratchpad/home_runs"
    mkdir -p "$sb/.agent/scratchpad"
    cp "$sb/.agent/scripts/_resolve_work_plans_dir.sh" "$sb/rwpd.orig"
    cat >> "$sb/.agent/scripts/_resolve_work_plans_dir.sh" <<EOF
eval "_counted_\$(declare -f records_home_root)"
records_home_root() { echo run >> "$count_log"; _counted_records_home_root "\$@"; }
EOF
    : > "$count_log"
    out="$(ps_run "$sb" list beta 2>&1)"
    assert_contains "list beta, counted: still not resolved" "# home_repo: not resolved: 'beta' sets no home_repo" "$out"
    assert_eq "list beta: the lookup ran once" "1" "$(wc -l < "$count_log" | tr -d ' ')"
    : > "$count_log"
    out="$(ps_run "$sb" list alpha 2>&1)"
    assert_contains "list alpha, counted: resolved" "# home_repo: $dir" "$out"
    assert_eq "list alpha: the lookup ran once" "1" "$(wc -l < "$count_log" | tr -d ' ')"
    mv "$sb/rwpd.orig" "$sb/.agent/scripts/_resolve_work_plans_dir.sh"
    mkdir -p "$sb/parent/inst"
    printf 'fam project %s\nfam-a ros2_colcon %s parent=fam\n' "$sb/parent" "$sb/parent/inst" >> "$sb/.agent/projects.local"
    out="$(ps_run "$sb" list fam 2>&1)"
    assert_not_contains "list on a parent root prints no home_repo line" "home_repo" "$out"
}

# The private_folder key (issue 729): an absolute or ~/ path on either type;
# a relative one refused at set and by check.
test_private_folder_key() {
    echo "TEST: private_folder: absolute or ~/ accepted on both types, relative refused"
    local sb out rc f v
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    rc=0; ps_run "$sb" set alpha "private_folder=~/private/alpha" >/dev/null 2>&1 || rc=$?
    assert_eq "a home-relative path accepted" "0" "$rc"
    # shellcheck disable=SC2088  # the literal "~/" text is what is stored
    assert_eq "get returns it as written" "~/private/alpha" "$(ps_run "$sb" get alpha private_folder)"
    rc=0; ps_run "$sb" set alpha "private_folder=$SANDBOX/private alpha" >/dev/null 2>&1 || rc=$?
    assert_eq "absolute path accepted" "0" "$rc"
    for v in "private/alpha" "./private" "~other/private" "~"; do
        rc=0; out="$(ps_run "$sb" set alpha "private_folder=$v" 2>&1)" || rc=$?
        assert_eq "refused: '$v'" "2" "$rc"
        assert_contains "refusal says why: '$v'" "private_folder must be an absolute path or start with ~/" "$out"
    done
    printf 'private_folder=relative/dir\n' > "$f"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a hand-written relative value fails check: exit 2" "2" "$rc"
    assert_contains "named with file:line" "$f:1: private_folder must be an absolute path" "$out"
    echo "beta ros2_colcon $SANDBOX/nowhere-beta" >> "$sb/.agent/projects.local"
    rc=0; ps_run "$sb" set beta "private_folder=~/private/beta" >/dev/null 2>&1 || rc=$?
    assert_eq "ros2_colcon accepts it" "0" "$rc"
}

test_test_suite_keys() {
    echo "TEST: test_suite_command, _repo, _branch, _timeout, _grace (issue 694): each value accepted or refused, read by both types"
    local sb out rc f kv k
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    f="$(pfile "$sb" alpha)"
    for kv in "test_suite_command=tools/nightly.sh all all" "test_suite_command=run.sh" \
        "test_suite_repo=owner/example" "test_suite_repo=o-1/r_2.x" "test_suite_branch=rolling" \
        "test_suite_branch=release/2" "test_suite_timeout=1" "test_suite_timeout=86400" \
        "test_suite_grace=1" "test_suite_grace=70"; do
        rc=0; out="$(ps_run "$sb" set alpha "$kv" 2>&1)" || rc=$?
        assert_eq "accepted: '$kv'" "0" "$rc"
        assert_eq "get returns it: '$kv'" "${kv#*=}" "$(ps_run "$sb" get alpha "${kv%%=*}")"
    done
    for kv in "test_suite_command=none" "test_suite_command=/usr/bin/x" "test_suite_command=../x" \
        "test_suite_command=tools/../../x" "test_suite_command=-x" "test_suite_command=~/x" \
        "test_suite_command=x;y" "test_suite_command=A=b x" \
        "test_suite_repo=example" "test_suite_repo=o/r.git" "test_suite_repo=https://github.com/o/r" \
        "test_suite_repo=o/.." "test_suite_repo=o/r/x" "test_suite_repo=-o/r" \
        "test_suite_branch=HEAD" "test_suite_branch=-x" "test_suite_branch=a..b" "test_suite_branch=a b" \
        "test_suite_branch=@{-1}" "test_suite_branch=x.lock" \
        "test_suite_timeout=0" "test_suite_timeout=86401" "test_suite_timeout=010" "test_suite_timeout=none" \
        "test_suite_grace=0" "test_suite_grace=71" "test_suite_grace=1.5"; do
        k="${kv%%=*}"
        rc=0; out="$(ps_run "$sb" set alpha "$kv" 2>&1)" || rc=$?
        assert_eq "refused: '$kv'" "2" "$rc"
        assert_contains "refusal names the key: '$kv'" "$k" "$out"
    done
    assert_eq "the refusals left the stored command" "run.sh" "$(ps_run "$sb" get alpha test_suite_command)"
    assert_eq "the refusals left the stored grace" "70" "$(ps_run "$sb" get alpha test_suite_grace)"
    rc=0; out="$(ps_run "$sb" set alpha "test_suite_command=/abs/x" 2>&1)" || rc=$?
    assert_contains "an absolute first word: told to stay inside the copy" "relative path inside the project's copy" "$out"
    printf 'test_suite_grace=99\n' > "$f"
    rc=0; out="$(ps_run "$sb" check alpha 2>&1)" || rc=$?
    assert_eq "a hand-written grace over 70 fails check: exit 2" "2" "$rc"
    assert_contains "named with file:line" "$f:1: test_suite_grace must be a whole number of seconds from 1 to 70" "$out"
    # A ros2_colcon project reads them too (in neither of its lists).
    echo "beta ros2_colcon $SANDBOX/nowhere-beta" >> "$sb/.agent/projects.local"
    rc=0; out="$(ps_run "$sb" set beta "test_suite_command=tools/nightly.sh all" test_suite_repo=owner/example \
        test_suite_branch=rolling test_suite_timeout=5400 test_suite_grace=60 2>&1)" || rc=$?
    assert_eq "ros2_colcon accepts all five" "0" "$rc"
}

test_source_keys() {
    echo "TEST: source, source_ref, source_path (#436): values, the cross-key rules, set/unset judged as the whole file"
    local sb rc_dir f out rc v
    sb="$(make_sandbox)"
    make_project "$sb" alpha >/dev/null
    rc_dir="$(mktemp -d -p "$SANDBOX")/rc"
    mkdir -p "$rc_dir"
    echo "rc ros2_colcon $rc_dir role=dev distro=fakefox" >> "$sb/.agent/projects.local"
    f="$(pfile "$sb" rc)"

    # Accepted shapes.
    for v in 'source=/abs/manifest.yaml' \
        $'source=https://example.invalid/m.git\nsource_ref=main' \
        $'source=file:///srv/m.git\nsource_ref=v1.2\nsource_path=sub/dir/manifest.yaml' \
        $'source=https://example.invalid/m\nsource_ref=0123abc' \
        $'source=https://example.invalid/m/x@y.git\nsource_ref=main' \
        $'source=https://example.invalid/m.git\nsource_ref=release/2'; do
        printf '%s\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "accepted: ${v//$'\n'/ }" "0" "$rc"
    done

    # Refused values, each naming its rule.
    for v in 'source=relative/m.yaml|source must be an absolute path' \
        'source=ftp://host/m.git|source must be an absolute path' \
        'source=/a b/m.yaml|source must be an absolute path' \
        $'source=https://e.invalid/m\x01.git|source must be an absolute path' \
        $'source=file:///srv/m\x7f.git|source must be an absolute path' \
        $'source=https://e.invalid/m.git\nsource_ref=-x|source_ref must be a branch, tag or commit' \
        $'source=https://e.invalid/m.git\nsource_ref=a..b|source_ref must be a branch, tag or commit' \
        $'source=https://e.invalid/m.git\nsource_ref=x.lock|source_ref must be a branch, tag or commit' \
        $'source=https://e.invalid/m.git\nsource_ref=HEAD|source_ref must be a branch, tag or commit, not HEAD' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=/etc/m.yaml|source_path must be the relative path of a file' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=a/../../m.yaml|source_path must be the relative path of a file' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=.|source_path must be the relative path of a file' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=sub/|source_path must be the relative path of a file' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=a//b.yaml|source_path must be the relative path of a file' \
        $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=./m.yaml|source_path must be the relative path of a file'; do
        printf '%s\n' "${v%%|*}" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        v="${v//$'\n'/ }"
        assert_eq "refused: ${v%%|*}" "2" "$rc"
        assert_contains "names the rule: ${v##*|}" "${v##*|}" "$out"
    done

    # Plain http is refused with its reason; bootstrap_url keeps http.
    printf 'source=http://example.invalid/m.git\nsource_ref=main\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "refused: plain http source" "2" "$rc"
    assert_contains "plain http: says why" "the manifest decides which repositories are cloned and built" "$out"
    assert_contains "plain http: says what to use" "use https://" "$out"
    # A user name or password in the URL is refused without printing it:
    # an '@' before the path begins, however many '/' follow the scheme
    # (git sends https:///u:p@h/x's credential to h).
    for v in 'https://alice:s3cr3tTOKEN@example.invalid/m.git' 'https://s3cr3tTOKEN@example.invalid/m.git' \
        'file://s3cr3tTOKEN@localhost/srv/m.git' 'HTTPS://bob:s3cr3tTOKEN@example.invalid/m.git' \
        'https:bob:s3cr3tTOKEN@example.invalid/m.git' 'Http://bob:s3cr3tTOKEN@example.invalid/m.git' \
        'ftp://bob:s3cr3tTOKEN@example.invalid/m.git' 'https://u:s3cr3tTOKEN@[::1]:8443/m.git' \
        'https://s3cr3tTOKEN@example.invalid:8443/a@b/m.git' \
        'https:///u:s3cr3tTOKEN@h/x' 'https:////u:s3cr3tTOKEN@h/x' 'https:/u:s3cr3tTOKEN@h/x' \
        'https:u:s3cr3tTOKEN@h/x' 'HTTPS://u:s3cr3tTOKEN@h/x' 'https://u:s3cr3tTOKEN@h/x' \
        'https://s3cr3tTOKEN@h/x' 'file://u:s3cr3tTOKEN@h/x' 'file:////u:s3cr3tTOKEN@h/x' \
        'http:///u:s3cr3tTOKEN@h/x'; do
        printf 'source=%s\nsource_ref=main\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "refused: userinfo in $v" "2" "$rc"
        assert_contains "userinfo: names the rule" "source must not carry a user name or password in its URL" "$out"
        assert_not_contains "userinfo: the secret is not printed" "s3cr3tTOKEN" "$out"
    done
    # A query or a fragment in an https:// URL is refused without printing
    # it (a file:// path may hold '?' and '#', below).
    for v in 'https://example.invalid/m.git?token=s3cr3tTOKEN' 'https://example.invalid/m.git#s3cr3tTOKEN' \
        'https://h/x?token=s3cr3tTOKEN' 'https://h/x#s3cr3tTOKEN'; do
        printf 'source=%s\nsource_ref=main\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "refused: query or fragment in $v" "2" "$rc"
        assert_contains "query or fragment: names the rule" "source must not have a query or a fragment" "$out"
        assert_not_contains "query or fragment: the secret is not printed" "s3cr3tTOKEN" "$out"
    done
    # Still accepted, as the two URL shapes read them: https://<host>
    # [:port]/<path> and file:///<path>. An '@' or ':' in the path, a port
    # and a bracketed IPv6 host are ordinary, and '?' and '#' in a file://
    # path are characters of the path, as in the path form;
    # https://user:123/abc@h/x is host 'user', port 123.
    for v in 'https://example.invalid:8443/m/x@y.git' 'https://example.invalid/owner/repo.git' \
        'file:///srv/abs/path.git' 'https://h/x.git' 'https://h.example.org:8443/a/b.git' \
        'https://[::1]:8443/a@b' 'https://[::1]/x@y' \
        'https://h/x:y@z/m.git' 'file:///srv/a:b@c/m.git' 'file:///tmp/a#b' 'file:///srv/m.git?x' \
        'https://user:123/abc@h/x'; do
        printf 'source=%s\nsource_ref=main\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "still accepted: $v" "0" "$rc"
    done
    for v in 'source=/abs/dir@2/manifest.yaml' 'source=/tmp/a#b'; do
        printf '%s\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "still accepted: ${v//$'\n'/ }" "0" "$rc"
    done
    # Any other refusal of a URL-like value does not print it either: a
    # value with a scheme that is neither shape (no path after the host, no
    # host, a file:// URL with a host or fewer slashes, another scheme).
    # https://u:s3cr3t/TOKEN@... and https://u:a/b/TOKEN@... were accepted
    # by the grammar's reading (host 'u', port 's3cr3t' or 'a'); the
    # allow-list's port is digits, so they are refused. file://h?TOKEN/...
    # was refused as a query in the authority; a file:// URL with a host
    # is not a shape at all now.
    for v in 'HTTPS://example.invalid/s3cr3tTOKEN.git' $'https://example.invalid/s3cr3tTOKEN\x01.git' \
        'https://example.invalid/a s3cr3tTOKEN.git' 'ftp://example.invalid/s3cr3tTOKEN.git' \
        '"https://u:s3cr3tTOKEN@example.invalid/m.git"' '<https://u:s3cr3tTOKEN@example.invalid/m.git>' \
        'relative/u:s3cr3tTOKEN@m.yaml' 'https://s3cr3tTOKEN' 'https:///s3cr3tTOKEN/x' \
        'file://s3cr3tTOKEN/x' 'file:/tmp/s3cr3tTOKEN' 'ssh://h/s3cr3tTOKEN' 'git://h/s3cr3tTOKEN' \
        'https://u:s3cr3tTOKEN/x@example.invalid/m.git' 'https://u:a/b/s3cr3tTOKEN@example.invalid/m.git' \
        'file://h?s3cr3tTOKEN/srv/m.git' $'https://h/a\ts3cr3tTOKEN'; do
        printf 'source=%s\nsource_ref=main\n' "$v" | write_pfile "$sb" rc
        rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
        assert_eq "refused: URL-like ${v//[[:cntrl:]]/?}" "2" "$rc"
        assert_contains "URL-like: names the rule" "source must be an absolute path to a file, or an https:// or file:// URL" "$out"
        assert_not_contains "URL-like: the value is not printed" "s3cr3tTOKEN" "$out"
    done
    # A host is ASCII whatever the locale: under a UTF-8 locale where
    # [A-Za-z] also matches 'é' and fullwidth letters, they are refused.
    local utf8_locale="" loc
    for loc in $(locale -a 2>/dev/null | grep -i 'utf-\?8'); do
        if LC_ALL="$loc" bash -c '[[ "é" =~ ^[A-Za-z]$ ]]' 2>/dev/null; then
            utf8_locale="$loc"; break
        fi
    done
    if [ -z "$utf8_locale" ]; then
        echo "  SKIP: non-ASCII host rows (no UTF-8 locale where [A-Za-z] matches 'é')"
    else
        for v in 'https://é/s3cr3tTOKEN' 'https://ｈ/s3cr3tTOKEN' 'https://hé.example/s3cr3tTOKEN'; do
            printf 'source=%s\nsource_ref=main\n' "$v" | write_pfile "$sb" rc
            rc=0; out="$(LC_ALL="$utf8_locale" ps_run "$sb" check rc 2>&1)" || rc=$?
            assert_eq "refused under $utf8_locale: non-ASCII host in $v" "2" "$rc"
            assert_not_contains "non-ASCII host: the value is not printed" "s3cr3tTOKEN" "$out"
        done
        printf 'source=https://h/%s\nsource_ref=main\n' 'é.git' | write_pfile "$sb" rc
        rc=0; LC_ALL="$utf8_locale" ps_run "$sb" check rc >/dev/null 2>&1 || rc=$?
        assert_eq "accepted under $utf8_locale: a non-ASCII path" "0" "$rc"
    fi
    printf 'source=https://e.invalid/m.git\nsource_ref=a/.hidden\n' | write_pfile "$sb" rc
    rc=0; ps_run "$sb" check rc >/dev/null 2>&1 || rc=$?
    assert_eq "refused: a ref component starting with '.'" "2" "$rc"
    printf 'source=https://e.invalid/m.git\nsource_path=a..b/m.yaml\nsource_ref=main\n' | write_pfile "$sb" rc
    rc=0; ps_run "$sb" check rc >/dev/null 2>&1 || rc=$?
    assert_eq "accepted: '..' inside a path component name" "0" "$rc"

    # Cross-key rules.
    printf 'source_ref=main\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "source_ref without source: exit 2" "2" "$rc"
    assert_contains "source_ref without source: says why" "source_ref is only valid with source" "$out"
    assert_contains "names the three-key unset" "project_setting.sh unset rc source source_ref source_path" "$out"
    printf 'source_path=m.yaml\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "source_path without source: exit 2" "2" "$rc"
    assert_contains "source_path without source: says why" "source_path is only valid with source" "$out"
    printf 'source=https://e.invalid/m.git\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "URL source without source_ref: exit 2" "2" "$rc"
    assert_contains "URL source: source_ref required" "so source_ref (the branch, tag or commit to use) is required" "$out"
    printf 'source=/abs/m.yaml\nsource_ref=main\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "path source with source_ref: exit 2" "2" "$rc"
    assert_contains "path source: source_ref does not apply" "is a path to a file, so source_ref does not apply" "$out"
    printf 'source=/abs/m.yaml\nsource_path=m.yaml\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "path source with source_path: exit 2" "2" "$rc"
    assert_contains "path source: source_path does not apply" "is a path to a file, so source_path does not apply" "$out"
    printf 'source=/abs/m.yaml\nbootstrap_url=https://e.invalid/b.yaml\n' | write_pfile "$sb" rc
    rc=0; out="$(ps_run "$sb" check rc 2>&1)" || rc=$?
    assert_eq "source beside bootstrap_url: exit 2" "2" "$rc"
    assert_contains "one source only" "source and bootstrap_url are both set: a project has one source only" "$out"

    # set and unset are judged as the whole resulting file.
    rm -f "$f"
    rc=0; out="$(ps_run "$sb" set rc source=https://e.invalid/m.git 2>&1)" || rc=$?
    assert_eq "set a URL source alone: exit 2" "2" "$rc"
    assert_eq "set a URL source alone: no file written" "no" "$([ -e "$f" ] && echo yes || echo no)"
    rc=0; ps_run "$sb" set rc source=https://e.invalid/m.git source_ref=main source_path=m/manifest.yaml >/dev/null 2>&1 || rc=$?
    assert_eq "set the three together: exit 0" "0" "$rc"
    assert_eq "the three are stored" $'source=https://e.invalid/m.git\nsource_ref=main\nsource_path=m/manifest.yaml' "$(cat "$f")"
    rc=0; out="$(ps_run "$sb" unset rc source 2>&1)" || rc=$?
    assert_eq "unset source alone, source_ref left: refused" "2" "$rc"
    assert_contains "the refusal names the multi-key unset" "remove the three together: .agent/scripts/project_setting.sh unset rc source source_ref source_path" "$out"
    assert_contains "the file is unchanged" "source=https://e.invalid/m.git" "$(cat "$f")"
    rc=0; ps_run "$sb" unset rc source source_ref source_path >/dev/null 2>&1 || rc=$?
    assert_eq "the multi-key unset the message gives works" "0" "$rc"
    assert_eq "the file is gone (nothing left)" "no" "$([ -e "$f" ] && echo yes || echo no)"
    rc=0; ps_run "$sb" set rc bootstrap_url=https://e.invalid/b.yaml >/dev/null 2>&1 || rc=$?
    rc=0; out="$(ps_run "$sb" set rc source=/abs/m.yaml 2>&1)" || rc=$?
    assert_eq "set source beside a stored bootstrap_url: refused" "2" "$rc"
    assert_contains "names bootstrap_url and its unset" "unset rc bootstrap_url" "$out"
    rm -f "$f"

    # single_project refuses the three, naming the manifest tool's init.
    for v in source=/abs/m.yaml source_ref=main source_path=m.yaml; do
        rc=0; out="$(ps_run "$sb" set alpha "$v" 2>&1)" || rc=$?
        assert_eq "single_project set ${v%%=*}: exit 1" "1" "$rc"
        assert_contains "single_project set ${v%%=*}: says why" "nothing resolves a source for it (a source for every type is issue #473)" "$out"
        assert_contains "single_project set ${v%%=*}: names the manifest tool's init" "gets its manifest from the manifest tool's init" "$out"
        assert_not_contains "single_project set ${v%%=*}: says it once" "give the type ros2_colcon" "$out"
    done

    # The dispatcher hands the keys to the adapter.
    printf 'source=https://e.invalid/m.git\nsource_ref=v2\nsource_path=x/m.yaml\n' | write_pfile "$sb" rc
    out="$(bash -c '
        source "$1/.agent/scripts/_project_registry.sh"
        e="$(project_file_entries "$1" rc)" || exit 9
        printf "%s|%s|%s\n" "$(_project_file_value_of "$e" source)" "$(_project_file_value_of "$e" source_ref)" "$(_project_file_value_of "$e" source_path)"' _ "$sb")"
    assert_eq "the parsed values" "https://e.invalid/m.git|v2|x/m.yaml" "$out"
    assert_contains "the dispatcher exports ACTIVE_PROJECT_SOURCE*" 'ACTIVE_PROJECT_SOURCE_PATH="$(_project_file_value_of "$_PF_ENTRIES" source_path' "$(cat "$sb/.agent/scripts/adapter")"
}

test_no_file_is_all_defaults
test_grammar_comments_blanks_crlf
test_grammar_errors
test_command_shell_syntax_refused
test_command_env_assignment_refused
test_command_tilde_word_refused
test_registry_refuses_dot_sh_name
test_absent_pair_resolves_to_default
test_default_outside_layout_comes_from_the_function
test_valid_combinations_on_acceptance_shape
test_refused_combinations
test_records_repo_workspace_by_remote_url
test_no_bash4_case_conversion
test_records_repo_workspace_by_local_path
test_records_repo_workspace_by_contents
test_records_dir_inside_workspace_repo
test_records_path_inside_another_repo_is_unverifiable
test_get_runs_the_records_check
test_dispatcher_refuses_workspace_records_repo
test_set_get_list_idempotent
test_set_keeps_comments_and_order
test_set_stops_on_a_failed_write_inside_a_condition
test_composite_keys_refused
test_set_keeps_mode_and_symlink
test_set_refuses_unusable_path
test_symlink_cases
test_unsearchable_settings_dir_fails_closed
test_unknown_key_repair
test_set_lock_and_interrupt_cleanup
test_set_lock_follows_shared_symlink_target
test_set_rechecks_the_file_after_the_lock_wait
test_set_writer_orphaned_by_a_killed_caller
test_set_without_flock_writes_unlocked
test_outside_without_layout_unregistered
test_malformed_registry_exits_2
test_set_refusals
test_set_refuses_non_default_records
test_worktree_copy_reads_main_and_refuses_writes
test_run_through_scripts_symlink
test_build_test_install_from_file
test_command_leading_dash_is_the_command
test_relative_script_path
test_none_values
test_ci_wait_key
test_test_limit_keys
test_shared_fallback_is_loud
test_missing_test_command_names_the_setting
test_malformed_file_stops_dispatcher
test_validate_reports_malformed_file
test_dashboard_reports_settings_files
test_dashboard_orphans_without_registered_projects
test_dashboard_no_project_pointer
test_dashboard_retired_shapes
test_parent_root_settings_file_is_flagged
test_type_unused_settings_refused
test_unused_settings_list_unreadable_or_crlf
test_env_inherited_commands_ignored
test_settings_command_gets_no_config_environment
test_bootstrap_url_precedence
test_source_keys
test_background_checks_key
test_private_folder_key
test_test_suite_keys
test_home_repo_key

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
