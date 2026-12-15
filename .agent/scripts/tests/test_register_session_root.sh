#!/usr/bin/env bash
# Tests for .agent/scripts/register_session_root.sh (#466, ADR-0021): a
# session started in a folder that is not registered registers that
# folder, and only that folder, through register_project.sh --skip-run.
# Covered: the registration itself (registry line, settings file, nothing
# in the folder, no build or test run, ~/.claude untouched), the dry run,
# each refusal (already registered, with --set; inside a registered root;
# over a registered root; inside or over the workspace; not the top of
# its repository; a linked worktree; a name already registered; a name
# that is not a valid project name; usage), a folder with no build command
# (refused until --set), the dry run's commands passed back as --set
# (written even after the folder changes), a folder of a type that reads
# no build or test command (registered with no --set; --set for them
# refused), a folder in no git repository
# (the named gap: refused and rolled back), a copy of the
# script in a linked worktree of the workspace (it registers in the main
# checkout), and that the script is not promoted to the user tier.
#
# Every fixture is synthetic: a sandbox workspace (a git repository with
# copies of the real scripts and project types), sandbox folders built
# here, and HOME redirected to the sandbox. No real checkout, registry or
# ~/.claude is touched.
#
# Run: bash .agent/scripts/tests/test_register_session_root.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): what
# this suite runs or copies through other scripts, farther from it than
# suites_for_files.sh follows on its own.
# covers: .claude-plugin/plugin.json
# covers: .agent/project_types/ros2_colcon/unused_settings
# covers: .agent/project_types/single_project/unused_settings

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

SANDBOX="$(mktemp -d)"
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

HOMEDIR="$SANDBOX/home"
mkdir -p "$HOMEDIR"
# A claude stub that records any call: registration from a project
# session must never run the installer.
STUB_BIN="$SANDBOX/bin"
STUB_LOG="$SANDBOX/claude-stub.log"
mkdir -p "$STUB_BIN"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$STUB_LOG" > "$STUB_BIN/claude"
chmod +x "$STUB_BIN/claude"
# The fixtures' build and test targets append here; none may run.
REG_LOG="$SANDBOX/reg.log"
: > "$REG_LOG"

# A sandbox workspace: a git repository (its own main checkout) holding
# copies of the real scripts, project types and user-tier files.
WS="$SANDBOX/wsbox/ws"
mkdir -p "$WS/.agent"
cp -r "$REAL_ROOT/.agent/scripts" "$WS/.agent/scripts"
rm -rf "$WS/.agent/scripts/tests"
cp -r "$REAL_ROOT/.agent/project_types" "$WS/.agent/project_types"
cp "$REAL_ROOT/.agent/user_tier_scripts.txt" "$WS/.agent/"
cp -r "$REAL_ROOT/.claude" "$WS/.claude"
cp -r "$REAL_ROOT/.claude-plugin" "$WS/.claude-plugin"
rm -f "$WS/.claude/settings.local.json"
printf '.agent/projects.local\n.agent/projects.d/\n.agent/project_config.sh\n.agent/scratchpad/\n.claude/settings.local.json\n' > "$WS/.gitignore"
gitq -C "$WS" init --quiet
gitq -C "$WS" add -A
gitq -C "$WS" commit --quiet -m sandbox
REGISTRY="$WS/.agent/projects.local"
pfile() { echo "$WS/.agent/projects.d/$1"; }
line_of() { grep -E "^$1[[:space:]]" "$REGISTRY" 2>/dev/null; }
status_of() { sed -n 's/^STATUS=//p' <<< "$1" | tail -1; }
reg_snapshot() { # the registry, then each settings file's name and content
    local f
    cat "$REGISTRY" 2>/dev/null
    for f in "$WS/.agent/projects.d"/*; do
        [ -f "$f" ] && { echo "-- ${f##*/}"; cat "$f"; }
    done
}

# A git folder with a Makefile whose build and test append to $REG_LOG.
# make_proj <parent dir> <name> [with Makefile? 1|0] → its path.
make_proj() {
    local dir="$1/$2" with_mk="${3:-1}"
    mkdir -p "$dir"
    if [ "$with_mk" -eq 1 ]; then
        printf 'all:\n\t@echo BUILD_RAN:%s >> "$(REG_LOG)"\ntest:\n\t@echo TEST_RAN:%s >> "$(REG_LOG)"\n' "$2" "$2" > "$dir/Makefile"
    else
        echo "notes" > "$dir/README"
    fi
    gitq -C "$dir" init --quiet
    gitq -C "$dir" add -A
    gitq -C "$dir" commit --quiet -m init
    gitq -C "$dir" remote add origin "git@example.invalid:someone/$2.git"
    echo "$dir"
}

