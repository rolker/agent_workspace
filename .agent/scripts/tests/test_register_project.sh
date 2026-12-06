#!/usr/bin/env bash
# Tests for .agent/scripts/register_project.sh and registration_verify.sh
# (issue #332, PR 2): registering a project in one call, adoption of a
# hand-registered one, idempotence, --dry-run, the static gate (a missing
# or shared-fallback command refused), rollback of a failed registration
# (validate, build, test, the user-tier check, an interrupt), the ros2_colcon
# setup that keeps the directory it created, --remove, --detect, and the
# refusals (a linked worktree, a type without registration.conf, a
# rewrite of a registered line).
#
# Every fixture is synthetic: a sandbox workspace (a git repository with
# copies of the real scripts, project types and user-tier files), sandbox
# projects built here, HOME redirected to the sandbox, and a stub `claude`
# that records its argv and edits the sandbox user settings the way the
# real CLI does. No real checkout, registry, ~/.claude or network is
# touched.
#
# Run: bash .agent/scripts/tests/test_register_project.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() { # <label> <condition as a command...>
    local label="$1"
    shift
    if "$@"; then pass "$label"; else fail "$label"; fi
}
has() { [[ "$1" == *"$2"* ]]; }

command -v jq >/dev/null 2>&1 || { echo "FATAL: jq is required" >&2; exit 1; }

SANDBOX="$(mktemp -d)"
# chmod first: a test may leave a directory it locked (chmod 000) when cut short.
trap 'chmod -R u+rwx "$SANDBOX" 2>/dev/null; rm -rf "$SANDBOX"' EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# ------------------------------------------------------------ fixtures ---

# The claude stub: records "<cwd>|<argv>" and edits the sandbox user
# settings (--scope user) or the cwd's .claude/settings.local.json (local
# scope) as `claude plugin` would, the machine-level record as
# `marketplace add` does, and the CLI's record of a user-scope install
# (plugins/installed_plugins.json) as `install` and `uninstall` do.
STUB_BIN="$SANDBOX/bin"
STUB="$STUB_BIN/claude"
STUB_LOG="$SANDBOX/claude-stub.log"
mkdir -p "$STUB_BIN"
cat > "$STUB" <<'STUBEOF'
#!/usr/bin/env bash
printf '%s|%s\n' "$PWD" "$*" >> "$STUB_LOG"
[[ -n "${STUB_FAIL:-}" ]] && exit 1
scope=local prev=""
for a in "$@"; do [[ "$prev" == --scope ]] && scope="$a"; prev="$a"; done
if [[ "$scope" == user ]]; then
    f="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
    mkdir -p "$(dirname "$f")"
else
    f=.claude/settings.local.json
    mkdir -p .claude
fi
[[ -f "$f" ]] || echo '{}' > "$f"
case "$1 $2 ${3:-}" in
    "plugin marketplace add")    filter='.extraKnownMarketplaces["agent-workspace"] = {source: {source: "directory", path: $a}}'; arg="$4" ;;
    "plugin marketplace remove") filter='del(.extraKnownMarketplaces["agent-workspace"])'; arg="" ;;
    "plugin install "*)          filter='.enabledPlugins[$a] = true'; arg="$3" ;;
    "plugin uninstall "*)        filter='del(.enabledPlugins[$a])'; arg="$3" ;;
    *) exit 0 ;;
esac
jq --arg a "$arg" "$filter" "$f" > "$f.tmp" && mv "$f.tmp" "$f"
if [[ "$2 $3" == "marketplace add" ]]; then
    km="$HOME/.claude/plugins/known_marketplaces.json"
    mkdir -p "$(dirname "$km")"
    [[ -f "$km" ]] || echo '{}' > "$km"
    jq --arg a "$arg" '.["agent-workspace"] = {source: {source: "directory", path: $a}}' "$km" > "$km.tmp" && mv "$km.tmp" "$km"
fi
if [[ "$scope" == user && ( "$2" == install || "$2" == uninstall ) ]]; then
    ip="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json"
    mkdir -p "$(dirname "$ip")"
    [[ -f "$ip" ]] || echo '{"version": 2, "plugins": {}}' > "$ip"
    if [[ "$2" == install ]]; then
        jq --arg id "$3" '.plugins[$id] = ([(.plugins[$id] // [])[] | select(.scope != "user")] + [{scope: "user"}])' "$ip" > "$ip.tmp" && mv "$ip.tmp" "$ip"
    else
        jq --arg id "$3" '.plugins[$id] = [(.plugins[$id] // [])[] | select(.scope != "user")]' "$ip" > "$ip.tmp" && mv "$ip.tmp" "$ip"
    fi
fi
STUBEOF
chmod +x "$STUB"
# vcs stub for ros2_colcon setup: imports nothing, or with VCS_MKDIRS=1
# makes a directory per repository, as a real import leaves.
cat > "$STUB_BIN/vcs" <<'EOF'
#!/usr/bin/env bash
in="$(cat)"
if [ -n "${VCS_MKDIRS:-}" ]; then
    sed -n 's/^  \([A-Za-z0-9_.-]*\):[[:space:]]*$/\1/p' <<< "$in" \
        | while IFS= read -r n; do mkdir -p "${@: -1}/$n"; done
fi
exit 0
EOF
chmod +x "$STUB_BIN/vcs"

HOMEDIR="$SANDBOX/home"
mkdir -p "$HOMEDIR"
# The build and test commands of the fixture projects append here.
REG_LOG="$SANDBOX/reg.log"
: > "$REG_LOG"

# A sandbox workspace: a git repository (its own main checkout) holding
# copies of the real scripts, project types and user-tier files.
make_ws() {
    local ws
    ws="$(mktemp -d -p "$SANDBOX")/ws"
    mkdir -p "$ws/.agent"
    cp -r "$REAL_ROOT/.agent/scripts" "$ws/.agent/scripts"
    rm -rf "$ws/.agent/scripts/tests"
    cp -r "$REAL_ROOT/.agent/project_types" "$ws/.agent/project_types"
    cp "$REAL_ROOT/.agent/user_tier_scripts.txt" "$ws/.agent/"
    cp -r "$REAL_ROOT/.claude" "$ws/.claude"
    cp -r "$REAL_ROOT/.claude-plugin" "$ws/.claude-plugin"
    rm -f "$ws/.claude/settings.local.json"
    printf '.agent/projects.local\n.agent/projects.d/\n.agent/project_config.sh\n.agent/scratchpad/\n.claude/settings.local.json\n' > "$ws/.gitignore"
    gitq -C "$ws" init --quiet
    gitq -C "$ws" add -A
    gitq -C "$ws" commit --quiet -m sandbox
    echo "$ws"
}

# A single_project fixture: a git repository with a Makefile whose build
# and test targets append to $REG_LOG. make_proj <name> [test-target? 1|0]
# [fail-build? 0|1] [fail-test? 0|1] → its path.
make_proj() {
    local name="$1" with_test="${2:-1}" fail_build="${3:-0}" fail_test="${4:-0}" dir
    dir="$(mktemp -d -p "$SANDBOX")/$name"
    mkdir -p "$dir"
    {
        printf 'all:\n\t@echo BUILD_RAN:%s >> "$(REG_LOG)"\n' "$name"
        [ "$fail_build" -eq 1 ] && printf '\t@exit 3\n'
        if [ "$with_test" -eq 1 ]; then
            printf 'test:\n\t@echo TEST_RAN:%s >> "$(REG_LOG)"\n' "$name"
            [ "$fail_test" -eq 1 ] && printf '\t@exit 4\n'
        fi
    } > "$dir/Makefile"
    gitq -C "$dir" init --quiet
    gitq -C "$dir" add -A
    gitq -C "$dir" commit --quiet -m init
    gitq -C "$dir" remote add origin "git@example.invalid:someone/$name.git"
    echo "$dir"
}

# The hand-registered fixture, shaped like the project the plan names
# (2026-09-23): a CMake layout with a build script, no remote, and only a
# one-line registry entry (no settings file, no legacy .sh).
make_cmake_proj() {
    local name="$1" dir
    dir="$(mktemp -d -p "$SANDBOX")/$name"
    mkdir -p "$dir/scripts" "$dir/src"
    printf 'cmake_minimum_required(VERSION 3.16)\nproject(%s)\n' "$name" > "$dir/CMakeLists.txt"
    printf '#!/usr/bin/env bash\necho BUILD_SCRIPT_RAN:%s >> "$REG_LOG"\n' "$name" > "$dir/scripts/build.sh"
    chmod +x "$dir/scripts/build.sh"
    gitq -C "$dir" init --quiet
    gitq -C "$dir" add -A
    gitq -C "$dir" commit --quiet -m init
    echo "$dir"
}

# Run register_project.sh (or another sandbox script) with the sandbox HOME
# and the claude stub, from a neutral directory.
reg() { # <ws> <args...>
    local ws="$1"
    shift
    (
        unset CLAUDE_CONFIG_DIR
        cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
            AGENT_WORKSPACE_CLAUDE_BIN="$STUB" "$ws/.agent/scripts/register_project.sh" "$@" 2>&1
    )
}
verify() { # <ws> <args...>
    local ws="$1"
    shift
    (
        unset CLAUDE_CONFIG_DIR
        cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
            AGENT_WORKSPACE_CLAUDE_BIN="$STUB" "$ws/.agent/scripts/registration_verify.sh" "$@" 2>&1
    )
}
detect() { # <ws> <dir>: --detect's proposals (stdout only)
    (cd "$SANDBOX" && "$1/.agent/scripts/register_project.sh" --detect "$2" 2>/dev/null)
}
install_ut() { # <ws>: install the user tier from this sandbox workspace
    (
        unset CLAUDE_CONFIG_DIR
        cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" \
            AGENT_WORKSPACE_CLAUDE_BIN="$STUB" "$1/.agent/scripts/user_tier_install.sh" "${@:2}" 2>&1
    )
}
uninstall_ut() { install_ut "$1" --uninstall >/dev/null; rm -rf "${HOMEDIR:?}/.claude"; }

line_of() { grep -E "^$2[[:space:]]" "$1/.agent/projects.local" 2>/dev/null; }
pfile() { echo "$1/.agent/projects.d/$2"; }
status_of() { sed -n 's/^STATUS=//p' <<< "$1" | tail -1; }
SLJ=.claude/settings.local.json

# ---------------------------------------------------------------- detect ---
echo "TEST: --detect proposes only a single correct command"
WS="$(make_ws)"
D="$SANDBOX/detect"
mkdir -p "$D/mk" "$D/cargo" "$D/go" "$D/npm" "$D/py" "$D/cmake" "$D/both" "$D/npmdefault"
printf 'all:\n\techo\ntest:\n\techo\n' > "$D/mk/Makefile"
touch "$D/cargo/Cargo.toml" "$D/go/go.mod" "$D/py/pytest.ini" "$D/both/Cargo.toml"
printf 'all:\n\techo\n' > "$D/both/Makefile"
printf '{"scripts": {"build": "tsc", "test": "jest"}}\n' > "$D/npm/package.json"
touch "$D/npm/pnpm-lock.yaml"
printf '{"scripts": {"test": "echo \\"Error: no test specified\\" && exit 1"}}\n' > "$D/npmdefault/package.json"
touch "$D/cmake/CMakeLists.txt"
out="$(detect "$WS" "$D/mk")"
check "Makefile: build=make, test=make test" [ "$out" = $'build=make\ntest=make test' ]
out="$(detect "$WS" "$D/cargo")"
check "Cargo.toml: cargo build, cargo test" [ "$out" = $'build=cargo build\ntest=cargo test' ]
out="$(detect "$WS" "$D/go")"
check "go.mod: go build ./..., go test ./..." [ "$out" = $'build=go build ./...\ntest=go test ./...' ]
out="$(detect "$WS" "$D/npm")"
check "package.json scripts with a pnpm lock: pnpm run build, pnpm test" [ "$out" = $'build=pnpm run build\ntest=pnpm test' ]
out="$(detect "$WS" "$D/npmdefault")"
check "npm init's placeholder test script is not proposed" [ -z "$out" ]
out="$(detect "$WS" "$D/py")"
check "a pytest config: test=pytest only" [ "$out" = "test=pytest" ]
out="$(reg "$WS" --detect "$D/cmake")"
check "CMake alone: nothing proposed, and the note says why" bash -c '! grep -q "^build=" <<< "$1" && [[ "$1" == *"configure then build, which is not one command"* ]]' _ "$out"
out="$(reg "$WS" --detect "$D/both")"
check "two build systems that disagree: no build proposed, the conflict named" \
    bash -c '! grep -q "^build=" <<< "$1" && [[ "$1" == *"several build systems propose different build commands"* && "$1" == *"test=cargo test"* ]]' _ "$out"
out="$(reg "$WS" --detect "$D/nowhere")"; rc=$?
check "--detect on a missing directory exits 1" [ "$rc" -eq 1 ]

echo "TEST: --detect reads package.json the same with jq and with the python3 fallback"
# A PATH without jq: every other command on PATH, linked into one directory.
NOJQ="$SANDBOX/nojq-bin"
mkdir -p "$NOJQ"
IFS=: read -r -a _pdirs <<< "$PATH"
for _pd in "${_pdirs[@]}"; do
    [ -d "$_pd" ] || continue
    for _x in "$_pd"/*; do
        _b="${_x##*/}"
        [ "$_b" = jq ] && continue
        [ -x "$_x" ] && [ ! -e "$NOJQ/$_b" ] && ln -s "$_x" "$NOJQ/$_b"
    done
done
mkdir -p "$D/npmnull" "$D/npmnoscripts"
printf '{"scripts": {"build": null, "test": "jest"}}\n' > "$D/npmnull/package.json"
printf '{"name": "x", "scripts": null}\n' > "$D/npmnoscripts/package.json"
if command -v python3 >/dev/null 2>&1 && ! PATH="$NOJQ" command -v jq >/dev/null 2>&1; then
    for pj in npm npmnull npmnoscripts; do
        with_jq="$(detect "$WS" "$D/$pj")"
        no_jq="$(cd "$SANDBOX" && PATH="$NOJQ" "$WS/.agent/scripts/register_project.sh" --detect "$D/$pj" 2>/dev/null)"
        check "$pj: the python3 fallback proposes what jq does ('${with_jq//$'\n'/, }')" [ "$no_jq" = "$with_jq" ]
    done
    no_jq="$(cd "$SANDBOX" && PATH="$NOJQ" "$WS/.agent/scripts/register_project.sh" --detect "$D/npmnull" 2>/dev/null)"
    check "without jq, a null build script proposes no build, never 'None'" [ "$no_jq" = "test=npm test" ]
else
    echo "  SKIP: python3 is not available, or jq cannot be hidden from PATH"
fi

# ------------------------------------------------- register, one call ---
echo "TEST: one call registers a single_project: registry line and settings file, no hand edits"
WS="$(make_ws)"
P="$(make_proj alpha)"
: > "$REG_LOG"; : > "$STUB_LOG"
out="$(reg "$WS" "$P")"; rc=$?
check "exit 0" [ "$rc" -eq 0 ]
check "STATUS=registered" [ "$(status_of "$out")" = registered ]
check "NAME and ROOT lines" bash -c '[[ "$1" == *$'"'"'\nNAME=alpha\nROOT='"'"'"$2"* ]]' _ "$out" "$P"
check "the registry line holds the absolute path and the type" \
    bash -c '[[ "$(line_of() { grep -E "^alpha[[:space:]]" "$1/.agent/projects.local"; }; line_of "$2")" == "alpha  single_project  $3" ]]' _ "$WS" "$WS" "$P"
check "the settings file holds the detected commands" \
    [ "$(cat "$(pfile "$WS" alpha)")" = $'build=make\ntest=make test' ]
check "build and test ran, in that order" [ "$(cat "$REG_LOG")" = $'BUILD_RAN:alpha\nTEST_RAN:alpha' ]
check "no user tier: a warning and the install step in NEXT, no CLI call" \
    bash -c '[[ "$1" == *"the user tier is not installed"* && "$1" == *"NEXT=install the user tier"* ]] && [ ! -s "$2" ]' _ "$out" "$STUB_LOG"
check "nothing written into the project" [ -z "$(git -C "$P" status --porcelain)" ]

echo "TEST: a second identical run changes no byte and says so"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
cp "$(pfile "$WS" alpha)" "$SANDBOX/pf.before"
out="$(reg "$WS" "$P")"; rc=$?
check "exit 0, STATUS=registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
check "registry unchanged" cmp -s "$WS/.agent/projects.local" "$SANDBOX/reg.before"
check "settings file unchanged" cmp -s "$(pfile "$WS" alpha)" "$SANDBOX/pf.before"
check "says nothing changed" has "$out" "nothing changed"
out="$(reg "$WS" alpha)"; rc=$?
check "the same by name: exit 0, nothing changed" bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"nothing changed"* ]]' _ "$rc" "$out"
check "registry still unchanged" cmp -s "$WS/.agent/projects.local" "$SANDBOX/reg.before"

echo "TEST: registration_verify.sh passes a registered project and is read-only"
: > "$REG_LOG"
out="$(verify "$WS" alpha)"; rc=$?
check "exit 0, VERIFY=pass" bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"VERIFY=pass"* ]]' _ "$rc" "$out"
check "names where each command comes from" has "$out" "OK: test: make test (settings file)"
check "the project's build and test did not run" [ ! -s "$REG_LOG" ]
out="$(verify "$WS" nosuch)"; rc=$?
check "an unregistered name exits 2" [ "$rc" -eq 2 ]

echo "TEST: --skip-run registers without running build and test, and says so"
PSK="$(make_proj upsilon)"
: > "$REG_LOG"
out="$(reg "$WS" "$PSK" --skip-run)"; rc=$?
check "exit 0, STATUS=registered, build and test not run" [ "$rc" -eq 0 -a "$(status_of "$out")" = "registered, build and test not run" ]
check "neither verb ran" [ ! -s "$REG_LOG" ]
reg "$WS" --remove upsilon >/dev/null

# ------------------------------------------------------------ dry run ---
echo "TEST: --dry-run writes nothing, for register and for remove"
P2="$(make_proj beta)"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
: > "$REG_LOG"; : > "$STUB_LOG"
out="$(reg "$WS" "$P2" --dry-run)"; rc=$?
check "exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = dry-run ]
check "lists the line, the settings, the gate and the verbs" \
    bash -c '[[ "$1" == *"would add the registry line: beta  single_project"* && "$1" == *"build=make    (detected"* && "$1" == *"would run: registration_verify.sh beta"* && "$1" == *"would run: adapter --project beta test"* ]]' _ "$out"