# Run the script (default: the sandbox workspace's copy) from <dir>, as a
# session started there would.
rsr() { # <dir> [args...]
    local dir="$1"
    shift
    (
        unset CLAUDE_CONFIG_DIR
        cd "$dir" && HOME="$HOMEDIR" PATH="$STUB_BIN:$PATH" REG_LOG="$REG_LOG" \
            AGENT_WORKSPACE_CLAUDE_BIN="$STUB_BIN/claude" \
            "${RSR_SCRIPT:-$WS/.agent/scripts/register_session_root.sh}" "$@" 2>&1
    )
}

P="$SANDBOX/src"
mkdir -p "$P"

# ------------------------------------------------------------ not promoted ---
echo "TEST: the script is not promoted to the user tier"
if grep -v '^[[:space:]]*#' "$REAL_ROOT/.agent/user_tier_scripts.txt" | grep -qF 'register_session_root.sh'; then
    fail "register_session_root.sh is listed in .agent/user_tier_scripts.txt (each call must ask for permission)"
else
    pass "no manifest line, so no allow-rule: each call asks for permission"
fi
check "the manifest's never-promoted comment names it" \
    grep -q '^#.*register_session_root\.sh' "$REAL_ROOT/.agent/user_tier_scripts.txt"
check "the script has no user-tier marker" \
    bash -c '! grep -q "user-tier: \(inert\|guarded-by\)" "$1"' _ "$REAL_ROOT/.agent/scripts/register_session_root.sh"

# ------------------------------------------------------------- dry run ---
echo "TEST: a dry run shows what registration would write and writes nothing"
ALPHA="$(make_proj "$P" alpha)"
out="$(rsr "$ALPHA" --dry-run)"; rc=$?
check "exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = "dry-run" ]
check "names the registry line it would add, with the folder's absolute path" has "$out" "would add the registry line: alpha  single_project  $ALPHA"
check "names the detected build and test commands" bash -c '[[ "$1" == *"build=make"* && "$1" == *"test=make test"* ]]' _ "$out"
check "says the build and test are not run" has "$out" "would not run:"
check "no registry and no settings file written" [ ! -e "$REGISTRY" -a ! -e "$(pfile alpha)" ]

# ------------------------------------------------------------- register ---
echo "TEST: an unregistered git folder registers itself"
out="$(rsr "$ALPHA")"; rc=$?
check "exit 0, registered with the build and test not run" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == registered,*"not run" ]]' _ "$rc" "$(status_of "$out")"
check "the registry holds its line, with its absolute path" bash -c '[[ "$1" == "alpha  single_project  $2" ]]' _ "$(line_of alpha)" "$ALPHA"
check "its settings file holds the detected commands" \
    bash -c 'grep -qx "build=make" "$1" && grep -qx "test=make test" "$1"' _ "$(pfile alpha)"
check "nothing was written into the folder" [ -z "$(git -C "$ALPHA" status --porcelain)" ]
check "neither the build nor the test ran" [ ! -s "$REG_LOG" ]
check "the installer never ran, and the sandbox ~/.claude was not created" [ ! -e "$STUB_LOG" -a ! -e "$HOMEDIR/.claude" ]

# ------------------------------------------------------------- refusals ---
echo "TEST: an already registered folder is refused before register_project.sh, --set included"
before="$(cat "$(pfile alpha)")"
snap="$(reg_snapshot)"
out="$(rsr "$ALPHA" --set build=x)"; rc=$?
check "exit 1, saying it is already registered" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"already registered as '"'"'alpha'"'"'"* ]]' _ "$rc" "$out"
check "its settings file is unchanged (no adoption writes --set)" [ "$(cat "$(pfile alpha)")" = "$before" ]
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]
check "register_project.sh was never reached (no STATUS line)" bash -c '! grep -q "^STATUS=" <<< "$1"' _ "$out"

echo "TEST: a folder inside a registered root is refused"
mkdir -p "$ALPHA/sub"
out="$(rsr "$ALPHA/sub")"; rc=$?
check "a subdirectory: exit 1, naming the root" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"inside the registered root of '"'"'alpha'"'"'"* ]]' _ "$rc" "$out"
NESTED="$(make_proj "$ALPHA" nested)"
out="$(rsr "$NESTED")"; rc=$?
check "a git repository nested in the root: exit 1, the same refusal" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"inside the registered root of '"'"'alpha'"'"'"* ]]' _ "$rc" "$out"
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: a folder over a registered root or the workspace is refused"
out="$(rsr "$P")"; rc=$?
check "the parent of a registered root: exit 1" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"registered root of '"'"'alpha'"'"' ($3) lies inside it"* ]]' _ "$rc" "$out" "$ALPHA"
out="$(rsr "$SANDBOX/wsbox")"; rc=$?
check "the parent of the workspace checkout: exit 1" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"workspace checkout"*"lies inside it"* ]]' _ "$rc" "$out"
out="$(rsr "$SANDBOX")"; rc=$?
check "a home-like folder holding both: exit 1" [ "$rc" -eq 1 ]
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: the workspace checkout, a folder in it, and a worktree of it are refused"
out="$(rsr "$WS")"; rc=$?
check "the workspace: exit 1" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"in the workspace checkout"* ]]' _ "$rc" "$out"
out="$(rsr "$WS/.agent")"; rc=$?
check "a folder in the workspace: exit 1" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"in the workspace checkout"* ]]' _ "$rc" "$out"
gitq -C "$WS" worktree add --quiet "$SANDBOX/ws-linked" 2>/dev/null
out="$(rsr "$SANDBOX/ws-linked")"; rc=$?
check "a linked worktree of the workspace elsewhere: exit 1" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"in the workspace checkout"* ]]' _ "$rc" "$out"
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: a folder that is not the top of its git repository, or a linked worktree, is refused"
BETA="$(make_proj "$P" beta)"
mkdir -p "$BETA/docs"
out="$(rsr "$BETA/docs")"; rc=$?
check "a subdirectory of an unregistered repository: exit 1, naming its top" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"not at its top; start the session at $3"* ]]' _ "$rc" "$out" "$BETA"
gitq -C "$BETA" worktree add --quiet "$SANDBOX/beta-wt" 2>/dev/null
out="$(rsr "$SANDBOX/beta-wt")"; rc=$?
check "a linked worktree: exit 1, naming the main checkout" bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"linked worktree"*"$3"* ]]' _ "$rc" "$out" "$BETA"
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: a name already registered is refused, pointing at registration from the workspace"
mkdir -p "$SANDBOX/other"
DUP="$(make_proj "$SANDBOX/other" alpha)"
out="$(rsr "$DUP")"; rc=$?
check "exit 1, naming the registered path and register_project.sh --name" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"the name '"'"'alpha'"'"' is already registered, at $3"* && "$2" == *"register_project.sh $4 --name <name>"* ]]' _ "$rc" "$out" "$ALPHA" "$DUP"
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: a folder whose name is not a valid project name is refused, pointing at registration from the workspace"
for bad in "sp ace" "tool.sh"; do
    BAD="$(make_proj "$SANDBOX/other" "$bad")"
    out="$(rsr "$BAD")"; rc=$?
    check "'$bad': exit 1, naming the name rule and register_project.sh --name" \
        bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"its name '"'"'$3'"'"' is not a valid project name"* && "$2" == *"register_project.sh $4 --name <name>"* ]]' _ "$rc" "$out" "$bad" "$BAD"
    check "'$bad': register_project.sh was never reached (no STATUS line)" bash -c '! grep -q "^STATUS=" <<< "$1"' _ "$out"
done
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

echo "TEST: usage errors write nothing"
for args in "$BETA" "--install-user-tier" "--name x" "--set install=x" "--set build=" "--set build=x --set build=y" "--set"; do
    # shellcheck disable=SC2086  # each case is a word list
    out="$(rsr "$BETA" $args)"; rc=$?
    check "'$args': exit 2" [ "$rc" -eq 2 ]
done
check "the registry is unchanged" [ "$(reg_snapshot)" = "$snap" ]