check "registry unchanged" cmp -s "$WS/.agent/projects.local" "$SANDBOX/reg.before"
check "no settings file" [ ! -e "$(pfile "$WS" beta)" ]
check "nothing ran: no build, no CLI, no ~/.claude" bash -c '[ ! -s "$1" ] && [ ! -s "$2" ] && [ ! -e "$3/.claude" ]' _ "$REG_LOG" "$STUB_LOG" "$HOMEDIR"
out="$(reg "$WS" --remove alpha --dry-run)"; rc=$?
check "remove --dry-run: exit 0, STATUS=dry-run, shows the settings" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=dry-run"* && "$2" == *"would remove the settings file"* && "$2" == *"    test=make test"* ]]' _ "$rc" "$out"
check "remove --dry-run: registry and settings file unchanged" \
    bash -c 'cmp -s "$1" "$2" && [ -f "$3" ] && [ ! -s "$4" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$(pfile "$WS" alpha)" "$STUB_LOG"

# ------------------------------------------------- the gate refuses ---
echo "TEST: no test command is refused; test=none is accepted"
P3="$(make_proj gamma 0)"
out="$(reg "$WS" "$P3")"; rc=$?
check "exit 1, STATUS=refused" [ "$rc" -eq 1 -a "$(status_of "$out")" = refused ]
check "the gate names the missing test command" has "$out" "FAIL: no test command"
check "no registry line, no settings file" bash -c '! grep -q "^gamma " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" gamma)"
out="$(reg "$WS" "$P3" --set test=none)"; rc=$?
check "with --set test=none: registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
check "test=none stored beside the detected build" [ "$(cat "$(pfile "$WS" gamma)")" = $'test=none\nbuild=make' ]

echo "TEST: the CMake layout is refused until build= names a script"
PC="$(make_cmake_proj delta)"
out="$(reg "$WS" "$PC")"; rc=$?
check "refused, naming the missing build command and why CMake has none" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"FAIL: no build command"* && "$2" == *"configure then build"* ]]' _ "$rc" "$out"
check "nothing left" bash -c '! grep -q "^delta " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" delta)"
: > "$REG_LOG"
out="$(reg "$WS" "$PC" --set build=./scripts/build.sh --set test=none)"; rc=$?
check "with build=./scripts/build.sh and test=none: registered, the script ran" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=registered"* ]] && grep -q BUILD_SCRIPT_RAN:delta "$3"' _ "$rc" "$out" "$REG_LOG"
check "no remote: a warning, not a failure" has "$out" "has no git remote: supported"

echo "TEST: a command only in the retired shared project_config.sh does not count (issue #265 part 4)"
printf 'BUILD_CMD="make"\nTEST_CMD="make test"\n' > "$WS/.agent/project_config.sh"
PS="$(make_cmake_proj epsilon)"
out="$(reg "$WS" "$PS")"; rc=$?
check "refused: no build command of its own" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"no build command: set it with .agent/scripts/project_setting.sh set epsilon build="* ]] && [[ "$2" != *"falls through"* ]]' _ "$rc" "$out"
rm -f "$WS/.agent/project_config.sh"

echo "TEST: an invalid --set value is refused before anything is written"
P4="$(make_proj zeta)"
out="$(reg "$WS" "$P4" --set 'build=make && make install')"; rc=$?
check "refused naming the shell operator" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"point the key at a script"* ]]' _ "$rc" "$out"
check "no line, no file" bash -c '! grep -q "^zeta " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" zeta)"
out="$(reg "$WS" "$P4" --set location=outside --set tracking=untracked)"; rc=$?
check "a records combination other than the default is refused (not yet honoured)" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"not stored until the records lookup lands"* ]]' _ "$rc" "$out"
out="$(reg "$WS" "$P4" --set buld=make)"; rc=$?
check "an unknown key is a usage error" [ "$rc" -eq 2 ]

echo "TEST: a '#' in the path or a field value is refused, never registered as something shorter"
# The registry strips from '#' to the end of a line, so phi#2 would read
# back as phi: a different directory, and a valid project too.
PHASH="$(make_proj phi)"
cp -r "$PHASH" "$PHASH#2"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
ls -A "$WS/.agent/projects.d" > "$SANDBOX/pd.before"
: > "$REG_LOG"
out="$(reg "$WS" "$PHASH#2" --name phi2)"; rc=$?
check "a path with '#': exit 1, STATUS=refused, naming the '#'" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"cannot hold a path with a blank, '"'"'='"'"' or '"'"'#'"'"'"* ]]' _ "$rc" "$out"
check "a path with '#': nothing written, nothing run" \
    bash -c 'cmp -s "$1" "$2" && [ "$(ls -A "$3")" = "$(cat "$4")" ] && [ ! -s "$5" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$WS/.agent/projects.d" "$SANDBOX/pd.before" "$REG_LOG"
for fv in "--role sim#x" "--distro foxy#2" "--parent fam#x" "--role 'a b'" "--distro a=b"; do
    eval "set -- $fv"
    out="$(reg "$WS" "$PHASH" "$@")"; rc=$?
    check "$fv: exit 1, refused naming the value" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"cannot hold a value with a blank, '"'"'='"'"' or '"'"'#'"'"'"* ]]' _ "$rc" "$out"
    check "$fv: nothing written" \
        bash -c 'cmp -s "$1" "$2" && [ "$(ls -A "$3")" = "$(cat "$4")" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$WS/.agent/projects.d" "$SANDBOX/pd.before"
done
out="$(reg "$WS" "$PHASH" --worktrees "$PHASH/wt#x")"; rc=$?
check "--worktrees with '#': refused, nothing written" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"cannot hold a value with a blank"* ]] && cmp -s "$3" "$4"' _ "$rc" "$out" "$WS/.agent/projects.local" "$SANDBOX/reg.before"
set --

echo "TEST: a settings file that existed before: a failed backup refuses, and a rollback restores it by rename"
# Fault injection: wrappers that fail mktemp, cp, mv or rm on one argument
# pattern and run the real tool otherwise. FAULT_ARMED_BY=<file> injects
# only once that file exists; FAULT_MODE=signal-after runs the real tool,
# then sends TERM to its caller, once (FAULT_ONCE=<marker file>).
FAULT_BIN="$SANDBOX/faultbin"
mkdir -p "$FAULT_BIN"
for tool in mktemp cp mv rm; do
    real="$(command -v "$tool")"
    cat > "$FAULT_BIN/$tool" <<EOF
#!/usr/bin/env bash
if [ "\${FAULT_TOOL:-}" = "$tool" ] && { [ -z "\${FAULT_ARMED_BY:-}" ] || [ -e "\$FAULT_ARMED_BY" ]; }; then
    for a in "\$@"; do
        [[ "\$a" == *"\$FAULT_ON"* ]] || continue
        if [ "\${FAULT_MODE:-fail}" = signal-after ]; then
            "$real" "\$@"; rc=\$?
            if [ ! -e "\$FAULT_ONCE" ]; then : > "\$FAULT_ONCE"; kill -TERM "\$PPID"; fi
            exit \$rc
        fi
        echo "$tool: injected failure" >&2; exit 1
    done
fi
exec "$real" "\$@"
EOF
    chmod +x "$FAULT_BIN/$tool"
done
faulty() { # <tool> <pattern> <ws> <args...>: reg with one injected failure
    (
        export FAULT_TOOL="$1" FAULT_ON="$2"
        PATH="$FAULT_BIN:$PATH"
        shift 2
        reg "$@"
    )
}
leftovers() { # the backup and restore files left in projects.d, by name
    find "$WS/.agent/projects.d" -maxdepth 1 \( -name '.settings-backup.*' -o -name '.settings-restore.*' \) | sed 's|.*/||'
}
PSI="$(make_proj psi 1 1 0)"   # its build fails
printf 'build=make\ntest=make test\n' > "$(pfile "$WS" psi)"
chmod 640 "$(pfile "$WS" psi)"
cp -p "$(pfile "$WS" psi)" "$SANDBOX/psi.before"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
for t in mktemp cp; do
    : > "$REG_LOG"
    out="$(faulty "$t" .settings-backup. "$WS" "$PSI" --set test=none)"; rc=$?
    check "$t of the backup fails: exit 1, STATUS=refused, naming the backup" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"could not back up the settings file"* ]]' _ "$rc" "$out"
    check "$t of the backup fails: the settings file and the registry are unchanged, nothing ran" \
        bash -c 'cmp -s "$1" "$2" && cmp -s "$3" "$4" && [ ! -s "$5" ]' _ "$(pfile "$WS" psi)" "$SANDBOX/psi.before" "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$REG_LOG"
    check "$t of the backup fails: no backup file left" [ -z "$(leftovers)" ]
done
out="$(reg "$WS" "$PSI" --set test=none)"; rc=$?
check "the build fails after the file was changed: refused, and the restore is reported" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"restored the settings file"* ]]' _ "$rc" "$out"
check "the settings file is back byte for byte, its mode kept" \
    bash -c 'cmp -s "$1" "$2" && [ "$(stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1")" = 640 ]' _ "$(pfile "$WS" psi)" "$SANDBOX/psi.before"
check "no line, no backup or restore file left" bash -c '! grep -q "^psi " "$1" && [ -z "$2" ]' _ "$WS/.agent/projects.local" "$(leftovers)"
out="$(faulty mv .settings-restore. "$WS" "$PSI" --set test=none)"; rc=$?
BK="$(leftovers | grep '^\.settings-backup\.' | head -1)"
check "the restore fails: a warning names the kept backup" \
    bash -c '[ "$1" -eq 1 ] && [ -n "$3" ] && [[ "$2" == *"could not restore the settings file"* && "$2" == *"kept in $4/$3"* ]]' _ "$rc" "$out" "$BK" "$WS/.agent/projects.d"
check "the restore fails: the backup holds the content from before the run, no restore temp left" \
    bash -c 'cmp -s "$1" "$2" && [ -z "$(find "$3" -maxdepth 1 -name ".settings-restore.*")" ]' _ "$WS/.agent/projects.d/$BK" "$SANDBOX/psi.before" "$WS/.agent/projects.d"
rm -f "$WS/.agent/projects.d/$BK" "$(pfile "$WS" psi)"

echo "TEST: a rollback keeps a settings file changed during the build, never overwrites it"
# The build sets a key through project_setting.sh, as someone working on
# the project might while a long build runs, then fails.
for case in new existing; do
    nm="sset$case"
    PSS="$(make_proj "$nm")"
    printf 'all:\n\t@"%s" set %s install=none\n\t@exit 3\ntest:\n\t@echo\n' "$WS/.agent/scripts/project_setting.sh" "$nm" > "$PSS/Makefile"
    rm -f "$(pfile "$WS" "$nm")"
    [ "$case" = existing ] && printf 'build=make\n' > "$(pfile "$WS" "$nm")"
    out="$(reg "$WS" "$PSS" --set test=none)"; rc=$?
    check "$case file: refused, warning that the file changed and is kept" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"changed after this run wrote it"*"so it is kept as it is"* && "$2" != *"restored the settings file"* && "$2" != *"removed the settings file"* ]]' _ "$rc" "$out"
    check "$case file: the change made during the build is still there, no line" \
        bash -c 'grep -qx "install=none" "$1" && grep -qx "test=none" "$1" && ! grep -q "^$3 " "$2"' _ "$(pfile "$WS" "$nm")" "$WS/.agent/projects.local" "$nm"
    if [ "$case" = existing ]; then
        BK="$(leftovers | grep '^\.settings-backup\.' | head -1)"
        check "existing file: the backup of its content before the run is kept and named" \
            bash -c '[ -n "$1" ] && [ "$(cat "$2/$1")" = "build=make" ] && [[ "$3" == *"its content before this run is in $2/$1"* ]]' _ "$BK" "$WS/.agent/projects.d" "$out"
        rm -f "$WS/.agent/projects.d/$BK"
    fi
    rm -f "$(pfile "$WS" "$nm")"
done

echo "TEST: a settings path that is a dangling symlink or a directory is refused before anything is written"
PSD="$(make_proj sdang)"
# The target's directory exists, so a writer would create the file there.
mkdir -p "$SANDBOX/sdangdir"
ln -s "$SANDBOX/sdangdir/sdang-target" "$(pfile "$WS" sdang)"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
: > "$REG_LOG"
out="$(reg "$WS" "$PSD")"; rc=$?
check "a dangling link: exit 1, STATUS=refused, naming the link" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"is a symlink to $3, which does not exist"* ]]' _ "$rc" "$out" "$SANDBOX/sdangdir/sdang-target"
check "a dangling link: registry unchanged, no file created through the link, nothing ran" \
    bash -c 'cmp -s "$1" "$2" && [ -L "$3" ] && [ ! -e "$3" ] && [ -z "$(ls -A "$4")" ] && [ ! -s "$5" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$(pfile "$WS" sdang)" "$SANDBOX/sdangdir" "$REG_LOG"
rm -f "$(pfile "$WS" sdang)"
mkdir -p "$(pfile "$WS" sdang)"
out="$(reg "$WS" "$PSD")"; rc=$?
check "a directory: exit 1, STATUS=refused, naming it" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"is there but is not a regular file"* ]]' _ "$rc" "$out"
check "a directory: registry unchanged, the directory kept, nothing ran" \
    bash -c 'cmp -s "$1" "$2" && [ -d "$3" ] && [ ! -s "$4" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$(pfile "$WS" sdang)" "$REG_LOG"
rmdir "$(pfile "$WS" sdang)"

# ---------------------------------------------- failures roll back ---
echo "TEST: a failing validate, build or test leaves no line, no file, and runs no CLI"
install_ut "$WS" >/dev/null || fail "installing the sandbox user tier"
PV="$SANDBOX/notgit/eta"
mkdir -p "$PV"
printf 'all:\n\techo\ntest:\n\techo\n' > "$PV/Makefile"
for case in "validate:$PV" "build:$(make_proj theta 1 1 0)" "test:$(make_proj iota 1 0 1)"; do
    what="${case%%:*}"; dir="${case#*:}"; nm="$(basename "$dir")"
    : > "$STUB_LOG"
    out="$(reg "$WS" "$dir")"; rc=$?
    check "$what fails: exit 1, STATUS=refused" [ "$rc" -eq 1 -a "$(status_of "$out")" = refused ]
    check "$what fails: no registry line, no settings file" \
        bash -c '! grep -q "^$3 " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" "$nm")" "$nm"
    check "$what fails: no CLI call, nothing in the root" \
        bash -c '[ ! -s "$1" ] && [ ! -e "$2/.claude/settings.local.json" ]' _ "$STUB_LOG" "$dir"
done

echo "TEST: with the user tier installed, registration runs no installer and no CLI, writes nothing in the root, and verifies the user tier"
PL="$(make_proj lambda)"
: > "$STUB_LOG"
cp "$HOMEDIR/.claude/settings.json" "$SANDBOX/user-settings.before"
out="$(reg "$WS" "$PL")"; rc=$?
check "exit 0, STATUS=registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
check "no installer run and no claude CLI call" \
    bash -c '[[ "$1" != *"== user_tier_install.sh"* ]] && [ ! -s "$2" ]' _ "$out" "$STUB_LOG"
check "nothing written into the root: no settings.local.json, a clean tree" \
    bash -c '[ ! -e "$1/$2" ] && [ -z "$(git -C "$1" status --porcelain)" ]' _ "$PL" "$SLJ"
check "the user settings are byte for byte the same" cmp -s "$HOMEDIR/.claude/settings.json" "$SANDBOX/user-settings.before"
check "the user-tier check ran and passed" bash -c '[[ "$1" == *"registration_verify.sh lambda --user-tier"* && "$1" == *"user tier installed and current"* && "$1" == *"a session started at $2 has root '"'"'lambda'"'"'"* ]]' _ "$out" "$PL"
check "NEXT names the onboarding step" has "$out" "NEXT=start a Claude Code session at $PL and run /agent-workspace:onboard-project"
rm -f "$SANDBOX/user-settings.before"

echo "TEST: a user tier that is out of date fails the user-tier check and rolls the registration back"
jq 'del(.enabledPlugins["agent-workspace@agent-workspace"])' "$HOMEDIR/.claude/settings.json" > "$SANDBOX/s.json" \
    && mv "$SANDBOX/s.json" "$HOMEDIR/.claude/settings.json"
PNU="$(make_proj nu2)"
: > "$STUB_LOG"
out="$(reg "$WS" "$PNU")"; rc=$?
check "exit 1, STATUS=refused, the check's drift shown, the repair named" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"not enabled at user scope"* && "$2" == *"repaired by .agent/scripts/user_tier_install.sh"* ]]' _ "$rc" "$out"
check "no registry line, no settings file, no CLI call" \
    bash -c '! grep -q "^nu2 " "$1" && [ ! -e "$2" ] && [ ! -s "$3" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" nu2)" "$STUB_LOG"
echo "TEST: --install-user-tier runs the installer first, which repairs it"
out="$(reg "$WS" "$PNU" --install-user-tier)"; rc=$?
check "exit 0, STATUS=registered, the installer ran before the check" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=registered"* && "$2" == *"== user_tier_install.sh"*"== registration_verify.sh nu2 --user-tier"* ]]' _ "$rc" "$out"
check "its CLI calls are at user scope only, none in the root" \
    bash -c 'grep -q -- "--scope user$" "$1" && ! grep -q -- "--scope local" "$1" && [ ! -e "$2/$3" ]' _ "$STUB_LOG" "$PNU" "$SLJ"
reg "$WS" --remove nu2 >/dev/null

echo "TEST: a user tier installed for another checkout is not touched"
cp "$HOMEDIR/.claude/agent-workspace-root" "$SANDBOX/root-file.saved"
printf '%s' "$SANDBOX/another-checkout" > "$HOMEDIR/.claude/agent-workspace-root"
PO="$(make_proj omega)"
: > "$STUB_LOG"
out="$(reg "$WS" "$PO")"; rc=$?
check "registered, with a warning naming the other checkout, and no CLI call" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=registered"* && "$2" == *"installed for another checkout ($4)"* ]] && [ ! -s "$3" ]' _ "$rc" "$out" "$STUB_LOG" "$SANDBOX/another-checkout"
cp "$SANDBOX/root-file.saved" "$HOMEDIR/.claude/agent-workspace-root"
reg "$WS" --remove omega >/dev/null

echo "TEST: an empty agent-workspace-root names no checkout: read as not installed, never as the current directory"
# Run from the workspace itself, where an empty path would resolve to "here".
: > "$HOMEDIR/.claude/agent-workspace-root"
PE="$(make_proj ephi)"
: > "$STUB_LOG"
out="$(
    unset CLAUDE_CONFIG_DIR
    cd "$WS" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
        AGENT_WORKSPACE_CLAUDE_BIN="$STUB" "$WS/.agent/scripts/register_project.sh" "$PE" 2>&1
)"; rc=$?
check "registered, warning that the file is empty and the user tier not installed" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=registered"* && "$2" == *"agent-workspace-root is empty or unreadable"* && "$2" == *"the user tier is not installed"* ]]' _ "$rc" "$out"
check "the installer did not run: no CLI call, no enable at the root" \
    bash -c '[ ! -s "$1" ] && [ ! -e "$2/.claude/settings.local.json" ]' _ "$STUB_LOG" "$PE"