# ------------------------------------------------ build and test commands ---
echo "TEST: a folder with no detectable build is refused until --set gives one"
GAMMA="$(make_proj "$P" gamma 0)"
out="$(rsr "$GAMMA" --dry-run)"; rc=$?
check "the dry run says no build command was detected (on its output, 2>&1)" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"no build command detected"* ]]' _ "$rc" "$out"
out="$(rsr "$GAMMA")"; rc=$?
check "the real run is refused by the gate and rolled back" \
    bash -c '[ "$1" -eq 1 ] && [ -z "$(grep -E "^gamma[[:space:]]" "$2")" ] && [ ! -e "$3" ]' _ "$rc" "$REGISTRY" "$(pfile gamma)"
out="$(rsr "$GAMMA" --set build=none --set "test=none")"; rc=$?
check "with --set build=none --set test=none it registers" \
    bash -c '[ "$1" -eq 0 ] && [ -n "$(grep -E "^gamma[[:space:]]" "$2")" ] && grep -qx "build=none" "$3" && grep -qx "test=none" "$3"' _ "$rc" "$REGISTRY" "$(pfile gamma)"

echo "TEST: a --set value with a blank reaches register_project.sh as one argument"
DELTA="$(make_proj "$P" delta 0)"
out="$(rsr "$DELTA" --set "build=make all" --set "test=make test")"; rc=$?
check "registered, the command kept whole" \
    bash -c '[ "$1" -eq 0 ] && grep -qx "build=make all" "$2"' _ "$rc" "$(pfile delta)"

echo "TEST: the dry run's commands passed as --set are what the real run writes, whatever the folder holds by then"
ZETA="$(make_proj "$P" zeta)"
out="$(rsr "$ZETA" --dry-run)"; rc=$?
# Each line is "    <key>=<command>    (detected (<file>))".
zb="$(sed -n 's/^    build=\(.*\)    (detected .*$/\1/p' <<< "$out")"
zt="$(sed -n 's/^    test=\(.*\)    (detected .*$/\1/p' <<< "$out")"
check "the dry run lists build= and test= lines to copy" [ "$rc" -eq 0 -a "$zb" = "make" -a "$zt" = "make test" ]
# The folder changes between the dry run and the real run: detection
# would now propose cargo build and cargo test.
printf '[package]\nname = "zeta"\n' > "$ZETA/Cargo.toml"
rm "$ZETA/Makefile"
out="$(rsr "$ZETA" --set "build=$zb" --set "test=$zt")"; rc=$?
check "registered, with exactly the dry run's commands" \
    bash -c '[ "$1" -eq 0 ] && grep -qx "build=make" "$2" && grep -qx "test=make test" "$2"' _ "$rc" "$(pfile zeta)"

echo "TEST: a folder of a type that reads no build or test command registers with no --set, and --set for them is refused"
# A sandbox multi-repository workspace folder: configs/manifest makes its
# type ros2_colcon, whose tool owns build and test (required_commands=none).
# One layer with no repositories, set up, so the static gate passes.
COLC="$P/eta"
mkdir -p "$COLC/configs/manifest/repos" "$COLC/layers/main/l1_ws/src"
printf 'l1\n' > "$COLC/configs/manifest/layers.txt"
printf 'distro: fakefox\n' > "$COLC/configs/manifest/bootstrap.yaml"
printf 'repositories:\n' > "$COLC/configs/manifest/repos/l1.repos"
gitq -C "$COLC" init --quiet
gitq -C "$COLC" add -A
gitq -C "$COLC" commit --quiet -m init
out="$(rsr "$COLC" --dry-run)"; rc=$?
check "first dry run: exit 0, its type, nothing to write and no note: line (the --set list stays empty)" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"would add the registry line: eta  ros2_colcon  $3"* && "$2" == *"no settings file (nothing to write)"* ]] && ! grep -q "^note:" <<< "$2"' _ "$rc" "$out" "$COLC"
out="$(rsr "$COLC" --dry-run --set build=none --set test=none)"; rc=$?
check "--set build=none is refused for it, naming the key and the type" \
    bash -c '[ "$1" -eq 1 ] && [ "$(sed -n "s/^STATUS=//p" <<< "$2" | tail -1)" = refused ] && [[ "$2" == *"'"'"'build'"'"' is not read for project '"'"'eta'"'"' (type ros2_colcon)"* ]]' _ "$rc" "$out"
out="$(rsr "$COLC" --dry-run)"; rc=$?
check "second dry run with the empty list: exit 0, STATUS=dry-run" [ "$rc" -eq 0 -a "$(status_of "$out")" = "dry-run" ]
out="$(rsr "$COLC")"; rc=$?
# The type runs no build or test at registration (run=none), so the
# status is a plain "registered", with no "not run" part.
check "the real call with no --set registers it: STATUS=registered, its line in the registry" \
    bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$(grep -E "^eta[[:space:]]" "$3")" == "eta  ros2_colcon  $4"* ]]' _ "$rc" "$(status_of "$out")" "$REGISTRY" "$COLC"
check "no settings file written for it" [ ! -e "$(pfile eta)" ]
out="$("$WS/.agent/scripts/session_root.sh" --dir "$COLC" 2>&1)"; rc=$?
check "session_root.sh now resolves it: type=project, project=eta" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"type=project"* && "$2" == *"project=eta"* ]]' _ "$rc" "$out"

# ------------------------------------------------------------- no git ---
echo "TEST: a folder in no git repository: the dry run looks clean, the real run is refused and rolled back (the named gap)"
PLAIN="$SANDBOX/plain/notes"
mkdir -p "$PLAIN"
printf 'all:\n\t@echo BUILD_RAN:plain >> "$(REG_LOG)"\ntest:\n\t@echo TEST_RAN:plain >> "$(REG_LOG)"\n' > "$PLAIN/Makefile"
out="$(rsr "$PLAIN" --dry-run)"; rc=$?
check "dry run: exit 0" [ "$rc" -eq 0 ]
out="$(rsr "$PLAIN")"; rc=$?
check "real run: exit 1, not a git repository" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"not a git repository"* ]]' _ "$rc" "$out"
check "rolled back: no registry line, no settings file" \
    bash -c '[ -z "$(grep -E "^notes[[:space:]]" "$1")" ] && [ ! -e "$2" ]' _ "$REGISTRY" "$(pfile notes)"

# ------------------------------------------- registration from a manifest ---
echo "TEST: --manifest and its options are passed to register_project.sh; a folder holding only .claude/ counts as empty (issue 503 part 2)"
# A stub manifest tool in the sandbox workspace: records where it ran and
# its arguments, makes .repos-manifest/resolved/ with nothing resolved and
# exits 0, so the gate then refuses the root (the real tool's run is below);
# --version prints the adapter's floor (its version check), not logged.
mkdir -p "$WS/.venv/bin"
MSTUB_LOG="$SANDBOX/mtool.log"
printf '#!/usr/bin/env bash\n[ "${1:-}" = --version ] && { echo 0.1.0; exit 0; }\necho "INIT_IN:$(pwd -P) ARGS:$*" >> "%s"\nmkdir -p .repos-manifest/resolved\nexit 0\n' "$MSTUB_LOG" > "$WS/.venv/bin/repos-manifest"
chmod +x "$WS/.venv/bin/repos-manifest"
MDIR="$SANDBOX/manifests"
mkdir -p "$MDIR"
printf 'format: 1\ndistros: [fakefox]\nrepositories: {}\n' > "$MDIR/m.yaml"
EMPTY="$SANDBOX/fresh/kappa"
mkdir -p "$EMPTY/.claude"
echo '{}' > "$EMPTY/.claude/settings.local.json"
snap="$(reg_snapshot)"
out="$(rsr "$EMPTY" --dry-run --manifest "$MDIR/m.yaml" --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/)"; rc=$?
check "dry run: exit 0, the line without role= or distro=, the init it would run" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"would add the registry line: kappa  ros2_colcon  $3"$'"'"'\n'"'"'* && "$2" == *"init $4 --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --yes"* ]]' \
    _ "$rc" "$out" "$EMPTY" "$MDIR/m.yaml"
check "dry run: nothing written, the tool not run" [ "$(reg_snapshot)" = "$snap" -a ! -e "$MSTUB_LOG" ]
out="$(rsr "$EMPTY" --dry-run --manifest "$MDIR/m.yaml" --distro fakefox --distro-dirs)"; rc=$?
check "dry run with --distro-dirs (issue 625): passed through, the init it would run has it" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"init $3 --distro-dirs --distro fakefox --yes"* ]]' _ "$rc" "$out" "$MDIR/m.yaml"
check "dry run with --distro-dirs: nothing written, the tool not run" [ "$(reg_snapshot)" = "$snap" -a ! -e "$MSTUB_LOG" ]
out="$(rsr "$EMPTY" --manifest "$MDIR/m.yaml" --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/)"; rc=$?
check "the real call: the folder holding only .claude/ is set up, init run in it with every option" \
    [ "$(cat "$MSTUB_LOG" 2>/dev/null)" = "INIT_IN:$EMPTY ARGS:init $MDIR/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --yes" ]