cp "$SANDBOX/root-file.saved" "$HOMEDIR/.claude/agent-workspace-root"
reg "$WS" --remove ephi >/dev/null

# ------------------------------------------------------------ adoption ---
echo "TEST: adopting a hand-registered project (a one-line entry, no settings file)"
PH="$(make_cmake_proj mu)"
printf 'mu single_project %s\n' "$PH" >> "$WS/.agent/projects.local"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
out="$(reg "$WS" mu)"; rc=$?
check "no build command: NOT READY, exit 1" [ "$rc" -eq 1 -a "$(status_of "$out")" = "NOT READY" ]
check "kept, never rolled back: the registry is byte for byte the same" cmp -s "$WS/.agent/projects.local" "$SANDBOX/reg.before"
check "says so: nothing rolled back, line and settings file unchanged" \
    has "$out" "'mu' was already registered, so nothing is rolled back: it stays registered; its registry line is unchanged; its settings file is unchanged"
out="$(reg "$WS" "$PH" --set build=./scripts/build.sh --set test=none)"; rc=$?
check "by path with the commands: registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
check "its line is kept as it was" cmp -s "$WS/.agent/projects.local" "$SANDBOX/reg.before"
check "it gets a settings file" [ "$(cat "$(pfile "$WS" mu)")" = $'build=./scripts/build.sh\ntest=none' ]

echo "TEST: adoption does not read a legacy .sh: its settings come from detection, nothing is copied (issue #265 part 4)"
PN="$(make_proj nu)"
printf 'nu single_project %s\n' "$PN" >> "$WS/.agent/projects.local"
cat > "$WS/.agent/projects.d/nu.sh" <<'EOF'
export PATH="/opt/sdk/bin:$PATH"
export SDK_ROOT=/opt/sdk
BUILD_CMD="./legacy_build.sh"
TEST_CMD="ls Makefil?"
EOF
out="$(reg "$WS" nu)"; rc=$?
check "registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
check "the settings file holds the detected commands, not the legacy ones" [ "$(cat "$(pfile "$WS" nu)")" = $'build=make\ntest=make test' ]
check "nothing is said to be copied from the legacy file" bash -c '[[ "$1" != *"copied from"* && "$1" != *"is not copied"* ]]' _ "$out"
check "the adapter's NOTE names what is left in the legacy file (its exports), not a copy" \
    has "$out" ".agent/projects.d/nu.sh sets or exports PATH, SDK_ROOT, which no command gets any more"
check "the legacy file is left alone" [ -f "$WS/.agent/projects.d/nu.sh" ]

echo "TEST: adoption refuses to rewrite a registered line"
out="$(reg "$WS" nu ros2_colcon)"; rc=$?
check "a different type is refused" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"no silent rewrite"* ]]' _ "$rc" "$out"
out="$(reg "$WS" "$(make_proj other)" --name nu)"; rc=$?
check "a different path for a registered name is refused" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"already registered, at"* ]]' _ "$rc" "$out"
out="$(reg "$WS" "$PN" --name xi)"; rc=$?
check "a registered path under another name is refused" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"already registered as '"'"'nu'"'"'"* ]]' _ "$rc" "$out"
out="$(reg "$WS" nu --role sim)"; rc=$?
check "a field the line lacks (role) is refused" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"no silent rewrite"* ]]' _ "$rc" "$out"

# -------------------------------------------------- parent roots ---
echo "TEST: a parent root, an instance, then the parent's default_instance"
PP="$SANDBOX/fam"
mkdir -p "$PP"
out="$(reg "$WS" "$PP" project)"; rc=$?
check "the parent registers" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
out="$(reg "$WS" "$PP" project --set build=make)"; rc=$?
check "a parent takes no settings" [ "$rc" -eq 2 ]
PI="$(make_proj fam-one)"
out="$(reg "$WS" "$PI" --parent fam)"; rc=$?
check "an instance with --parent registers" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
out="$(reg "$WS" fam --default-instance fam-one)"; rc=$?
check "adding a missing default_instance to the parent is allowed" \
    bash -c '[ "$1" -eq 0 ] && grep -qE "^fam .*default_instance=fam-one" "$2"' _ "$rc" "$WS/.agent/projects.local"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
: > "$STUB_LOG"
out="$(reg "$WS" --remove fam-one)"; rc=$?
check "removing the parent's default_instance is refused before anything changes" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"would not parse"* ]] && cmp -s "$3" "$4" && [ ! -s "$5" ]' _ "$rc" "$out" "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$STUB_LOG"
out="$(reg "$WS" --remove fam)"; rc=$?
check "removing a parent with instances is refused, listing them" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"parent root with instances"* && "$2" == *"fam-one"* ]]' _ "$rc" "$out"

# ------------------------------------------------- ros2_colcon setup ---
echo "TEST: ros2_colcon: setup's directory is kept, and named, when a later check fails"
if command -v curl >/dev/null 2>&1; then
    MR="$SANDBOX/remote/manifest_repo"
    mkdir -p "$MR/config/repos"
    printf 'l1\n' > "$MR/config/layers.txt"
    printf 'distro: fakefox\n' > "$MR/config/bootstrap.yaml"
    printf 'repositories:\n  pkg_a:\n    type: git\n    url: file:///nonexistent/pkg_a.git\n    version: fakefox\n' > "$MR/config/repos/l1.repos"
    gitq -C "$MR" init --quiet -b fakefox
    gitq -C "$MR" add -A
    gitq -C "$MR" commit --quiet -m init
    printf 'git_url: file://%s\nbranch: fakefox\n' "$MR" > "$SANDBOX/remote/bootstrap.yaml"
    RC_DIR="$SANDBOX/colcon/omicron"
    out="$(reg "$WS" "$RC_DIR" --set "bootstrap_url=file://$SANDBOX/remote/bootstrap.yaml")"; rc=$?
    check "the type is detected from the bootstrap_url, and setup ran" \
        bash -c '[[ "$1" == *"omicron  ros2_colcon"* && "$1" == *"== adapter --project omicron setup"* ]]' _ "$out"
    check "validate fails: exit 1, STATUS=refused" [ "$rc" -eq 1 -a "$(status_of "$out")" = refused ]
    check "no registry line, no settings file" \
        bash -c '! grep -q "^omicron " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" omicron)"
    check "the directory setup created is kept and named on KEPT=" \
        bash -c '[ -d "$1/configs" ] && [[ "$2" == *$'"'"'\nKEPT='"'"'"$1"$'"'"'\n'"'"'* ]]' _ "$RC_DIR" "$out"
    mkdir -p "$SANDBOX/colcon/pi"
    out="$(reg "$WS" "$SANDBOX/colcon/pi" ros2_colcon --set "bootstrap_url=file://$SANDBOX/remote/bootstrap.yaml")"; rc=$?
    check "a directory that existed is never set up, and never kept or removed" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" != *"adapter --project pi setup"* && "$2" != *KEPT=* ]] && [ -d "$3" ]' _ "$rc" "$out" "$SANDBOX/colcon/pi"
else
    echo "  SKIP: curl is not available (the bootstrap fetch needs it)"
fi

# ----------------------------------------------------------- source ---
echo "TEST: --set source=... does not choose the type: without the type ros2_colcon it is refused, naming the manifest tool"
SRC_DIR="$SANDBOX/colcon/upsilon"
out="$(reg "$WS" "$SRC_DIR" --set "source=$SANDBOX/no/manifest.yaml")"; rc=$?
check "detected as single_project, refused: exit not 0" [ "$rc" -ne 0 ]
check "the refusal says why and names the manifest tool's init" \
    bash -c '[[ "$1" == *"nothing resolves a source for it"* && "$1" == *"gets its manifest from the manifest tool'"'"'s init"* ]]' _ "$out"
check "no registry line, no settings file" \
    bash -c '! grep -q "^upsilon " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" upsilon)"

echo "TEST: --set source, source_ref or source_path with the type ros2_colcon is refused before anything is written, naming the manifest tool's init (issue 569)"
SRC_DIR="$SANDBOX/colcon/phi"
out="$(reg "$WS" "$SRC_DIR" ros2_colcon --set "source=$SANDBOX/no/manifest.yaml")"; rc=$?
check "refused: exit 1, STATUS=refused" [ "$rc" -eq 1 -a "$(status_of "$out")" = refused ]
check "the refusal names the key, the type, the way on and the design's section" \
    bash -c '[[ "$1" == *"--set source is refused for a project of type ros2_colcon: the manifest route it selected is removed"* && "$1" == *"register a new, empty directory from the manifest in one step, with no source, source_ref or source_path setting (register_project.sh <dir> --manifest <file> --distro <distro> [--role <role>], which runs the manifest tool'"'"'s init in it"* && "$1" == *"\"A root that sets source\""* ]]' _ "$out"
check "NEXT= names the directory and registering it without the key" \
    bash -c '[[ "$1" == *$'"'"'\nNEXT=register '"'"'"$2"'"'"' without --set source, after the steps above'"'"'* ]]' _ "$out" "$SRC_DIR"
check "setup never ran" bash -c '[[ "$1" != *"adapter --project phi setup"* ]]' _ "$out"
check "no registry line, no settings file" \
    bash -c '! grep -q "^phi " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" phi)"
check "no directory made, and none named on KEPT=" \
    bash -c '[ ! -e "$1" ] && [[ "$2" != *KEPT=* ]]' _ "$SRC_DIR" "$out"
for _k in source_ref=v1 source_path=m.yaml; do
    out="$(reg "$WS" "$SRC_DIR" ros2_colcon --set "$_k")"; rc=$?
    check "--set ${_k%%=*} alone: refused through the type's list, nothing written" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--set ${4%%=*} is refused for a project of type ros2_colcon"* ]] && ! grep -q "^phi " "$3" && [ ! -e "$5" ] && [ ! -e "$6" ]' \
        _ "$rc" "$out" "$WS/.agent/projects.local" "$_k" "$(pfile "$WS" phi)" "$SRC_DIR"
done
mkdir -p "$SANDBOX/colcon/chi"
out="$(reg "$WS" "$SANDBOX/colcon/chi" ros2_colcon --set "source=$SANDBOX/no/manifest.yaml" --dry-run)"; rc=$?
check "a dry run is refused the same way, and the directory that existed is left" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--set source is refused for a project of type ros2_colcon"* ]] && [ -d "$3" ] && ! grep -q "^chi " "$4"' \
    _ "$rc" "$out" "$SANDBOX/colcon/chi" "$WS/.agent/projects.local"
rmdir "$SANDBOX/colcon/chi"

# ------------------------------------------- registration from a manifest ---
# issue 503 part 2: --manifest hands the manifest's options to the type's
# `adapter setup`, which runs the manifest tool's init in the root. A
# workspace of its own, whose .venv/bin/repos-manifest is a stub tool:
# it records where it ran and its arguments (MLOG), then, by STUB_INIT,
# refuses with nothing made (early), makes .repos-manifest/ and fails
# (made-fail), makes .repos-manifest/resolved/ with nothing resolved and
# exits 0 (made: the gate's validate then refuses it), or sends TERM to
# every adapter process above it before making anything (kill: the adapter
# ends before its own cleanup, as on a signal).
WSM="$(make_ws)"
MLOG="$SANDBOX/mtool.log"
mkdir -p "$WSM/.venv/bin"
cat > "$WSM/.venv/bin/repos-manifest" <<EOF
#!/usr/bin/env bash
# --version prints the adapter's floor (its version check); not logged.
[ "\${1:-}" = --version ] && { echo 0.1.0; exit 0; }
echo "INIT_IN:\$(pwd -P) ARGS:\$*" >> "$MLOG"
case "\${STUB_INIT:-made}" in
    early) echo "stub tool: refused, nothing set up" >&2; exit 1 ;;
    made-fail) mkdir .repos-manifest; echo "stub tool: a clone failed" >&2; exit 1 ;;
    made) mkdir -p .repos-manifest/resolved; exit 0 ;;
    kill)
        pids=""
        p="\$PPID"
        while [ -n "\$p" ] && [ "\$p" -gt 1 ]; do
            case "\$(ps -o args= -p "\$p" 2>/dev/null)" in *"/.agent/scripts/adapter "*) pids="\$pids \$p" ;; esac
            p="\$(ps -o ppid= -p "\$p" 2>/dev/null | tr -d ' ')"
        done
        # shellcheck disable=SC2086
        kill -TERM \$pids
        exit 1 ;;
esac
EOF
chmod +x "$WSM/.venv/bin/repos-manifest"
MD="$SANDBOX/manifests"
mkdir -p "$MD"
printf 'format: 1\ndistros: [fakefox]\nrepositories: {}\n' > "$MD/m.yaml"
mreg() { : > "$MLOG"; reg "$WSM" "$@"; }
# The next step that registers a root the tool has set up: the command as
# given, with the manifest's options dropped (not a bare path, which would
# drop --name, --set and the rest).
MRERUN="re-run the same register_project.sh command without --manifest, --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from"

echo "TEST: --manifest: usage errors write nothing"
MR1="$SANDBOX/mroots/one"
for args in "--with g" "--fetch-from p" "--distro-dirs" "--manifest $MD/m.yaml" "--manifest $MD/m.yaml --distro fakefox --no-setup" \
            "--manifest $MD/m.yaml --manifest $MD/m.yaml --distro fakefox" "--manifest $MD/m.yaml --distro fakefox --fetch-from a --fetch-from b" \
            "--manifest $MD/m.yaml --distro fakefox --distro-dirs --distro-dirs"; do
    # shellcheck disable=SC2086  # each case is a word list
    out="$(mreg "$MR1" $args)"; rc=$?
    check "'$args': exit 2, nothing written, no tool run" \
        bash -c '[ "$1" -eq 2 ] && [ ! -s "$2" ] && [ ! -e "$3" ] && ! grep -q "^one " "$4" 2>/dev/null' _ "$rc" "$MLOG" "$MR1" "$WSM/.agent/projects.local"
done
out="$(mreg "$MR1" --manifest "$MD/m.yaml")"
check "--manifest without --distro names the reason" has "$out" "--manifest needs --distro"
out="$(mreg "$MR1" --distro-dirs)"
check "--distro-dirs without --manifest names the reason" has "$out" "--with, --fetch-from and --distro-dirs go to the manifest tool's init, with --manifest"
out="$(mreg "$MR1" --manifest "$MD/m.yaml" --distro a --distro fakefox)"
check "--manifest with two --distro names --distro-dirs and setup --distro" \
    has "$out" "--distro given twice: registration sets the root up for one distro; for several distros, register with --distro-dirs and add the rest with adapter setup --distro <distro> once it is registered"

echo "TEST: --with, --fetch-from, --distro and --role values that start with '-' are usage errors, nothing written, no tool run"
MR8="$SANDBOX/mroots/dash"
for _case in "with|--distro fakefox --with -x" "fetch-from|--distro fakefox --fetch-from -x" "distro|--distro -x" "role|--distro fakefox --role -x"; do
    _opt="${_case%%|*}"; args="${_case#*|}"
    # shellcheck disable=SC2086  # each case is a word list
    out="$(mreg "$MR8" --manifest "$MD/m.yaml" $args)"; rc=$?
    check "'$args': exit 2, names the value that starts with '-', nothing written, no tool run" \
        bash -c '[ "$1" -eq 2 ] && [[ "$2" == *"--$6 needs a value that does not start with '"'"'-'"'"'; got '"'"'-x'"'"'"* ]] && [ ! -s "$3" ] && [ ! -e "$4" ] && ! grep -q "^dash " "$5" 2>/dev/null' \
        _ "$rc" "$out" "$MLOG" "$MR8" "$WSM/.agent/projects.local" "$_opt"
done

echo "TEST: with --manifest, a repeated --distro or --role is a usage error (registration sets the root up for one distro); without --manifest the last still counts"
MR9="$SANDBOX/mroots/twice"
for _case in "distro|--distro a --distro fakefox" "role|--distro fakefox --role x --role y"; do
    _opt="${_case%%|*}"; args="${_case#*|}"
    for dry in "" --dry-run; do
        # shellcheck disable=SC2086  # each case is a word list
        out="$(mreg "$MR9" --manifest "$MD/m.yaml" $args $dry)"; rc=$?
        check "'$args' ${dry:-(real run)}: exit 2, '--$_opt given twice', nothing written, no tool run" \
            bash -c '[ "$1" -eq 2 ] && [[ "$2" == *"--$6 given twice: registration sets the root up for one distro"* ]] && [ ! -s "$3" ] && [ ! -e "$4" ] && ! grep -q "^twice " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$MLOG" "$MR9" "$WSM/.agent/projects.local" "$_opt"
    done
done
MP9="$(make_proj twicep)"
out="$(reg "$WSM" "$MP9" --distro a --distro b --skip-run --dry-run)"; rc=$?
check "without --manifest, two --distro: the last is taken, as before" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"distro=b"* && "$2" != *"distro=a"* ]]' _ "$rc" "$out"

echo "TEST: --manifest --dry-run prints the init command line and writes nothing"
out="$(cd "$MD" && : > "$MLOG" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" "$WSM/.agent/scripts/register_project.sh" "$MR1" --manifest m.yaml \
    --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --dry-run 2>&1)"; rc=$?
check "exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = dry-run ]
check "the type is the one whose registration.conf takes a manifest, and the line has no role= or distro=" \
    bash -c '[[ "$1" == *"would add the registry line: one  ros2_colcon  $2"$'"'"'\n'"'"'* ]] && [[ "$1" != *"role=dev"* && "$1" != *"distro=fakefox"* ]]' _ "$out" "$MR1"
check "the adapter's setup with the manifest made absolute" \
    has "$out" "would run: adapter --project one setup --manifest $MD/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ (from the manifest; $MR1 does not exist)"
check "the init it runs, in the root, with no --distro-dirs (a flat root), and --yes" \
    has "$out" "    which runs: cd $MR1 && $WSM/.venv/bin/repos-manifest init $MD/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --yes"
check "nothing written, no directory, no tool run" bash -c 'nothing_written() { ! grep -q "^one " "$1" 2>/dev/null && [ ! -e "$2" ] && [ ! -e "$3" ]; }; nothing_written "$1" "$2" "$3" && [ ! -s "$4" ]' \
    _ "$WSM/.agent/projects.local" "$(pfile "$WSM" one)" "$MR1" "$MLOG"

echo "TEST: --manifest --distro-dirs: passed to the adapter's setup and so to init (issue 625)"
out="$(mreg "$MR1" --manifest "$MD/m.yaml" --distro fakefox --distro-dirs --role dev --dry-run)"; rc=$?
check "--distro-dirs: exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = dry-run ]
check "--distro-dirs: the adapter's setup is given it" \
    has "$out" "would run: adapter --project one setup --manifest $MD/m.yaml --distro fakefox --distro-dirs --role dev (from the manifest; $MR1 does not exist)"