check "the stub's root fails the gate: refused and rolled back, the folder (which existed) not on KEPT=" \
    bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [[ "$3" != *KEPT=* ]] && [ "$4" = "$5" ]' _ "$rc" "$(status_of "$out")" "$out" "$(reg_snapshot)" "$snap"
check "the next step is the tool's sync, then the same register_project.sh command without the manifest's options" \
    has "$out" "cd $EMPTY && $WS/.venv/bin/repos-manifest sync --distro fakefox when the sync did not finish, then re-run the same register_project.sh command without --manifest, --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from"
rm -f "$MSTUB_LOG"
OTHER="$SANDBOX/fresh/lambda"
mkdir -p "$OTHER/.claude"
echo notes > "$OTHER/notes.txt"
out="$(rsr "$OTHER" --manifest "$MDIR/m.yaml" --distro fakefox)"; rc=$?
check "a folder holding anything but .claude/: refused, nothing written, the tool not run" \
    bash -c '[ "$1" -eq 1 ] && [[ "$2" == *"holds files already"* ]] && [ "$6" = "$3" ] && [ ! -e "$4" ] && [ "$(ls -A "$5" | tr "\n" " ")" = ".claude notes.txt " ]' \
    _ "$rc" "$out" "$snap" "$MSTUB_LOG" "$OTHER" "$(reg_snapshot)"
for args in "--distro fakefox" "--distro-dirs" "--role dev" "--with g" "--fetch-from p" "--manifest" "--manifest $MDIR/m.yaml" \
            "--manifest-path m.yaml --distro fakefox" "--manifest-ref main --distro fakefox" "--manifest-path"; do
    # shellcheck disable=SC2086  # each case is a word list
    out="$(rsr "$OTHER" $args)"; rc=$?
    check "'$args': a usage error, exit 2, nothing written" [ "$rc" -eq 2 -a "$(reg_snapshot)" = "$snap" ]
done
out="$(rsr "$OTHER" --manifest-path m.yaml --manifest-ref main --distro fakefox)"
check "--manifest-path and --manifest-ref without --manifest: the error names them" \
    has "$out" "register_session_root: --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from go with --manifest"
# A value that is or holds the word --manifest is no --manifest option
# (issue 618 item 5, 613 item 1): the check reads the options, not the
# flattened list of options and values.
out="$(rsr "$OTHER" --distro --manifest)"; rc=$?
check "--distro --manifest (the word as --distro's value): exit 2, the error names the pairing, nothing written" \
    bash -c '[ "$1" -eq 2 ] && [[ "$2" == *"register_session_root: --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from go with --manifest"* ]] && [ "$3" = "$4" ]' \
    _ "$rc" "$out" "$(reg_snapshot)" "$snap"
out="$(rsr "$OTHER" --fetch-from "x --manifest y")"; rc=$?
check "--fetch-from 'x --manifest y' (the word inside a value): exit 2, the error names the pairing, nothing written" \
    bash -c '[ "$1" -eq 2 ] && [[ "$2" == *"register_session_root: --manifest-path, --manifest-ref, --distro, --distro-dirs, --role, --with and --fetch-from go with --manifest"* ]] && [ "$3" = "$4" ]' \
    _ "$rc" "$out" "$(reg_snapshot)" "$snap"

echo "TEST: --manifest-path and --manifest-ref are passed to register_project.sh as given (issue 615)"
GROOT="$SANDBOX/fresh/mu"
mkdir -p "$GROOT/.claude"
rm -f "$MSTUB_LOG"
out="$(rsr "$GROOT" --dry-run --manifest "https://user:secret@example.invalid/sys.git" --manifest-path sys/m.yaml --manifest-ref field --distro fakefox)"; rc=$?
check "dry run: exit 0, the git-form init with the URL masked, the password nowhere, the tool not run" \
    bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"init https://***@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --yes"* && "$2" != *secret* ]] && [ ! -e "$3" ]' \
    _ "$rc" "$out" "$MSTUB_LOG"
check "dry run: nothing written" [ "$(reg_snapshot)" = "$snap" ]
out="$(rsr "$GROOT" --manifest gh:org/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox)"; rc=$?
check "the real call: init run in the folder holding only .claude/, with the location, the path and the ref as given" \
    [ "$(cat "$MSTUB_LOG" 2>/dev/null)" = "INIT_IN:$GROOT ARGS:init gh:org/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --yes" ]
check "the stub's root fails the gate: refused and rolled back" \
    bash -c '[ "$1" -eq 1 ] && [ "$2" = refused ] && [ "$3" = "$4" ]' _ "$rc" "$(status_of "$out")" "$(reg_snapshot)" "$snap"
rm -f "$MSTUB_LOG"
rm -f "$WS/.venv/bin/repos-manifest"

# ------------------------------------- a root the manifest tool set up ---
echo "TEST: a root the manifest tool set up, in no git repository, registers from its own session (issue 503)"
# Its resolved files are written by the installed resolver (its own
# repository since #675), run by REPOS_MANIFEST_TEST_PYTHON when set (the
# nightly check's), else the first python that imports it and yaml (the
# main checkout's venv, which the adapter runs, then the python of a
# repos-manifest on PATH, else python3); with none, a failure where the resolver is meant to be present
# (that variable set, a repos-manifest on PATH, the main checkout's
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
    # The gate's validate runs the tool's status, from the workspace's
    # .venv/bin/repos-manifest (the installed tool) with python3 beside
    # it, as make install-repos-manifest installs them; the root's
    # config.yaml is the tool's shape, and its repo a clone of a local one.
    mkdir -p "$WS/.venv/bin"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$WS/.venv/bin/repos-manifest"
    chmod +x "$WS/.venv/bin/repos-manifest"
    ln -sf "$MR_PY" "$WS/.venv/bin/python3"
    TS="$SANDBOX/toolsys"
    TROOT="$TS/tsys"
    mkdir -p "$TS/remote/pkg_a"
    gitq -C "$TS/remote/pkg_a" init --quiet -b main
    echo pkg_a > "$TS/remote/pkg_a/README"
    gitq -C "$TS/remote/pkg_a" add README
    gitq -C "$TS/remote/pkg_a" commit --quiet -m first
    mkdir -p "$TROOT/.repos-manifest/resolved"
    printf 'format: 1\ndistros: [fakefox]\nlayers: [core]\nrepositories:\n  pkg_a:\n    type: git\n    url: file://%s\n    version: main\n    layer: core\n' "$TS/remote/pkg_a" > "$TS/m.manifest.yaml"
    printf 'manifest: ../m.manifest.yaml\nlayout: distro-dirs\ndistros:\n  fakefox: {}\n' > "$TROOT/.repos-manifest/config.yaml"
    (cd "$TS" && "$MR_PY" -m repos_manifest.cli resolve --manifest m.manifest.yaml \
        --distro fakefox --out "$TROOT/.repos-manifest/resolved/fakefox" >/dev/null)
    gitq clone --quiet "file://$TS/remote/pkg_a" "$TROOT/fakefox/core/src/pkg_a"
    check "precondition: the root is in no git repository" bash -c '! git -C "$1" rev-parse --git-dir >/dev/null 2>&1' _ "$TROOT"
    out="$(rsr "$TROOT")"; rc=$?
    check "the real call registers it: STATUS=registered, type ros2_colcon from .repos-manifest/" \
        bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$(grep -E "^tsys[[:space:]]" "$3")" == "tsys  ros2_colcon  $4" ]]' _ "$rc" "$(status_of "$out")" "$REGISTRY" "$TROOT"
    check "its gate passed through the tool route's validate" \
        bash -c '[[ "$1" == *"OK: adapter validate passed"* && "$1" == *"VERIFY=pass"* ]]' _ "$out"
    check "nothing written in the root" bash -c '[ ! -e "$1/configs" ] && [ ! -e "$1/.claude" ]' _ "$TROOT"
    out="$("$WS/.agent/scripts/session_root.sh" --dir "$TROOT" 2>&1)"; rc=$?
    check "session_root.sh resolves a session at the root: project=tsys" \
        bash -c '[ "$1" -eq 0 ] && [[ "$2" == *"project=tsys"* ]]' _ "$rc" "$out"
    echo "TEST: a root the manifest tool set up with two distros, in no git repository, registers from its own session"
    T2="$TS/t2"
    mkdir -p "$T2/.repos-manifest/resolved"
    printf 'format: 1\ndistros: [fakefox, fakefox2]\nlayers: [core]\nrepositories:\n  pkg_a:\n    type: git\n    url: file://%s\n    version: main\n    layer: core\n' "$TS/remote/pkg_a" > "$TS/m2.manifest.yaml"
    printf 'manifest: ../m2.manifest.yaml\nlayout: distro-dirs\ndistros:\n  fakefox: {}\n  fakefox2: {}\n' > "$T2/.repos-manifest/config.yaml"
    for _d in fakefox fakefox2; do
        (cd "$TS" && "$MR_PY" -m repos_manifest.cli resolve --manifest m2.manifest.yaml \
            --distro "$_d" --out "$T2/.repos-manifest/resolved/$_d" >/dev/null)
        gitq clone --quiet "file://$TS/remote/pkg_a" "$T2/$_d/core/src/pkg_a"
    done
    out="$(rsr "$T2")"; rc=$?
    check "the real call registers it: STATUS=registered, its gate's adapter validate passed" \
        bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$3" == *"OK: adapter validate passed"* ]] && [[ "$(grep -E "^t2[[:space:]]" "$4")" == "t2  ros2_colcon  $5" ]]' _ "$rc" "$(status_of "$out")" "$out" "$REGISTRY" "$T2"
    echo "TEST: an empty folder holding only .claude/ is set up from a manifest by the real tool and registered from its own session, in one call"
    if command -v vcs >/dev/null 2>&1; then
        MROOT="$TS/mu"
        mkdir -p "$MROOT/.claude"
        echo '{}' > "$MROOT/.claude/settings.local.json"
        out="$(rsr "$MROOT" --manifest "$TS/m.manifest.yaml" --distro fakefox)"; rc=$?
        check "STATUS=registered, the gate's validate passed" \
            bash -c '[ "$1" -eq 0 ] && [ "$2" = registered ] && [[ "$3" == *"OK: adapter validate passed"* ]]' _ "$rc" "$(status_of "$out")" "$out"
        check "the line holds the name, the type and the path only" [ "$(line_of mu)" = "mu  ros2_colcon  $MROOT" ]
        check "the tool set the folder up flat (the default): its record and the repo at <root>/core/src, beside .claude/" \
            [ -d "$MROOT/.repos-manifest" -a -d "$MROOT/core/src/pkg_a/.git" -a ! -e "$MROOT/fakefox" -a -f "$MROOT/.claude/settings.local.json" ]
    else
        echo "  SKIPPED: vcs is not on PATH; the real tool's init needs it"
    fi