check "--distro-dirs: the init it runs has it, before --distro" \
    has "$out" "    which runs: cd $MR1 && $WSM/.venv/bin/repos-manifest init $MD/m.yaml --distro-dirs --distro fakefox --role dev --yes"

echo "TEST: --manifest: a relative name that starts with '-' (./-m.yaml, -m.yaml), and one read with CDPATH exported, give the file's own absolute path"
cp "$MD/m.yaml" "$MD/-m.yaml"
mkdir -p "$MD/sub" "$SANDBOX/cdpath/sub"
cp "$MD/m.yaml" "$MD/sub/m.yaml"
for _case in "./-m.yaml|" "-m.yaml|" "sub/m.yaml|$SANDBOX/cdpath"; do
    _rel="${_case%%|*}"; _cdp="${_case#*|}"
    out="$(cd "$MD" && : > "$MLOG" && CDPATH="$_cdp" HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" "$WSM/.agent/scripts/register_project.sh" "$MR1" \
        --manifest "$_rel" --distro fakefox --dry-run 2>&1)"; rc=$?
    check "'$_rel'${_cdp:+ with CDPATH=$_cdp exported}: exit 0, the manifest named by its own absolute path, nothing run" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"would run: adapter --project one setup --manifest $3 --distro fakefox ("* && "$2" == *"init $3 --distro fakefox"* ]] && [ ! -s "$4" ] && [ ! -e "$5" ]' \
        _ "$rc" "$out" "$MD/${_rel#./}" "$MLOG" "$MR1"
done
rm -rf "$MD/-m.yaml" "$MD/sub" "$SANDBOX/cdpath"

echo "TEST: --manifest: a --fetch-from prefix's user name and password are masked where they are printed, and the tool is given the prefix as it was"
MSECRET="https://user:secret@example.invalid/field/"
out="$(mreg "$MR1" --manifest "$MD/m.yaml" --distro fakefox --fetch-from "$MSECRET" --dry-run)"; rc=$?
check "dry run: exit 0, the prefix masked in the setup line and in the init line, the password nowhere in the output" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"setup --manifest $3 --distro fakefox --fetch-from https://***@example.invalid/field/ ("* && "$2" == *"--fetch-from https://***@example.invalid/field/ --yes"* && "$2" != *secret* ]]' \
    _ "$rc" "$out" "$MD/m.yaml"
MRF="$SANDBOX/mroots/fetch"
out="$(export STUB_INIT=early; mreg "$MRF" --manifest "$MD/m.yaml" --distro fakefox --fetch-from "$MSECRET")"; rc=$?
check "real run: the setup banner and the adapter's Running: line show the prefix masked, the password nowhere in the output" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"== adapter --project fetch setup --manifest $3 --distro fakefox --fetch-from https://***@example.invalid/field/ ("* && "$2" == *"Running: "*"--fetch-from https://***@example.invalid/field/ --yes"* && "$2" != *secret* ]]' \
    _ "$rc" "$out" "$MD/m.yaml"
check "real run: the tool was given the prefix unmasked" has "$(cat "$MLOG")" "--fetch-from $MSECRET --yes"

echo "TEST: --manifest: a manifest URL's user name and password are masked in its refusal, a dry run too"
for dry in "" --dry-run; do
    for loc in "https://user:secret@example.invalid" "https://user:secret@example.invalid/field/m.yaml"; do
        out="$(mreg "$SANDBOX/mroots/url" --manifest "$loc" --distro fakefox $dry)"; rc=$?
        check "$loc ${dry:-(real run)}: refused with the URL masked, the password nowhere in the output, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest https://***@example.invalid"*": a URL or git location is read as a git repo"* && "$2" != *secret* ]] && [ ! -s "$3" ] && [ ! -e "$4" ]' \
            _ "$rc" "$out" "$MLOG" "$SANDBOX/mroots/url"
    done
done

echo "TEST: --manifest: each refusal comes before anything is written, a dry run too"
mkdir -p "$SANDBOX/mroots/setup/.repos-manifest" "$SANDBOX/mroots/full" "$SANDBOX/mroots/afile"
echo notes > "$SANDBOX/mroots/full/README"
: > "$SANDBOX/mroots/notadir"
for dry in "" --dry-run; do
    out="$(mreg "$SANDBOX/mroots/setup" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "a root set up already ${dry:-(real run)}: refused as set up, naming the tool's sync, registering without --manifest and the adapter's setup --distro, not as holding files" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is set up already (it holds .repos-manifest/)"* && "$2" == *"cd $3 && "*"/repos-manifest sync --distro fakefox"* && "$2" == *"NEXT=register it: $4"* && "$2" == *"once it is registered, .agent/scripts/adapter --project setup setup --distro <distro> adds it"* && "$2" != *"register_project.sh $3"* && "$2" != *"holds files already"* ]]' \
        _ "$rc" "$out" "$SANDBOX/mroots/setup" "$MRERUN"
    out="$(mreg "$SANDBOX/mroots/full" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "a root holding a file ${dry:-(real run)}: refused, left as it was" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"holds files already"* ]] && [ "$(ls -A "$3")" = README ]' _ "$rc" "$out" "$SANDBOX/mroots/full"
    out="$(mreg "$SANDBOX/mroots/notadir" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "a root that is a file ${dry:-(real run)}: refused" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is there and is not a directory"* ]]' _ "$rc" "$out"
    for loc in https://example.invalid/m.yaml git@example.invalid:owner/m.git; do
        out="$(mreg "$SANDBOX/mroots/url" --manifest "$loc" --distro fakefox $dry)"; rc=$?
        check "$loc without --manifest-path ${dry:-(real run)}: refused naming --manifest-path, an http(s) file that is not a git repo kept refused, nothing written" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest $6: a URL or git location is read as a git repo, and the manifest file in it is named with --manifest-path <file in the repo> [--manifest-ref <branch or tag>]"* && "$2" == *"A manifest at an http or https URL that is not a git repo is not read by the manifest tool: save it to the local disk and give --manifest that file"* && "$2" == *"NEXT=add --manifest-path <file in the repo> for a manifest kept in a git repo, or give --manifest a file on the local disk"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && ! grep -q "^url " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$SANDBOX/mroots/url" "$MLOG" "$WSM/.agent/projects.local" "$loc"
    done
    out="$(mreg "$SANDBOX/mroots/url" --manifest "$MD" --distro fakefox $dry)"; rc=$?
    check "a directory as the manifest ${dry:-(real run)}: refused, not a regular file" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is not a regular file"* ]] && [ ! -e "$3" ]' _ "$rc" "$out" "$SANDBOX/mroots/url"
    out="$(mreg "$SANDBOX/mroots/url" --manifest "$MD/none.yaml" --distro fakefox $dry)"; rc=$?
    check "a missing manifest ${dry:-(real run)}: refused, no such file" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"$3: no such file"* ]] && [ ! -e "$4" ]' _ "$rc" "$out" "$MD/none.yaml" "$SANDBOX/mroots/url"
    out="$(mreg "$SANDBOX/mroots/url" single_project --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "a type whose registration.conf says manifest=none ${dry:-(real run)}: refused" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"a project of type single_project is not set up from a manifest (its registration.conf says manifest=none)"* ]] && [ ! -e "$3" ]' _ "$rc" "$out" "$SANDBOX/mroots/url"
    out="$(mreg "$SANDBOX/mroots/url" --manifest "$MD/m.yaml" --distro fakefox --set bootstrap_url=https://example.invalid/b.yaml $dry)"; rc=$?
    check "--set bootstrap_url ${dry:-(real run)}: refused before anything is written" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--set bootstrap_url sets bootstrap_url, the bootstrap route'"'"'s setting"* && "$2" == *"NEXT=drop --set bootstrap_url"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && [ ! -e "$5" ]' \
        _ "$rc" "$out" "$SANDBOX/mroots/url" "$MLOG" "$(pfile "$WSM" url)"
done
# An argument that is an existing regular file is a file, whatever it looks like.
printf 'format: 1\n' > "$SANDBOX/u@h:m.yaml"
out="$(cd "$SANDBOX" && HOME="$HOMEDIR" "$WSM/.agent/scripts/register_project.sh" "$SANDBOX/mroots/url" --manifest u@h:m.yaml --distro fakefox --dry-run 2>&1)"; rc=$?
check "an existing file named like user@host:path is taken as the file" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"init $3 --distro fakefox"* ]]' _ "$rc" "$out" "$(printf '%q' "$SANDBOX/u@h:m.yaml")"
rm -f "$SANDBOX/u@h:m.yaml"

echo "TEST: --manifest: a root inside a directory that holds .repos-manifest (a system the tool set up) is refused, a dry run too, also through a link in the path (issue 652)"
MH="$SANDBOX/mholder"
mkdir -p "$MH/.repos-manifest" "$MH/outer" "$MH/sub"
ln -s "$MH/sub" "$SANDBOX/mlink"
for dry in "" --dry-run; do
    for _r in "$MH/outer/inner" "$MH/fresh/deeper" "$MH/outer" "$SANDBOX/mlink/inner"; do
        out="$(mreg "$_r" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
        check "$_r ${dry:-(real run)}: refused, naming the holder, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"$3 holds .repos-manifest"* && "$2" == *"NEXT=give a directory outside that tree"* ]] && [ ! -s "$4" ] && ! grep -qF -- "$5" "$6" 2>/dev/null && [ ! -e "$7/outer/inner" ] && [ ! -e "$7/fresh" ] && [ ! -e "$7/sub/inner" ]' \
            _ "$rc" "$out" "$(cd "$MH" && pwd -P)" "$MLOG" "$_r" "$WSM/.agent/projects.local" "$MH"
    done
done
mkdir -p "$SANDBOX/mholder_sib"
out="$(mreg "$SANDBOX/mholder_sib/new" --manifest "$MD/m.yaml" --distro fakefox --dry-run)"; rc=$?
check "a sibling directory with no holder above it: the dry run passes" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" != *"holds .repos-manifest"* ]]' _ "$rc" "$out"
rm -rf "$MH" "$SANDBOX/mlink" "$SANDBOX/mholder_sib"

echo "TEST: --manifest: a root whose nearest existing directory cannot be entered is refused, a dry run too, as the walk up to a .repos-manifest holder cannot be made (issue 652)"
if [ "$(id -u)" -eq 0 ]; then
    echo "  SKIP: running as root, chmod is not enforced"
else
    MH="$SANDBOX/mholder_locked"
    mkdir -p "$MH/.repos-manifest" "$MH/locked"
    chmod 000 "$MH/locked"
    for dry in "" --dry-run; do
        out="$(mreg "$MH/locked/inner" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
        check "a root under a directory that cannot be entered ${dry:-(real run)}: refused naming that directory, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: $3 cannot be entered (no search permission), so whether $4 is inside a system the manifest tool set up"* && "$2" == *"STATUS=refused"* && "$2" == *"NEXT=give a directory whose existing parents can be entered"* ]] && [ ! -s "$5" ] && ! grep -qF -- "$4" "$6" 2>/dev/null' \
            _ "$rc" "$out" "$MH/locked" "$MH/locked/inner" "$MLOG" "$WSM/.agent/projects.local"
    done
    chmod 755 "$MH/locked"
    check "nothing was made under the directory that could not be entered" [ ! -e "$MH/locked/inner" ]
    rm -rf "$MH"
fi

# ------------------------------- a manifest file in a git repo (issue 615) ---
echo "TEST: --manifest-path, --manifest-ref: usage errors write nothing and run no tool"
MG="$SANDBOX/mroots/gitform"
MGURL="https://user:secret@example.invalid/sys.git"
for args in "--manifest-path m.yaml --distro fakefox" "--manifest-ref main --distro fakefox" \
            "--manifest $MGURL --manifest-ref main --distro fakefox" \
            "--manifest $MGURL --manifest-path m.yaml --manifest-path n.yaml --distro fakefox" \
            "--manifest $MGURL --manifest-path m.yaml --manifest-ref a --manifest-ref b --distro fakefox" \
            "--manifest $MGURL --manifest-path -x --distro fakefox" \
            "--manifest $MGURL --manifest-path m.yaml --manifest-ref --yes --distro fakefox" \
            "--manifest -oProxyCommand=x:r.git --manifest-path m.yaml --distro fakefox"; do
    for dry in "" --dry-run; do
        # shellcheck disable=SC2086  # each case is a word list
        out="$(mreg "$MG" $args $dry)"; rc=$?
        check "'${args//$MGURL/<url>}' ${dry:-(real run)}: exit 2, nothing written, no tool run, no password shown" \
            bash -c '[ "$1" -eq 2 ] && [ ! -s "$2" ] && [ ! -e "$3" ] && ! grep -q "^gitform " "$4" 2>/dev/null && [[ "$5" != *secret* ]]' _ "$rc" "$MLOG" "$MG" "$WSM/.agent/projects.local" "$out"
    done
done
out="$(mreg "$MG" --manifest-path m.yaml --distro fakefox)"
check "--manifest-path without --manifest names the pairing" has "$out" "--manifest-path and --manifest-ref go with --manifest <repo url>"
out="$(mreg "$MG" --manifest "$MGURL" --manifest-ref main --distro fakefox)"
check "--manifest-ref without --manifest-path names it" has "$out" "--manifest-ref needs --manifest-path"
out="$(mreg "$MG" --manifest "$MGURL" --manifest-path m.yaml --manifest-ref --yes --distro fakefox)"
check "a --manifest-ref value that starts with '-' is named" has "$out" "--manifest-ref needs a value that does not start with '-'; got '--yes'"

echo "TEST: --manifest <repo url> --manifest-path --manifest-ref --dry-run: the init command in the git form, the URL masked, the tool's record named, nothing written, no tool run"
out="$(mreg "$MG" --manifest "$MGURL" --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev --dry-run)"; rc=$?
check "exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = dry-run ]
check "the adapter's setup with the URL masked, the path and the ref" \
    has "$out" "would run: adapter --project gitform setup --manifest https://***@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev (from the manifest; $MG does not exist)"
check "the init it runs: the repo, then the path and the ref, then --distro" \
    has "$out" "    which runs: cd $MG && $WSM/.venv/bin/repos-manifest init https://***@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev --yes"
check "it says the tool keeps the location as given in its config.yaml, and nothing goes to the registry or settings" \
    has "$out" "the manifest tool keeps the repo's location as given (user name and password too, when it has them) in $MG/.repos-manifest/config.yaml; nothing about the manifest goes to the registry line or the settings file"
check "the password is nowhere in the output" bash -c '[[ "$1" != *secret* ]]' _ "$out"
check "nothing written, no directory, the stub tool not called" \
    bash -c '! grep -q "^gitform " "$1" 2>/dev/null && [ ! -e "$2" ] && [ ! -e "$3" ] && [ ! -s "$4" ]' _ "$WSM/.agent/projects.local" "$(pfile "$WSM" gitform)" "$MG" "$MLOG"

echo "TEST: --manifest-path: the repo's location by the tool's rule (a ':' before the first '/'): host:path and an ssh alias are handed to init"
for loc in example.invalid:org/sys.git gh:org/sys.git git@example.invalid:org/sys.git file:///srv/sys.git; do
    out="$(mreg "$MG" --manifest "$loc" --manifest-path m.yaml --distro fakefox --dry-run)"; rc=$?
    check "$loc: dry run exit 0, init given it as written" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"repos-manifest init $3 --manifest-path m.yaml --distro fakefox --yes"* ]] && [ ! -s "$4" ]' _ "$rc" "$out" "$(printf '%q' "$loc")" "$MLOG"
done
out="$(export STUB_INIT=early; mreg "$MG" --manifest gh:org/sys.git --manifest-path sys/m.yaml --manifest-ref v2 --distro fakefox)"; rc=$?
check "real run, init refusing: init ran once in the root with the location, the path and the ref as given" \
    [ "$(cat "$MLOG")" = "INIT_IN:$MG ARGS:init gh:org/sys.git --manifest-path sys/m.yaml --manifest-ref v2 --distro fakefox --yes" ]
check "refused and rolled back: no line, no settings file, no root, no KEPT=" \
    bash -c '[ "$1" -eq 1 ] && ! grep -q "^gitform " "$2" && [ ! -e "$3" ] && [ ! -e "$4" ] && [[ "$5" != *KEPT=* ]]' _ "$rc" "$WSM/.agent/projects.local" "$(pfile "$WSM" gitform)" "$MG" "$out"

echo "TEST: --manifest-path with a --manifest that is a local file or no location (no host before the ':', or nothing after it) is refused before anything is written"
for dry in "" --dry-run; do
    for loc in "$MD/m.yaml" "$MD/none.git" org/sys.git : :x gh:; do
        out="$(mreg "$MG" --manifest "$loc" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
        check "$loc ${dry:-(real run)}: refused naming the pairing, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"with --manifest-path: --manifest is then the git repo that holds the manifest file"* && "$2" == *"NEXT=give --manifest the repo'"'"'s URL, or drop --manifest-path (and --manifest-ref) for a file on the local disk"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && ! grep -q "^gitform " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$MG" "$MLOG" "$WSM/.agent/projects.local"
    done
    out="$(mreg "$SANDBOX/mroots/full" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
    check "a folder that is not empty ${dry:-(real run)}: refused, left as it was" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"holds files already"* ]] && [ "$(ls -A "$3")" = README ] && [ ! -s "$4" ]' _ "$rc" "$out" "$SANDBOX/mroots/full" "$MLOG"
    out="$(mreg "$MG" single_project --manifest "$MGURL" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
    check "a type whose registration.conf says manifest=none ${dry:-(real run)}: refused" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"a project of type single_project is not set up from a manifest (its registration.conf says manifest=none)"* ]] && [ ! -e "$3" ]' _ "$rc" "$out" "$MG"
done

echo "TEST: --manifest host:path or an ssh alias without --manifest-path: refused naming --manifest-path, not as a missing file"
for dry in "" --dry-run; do
    for loc in example.invalid:org/sys.git gh:org/sys.git; do
        out="$(mreg "$MG" --manifest "$loc" --distro fakefox $dry)"; rc=$?
        check "$loc ${dry:-(real run)}: refused naming --manifest-path, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest $6: a URL or git location is read as a git repo"* && "$2" == *"NEXT=add --manifest-path <file in the repo>"* && "$2" != *"no such file"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && ! grep -q "^gitform " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$MG" "$MLOG" "$WSM/.agent/projects.local" "$loc"
    done
    out="$(mreg "$MG" --manifest org/sys.git --distro fakefox $dry)"; rc=$?
    check "org/sys.git (no ':') ${dry:-(real run)}: still refused as no such file" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest org/sys.git: no such file"* ]] && [ ! -e "$3" ]' _ "$rc" "$out" "$MG"
done

echo "TEST: --manifest with nothing after the location's ':' (user@host:, host:) is not a location by either rule: never told to add --manifest-path and then to drop it (issue 652)"
for loc in "user@example.invalid:" "example.invalid:"; do
    for dry in "" --dry-run; do
        out="$(mreg "$MG" --manifest "$loc" --distro fakefox $dry)"; rc=$?
        check "$loc without --manifest-path ${dry:-(real run)}: no such file, not told to add --manifest-path, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest $3: no such file"* && "$2" != *"add --manifest-path"* ]] && [ ! -e "$4" ] && [ ! -s "$5" ]' _ "$rc" "$out" "$loc" "$MG" "$MLOG"
        out="$(mreg "$MG" --manifest "$loc" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
        check "$loc with --manifest-path ${dry:-(real run)}: refused as no repo location, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest $3 with --manifest-path: --manifest is then the git repo"* ]] && [ ! -e "$4" ] && [ ! -s "$5" ]' _ "$rc" "$out" "$loc" "$MG" "$MLOG"
    done
done
out="$(mreg "$MG" --manifest "./a://b" --distro fakefox --dry-run)"; rc=$?
check "./a://b (a '/' before the ':': a path by the tool's rule), no such file: said so" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest ./a://b: no such file"* ]]' _ "$rc" "$out"

echo "TEST: --manifest naming an existing directory that looks like a git location (a:b): 'not a regular file', not the URL message (issue 652)"
mkdir -p "$SANDBOX/colon/a:b"
for dry in "" --dry-run; do
    out="$(cd "$SANDBOX/colon" && : > "$MLOG" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" "$WSM/.agent/scripts/register_project.sh" "$MG" --manifest a:b --distro fakefox $dry 2>&1)"; rc=$?
    check "an existing directory a:b ${dry:-(real run)}: refused as not a regular file, nothing written, no tool run" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest a:b is not a regular file"* && "$2" != *"read as a git repo"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ]' _ "$rc" "$out" "$MG" "$MLOG"
done
rmdir "$SANDBOX/colon/a:b"
out="$(cd "$SANDBOX/colon" && : > "$MLOG" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" "$WSM/.agent/scripts/register_project.sh" "$MG" --manifest a:b --distro fakefox --dry-run 2>&1)"; rc=$?
check "a:b that does not exist: still the URL message naming --manifest-path" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--manifest a:b: a URL or git location is read as a git repo"* ]]' _ "$rc" "$out"
rm -rf "$SANDBOX/colon"

echo "TEST: --manifest-path absolute or with a '..' part, and a repo URL whose scheme the tool does not read, are refused before anything is written, a dry run too"
for dry in "" --dry-run; do
    for mp in /etc/m.yaml ../m.yaml a/../m.yaml sys/..; do
        out="$(mreg "$MG" --manifest "$MGURL" --manifest-path "$mp" --distro fakefox $dry)"; rc=$?
        check "--manifest-path $mp ${dry:-(real run)}: refused, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: --manifest-path $6: the manifest file is named by its path relative to the top of the repo"* && "$2" == *"NEXT=give --manifest-path a path relative to the top of the repo"* && "$2" != *secret* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && ! grep -q "^gitform " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$MG" "$MLOG" "$WSM/.agent/projects.local" "$mp"
    done
    for loc in ftp://example.invalid/sys.git git://example.invalid/sys.git HTTPS://example.invalid/sys.git; do
        out="$(mreg "$MG" --manifest "$loc" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
        check "--manifest $loc ${dry:-(real run)}: refused, nothing written, no tool run" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: --manifest $6: the manifest tool reads a repo URL that starts with https://, http://, ssh:// or file://"* && "$2" == *"NEXT=give --manifest the repo'"'"'s https, http, ssh or file URL, or a [user@]host:path location"* ]] && [ ! -e "$3" ] && [ ! -s "$4" ] && ! grep -q "^gitform " "$5" 2>/dev/null' \
            _ "$rc" "$out" "$MG" "$MLOG" "$WSM/.agent/projects.local" "$loc"
    done
done
for mp in sys/m.yaml a/..b/m.yaml ./m.yaml; do
    out="$(mreg "$MG" --manifest "$MGURL" --manifest-path "$mp" --distro fakefox --dry-run)"; rc=$?
    check "--manifest-path $mp: a path in the repo, the dry run passes as before" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"init https://***@example.invalid/sys.git --manifest-path $3 --distro fakefox"* ]]' _ "$rc" "$out" "$(printf '%q' "$mp")"
done

echo "TEST: a refused --manifest or --manifest-path holding a control character is printed quoted, so it cannot break the line; an ordinary one prints as given"
for dry in "" --dry-run; do
    out="$(mreg "$MG" --manifest $'bad\nname' --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
    check "--manifest with a newline, with --manifest-path ${dry:-(real run)}: the value printed as \$'bad\\nname' inside the ERROR line, nothing written" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: --manifest \$'"'"'bad\\nname'"'"' with --manifest-path: "* ]] && [[ "$2" != *$'"'"'\nname'"'"'* ]] && [ ! -e "$3" ] && [ ! -s "$4" ]' _ "$rc" "$out" "$MG" "$MLOG"
    out="$(mreg "$MG" --manifest $'https://u:secret@h/x\r' --distro fakefox $dry)"; rc=$?
    check "a masked URL with a carriage return, without --manifest-path ${dry:-(real run)}: masked and quoted, the password nowhere" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: --manifest \$'"'"'https://***@h/x\\r'"'"': a URL or git location is read as a git repo"* && "$2" != *secret* && "$2" != *$'"'"'\r'"'"'* ]]' _ "$rc" "$out"
    out="$(mreg "$MG" --manifest "$MGURL" --manifest-path $'/m\tx.yaml' --distro fakefox $dry)"; rc=$?
    check "--manifest-path with a tab ${dry:-(real run)}: printed quoted in its refusal" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"ERROR: --manifest-path \$'"'"'/m\\tx.yaml'"'"': the manifest file is named"* && "$2" != *$'"'"'\t'"'"'* ]]' _ "$rc" "$out"
    out="$(mreg "$MG" --manifest "https://u:secret@h/x" --distro fakefox $dry)"; rc=$?
    check "an ordinary masked URL ${dry:-(real run)}: printed as before, unquoted" \
        has "$out" "ERROR: --manifest https://***@h/x: a URL or git location is read as a git repo"
done

echo "TEST: --manifest-path: a type that lists local-file only is refused for the git form, and no type is chosen for it"
cp "$WSM/.agent/project_types/ros2_colcon/registration.conf" "$SANDBOX/rc.conf.orig"
sed -i 's/^manifest=.*/manifest=local-file/' "$WSM/.agent/project_types/ros2_colcon/registration.conf"
out="$(mreg "$MG" ros2_colcon --manifest "$MGURL" --manifest-path m.yaml --distro fakefox --dry-run)"; rc=$?
check "the type given: refused naming the form" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"a project of type ros2_colcon is not set up from a manifest of the form git-repo (its registration.conf says manifest=local-file)"* ]]' _ "$rc" "$out"
out="$(mreg "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox --dry-run)"; rc=$?
check "no type given: no type lists git-repo" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"no project type sets a root up from a manifest of the form git-repo"* ]]' _ "$rc" "$out"
out="$(mreg "$MG" --manifest "$MD/m.yaml" --distro fakefox --dry-run)"; rc=$?
check "the local-file form still chooses the type" [ "$rc" -eq 0 ]
cp "$SANDBOX/rc.conf.orig" "$WSM/.agent/project_types/ros2_colcon/registration.conf"

echo "TEST: --manifest-path: init makes the system and fails (a first sync cut short): the root kept, the next step the tool's sync, then the command without the manifest's options"
MGK="$SANDBOX/mroots/gitkept"
out="$(export STUB_INIT=made-fail; mreg "$MGK" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox)"; rc=$?
check "exit 1, KEPT= the root, which holds the system" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *$'"'"'\nKEPT='"'"'"$3"$'"'"'\n'"'"'* ]] && [ -d "$3/.repos-manifest" ]' _ "$rc" "$out" "$MGK"
check "NEXT= the tool's sync, then registering without the manifest's options" \
    has "$out" "NEXT=fix what the manifest tool reports; then cd $MGK && $WSM/.venv/bin/repos-manifest sync --distro fakefox when the sync did not finish, then $MRERUN"
check "the tool was handed the URL unmasked; the output never shows the password" \
    bash -c '[[ "$(cat "$1")" == *"init $2 --manifest-path m.yaml --distro fakefox"* && "$3" != *secret* ]]' _ "$MLOG" "$MGURL" "$out"
_mgk_out="$out"
out="$(mreg "$MGK" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox)"; rc=$?
check "the same call again is refused (set up already), naming the tool's sync" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is set up already (it holds .repos-manifest/)"* && "$2" == *"sync --distro fakefox"* ]] && [ ! -s "$3" ]' _ "$rc" "$out" "$MLOG"
# The NEXT's sync step, taken from the output and run as printed, runs the
# tool's sync in the root (issue 618 item 2). The stub cannot pass the
# gate's validate, so the registration that follows is not run here; the
# real-tool test "after a refused, rolled-back registration of a root the
# real tool set up, the printed next step, run literally, fixes it" runs
# the printed step and then registers.
_step="$(grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?' <<< "$_mgk_out" | head -n1 || true)"
: > "$MLOG"
(cd "$SANDBOX" && bash -c "$_step" >/dev/null 2>&1); rc=$?
check "the printed sync step, run literally: exit 0, the tool's sync for fakefox run in the root" \
    bash -c '[ "$1" -eq 0 ] && [ "$(cat "$2")" = "INIT_IN:$3 ARGS:sync --distro fakefox" ]' _ "$rc" "$MLOG" "$MGK"
rm -rf "$MGK"

echo "TEST: --manifest-path into a folder holding only .claude/, init failing: init runs there, the folder and its .claude/ are left as they were"
MGC="$SANDBOX/mroots/gitclaude"
mkdir -p "$MGC/.claude"
echo '{"k": 1}' > "$MGC/.claude/settings.local.json"
claude_state() { (cd "$1" && find .claude | sort && cat .claude/settings.local.json); }
_claude_sum="$(claude_state "$MGC")"
out="$(export STUB_INIT=early; mreg "$MGC" --manifest gh:org/sys.git --manifest-path m.yaml --distro fakefox)"; rc=$?
check "init refusing with nothing made: init ran once in the folder" \
    [ "$(cat "$MLOG")" = "INIT_IN:$MGC ARGS:init gh:org/sys.git --manifest-path m.yaml --distro fakefox --yes" ]
check "init refusing with nothing made: exit 1, no registry line, no settings file, no KEPT=" \
    bash -c '[ "$1" -eq 1 ] && ! grep -q "^gitclaude " "$2" && [ ! -e "$3" ] && [[ "$4" != *KEPT=* ]]' _ "$rc" "$WSM/.agent/projects.local" "$(pfile "$WSM" gitclaude)" "$out"
check "init refusing with nothing made: the folder holds only .claude/, its content unchanged" \
    bash -c '[ "$(ls -A "$1")" = .claude ] && [ "$3" = "$2" ]' _ "$MGC" "$_claude_sum" "$(claude_state "$MGC")"
out="$(export STUB_INIT=made-fail; mreg "$MGC" --manifest gh:org/sys.git --manifest-path m.yaml --distro fakefox)"; rc=$?
check "init making the system and failing: init ran once in the folder" \
    [ "$(cat "$MLOG")" = "INIT_IN:$MGC ARGS:init gh:org/sys.git --manifest-path m.yaml --distro fakefox --yes" ]
check "init making the system and failing: exit 1, no registry line, the folder (which existed) said to hold what init left, not on KEPT=" \
    bash -c '[ "$1" -eq 1 ] && ! grep -q "^gitclaude " "$2" && [[ "$3" == *"$4 existed before; it holds what init left"* && "$3" != *KEPT=* ]]' _ "$rc" "$WSM/.agent/projects.local" "$out" "$MGC"
check "init making the system and failing: .claude/ unchanged beside the tool's .repos-manifest/" \
    bash -c '[ "$(ls -A "$1" | tr "\n" " ")" = ".claude .repos-manifest " ] && [ "$3" = "$2" ]' _ "$MGC" "$_claude_sum" "$(claude_state "$MGC")"
rm -rf "$MGC"

echo "TEST: the tool's sync step is printed quoted, so it runs as printed from a root whose path holds a shell character ('&')"
MQ="$SANDBOX/mroots/a&b/mk"
out="$(export STUB_INIT=made-fail; mreg "$MQ" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
_qstep="cd $(printf '%q' "$MQ") && $(printf '%q' "$WSM/.venv/bin/repos-manifest") sync --distro fakefox"
check "init made the system and failed: exit 1, NEXT names the step quoted" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"NEXT=fix what the manifest tool reports; then $3 when the sync did not finish"* ]]' _ "$rc" "$out" "$_qstep"
_step="$(grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?' <<< "$out" | head -n1 || true)"
: > "$MLOG"
bash -c "$_step" >/dev/null 2>&1; rc=$?
check "the step taken from the output runs: exit 0, the tool's sync run in the root" \
    bash -c '[ "$1" -eq 0 ] && [ "$(cat "$2")" = "INIT_IN:$3 ARGS:sync --distro fakefox" ]' _ "$rc" "$MLOG" "$MQ"
out="$(mreg "$MQ" --manifest "$MD/m.yaml" --distro fakefox --dry-run)"; rc=$?
check "the root set up already: the refusal names the same step quoted" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is set up already (it holds .repos-manifest/)"*"the tool'"'"'s sync finishes it: $3"* ]]' _ "$rc" "$out" "$_qstep"
rm -rf "$SANDBOX/mroots/a&b"

echo "TEST: --manifest: the manifest tool not installed is refused before anything is written, a dry run too"
WSN="$(make_ws)"
for dry in "" --dry-run; do
    out="$(reg "$WSN" "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
    check "${dry:-(real run)}: refused naming make install-repos-manifest, no line, no root" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"the manifest tool is not installed at $3"* && "$2" == *"make install-repos-manifest"* && "$2" != *"added the registry line"* ]] && ! grep -q "^gitform " "$4" 2>/dev/null && [ ! -e "$5" ]' \
        _ "$rc" "$out" "$WSN/.venv/bin/repos-manifest" "$WSN/.agent/projects.local" "$MG"
    out="$(reg "$WSN" "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox --set bootstrap_url=https://example.invalid/b.yaml $dry)"; rc=$?
    check "with --set bootstrap_url ${dry:-(real run)}: refused naming bootstrap_url first (the fix that needs no install), not the tool, no line, no root" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"--set bootstrap_url sets bootstrap_url, the bootstrap route'"'"'s setting"* && "$2" == *"NEXT=drop --set bootstrap_url"* && "$2" != *"the manifest tool is not installed"* ]] && ! grep -q "^gitform " "$3" 2>/dev/null && [ ! -e "$4" ]' \
        _ "$rc" "$out" "$WSN/.agent/projects.local" "$MG"
done

echo "TEST: --manifest: a manifest tool older than the type's version floor is refused before anything is written, a dry run too (issue 675)"
# The type's own check (registration_manifest_tool_check, the adapter's
# _rc_check_resolver): the dry run says what the real run's setup would.
mkdir -p "$WSN/.venv/bin"
printf '#!/usr/bin/env bash\n[ "${1:-}" = --version ] && { echo 0.0.9; exit 0; }\necho "RAN:$*" >> "%s"\nexit 0\n' "$SANDBOX/oldtool.log" > "$WSN/.venv/bin/repos-manifest"
chmod +x "$WSN/.venv/bin/repos-manifest"
for dry in "" --dry-run; do
    out="$(reg "$WSN" "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox $dry)"; rc=$?
    check "an older tool, ${dry:-(real run)}: refused naming its version, the floor and make install-repos-manifest; no line, no root, the tool not run" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"the manifest tool at $3 is version 0.0.9; this adapter needs version 0.1.0 or newer; run: make install-repos-manifest"* && "$2" == *"STATUS=refused"* && "$2" != *"added the registry line"* ]] && ! grep -q "^gitform " "$4" 2>/dev/null && [ ! -e "$5" ] && [ ! -e "$6" ]' \
        _ "$rc" "$out" "$WSN/.venv/bin/repos-manifest" "$WSN/.agent/projects.local" "$MG" "$SANDBOX/oldtool.log"
done
printf '#!/usr/bin/env bash\n[ "${1:-}" = --version ] && { echo 0.1.0; exit 0; }\nexit 1\n' > "$WSN/.venv/bin/repos-manifest"
out="$(reg "$WSN" "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox --dry-run)"; rc=$?
check "a tool at the floor: the dry run passes the check" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" != *"this adapter needs version"* ]]' _ "$rc" "$out"
# An adapter that reads WORKSPACE_ROOT and ADAPTER_TYPE_DIR when sourced
# (under set -u) gets them as the adapter dispatcher sets them.
cp "$WSN/.agent/project_types/ros2_colcon/adapter.sh" "$SANDBOX/rc_adapter.orig"
printf '\nprintf "%%s|%%s\\n" "$WORKSPACE_ROOT" "$ADAPTER_TYPE_DIR" > "%s"\n' "$SANDBOX/adapter_env.log" >> "$WSN/.agent/project_types/ros2_colcon/adapter.sh"
out="$(reg "$WSN" "$MG" --manifest "$MGURL" --manifest-path m.yaml --distro fakefox --dry-run)"; rc=$?
wsn_p="$(cd "$WSN" && pwd -P)"
check "an adapter reading WORKSPACE_ROOT and ADAPTER_TYPE_DIR when sourced: the check passes, with both set as the dispatcher sets them" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" != *"could not be read"* ]] && [ "$(cat "$3")" = "$4|$4/.agent/project_types/ros2_colcon" ]' \
    _ "$rc" "$out" "$SANDBOX/adapter_env.log" "$wsn_p"
cp "$SANDBOX/rc_adapter.orig" "$WSN/.agent/project_types/ros2_colcon/adapter.sh"
rm -f "$WSN/.venv/bin/repos-manifest"

echo "TEST: --manifest on a registered name or path is refused (adoption keeps the line)"
mkdir -p "$SANDBOX/mroots/known"
echo "known  ros2_colcon  $SANDBOX/mroots/known" >> "$WSM/.agent/projects.local"
cp "$WSM/.agent/projects.local" "$SANDBOX/mreg.before"
for target in known "$SANDBOX/mroots/known"; do
    out="$(mreg "$target" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
    check "'$target': refused, the line kept, no tool run" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"is registered already"* && "$2" == *"NEXT=drop --manifest, --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from, or give a new directory"* && "$2" == *"is registered by the same register_project.sh command without --manifest, --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from)"* ]] && cmp -s "$3" "$4" && [ ! -s "$5" ]' \
        _ "$rc" "$out" "$WSM/.agent/projects.local" "$SANDBOX/mreg.before" "$MLOG"