else
    if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ] || command -v repos-manifest >/dev/null 2>&1 || [ -n "${CI:-}" ] \
        || { [ -n "$_common" ] && [ -x "${_common%/.git}/.venv/bin/repos-manifest" ]; }; then
        fail "no python imports both yaml and repos_manifest, though the resolver is meant to be present here (${REPOS_MANIFEST_TEST_PYTHON:+REPOS_MANIFEST_TEST_PYTHON is $REPOS_MANIFEST_TEST_PYTHON; }install it with make install-repos-manifest from the main checkout)"
    else
        echo "  SKIPPED: no python imports both yaml and repos_manifest; install the tool (make install-repos-manifest)"
    fi
fi

# ------------------------------------------------ copy in a worktree ---
echo "TEST: the copy in a linked worktree of the workspace registers in the main checkout"
EPS="$(make_proj "$P" epsilon)"
out="$(RSR_SCRIPT="$SANDBOX/ws-linked/.agent/scripts/register_session_root.sh" rsr "$EPS")"; rc=$?
check "exit 0, the line in the main checkout's registry" \
    bash -c '[ "$1" -eq 0 ] && [ -n "$(grep -E "^epsilon[[:space:]]" "$2")" ]' _ "$rc" "$REGISTRY"
check "no registry in the linked worktree" [ ! -e "$SANDBOX/ws-linked/.agent/projects.local" ]

check "across every case, no build or test ran" [ ! -s "$REG_LOG" ]
check "across every case, the installer never ran and ~/.claude was not created" [ ! -e "$STUB_LOG" -a ! -e "$HOMEDIR/.claude" ]

echo ""
echo "test_register_session_root: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