done
reg "$WSM" --remove known >/dev/null

echo "TEST: a settings file kept from an earlier registration that sets source or bootstrap_url is refused before anything is written (issue 599)"
mkdir -p "$WSM/.agent/projects.d"
for dry in "" --dry-run; do
    printf 'source=%s\n' "$MD/m.yaml" > "$(pfile "$WSM" kept)"
    out="$(mreg "$SANDBOX/mroots/kept" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "source in a kept file, with --manifest ${dry:-(real run)}: refused, naming the file and the three lines, no line, no init" \
        bash -c '[ "$1" -eq 1 ] && [ "$(sed -n "s/^STATUS=//p" <<< "$2" | tail -1)" = refused ] && [[ "$2" == *"the settings file $3, kept from an earlier registration, sets source, which is refused for a project of type ros2_colcon"* && "$2" == *"NEXT=remove the source, source_ref, source_path lines from $3 (or remove the file), then re-run"* ]] && ! grep -q "^kept " "$4" 2>/dev/null && [ ! -s "$5" ] && [ ! -e "$6" ]' \
        _ "$rc" "$out" "$(pfile "$WSM" kept)" "$WSM/.agent/projects.local" "$MLOG" "$SANDBOX/mroots/kept"
    check "the kept file is left as it was" [ "$(cat "$(pfile "$WSM" kept)")" = "source=$MD/m.yaml" ]
    out="$(mreg "$SANDBOX/mroots/kept" ros2_colcon $dry)"; rc=$?
    check "source in a kept file, without --manifest ${dry:-(real run)}: refused the same way, before any line or setup" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"kept from an earlier registration, sets source"* && "$2" != *"== adapter"* ]] && ! grep -q "^kept " "$3" 2>/dev/null' \
        _ "$rc" "$out" "$WSM/.agent/projects.local"
    printf 'bootstrap_url=https://example.invalid/b.yaml\n' > "$(pfile "$WSM" kept)"
    out="$(mreg "$SANDBOX/mroots/kept" --manifest "$MD/m.yaml" --distro fakefox $dry)"; rc=$?
    check "bootstrap_url in a kept file, with --manifest ${dry:-(real run)}: refused, naming the file" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"the settings file $3, kept from an earlier registration, sets bootstrap_url"* && "$2" == *"NEXT=remove the bootstrap_url line from $3 (or remove the file), then re-run"* ]] && ! grep -q "^kept " "$4" 2>/dev/null && [ ! -s "$5" ] && [ ! -e "$6" ]' \
        _ "$rc" "$out" "$(pfile "$WSM" kept)" "$WSM/.agent/projects.local" "$MLOG" "$SANDBOX/mroots/kept"
done
rm -f "$(pfile "$WSM" kept)"

echo "TEST: --distro or --role without --manifest on a root the manifest tool set up is refused before anything is written"
for dry in "" --dry-run; do
    for opt in "--distro fakefox" "--role dev"; do
        # shellcheck disable=SC2086
        out="$(mreg "$SANDBOX/mroots/setup" $opt $dry)"; rc=$?
        check "'$opt' ${dry:-(real run)}: refused as a second record, nothing written" \
            bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"a distro= or role= on the registry line is a second record that validate refuses"* && "$2" == *"NEXT=drop --distro and --role"* && "$2" != *"added the registry line"* ]] && ! grep -q "^setup " "$3" 2>/dev/null' \
            _ "$rc" "$out" "$WSM/.agent/projects.local"
    done
done

echo "TEST: --manifest: init refuses with nothing made: the directories setup made are removed, nothing is left"
MRN="$SANDBOX/mroots/deep/er/two"
out="$(export STUB_INIT=early; mreg "$MRN" --manifest "$MD/m.yaml" --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/)"; rc=$?
check "exit 1, STATUS=refused" [ "$rc" -eq 1 -a "$(status_of "$out")" = refused ]
check "init ran once, in the root, with the manifest made absolute, no --distro-dirs, each option and --yes" \
    [ "$(cat "$MLOG")" = "INIT_IN:$MRN ARGS:init $MD/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --yes" ]
check "the registry line written held no role= or distro=" \
    has "$out" "added the registry line: two  ros2_colcon  $MRN"$'\n'
check "no line, no settings file, no root, and the directories above it made for it are gone" \
    bash -c '! grep -q "^two " "$1" && [ ! -e "$2" ] && [ ! -e "$3" ] && [ ! -e "$4" ] && [ -d "$5" ]' \
    _ "$WSM/.agent/projects.local" "$(pfile "$WSM" two)" "$MRN" "$SANDBOX/mroots/deep" "$SANDBOX/mroots"
check "no KEPT=, and no word of setup not being run again" bash -c '[[ "$1" != *KEPT=* && "$1" != *"not run again"* ]]' _ "$out"

echo "TEST: --manifest: an empty existing directory is set up; init refusing leaves it, empty, never on KEPT="
mkdir -p "$SANDBOX/mroots/empty"
out="$(export STUB_INIT=early; mreg "$SANDBOX/mroots/empty" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
check "setup ran in it, refused, the directory left empty, no KEPT=" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"(from the manifest; $3 is empty)"* && "$2" != *KEPT=* && "$2" != *"not run again"* ]] && [ -d "$3" ] && [ -z "$(ls -A "$3")" ] && [ -s "$4" ]' \
    _ "$rc" "$out" "$SANDBOX/mroots/empty" "$MLOG"

echo "TEST: --manifest: init makes the system and fails: the new root is kept on KEPT=, the next step is the tool's sync, then registering without --manifest"
MRK="$SANDBOX/mroots/kept2"
out="$(export STUB_INIT=made-fail; mreg "$MRK" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
check "exit 1, STATUS=refused, KEPT= the root, which holds the system" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *$'"'"'\nKEPT='"'"'"$3"$'"'"'\n'"'"'* ]] && [ -d "$3/.repos-manifest" ]' _ "$rc" "$out" "$MRK"
check "NEXT= names the tool's sync for the distro, then registering without --manifest, and that setup is not run again" \
    has "$out" "NEXT=fix what the manifest tool reports; then cd $MRK && $WSM/.venv/bin/repos-manifest sync --distro fakefox when the sync did not finish, then $MRERUN (setup is not run again on the kept $MRK; remove it first to start over)"
check "no line, no settings file" bash -c '! grep -q "^kept2 " "$1" && [ ! -e "$2" ]' _ "$WSM/.agent/projects.local" "$(pfile "$WSM" kept2)"

echo "TEST: --manifest: init succeeds and the gate fails, in a directory that existed: never on KEPT=, named as holding what init left, the next step the tool's"
mkdir -p "$SANDBOX/mroots/was"
out="$(export STUB_INIT=made; mreg "$SANDBOX/mroots/was" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
check "exit 1, STATUS=refused, the gate failed" \
    bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *"the static gate failed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
check "no KEPT=, no word of setup not being run again; the directory is named as holding what init left" \
    bash -c '[[ "$1" != *KEPT=* && "$1" != *"not run again"* && "$1" == *"$2 existed before; it holds what init left"* ]]' _ "$out" "$SANDBOX/mroots/was"
check "NEXT= names the tool's sync, then registering without --manifest" \
    has "$out" "; then cd $SANDBOX/mroots/was && $WSM/.venv/bin/repos-manifest sync --distro fakefox when the sync did not finish, then $MRERUN"
check "no line, no settings file" bash -c '! grep -q "^was " "$1" && [ ! -e "$2" ]' _ "$WSM/.agent/projects.local" "$(pfile "$WSM" was)"

echo "TEST: --manifest: an unexpected stop after init set the root up: the next step is the tool's sync, then the same command without the manifest's options"
cp "$WSM/.agent/scripts/register_project.sh" "$SANDBOX/register_project.sh.orig"
sed -i 's|^# 2\. The static gate\.$|: "$REGISTER_TEST_UNSET_VARIABLE"\n&|' "$WSM/.agent/scripts/register_project.sh"
check "the fault is in the sandbox copy, after setup" grep -q REGISTER_TEST_UNSET_VARIABLE "$WSM/.agent/scripts/register_project.sh"
out="$(export STUB_INIT=made; mreg "$SANDBOX/mroots/unx" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
cp "$SANDBOX/register_project.sh.orig" "$WSM/.agent/scripts/register_project.sh"
check "stopped unexpectedly; NEXT= the tool's sync, then the same command without the manifest's options, never a bare re-run" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"stopped unexpectedly"* && "$2" == *"NEXT=cd $4 && "*"sync --distro fakefox when the sync did not finish, then $3, and report the error above if it recurs"* && "$2" != *"or re-run register_project.sh"* ]]' \
    _ "$rc" "$out" "$MRERUN" "$SANDBOX/mroots/unx"

echo "TEST: --manifest: the adapter ended by TERM before init made anything: the rollback removes the root setup made"
MRS="$SANDBOX/mroots/sig/three"
out="$(export STUB_INIT=kill; mreg "$MRS" --manifest "$MD/m.yaml" --distro fakefox)"; rc=$?
check "precondition: the stub tool ran" [ -s "$MLOG" ]
check "exit 1, STATUS=refused, the adapter's setup failed" \
    bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *"adapter setup failed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
check "no line, no settings file, no root and no directory above it made, no KEPT=" \
    bash -c '! grep -q "^three " "$1" && [ ! -e "$2" ] && [ ! -e "$3" ] && [ ! -e "$4" ] && [[ "$5" != *KEPT=* ]]' \
    _ "$WSM/.agent/projects.local" "$(pfile "$WSM" three)" "$MRS" "$SANDBOX/mroots/sig" "$out"
check "the rollback said it removed the root" has "$out" "removed $MRS (empty, made by setup)"

# The tool route's registration test below ("a root the manifest tool set
# up") runs the installed repos-manifest (its own repository since #675),
# by REPOS_MANIFEST_TEST_PYTHON when set (the nightly check's), else the
# first python that imports it and yaml (the main checkout's venv, which
# the adapter runs, then the python of a repos-manifest on PATH, else
# python3); with none it is a failure
# where the resolver is meant to be present (REPOS_MANIFEST_TEST_PYTHON
# set, a repos-manifest on PATH, the main checkout's
# .venv/bin/repos-manifest, or CI), a loud skip elsewhere.
MR_PY=""
_common="$(git -C "$REAL_ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
_onpath_py=""
_onpath="$(command -v repos-manifest 2>/dev/null || true)"
# pip writes a #!/bin/sh wrapper when the Python's path is long or has a
# space; its second line execs the Python ('''exec' <python> ..., the path
# quoted only when it has a space), read as the Makefile's probe reads it:
# the first word after '''exec' .
_line2=""
if [ -n "$_onpath" ] && { IFS= read -r _shebang && IFS= read -r _line2 || true; } < "$_onpath" && [[ "$_shebang" == '#!'* ]]; then
    _shebang="${_shebang#\#!}"
    if [[ "${_shebang%%[[:space:]]}" == /bin/sh && "$_line2" == "'''exec' "* ]]; then
        _line2="${_line2#"'''exec' "}"
        if [[ "$_line2" == \"* ]]; then
            _line2="${_line2#\"}"
            _shebang="${_line2%%\"*}"
        else
            _shebang="${_line2%%[[:space:]]*}"
        fi
    fi
    case "$_shebang" in
        "/usr/bin/env "*) _onpath_py="$(command -v "${_shebang#/usr/bin/env }" 2>/dev/null || true)" ;;
        *) _onpath_py="$_shebang" ;;
    esac
fi
if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ]; then
    _cands=("$REPOS_MANIFEST_TEST_PYTHON")
else
    _cands=(${_common:+"${_common%/.git}/.venv/bin/python3"} ${_onpath_py:+"$_onpath_py"} "$(command -v python3 2>/dev/null || true)")
fi
for _py in "${_cands[@]}"; do
    [ -n "$_py" ] && [ -x "$_py" ] || continue
    if (cd / && "$_py" -E -c 'import yaml, repos_manifest') 2>/dev/null; then
        MR_PY="$_py"; break
    fi
done
if [ -n "$MR_PY" ]; then
    mkdir -p "$WS/.venv/bin"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$WS/.venv/bin/repos-manifest"
    chmod +x "$WS/.venv/bin/repos-manifest"
    # python3 beside the tool, as in the venv make install-repos-manifest
    # makes: the tool route's validate reads status's document with it.
    ln -sf "$MR_PY" "$WS/.venv/bin/python3"
else
    if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ] || command -v repos-manifest >/dev/null 2>&1 || [ -n "${CI:-}" ] \
        || { [ -n "$_common" ] && [ -x "${_common%/.git}/.venv/bin/repos-manifest" ]; }; then
        fail "no python imports both yaml and repos_manifest, though the resolver is meant to be present here (${REPOS_MANIFEST_TEST_PYTHON:+REPOS_MANIFEST_TEST_PYTHON is $REPOS_MANIFEST_TEST_PYTHON; }install it with make install-repos-manifest from the main checkout)"
    else
        echo "  SKIPPED: no python imports both yaml and repos_manifest; install the tool (make install-repos-manifest)"
    fi
fi

# --------------------------------------------------- a missing type ---
echo "TEST: a type without registration.conf is refused"
mkdir -p "$WS/.agent/project_types/bare_type"
cp "$WS/.agent/project_types/single_project/adapter.sh" "$WS/.agent/project_types/bare_type/adapter.sh"
out="$(reg "$WS" "$(make_proj rho)" bare_type)"; rc=$?
check "refused, naming the missing file" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"registration.conf is missing or invalid"* ]]' _ "$rc" "$out"
rm -rf "$WS/.agent/project_types/bare_type"

echo "TEST: a type that is not a plain name (../x) is refused before any path is built from it (issue 675)"
mkdir -p "$WS/.agent/escape"
cp "$WS/.agent/project_types/single_project/adapter.sh" "$WS/.agent/escape/adapter.sh"
cp "$WS/.agent/project_types/single_project/registration.conf" "$WS/.agent/escape/registration.conf" 2>/dev/null || true
printf ': > %q\n' "$SANDBOX/escape.sourced" >> "$WS/.agent/escape/adapter.sh"
for dry in "" --dry-run; do
    out="$(reg "$WS" "$(make_proj "esc${dry:+d}")" ../escape $dry)"; rc=$?
    check "../escape ${dry:-(real run)}: refused as no type name, nothing sourced, no line" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"'"'"'../escape'"'"' is not a project type name"* && "$2" == *"STATUS=refused"* ]] && [ ! -e "$3" ] && ! grep -q "^esc" "$4"' \
        _ "$rc" "$out" "$SANDBOX/escape.sourced" "$WS/.agent/projects.local"
done
rm -rf "$WS/.agent/escape"

# ------------------------------------------------------------ remove ---
echo "TEST: --remove refuses live worktrees, then removes the line and the file, not the project"
mkdir -p "$PL/worktrees/issue-lambda-7"
out="$(reg "$WS" --remove lambda)"; rc=$?
check "refused while a worktree is live, naming it" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"live worktrees"* && "$2" == *"issue-lambda-7"* ]] && grep -q "^lambda " "$3"' _ "$rc" "$out" "$WS/.agent/projects.local"
rmdir "$PL/worktrees/issue-lambda-7" "$PL/worktrees"
: > "$STUB_LOG"
out="$(reg "$WS" --remove lambda)"; rc=$?
check "exit 0, STATUS=removed" [ "$rc" -eq 0 -a "$(status_of "$out")" = removed ]
check "no claude CLI call, and nothing written in the root" \
    bash -c '[ ! -s "$1" ] && [ ! -e "$2/$3" ] && [ -z "$(git -C "$2" status --porcelain)" ]' _ "$STUB_LOG" "$PL" "$SLJ"
check "the line and the settings file are gone; the content was printed" \
    bash -c '! grep -q "^lambda " "$1" && [ ! -e "$2" ] && [[ "$3" == *"    build=make"* ]]' _ "$WS/.agent/projects.local" "$(pfile "$WS" lambda)" "$out"
check "the project is left alone, and the output says so" \
    bash -c '[ -f "$1/Makefile" ] && [[ "$2" == *"left alone: the project at"* ]]' _ "$PL" "$out"
out="$(reg "$WS" --remove gamma --keep-settings)"; rc=$?
check "--keep-settings keeps the file" bash -c '[ "$1" -eq 0 ] && [ -f "$2" ] && ! grep -q "^gamma " "$3"' _ "$rc" "$(pfile "$WS" gamma)" "$WS/.agent/projects.local"
out="$(reg "$WS" --remove nosuch)"; rc=$?
check "removing an unregistered name exits 1" [ "$rc" -eq 1 ]

# ------------------------------------------------------------ interrupt ---
echo "TEST: an interrupt during the build rolls the registration back"
PT="$(make_proj tau)"
printf 'all:\n\t@echo BUILD_START:tau >> "$(REG_LOG)"\n\t@sleep 2\ntest:\n\t@echo\n' > "$PT/Makefile"
: > "$REG_LOG"
(
    unset CLAUDE_CONFIG_DIR
    cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
        AGENT_WORKSPACE_CLAUDE_BIN="$STUB" exec "$WS/.agent/scripts/register_project.sh" "$PT" > "$SANDBOX/int.out" 2>&1
) &
IPID=$!
for _ in $(seq 1 100); do grep -q BUILD_START:tau "$REG_LOG" && break; sleep 0.1; done
kill -TERM "$IPID" 2>/dev/null
wait "$IPID"; rc=$?
out="$(cat "$SANDBOX/int.out")"
check "exit 143, STATUS=refused, interrupted" bash -c '[ "$1" -eq 143 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"interrupted"* ]]' _ "$rc" "$out"
check "no registry line, no settings file" \
    bash -c '! grep -q "^tau " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" tau)"

echo "TEST: an interrupt on an adopted project keeps it, and says what the run already changed"
PTA="$(make_proj taua)"
printf 'all:\n\t@echo BUILD_START:taua >> "$(REG_LOG)"\n\t@sleep 2\ntest:\n\t@echo\n' > "$PTA/Makefile"
printf 'taua  single_project  %s\n' "$PTA" >> "$WS/.agent/projects.local"
printf 'build=make\ntest=make test\n' > "$(pfile "$WS" taua)"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
: > "$REG_LOG"
(
    unset CLAUDE_CONFIG_DIR
    cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
        AGENT_WORKSPACE_CLAUDE_BIN="$STUB" exec "$WS/.agent/scripts/register_project.sh" taua --set test=none > "$SANDBOX/int.out" 2>&1
) &
IPID=$!
for _ in $(seq 1 100); do grep -q BUILD_START:taua "$REG_LOG" && break; sleep 0.1; done
kill -TERM "$IPID" 2>/dev/null
wait "$IPID"; rc=$?
out="$(cat "$SANDBOX/int.out")"
check "exit 143, STATUS=NOT READY, never 'nothing is registered'" \
    bash -c '[ "$1" -eq 143 ] && [[ "$2" == *"STATUS=NOT READY"* && "$2" != *"nothing is registered"* ]]' _ "$rc" "$out"
check "says it stays registered and the settings file keeps the values written" \
    has "$out" "'taua' was already registered, so nothing is rolled back: it stays registered; its registry line is unchanged; its settings file keeps the values written above"
check "the line is kept byte for byte, and the settings file holds the --set value" \
    bash -c 'cmp -s "$1" "$2" && grep -qx "test=none" "$3"' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$(pfile "$WS" taua)"
reg "$WS" --remove taua >/dev/null

echo "TEST: a signal right after the registry rename still removes the line"
# mv renames the new registry into place, then the caller gets TERM: the
# trap runs before the run records that the line was written.
PSR="$(make_proj sigrn)"
rm -f "$SANDBOX/fault.once"
out="$(export FAULT_MODE=signal-after FAULT_ONCE="$SANDBOX/fault.once"; faulty mv projects.local "$WS" "$PSR")"; rc=$?
check "the signal arrived after the rename" [ -e "$SANDBOX/fault.once" ]
check "exit 143, STATUS=refused, nothing is registered" \
    bash -c '[ "$1" -eq 143 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"interrupted; nothing is registered"* ]]' _ "$rc" "$out"
check "no registry line, no settings file" \
    bash -c '! grep -q "^sigrn " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" sigrn)"

echo "TEST: an interrupt whose rollback cannot remove the line says so, never 'nothing is registered'"
PTL="$(make_proj taul)"
printf 'all:\n\t@echo BUILD_START:taul >> "$(REG_LOG)"\n\t@sleep 2\ntest:\n\t@echo\n' > "$PTL/Makefile"
rm -f "$SANDBOX/fault.arm"
: > "$REG_LOG"
(
    export FAULT_TOOL=mv FAULT_ON=projects.local FAULT_ARMED_BY="$SANDBOX/fault.arm"
    unset CLAUDE_CONFIG_DIR
    cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$FAULT_BIN:$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
        AGENT_WORKSPACE_CLAUDE_BIN="$STUB" exec "$WS/.agent/scripts/register_project.sh" "$PTL" > "$SANDBOX/int.out" 2>&1
) &
IPID=$!
for _ in $(seq 1 100); do grep -q BUILD_START:taul "$REG_LOG" && break; sleep 0.1; done
: > "$SANDBOX/fault.arm"
kill -TERM "$IPID" 2>/dev/null
wait "$IPID"; rc=$?
rm -f "$SANDBOX/fault.arm"
out="$(cat "$SANDBOX/int.out")"
check "exit 143, STATUS=NOT READY, never 'nothing is registered'" \
    bash -c '[ "$1" -eq 143 ] && [[ "$2" == *"STATUS=NOT READY"* && "$2" != *"nothing is registered"* ]]' _ "$rc" "$out"
check "the output and NEXT name the line left behind" \
    bash -c '[[ "$1" == *"the rollback could not undo everything; left: its registry line in "* && "$1" == *"NEXT=undo by hand what the rollback left (its registry line in "* ]]' _ "$out"
check "the settings file was still removed; the line is there, as reported" \
    bash -c 'grep -q "^taul " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" taul)"
reg "$WS" --remove taul >/dev/null

echo "TEST: a signal during a failure's rollback waits for the rollback to finish"
# The build arms the fault and fails; the rollback's registry rename then
# sends TERM to the run (signal-after, once), between the line and the
# settings file.
PSB="$(make_proj sigrb)"
printf 'all:\n\t@: > "$(FAULT_ARMED_BY)"\n\t@exit 3\ntest:\n\t@echo\n' > "$PSB/Makefile"
rm -f "$SANDBOX/fault.arm" "$SANDBOX/fault.once"
out="$(export FAULT_MODE=signal-after FAULT_ONCE="$SANDBOX/fault.once" FAULT_ARMED_BY="$SANDBOX/fault.arm"; faulty mv projects.local "$WS" "$PSB")"; rc=$?
check "the signal arrived during the rollback" bash -c '[ -e "$1" ] && [ -e "$2" ]' _ "$SANDBOX/fault.arm" "$SANDBOX/fault.once"
rm -f "$SANDBOX/fault.arm" "$SANDBOX/fault.once"
check "exit 1, STATUS=refused for the build failure, never 'nothing is registered'" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"adapter build failed"* && "$2" == *"STATUS=refused"* && "$2" != *"nothing is registered"* ]]' _ "$rc" "$out"
check "the rollback finished: no registry line, no settings file" \
    bash -c '! grep -q "^sigrb " "$1" && [ ! -e "$2" ] && [[ "$3" == *"removed the settings file"* ]]' _ "$WS/.agent/projects.local" "$(pfile "$WS" sigrb)" "$out"

echo "TEST: a second signal during an interrupt's rollback waits for the rollback to finish"
PTS="$(make_proj taus)"
printf 'all:\n\t@echo BUILD_START:taus >> "$(REG_LOG)"\n\t@sleep 2\ntest:\n\t@echo\n' > "$PTS/Makefile"
rm -f "$SANDBOX/fault.arm" "$SANDBOX/fault.once"
: > "$REG_LOG"
(
    export FAULT_TOOL=mv FAULT_ON=projects.local FAULT_ARMED_BY="$SANDBOX/fault.arm" FAULT_MODE=signal-after FAULT_ONCE="$SANDBOX/fault.once"
    unset CLAUDE_CONFIG_DIR
    cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$FAULT_BIN:$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
        AGENT_WORKSPACE_CLAUDE_BIN="$STUB" exec "$WS/.agent/scripts/register_project.sh" "$PTS" > "$SANDBOX/int.out" 2>&1
) &
IPID=$!
for _ in $(seq 1 100); do grep -q BUILD_START:taus "$REG_LOG" && break; sleep 0.1; done
: > "$SANDBOX/fault.arm"
kill -TERM "$IPID" 2>/dev/null
wait "$IPID"; rc=$?
check "the second signal arrived during the rollback" [ -e "$SANDBOX/fault.once" ]
rm -f "$SANDBOX/fault.arm" "$SANDBOX/fault.once"
out="$(cat "$SANDBOX/int.out")"
check "exit 143, STATUS=refused, interrupted, never 'stopped unexpectedly'" \
    bash -c '[ "$1" -eq 143 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"interrupted; nothing is registered"* && "$2" != *"stopped unexpectedly"* ]]' _ "$rc" "$out"
check "the rollback finished: no registry line, no settings file" \
    bash -c '! grep -q "^taus " "$1" && [ ! -e "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" taus)"

echo "TEST: an unexpected exit inside the rollback says it stopped part way, NOT READY, naming what it left"
# A sandbox copy of the script with an unset variable read in the rollback,
# after the registry line is removed and before the settings file is.
WSR="$(make_ws)"
sed -i.bak 's|^    if \[ "\$SETTINGS_WRITING" -eq 1 \] && \[ -n "\$SETTINGS_WRITTEN_SUM" \] \\$|    : "$REGISTER_TEST_UNSET_VARIABLE"\n&|' "$WSR/.agent/scripts/register_project.sh"
rm -f "$WSR/.agent/scripts/register_project.sh.bak"
check "the fault is in the sandbox copy's rollback" grep -q REGISTER_TEST_UNSET_VARIABLE "$WSR/.agent/scripts/register_project.sh"
PRP="$(make_proj rbpart 1 1 0)"   # its build fails
out="$(reg "$WSR" "$PRP")"; rc=$?
check "exit non-zero, STATUS=NOT READY, 'the rollback stopped part way'" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"the rollback stopped part way"* && "$2" == *"STATUS=NOT READY"* && "$2" != *"STATUS=refused"* ]]' _ "$rc" "$out"
check "the settings file it left is named on NEXT, and is there; the line is gone" \
    bash -c '[[ "$1" == *"NEXT="*"the settings file $2"* ]] && [ -e "$2" ] && ! grep -q "^rbpart " "$3"' _ "$out" "$(pfile "$WSR" rbpart)" "$WSR/.agent/projects.local"

echo "TEST: an unexpected exit inside the settings restore, after the rename, names the backup it left"
# A sandbox copy of the script with an unset variable read in
# restore_settings, after the backup is renamed onto the settings file and
# before the backup is removed: the file no longer matches this run's
# write, and the hidden backup is still in projects.d.
WSB="$(make_ws)"
sed -i.bak 's|^        if cp -p -- "\$SETTINGS_BACKUP" "\$tmp" && mv -f -- "\$tmp" "\$dest" && .*; then$|&\n            : "$REGISTER_TEST_UNSET_VARIABLE"|' "$WSB/.agent/scripts/register_project.sh"
rm -f "$WSB/.agent/scripts/register_project.sh.bak"
check "the fault is in the sandbox copy's restore_settings" grep -q REGISTER_TEST_UNSET_VARIABLE "$WSB/.agent/scripts/register_project.sh"
PRB="$(make_proj rbbak 1 1 0)"   # its build fails
mkdir -p "$WSB/.agent/projects.d"
printf 'build=make\ntest=make test\n' > "$(pfile "$WSB" rbbak)"
cp -p "$(pfile "$WSB" rbbak)" "$SANDBOX/rbbak.before"
out="$(reg "$WSB" "$PRB" --set test=none)"; rc=$?
BKB="$(find "$WSB/.agent/projects.d" -maxdepth 1 -name '.settings-backup.*' | head -1)"
check "exit non-zero, STATUS=NOT READY, 'the rollback stopped part way'" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"the rollback stopped part way"* && "$2" == *"STATUS=NOT READY"* && "$2" != *"STATUS=refused"* ]]' _ "$rc" "$out"
check "the settings file is back (the rename happened), the backup is still there" \
    bash -c 'cmp -s "$1" "$2" && [ -n "$3" ] && cmp -s "$3" "$2"' _ "$(pfile "$WSB" rbbak)" "$SANDBOX/rbbak.before" "$BKB"
check "the backup is named on NEXT, to remove once the settings file is right" \
    bash -c '[ -n "$2" ] && [[ "$(tail -n 4 <<< "$1" | grep "^NEXT=")" == *"the backup of the settings file'"'"'s content before this run, $2 (remove it once $3 is right)"* ]]' _ "$out" "$BKB" "$(pfile "$WSB" rbbak)"
rm -f "$BKB" "$SANDBOX/rbbak.before"

echo "TEST: an unexpected exit after the settings backup, before the write, removes the backup"
# A sandbox copy of the script with an unset variable read after
# backup_settings and before SETTINGS_WRITING=1: the settings file was never
# written, so the hidden backup only duplicates it and is this run's to remove.
WSW="$(make_ws)"
sed -i.bak 's|^    SETTINGS_WRITING=1$|    : "$REGISTER_TEST_UNSET_VARIABLE"\n&|' "$WSW/.agent/scripts/register_project.sh"
rm -f "$WSW/.agent/scripts/register_project.sh.bak"
check "the fault is in the sandbox copy, before the settings write" grep -q REGISTER_TEST_UNSET_VARIABLE "$WSW/.agent/scripts/register_project.sh"
PRW="$(make_proj rbwin)"
mkdir -p "$WSW/.agent/projects.d"
printf 'build=make\ntest=make test\n' > "$(pfile "$WSW" rbwin)"
cp -p "$(pfile "$WSW" rbwin)" "$SANDBOX/rbwin.before"
wleft() { find "$WSW/.agent/projects.d" -maxdepth 1 \( -name '.settings-backup.*' -o -name '.settings-restore.*' \); }
out="$(reg "$WSW" "$PRW" --set test=none)"; rc=$?
check "exit non-zero, STATUS=refused, saying it stopped unexpectedly" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"stopped unexpectedly"* && "$2" == *"STATUS=refused"* && "$2" != *"STATUS=NOT READY"* ]]' _ "$rc" "$out"
check "the settings file is byte for byte as before, no registry line, no backup or restore file left" \
    bash -c 'cmp -s "$1" "$2" && ! grep -q "^rbwin " "$3" && [ -z "$4" ]' _ "$(pfile "$WSW" rbwin)" "$SANDBOX/rbwin.before" "$WSW/.agent/projects.local" "$(wleft)"
out="$(faulty rm .settings-backup. "$WSW" "$PRW" --set test=none)"; rc=$?
BKW="$(wleft | head -1)"
check "the backup cannot be removed: a warning, and the backup named on NEXT" \
    bash -c '[ "$1" -ne 0 ] && [ -n "$3" ] && [[ "$2" == *"could not remove the backup"* && "$(tail -n 4 <<< "$2" | grep "^NEXT=")" == *"the backup of the settings file'"'"'s content before this run, $3 (remove it)"* ]]' _ "$rc" "$out" "$BKW"
check "the backup cannot be removed: the settings file is as before, the backup holds the same content" \
    bash -c 'cmp -s "$1" "$2" && cmp -s "$3" "$2"' _ "$(pfile "$WSW" rbwin)" "$SANDBOX/rbwin.before" "$BKW"
rm -f "$BKW" "$SANDBOX/rbwin.before"

echo "TEST: a failure whose rollback cannot remove the settings file names it on NEXT"
PRF="$(make_proj rmfa 1 1 0)"   # its build fails
out="$(faulty rm "projects.d/rmfa" "$WS" "$PRF")"; rc=$?
check "exit 1, STATUS=refused (the line is gone), the settings file named on NEXT" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"NEXT=undo by hand what the rollback left (the settings file $3)"* && "$2" != *"removed the settings file"* ]]' _ "$rc" "$out" "$(pfile "$WS" rmfa)"
check "no line; the settings file is there, as reported" \
    bash -c '! grep -q "^rmfa " "$1" && [ -f "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" rmfa)"
rm -f "$(pfile "$WS" rmfa)"

echo "TEST: --remove reports a settings file it could not remove, and a line it could not remove"
PRM="$(make_proj rmset)"
reg "$WS" "$PRM" >/dev/null
check "registered" grep -q "^rmset " "$WS/.agent/projects.local"
cp "$WS/.agent/projects.local" "$SANDBOX/reg.before"
: > "$STUB_LOG"
out="$(faulty mv projects.local "$WS" --remove rmset)"; rc=$?
check "the line cannot be written: refused, naming the hand removal" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"could not write the registry without"* && "$2" == *"NEXT=remove its line from"* && "$2" != *plugin* ]]' _ "$rc" "$out"
check "the line and the settings file are kept; no CLI call, nothing in the root" \
    bash -c 'cmp -s "$1" "$2" && [ -f "$3" ] && [ ! -s "$4" ] && [ ! -e "$5/.claude" ]' _ "$WS/.agent/projects.local" "$SANDBOX/reg.before" "$(pfile "$WS" rmset)" "$STUB_LOG" "$PRM"
out="$(faulty rm "projects.d/rmset" "$WS" --remove rmset)"; rc=$?
check "the settings file cannot be removed: exit 1, never STATUS=removed or 'removed the settings file'" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=removed, settings file left"* && "$2" == *"could not remove the settings file"* && "$2" != *"removed the settings file"* && "$2" != *$'"'"'\nSTATUS=removed\n'"'"'* ]]' _ "$rc" "$out"
check "the line is gone, the settings file is there, as reported" \
    bash -c '! grep -q "^rmset " "$1" && [ -f "$2" ]' _ "$WS/.agent/projects.local" "$(pfile "$WS" rmset)"
rm -f "$(pfile "$WS" rmset)"

echo "TEST: an unexpected exit after the run started rolls back and prints the last lines"
# A sandbox copy of the script with an unset variable read after step 1:
# set -u ends the run there, at no step's choice.
WSU="$(make_ws)"
sed -i.bak 's|^# 2\. The static gate\.$|: "$REGISTER_TEST_UNSET_VARIABLE"\n&|' "$WSU/.agent/scripts/register_project.sh"
rm -f "$WSU/.agent/scripts/register_project.sh.bak"
check "the fault is in the sandbox copy" grep -q REGISTER_TEST_UNSET_VARIABLE "$WSU/.agent/scripts/register_project.sh"
PUX="$(make_proj unx)"
out="$(reg "$WSU" "$PUX")"; rc=$?
check "a new registration: exit non-zero, STATUS=refused, saying it stopped unexpectedly" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"stopped unexpectedly"* && "$2" == *"STATUS=refused"* && "$2" == *"NAME=unx"* ]]' _ "$rc" "$out"
check "a new registration: rolled back, no line, no settings file" \
    bash -c '! grep -q "^unx " "$1" && [ ! -e "$2" ]' _ "$WSU/.agent/projects.local" "$(pfile "$WSU" unx)"
printf 'unx  single_project  %s\n' "$PUX" >> "$WSU/.agent/projects.local"
cp "$WSU/.agent/projects.local" "$SANDBOX/reg.before"
out="$(reg "$WSU" unx)"; rc=$?
check "an adopted project: exit non-zero, STATUS=NOT READY, kept and said so" \
    bash -c '[ "$1" -ne 0 ] && [[ "$2" == *"stopped unexpectedly"* && "$2" == *"STATUS=NOT READY"* && "$2" == *"nothing is rolled back"* ]] && cmp -s "$3" "$4"' _ "$rc" "$out" "$WSU/.agent/projects.local" "$SANDBOX/reg.before"

# ------------------------------------------------------- registry lock ---
LOCKF="$WS/.agent/projects.d/.registry.lock"
snap() { # <ws>: the registry and every file in projects.d, with checksums
    cksum < "$1/.agent/projects.local"
    (cd "$1/.agent/projects.d" && find . -type f -exec cksum {} + | sort)
}
if command -v flock >/dev/null 2>&1; then
    echo "TEST: a run against a held registry lock refuses, and neither writes nor removes anything"
    PLK="$(make_proj chi)"
    snap "$WS" > "$SANDBOX/snap.before"
    exec 7>>"$LOCKF"
    flock -x 7
    : > "$REG_LOG"; : > "$STUB_LOG"
    out="$(PROJECT_FILE_LOCK_WAIT=1 reg "$WS" "$PLK" 7>&-)"; rc=$?
    check "register: exit 1, STATUS=refused, naming the lock" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"holds the registry lock"* ]]' _ "$rc" "$out"
    out="$(PROJECT_FILE_LOCK_WAIT=1 reg "$WS" --remove nu 7>&-)"; rc=$?
    check "remove: exit 1, STATUS=refused, naming the lock" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"STATUS=refused"* && "$2" == *"holds the registry lock"* ]]' _ "$rc" "$out"
    exec 7>&-
    snap "$WS" > "$SANDBOX/snap.after"
    check "the registry and projects.d are byte for byte the same" cmp -s "$SANDBOX/snap.before" "$SANDBOX/snap.after"
    check "nothing ran: no build, no CLI call" bash -c '[ ! -s "$1" ] && [ ! -s "$2" ]' _ "$REG_LOG" "$STUB_LOG"

    echo "TEST: a run that waited for the lock checks under it, so a concurrent winner's settings file is kept"
    # The run blocks on the lock; meanwhile this test, as the winning run,
    # registers the same project. Checked before the lock, the waiting run
    # would still think the name free and its settings file its own, and
    # its rollback would delete the winner's file.
    PRC="$(make_proj kai)"
    exec 7>>"$LOCKF"
    flock -x 7
    (
        unset CLAUDE_CONFIG_DIR
        cd "$SANDBOX" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" STUB_LOG="$STUB_LOG" REG_LOG="$REG_LOG" \
            AGENT_WORKSPACE_CLAUDE_BIN="$STUB" PROJECT_FILE_LOCK_WAIT=30 \
            exec "$WS/.agent/scripts/register_project.sh" "$PRC" > "$SANDBOX/race.out" 2>&1
    ) 7>&- &
    RPID=$!
    for _ in $(seq 1 100); do pgrep -P "$RPID" -x flock >/dev/null && break; sleep 0.1; done
    printf 'kai  single_project  %s\n' "$PRC" >> "$WS/.agent/projects.local"
    printf 'build=make\ntest=make test\n' > "$(pfile "$WS" kai)"
    exec 7>&-
    wait "$RPID"; rc=$?
    out="$(cat "$SANDBOX/race.out")"
    check "the waiting run adopts the winner's registration: exit 0, nothing changed" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"STATUS=registered"* && "$2" == *"nothing changed"* ]]' _ "$rc" "$out"
    check "the winner's settings file is kept, byte for byte" [ "$(cat "$(pfile "$WS" kai)")" = $'build=make\ntest=make test' ]
    check "the winner's line is there once" [ "$(grep -c '^kai ' "$WS/.agent/projects.local")" -eq 1 ]
    reg "$WS" --remove kai >/dev/null
else
    echo "  SKIP: flock is not available (the registry lock needs it)"
fi

# ------------------------------------- a root the manifest tool set up ---
echo "TEST: a root the manifest tool set up, in no git repository (issue 503): type detected, the gate passes, no role= or distro="
# Its config.yaml is the tool's shape (the manifest, the layout, the
# distros: validate runs the real status, which reads it); its resolved
# files are written by the installed resolver (MR_PY, found above); each
# repo is a git clone of a local repository at <root>/<distro>/<layer>/src.
if [ -n "$MR_PY" ]; then
    TS="$(mktemp -d -p "$SANDBOX")"
    TROOT="$TS/tsys"
    for _n in pkg_u pkg_a; do
        mkdir -p "$TS/remote/$_n"
        gitq -C "$TS/remote/$_n" init --quiet -b main
        echo "$_n" > "$TS/remote/$_n/README"
        gitq -C "$TS/remote/$_n" add README
        gitq -C "$TS/remote/$_n" commit --quiet -m first
    done
    mkdir -p "$TROOT/.repos-manifest/resolved"
    printf 'format: 1\ndistros: [fakefox]\nlayers: [core]\nrepositories:\n  pkg_u:\n    type: git\n    url: file://%s\n    version: main\n  pkg_a:\n    type: git\n    url: file://%s\n    version: main\n    layer: core\n' \
        "$TS/remote/pkg_u" "$TS/remote/pkg_a" > "$TS/m.manifest.yaml"
    printf 'manifest: ../m.manifest.yaml\nlayout: distro-dirs\ndistros:\n  fakefox: {}\n' > "$TROOT/.repos-manifest/config.yaml"
    (cd "$TS" && "$MR_PY" -m repos_manifest.cli resolve --manifest m.manifest.yaml \
        --distro fakefox --out "$TROOT/.repos-manifest/resolved/fakefox" >/dev/null)
    gitq clone --quiet "file://$TS/remote/pkg_u" "$TROOT/fakefox/src/pkg_u"
    gitq clone --quiet "file://$TS/remote/pkg_a" "$TROOT/fakefox/core/src/pkg_a"
    check "precondition: the root is in no git repository" bash -c '! git -C "$1" rev-parse --git-dir >/dev/null 2>&1' _ "$TROOT"
    : > "$STUB_LOG"
    out="$(reg "$WS" "$TROOT")"; rc=$?
    check "exit 0, STATUS=registered" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
    check "type ros2_colcon detected from .repos-manifest/, no setup run" \
        bash -c '[[ "$(grep -E "^tsys[[:space:]]" "$1")" == "tsys  ros2_colcon  $2" ]] && [[ "$3" != *"== adapter --project tsys setup"* ]]' _ "$WS/.agent/projects.local" "$TROOT" "$out"
    check "the gate passed through the tool route's validate" \
        bash -c '[[ "$1" == *"OK: adapter validate passed"* && "$1" == *"VERIFY=pass"* ]]' _ "$out"
    check "the user-tier check accepts a session at the root" \
        bash -c '[[ "$1" == *"a session started at $2 has root '"'"'tsys'"'"'"* ]]' _ "$out" "$TROOT"
    check "no settings file, nothing written in the root, no CLI call" \
        bash -c '[ ! -e "$1" ] && [ ! -e "$2/configs" ] && [ ! -e "$2/.claude" ] && [ ! -s "$3" ]' _ "$(pfile "$WS" tsys)" "$TROOT" "$STUB_LOG"
    out="$(reg "$WS" --remove tsys)"
    echo "TEST: a root the tool set up that the adapter cannot use (nothing resolved) is refused and rolled back, with no setup"
    TBAD="$TS/tbad"
    mkdir -p "$TBAD/.repos-manifest/resolved"
    out="$(reg "$WS" "$TBAD")"; rc=$?
    check "exit 1, STATUS=refused, naming the next step" \
        bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *"holds nothing resolved for any distro yet"* && "$3" == *"cd $4 && "*"/repos-manifest sync"* && "$3" != *"--project tbad sync"* ]]' _ "$rc" "$(status_of "$out")" "$out" "$TBAD"
    check "rolled back, and setup was not run" \
        bash -c '! grep -q "^tbad " "$1" && [ ! -e "$2/configs" ] && [[ "$3" != *"== adapter --project tbad setup"* ]]' _ "$WS/.agent/projects.local" "$TBAD" "$out"
    echo "TEST: a dangling .repos-manifest link is typed ros2_colcon, as the adapter routes it, and refused, saying so"
    TDANGLE="$TS/tdangle"
    mkdir -p "$TDANGLE"
    ln -s "$TS/nowhere" "$TDANGLE/.repos-manifest"
    out="$(reg "$WS" "$TDANGLE")"; rc=$?
    check "exit 1, STATUS=refused, the link to nothing named, fixing or removing it the next step" \
        bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *".repos-manifest is a link to nothing"* && "$3" == *"Fix $4/.repos-manifest"* && "$3" == *"/repos-manifest init <manifest> --distro <distro> [--distro-dirs]"* && "$3" != *"/repos-manifest sync"* ]]' _ "$rc" "$(status_of "$out")" "$out" "$TDANGLE"
    check "rolled back" bash -c '! grep -q "^tdangle " "$1"' _ "$WS/.agent/projects.local"
    echo "TEST: a root the manifest tool set up with two distros, in no git repository, registers from the workspace: validate covers both"
    T2="$TS/t2"
    mkdir -p "$T2/.repos-manifest/resolved"
    printf 'format: 1\ndistros: [fakefox, fakefox2]\nlayers: [core]\nrepositories:\n  pkg_a:\n    type: git\n    url: file://%s\n    version: main\n    layer: core\n' \
        "$TS/remote/pkg_a" > "$TS/m2.manifest.yaml"
    printf 'manifest: ../m2.manifest.yaml\nlayout: distro-dirs\ndistros:\n  fakefox: {}\n  fakefox2: {}\n' > "$T2/.repos-manifest/config.yaml"
    for _d in fakefox fakefox2; do
        (cd "$TS" && "$MR_PY" -m repos_manifest.cli resolve --manifest m2.manifest.yaml \
            --distro "$_d" --out "$T2/.repos-manifest/resolved/$_d" >/dev/null)
        gitq clone --quiet "file://$TS/remote/pkg_a" "$T2/$_d/core/src/pkg_a"
    done
    out="$(reg "$WS" "$T2")"; rc=$?
    check "exit 0, STATUS=registered, its gate's adapter validate passed" \
        bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$3" == *"OK: adapter validate passed"* && "$3" == *"VERIFY=pass"* ]]' _ "$rc" "$(status_of "$out")" "$out"
    out="$(cd "$WS" && "$WS/.agent/scripts/adapter" --project t2 validate 2>&1)"; rc=$?
    check "validate from the workspace, as the gate runs it, covers both distros" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"for distro fakefox ("* && "$2" == *"for distro fakefox2 ("* ]]' _ "$rc" "$out"
    out="$(reg "$WS" --remove t2)"
    echo "TEST: after a refused, rolled-back registration of a root the real tool set up, the printed next step, run literally, fixes it"
    if command -v vcs >/dev/null 2>&1; then
        TR="$TS/treal"
        for _n in pkg_u pkg_a; do
            mkdir -p "$TS/rremote/$_n"
            gitq -C "$TS/rremote/$_n" init --quiet -b main
            echo "$_n" > "$TS/rremote/$_n/README"
            gitq -C "$TS/rremote/$_n" add README
            gitq -C "$TS/rremote/$_n" commit --quiet -m first
        done
        printf 'format: 1\ndistros: [fakefox]\nlayers: [core]\nrepositories:\n  pkg_u:\n    type: git\n    url: file://%s\n    version: main\n  pkg_a:\n    type: git\n    url: file://%s\n    version: main\n    layer: core\n' \
            "$TS/rremote/pkg_u" "$TS/rremote/pkg_a" > "$TS/mreal.manifest.yaml"
        mkdir -p "$TR"
        (cd "$TR" && "$WS/.venv/bin/repos-manifest" init ../mreal.manifest.yaml --distro-dirs --distro fakefox --yes >/dev/null 2>&1)
        check "precondition: the real tool set the root up" [ -f "$TR/.repos-manifest/resolved/fakefox/layers.txt" -a -d "$TR/fakefox/core/src/pkg_a" ]
        # Nothing resolved (an init cut short).
        rm -r "$TR/.repos-manifest/resolved/fakefox"
        out="$(reg "$WS" "$TR")"; rc=$?
        check "nothing resolved: refused and rolled back" \
            bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && ! grep -q "^treal " "$3"' _ "$rc" "$(status_of "$out")" "$WS/.agent/projects.local"
        _step="$(grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?' <<< "$out" | head -n1 || true)"
        check "nothing resolved: the step is the tool's sync in the root" [ "$_step" = "cd $TR && $WS/.venv/bin/repos-manifest sync" ]
        (cd "$SANDBOX" && bash -c "$_step" >/dev/null 2>&1); rc=$?
        check "nothing resolved: the step, run literally, exits 0" [ "$rc" -eq 0 ]
        out="$(reg "$WS" "$TR")"; rc=$?
        check "nothing resolved: registration then passes" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
        out="$(reg "$WS" --remove treal)"
        # A clone missing: validate's missing line (from the tool's status) at the gate.
        rm -rf "$TR/fakefox/core/src/pkg_a"
        out="$(reg "$WS" "$TR")"; rc=$?
        check "a clone missing: refused and rolled back, no adapter verb named" \
            bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && ! grep -q "^treal " "$3" && [[ "$4" == *"fakefox/core/src/pkg_a missing:"* && "$4" != *"--project treal sync"* ]]' _ "$rc" "$(status_of "$out")" "$WS/.agent/projects.local" "$out"
        _step="$(grep " missing: " <<< "$out" | grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?' | head -n1 || true)"
        check "a clone missing: the step is the tool's sync for fakefox in the root" \
            [ "$_step" = "cd $TR && $WS/.venv/bin/repos-manifest sync --distro fakefox" ]
        (cd "$SANDBOX" && bash -c "$_step" >/dev/null 2>&1); rc=$?
        check "a clone missing: the step, run literally, exits 0 and clones it" [ "$rc" -eq 0 -a -d "$TR/fakefox/core/src/pkg_a/.git" ]
        out="$(reg "$WS" "$TR")"; rc=$?
        check "a clone missing: registration then passes" [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
        out="$(reg "$WS" --remove treal)"
        echo "TEST: registration from a manifest with the real tool: a new root set up by init and registered in one call, nothing about the manifest recorded"
        TM="$TS/tman/mfnu"
        # The real vcs: the suite's vcs stub (in STUB_BIN) clones nothing.
        mkdir -p "$SANDBOX/bin-novcs"
        ln -sf "$STUB" "$SANDBOX/bin-novcs/claude"
        out="$(STUB_BIN="$SANDBOX/bin-novcs"; reg "$WS" "$TM" --manifest "$TS/mreal.manifest.yaml" --distro fakefox)"; rc=$?
        check "exit 0, STATUS=registered, the gate's validate passed" \
            bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$3" == *"OK: adapter validate passed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
        check "the line holds the name, the type and the path only" [ "$(line_of "$WS" mfnu)" = "mfnu  ros2_colcon  $TM" ]
        check "no settings file" [ ! -e "$(pfile "$WS" mfnu)" ]
        check "the tool set the root up flat, with no directory per distro (the default), its repos cloned" \
            [ -f "$TM/.repos-manifest/resolved/layers.txt" -a -d "$TM/core/src/pkg_a/.git" -a -d "$TM/src/pkg_u/.git" -a ! -e "$TM/fakefox" ]
        out="$(cd "$WS" && "$WS/.agent/scripts/adapter" --project mfnu validate 2>&1)"; rc=$?
        check "adapter validate passes on it" [ "$rc" -eq 0 ]
        out="$(reg "$WS" --remove mfnu)"
        TM2="$TS/tman/mfxi"
        out="$(STUB_BIN="$SANDBOX/bin-novcs"; reg "$WS" "$TM2" --manifest "$TS/mreal.manifest.yaml" --distro otherfox)"; rc=$?
        check "a distro the manifest does not list: refused by the tool's own message, rolled back" \
            bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *"otherfox"* && "$3" == *"adapter setup failed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
        check "nothing left: no line, no settings file, no root, no KEPT=" \
            bash -c '! grep -q "^mfxi " "$1" && [ ! -e "$2" ] && [ ! -e "$3" ] && [[ "$4" != *KEPT=* ]]' _ "$WS/.agent/projects.local" "$(pfile "$WS" mfxi)" "$TM2" "$out"
        echo "TEST: registration from a manifest file in a git repo with the real tool (issue 615): init reads it at the ref given, the root is set up and registered in one call"
        # A local git repo holds the manifest on a branch that is not its
        # default: its default branch has none, so only the ref passed
        # reaches the file.
        MREPO="$TS/sysrepo"
        mkdir -p "$MREPO"
        gitq -C "$MREPO" init --quiet -b main
        echo "no manifest here" > "$MREPO/README"
        gitq -C "$MREPO" add README
        gitq -C "$MREPO" commit --quiet -m first
        gitq -C "$MREPO" checkout --quiet -b field
        mkdir -p "$MREPO/sys"
        cp "$TS/mreal.manifest.yaml" "$MREPO/sys/m.yaml"
        gitq -C "$MREPO" add sys/m.yaml
        gitq -C "$MREPO" commit --quiet -m manifest
        gitq -C "$MREPO" checkout --quiet main
        TMG="$TS/tman/mfgit"
        out="$(STUB_BIN="$SANDBOX/bin-novcs"; reg "$WS" "$TMG" --manifest "file://$MREPO" --manifest-path sys/m.yaml --manifest-ref field --distro fakefox)"; rc=$?
        check "exit 0, STATUS=registered, the gate's validate passed" \
            bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$3" == *"OK: adapter validate passed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
        check "the line holds the name, the type and the path only; no settings file" \
            bash -c '[ "$1" = "mfgit  ros2_colcon  $2" ] && [ ! -e "$3" ]' _ "$(line_of "$WS" mfgit)" "$TMG" "$(pfile "$WS" mfgit)"
        check "the tool set the root up from the file at the ref given, its repos cloned" \
            [ -f "$TMG/.repos-manifest/resolved/layers.txt" -a -d "$TMG/core/src/pkg_a/.git" -a -d "$TMG/src/pkg_u/.git" ]
        out="$(reg "$WS" --remove mfgit)"
        out="$(reg "$WS" "$TMG")"; rc=$?
        check "removed, then registered again without the manifest's options: the root the tool set up passes" \
            [ "$rc" -eq 0 -a "$(status_of "$out")" = registered ]
        out="$(reg "$WS" --remove mfgit)"
        TMG2="$TS/tman/mfgit2"
        out="$(STUB_BIN="$SANDBOX/bin-novcs"; reg "$WS" "$TMG2" --manifest "file://$MREPO" --manifest-path sys/m.yaml --distro fakefox)"; rc=$?
        check "without --manifest-ref (the default branch has no such file): refused by the tool, nothing left" \
            bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" == *"adapter setup failed"* ]] && ! grep -q "^mfgit2 " "$4" && [ ! -e "$5" ]' _ "$rc" "$(status_of "$out")" "$out" "$WS/.agent/projects.local" "$TMG2"
    else
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
    fi
else
    if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ] || command -v repos-manifest >/dev/null 2>&1 || [ -n "${CI:-}" ] \
        || { [ -n "$_common" ] && [ -x "${_common%/.git}/.venv/bin/repos-manifest" ]; }; then
        fail "no python imports both yaml and repos_manifest, though the resolver is meant to be present here (${REPOS_MANIFEST_TEST_PYTHON:+REPOS_MANIFEST_TEST_PYTHON is $REPOS_MANIFEST_TEST_PYTHON; }install it with make install-repos-manifest from the main checkout)"
    else
        echo "  SKIPPED: no python imports both yaml and repos_manifest; install the tool (make install-repos-manifest)"
    fi
fi

# ------------------------------------------------------- linked worktree ---
echo "TEST: refused from a linked worktree of the workspace"
gitq -C "$WS" worktree add --quiet "$SANDBOX/ws-linked" 2>/dev/null
out="$(reg "$SANDBOX/ws-linked" "$(make_proj sigma)")"; rc=$?
check "exit 1, naming the main checkout's copy" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"refusing to run from a linked worktree"* && "$2" == *"$3/.agent/scripts/register_project.sh"* ]]' _ "$rc" "$out" "$(cd "$WS" && pwd -P)"
out="$(detect "$SANDBOX/ws-linked" "$D/mk")"; rc=$?
check "--detect still works there (read-only)" [ "$rc" -eq 0 -a "$out" = $'build=make\ntest=make test' ]
gitq -C "$WS" worktree remove --force "$SANDBOX/ws-linked" 2>/dev/null

uninstall_ut "$WS"

echo ""
echo "test_register_project: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
