#!/usr/bin/env bash
# Tests for the ros2_colcon adapter (#172 step 6 phase 1, issue #235).
#
# Everything runs against sandbox workspaces (mktemp) with the real
# dispatcher, registry lib, and adapters copied in. The colcon/vcs
# toolchain and the ROS underlay are stubs — no ROS installation, no
# network, and no dependency on any real project checkout (workspace
# gates verify with synthetic sandboxes only).
#
# Run: bash .agent/scripts/tests/test_ros2_colcon.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"

PASS=0

# The adapter (and the build.sh/test.sh shims that exec it) carries the
# user-tier guard added in #317: it refuses when the cwd is neither inside
# its own workspace checkout nor under a registered project root. These
# fixtures drive a SANDBOX workspace, so every invocation runs from inside
# that sandbox -- which is what a real `make build` does too.
run_in_ws() {  # <sandbox> <command> [args...]
    local sb="$1"; shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && "$@")
}
FAIL=0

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

# One sandbox for the whole run, created at top level (not inside $()) so
# the trap actually fires — see issue #297. Helpers carve per-test
# directories out of it with `mktemp -d -p "$SANDBOX"`, which needs no
# shared state and so survives being called as `sb="$(make_sandbox)"`.
SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

# git@github.com:<owner>/<repo>.git is served from the fake_remotes/github.com
# folder of the per-test sandbox git runs in (found upward from git's own
# working directory); outside one, it fails as an unreachable host does.
# No test reaches the network.
cat > "$SANDBOX/fakessh" <<'SSH_EOF'
#!/usr/bin/env bash
d="$PWD"
while [ "$d" != / ] && [ ! -d "$d/fake_remotes/github.com" ]; do d="$(dirname "$d")"; done
if [ ! -d "$d/fake_remotes/github.com" ]; then
    echo "ssh: Could not resolve hostname github.com: Name or service not known" >&2
    exit 255
fi
cd "$d/fake_remotes/github.com" && eval "exec ${@: -1}"
SSH_EOF
chmod +x "$SANDBOX/fakessh"
export GIT_SSH_COMMAND="$SANDBOX/fakessh"

# Base sandbox: dispatcher + registry lib + both adapter types.
make_sandbox() {
    local sb
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/scripts" "$sb/.agent/project_types" "$sb/.agent/projects.d"
    cp "$REAL_ROOT/.agent/scripts/adapter" "$sb/.agent/scripts/adapter"
    cp "$REAL_ROOT/.agent/scripts/_project_registry.sh" "$sb/.agent/scripts/_project_registry.sh"
    cp "$REAL_ROOT/.agent/scripts/validate_adapter.sh" "$sb/.agent/scripts/validate_adapter.sh"
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$sb/.agent/project_types/"
    cp -r "$REAL_ROOT/.agent/project_types/ros2_colcon" "$sb/.agent/project_types/"
    echo "$sb"
}

# Stub toolchain: colcon records invocations (cwd, subcommand, the layers
# already sourced into its environment) and fabricates install/local_setup
# on build; vcs records imports and simulates per-layer failures.
make_toolchain_stubs() {
    local sb="$1"
    mkdir -p "$sb/bin"
    cat > "$sb/bin/colcon" <<'EOF'
#!/usr/bin/env bash
here="$(pwd -P)"
echo "COLCON_RAN_IN:$here CMD:$1 SOURCED:${SOURCED_LAYERS:-none}" >> "${COLCON_LOG:?}"
if [ -f "$here/.colcon_fail" ]; then
    exit 3
fi
if [ "$1" = "build" ]; then
    mkdir -p "$here/install"
    layer="$(basename "$here")"
    printf 'export SOURCED_LAYERS="${SOURCED_LAYERS:-}+%s"\n' "$layer" \
        > "$here/install/local_setup.bash"
fi
exit 0
EOF
    cat > "$sb/bin/vcs" <<'EOF'
#!/usr/bin/env bash
# Usage seen from the adapter: vcs import --skip-existing <src_dir> < repos
target="${@: -1}"
cat > "$target/.vcs_input"
echo "VCS_IMPORT:$target" >> "${VCS_LOG:?}"
layer_ws="$(basename "$(dirname "$target")")"
case " ${VCS_FAIL_LAYERS:-} " in
    *" ${layer_ws%_ws} "*) exit 1 ;;
esac
# VCS_MKDIRS=1: a directory per repository, as a real import leaves.
if [ -n "${VCS_MKDIRS:-}" ]; then
    sed -n 's/^  \([A-Za-z0-9_.-]*\):[[:space:]]*$/\1/p' "$target/.vcs_input" \
        | while IFS= read -r n; do mkdir -p "$target/$n"; done
fi
exit 0
EOF
    chmod +x "$sb/bin/colcon" "$sb/bin/vcs"
}

# Fake ROS underlay for distro "fakefox" under $sb/rosroot.
make_underlay() {
    local sb="$1" distro="${2:-fakefox}"
    mkdir -p "$sb/rosroot/$distro"
    echo 'export SOURCED_LAYERS="base"' > "$sb/rosroot/$distro/setup.bash"
}

# Write a .repos file with the given repo names, all pinned to $version.
write_repos_file() {
    local file="$1" version="$2"
    shift 2
    {
        echo "repositories:"
        local name
        for name in "$@"; do
            echo "  $name:"
            echo "    type: git"
            echo "    url: file:///nonexistent/${name}.git"
            echo "    version: $version"
        done
    } > "$file"
}

# Synthetic layered project "tiered": layers l1, l2, l3 (l3 optional),
# distro fakefox declared in bootstrap.yaml, registered in the registry,
# ROS_ROOT_DIR pointed at the sandbox underlay.
make_colcon_project() {
    local sb="$1"
    local proj="$sb/projects/tiered"
    local mdir="$proj/configs/manifest"
    mkdir -p "$mdir/repos"
    printf 'l1\nl2\nl3\n' > "$mdir/layers.txt"
    printf 'l3\n' > "$mdir/optional_layers.txt"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' \
        > "$mdir/bootstrap.yaml"
    write_repos_file "$mdir/repos/l1.repos" fakefox pkg_a pkg_b
    write_repos_file "$mdir/repos/l2.repos" fakefox pkg_c
    write_repos_file "$mdir/repos/l3.repos" fakefox pkg_priv
    echo "tiered ros2_colcon projects/tiered" >> "$sb/.agent/projects.local"
    make_underlay "$sb"
    echo "$proj"
}

# Full environment for adapter runs: stub toolchain on PATH, log paths set.
# Usage: run_adapter <sb> <verb-and-args...>
run_adapter() {
    local sb="$1"
    shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" \
        COLCON_LOG="$sb/colcon.log" VCS_LOG="$sb/vcs.log" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered "$@")
}

# Create src/ checkouts matching the manifest (as if setup had run with
# real tools): plain dirs by default, git repos with origin when asked.
# Usage: populate_layer <proj> <layer> [--git] <name...>
populate_layer() {
    local proj="$1" layer="$2" as_git=false
    shift 2
    if [ "${1:-}" = "--git" ]; then
        as_git=true
        shift
    fi
    local name dir
    for name in "$@"; do
        dir="$proj/layers/main/${layer}_ws/src/$name"
        mkdir -p "$dir"
        if [ "$as_git" = true ]; then
            git -C "$dir" init --quiet
            git -C "$dir" remote add origin "git@github.com:owner/${name}.git"
        fi
    done
}

# ---- worktree_create.sh / worktree_remove.sh / worktree_list.sh
#      package-worktree integration (ADR-0012, plan step 9) ----

# A sandbox with the worktree scripts added, plus a real (committed) git
# repo standing in for the workspace so worktree_create.sh's own git
# operations (fetch/show-ref against ROOT_DIR) have something to work
# with. A failing gh/git-bug stub keeps issue lookups offline.
make_worktree_sandbox() {
    local sb
    sb="$(make_sandbox)"
    cp "$REAL_ROOT/.agent/scripts/worktree_create.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/worktree_enter.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/worktree_remove.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/worktree_list.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/_worktree_helpers.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/_resolve_default_branch.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/_issue_helpers.sh" "$sb/.agent/scripts/"
    cp "$REAL_ROOT/.agent/scripts/_pr_base.sh" "$sb/.agent/scripts/"
    mkdir -p "$sb/stubbin"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$sb/stubbin/gh"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$sb/stubbin/git-bug"
    chmod +x "$sb/stubbin/gh" "$sb/stubbin/git-bug"
    # `-b main`: new worktree branches start from the default branch (#323).
    git -C "$sb" init --quiet -b main
    git -C "$sb" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m init
    echo "$sb"
}

# A real (committed) git repo for a package under a layer's src/, standing
# in for a real package checkout post-`adapter setup`. Its origin is
# git@github.com:owner/<name>.git, which the adapter reads as owner/<name>,
# served offline by the GIT_SSH_COMMAND stub below from the sandbox's
# fake_remotes/github.com/owner/<name>.git: a package worktree's owning
# branch starts from its base as origin has it (issue 429), and the base is
# the manifest's pin, fakefox, which origin holds as a branch beside main.
make_committed_pkg_repo() {
    local proj="$1" layer="$2" name="$3"
    local dir="$proj/layers/main/${layer}_ws/src/$name"
    local bare
    bare="$(dirname "$(dirname "$proj")")/fake_remotes/github.com/owner/${name}.git"
    mkdir -p "$dir" "$(dirname "$bare")"
    git -C "$dir" init --quiet
    echo "$name" > "$dir/README.md"
    git -C "$dir" add README.md
    git -C "$dir" -c user.name=t -c user.email=t@t commit --quiet -m init
    git -C "$dir" branch -m main 2>/dev/null || true
    git init --quiet --bare -b main "$bare"
    git -C "$dir" remote add origin "git@github.com:owner/${name}.git"
    git -C "$dir" push --quiet origin main main:fakefox
    git -C "$dir" fetch --quiet origin
    git -C "$dir" remote set-head origin main >/dev/null
}

# These tests are about the manifest and layout, not the branch lookup.
# make_committed_pkg_repo's origins answer (the GIT_SSH_COMMAND stub), so
# there the lookup decides as it would online; --allow-unverified-branch
# (#323) is kept for an origin that cannot be reached, which then starts a
# sibling's branch anyway. It never applies to a base (issue 429).
run_worktree_create() {
    local sb="$1"
    shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" "$sb/.agent/scripts/worktree_create.sh" --allow-unverified-branch "$@")
}

run_worktree_remove() {
    local sb="$1"
    shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" "$sb/.agent/scripts/worktree_remove.sh" "$@")
}

test_worktree_create_package_success() {
    echo "TEST: worktree_create makes a real package worktree; sibling untouched; env.sh generated"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#111 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-111"
    assert_eq "aggregate dir created" "true" "$([ -d "$wt" ] && echo true || echo false)"
    assert_eq "named package is a real worktree (not a symlink)" \
        "false" "$([ -L "$wt/l1_ws/src/pkg_a" ] && echo true || echo false)"
    assert_eq "worktree checked out on feature/issue-111" \
        "feature/issue-111" "$(git -C "$wt/l1_ws/src/pkg_a" branch --show-current)"
    assert_eq "sibling package untouched in the hosted instance" \
        "false" "$([ -L "$proj/layers/main/l1_ws/src/pkg_b" ] && echo true || echo false)"
    assert_eq "sibling still on its original branch in the hosted instance" \
        "main" "$(git -C "$proj/layers/main/l1_ws/src/pkg_b" branch --show-current)"
    assert_eq "env.sh generated" "true" "$([ -f "$wt/env.sh" ] && echo true || echo false)"
    assert_eq "env.sh scrubs, then runtime-guards underlay+l1 install, in order" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $proj/layers/main/l1_ws/install/local_setup.bash ]; then source $proj/layers/main/l1_ws/install/local_setup.bash; fi
if [ -f $wt/l1_ws/install/local_setup.bash ]; then source $wt/l1_ws/install/local_setup.bash; fi" \
        "$(< "$wt/env.sh")"
    assert_eq "build.sh generated and executable" "true" "$([ -x "$wt/build.sh" ] && echo true || echo false)"
    assert_eq "test.sh generated and executable" "true" "$([ -x "$wt/test.sh" ] && echo true || echo false)"
    local build_sh test_sh
    build_sh="$(< "$wt/build.sh")"
    test_sh="$(< "$wt/test.sh")"
    assert_contains "build.sh opts in with --allow-overriding" "--allow-overriding" "$build_sh"
    assert_contains "test.sh opts in with --allow-overriding" "--allow-overriding" "$test_sh"
    assert_contains "build.sh computes the override list at run time (colcon list)" \
        "OVERRIDES=\"\$(colcon list --names-only --base-paths src" "$build_sh"
    assert_contains "test.sh computes the override list at run time (colcon list)" \
        "OVERRIDES=\"\$(colcon list --names-only --base-paths src" "$test_sh"
    assert_not_contains "build.sh never hard-codes a package name for --allow-overriding" \
        "--allow-overriding pkg_a" "$build_sh"
    assert_eq "build.sh is syntactically valid bash" "0" "$(bash -n "$wt/build.sh" >/dev/null 2>&1; echo $?)"
    assert_eq "test.sh is syntactically valid bash" "0" "$(bash -n "$wt/test.sh" >/dev/null 2>&1; echo $?)"
    assert_eq "manifest written" "true" "$([ -f "$wt/.worktree-repos" ] && echo true || echo false)"
    # No --base: the base is the manifest's pin of pkg_a, fakefox, a branch
    # on origin (issue 429), never origin's default branch by omission.
    assert_eq "no --base: the header records the pin as base=" \
        "# project=tiered issue=owner/pkg_a#111 layer=l1 base=fakefox" "$(head -n1 "$wt/.worktree-repos")"
    assert_contains "the banner names the base and where it came from" \
        "Base:       fakefox (from the project's pin of pkg_a;" "$out"
    assert_eq "the owning branch starts at origin's fakefox" \
        "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" rev-parse refs/remotes/origin/fakefox)" \
        "$(git -C "$wt/l1_ws/src/pkg_a" rev-parse HEAD)"
    assert_eq "sourcing env.sh under set -e with no install present still exits 0" \
        "ok" "$(bash -c "set -e; source '$wt/env.sh'; echo ok" 2>&1)"
    assert_contains "enter banner uses the qualified issue and --project" \
        "worktree_enter.sh --issue owner/pkg_a#111 --type project --project tiered" "$out"
    assert_contains "remove banner uses the qualified issue and --project" \
        "worktree_remove.sh --issue owner/pkg_a#111 --type project --project tiered" "$out"
    assert_not_contains "banner never prints the bare number for a package worktree" \
        "--issue 111 --type project" "$out"
}

# Issue 585: worktree_create.sh run as the copy inside a linked worktree of
# the workspace makes the package worktree where the main checkout's
# registry puts it, and its --layer path sources the main checkout's
# _pr_base.sh (the base from the pin) and calls the main checkout's adapter
# (worktree_env writes env.sh). The worktree's own _pr_base.sh and adapter
# are removed from its copy, so a call to either fails the run.
test_worktree_create_package_from_worktree_copy() {
    echo "TEST: worktree_create.sh as a linked worktree's copy makes a package worktree from the main checkout's registry, _pr_base.sh and adapter (issue 585)"
    local sb out rc=0 proj wt wtc
    sb="$(make_worktree_sandbox)"
    # git -C "" would act on the cwd: stop unless the sandbox is real.
    if [ -z "$sb" ] || [ ! -d "$sb" ] || [[ "$sb" != "$SANDBOX"/* ]]; then
        assert_eq "fixture: the per-test sandbox was made" "true" "false"
        return
    fi
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    # The scripts committed, so the linked worktree carries its own copy;
    # the registry (.agent/projects.local) stays untracked, in the main
    # checkout only.
    git -C "$sb" add .agent/scripts .agent/project_types
    git -C "$sb" -c user.name=t -c user.email=t@t commit --quiet -m "workspace scripts"
    wtc="$sb/worktrees/workspace/issue-workspace-3"
    mkdir -p "$sb/worktrees/workspace"
    git -C "$sb" worktree add --quiet -b feature/issue-3 "$wtc" main
    rm -f "$wtc/.agent/scripts/_pr_base.sh" "$wtc/.agent/scripts/adapter"
    if [ ! -x "$wtc/.agent/scripts/worktree_create.sh" ] || [ -e "$wtc/.agent/projects.local" ] \
       || [ -e "$wtc/.agent/scripts/_pr_base.sh" ] || [ -e "$wtc/.agent/scripts/adapter" ]; then
        assert_eq "fixture: the worktree carries the scripts, without _pr_base.sh, the adapter and the registry" "true" "false"
        return
    fi
    out="$(cd "$wtc" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$wtc/.agent/scripts/worktree_create.sh" --allow-unverified-branch --issue owner/pkg_a#111 \
        --type project --project tiered --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-111"
    assert_eq "the package worktree is under the registered project" "true" "$([ -d "$wt" ] && echo true || echo false)"
    assert_eq "worktree checked out on feature/issue-111" \
        "feature/issue-111" "$(git -C "$wt/l1_ws/src/pkg_a" branch --show-current 2>/dev/null)"
    assert_eq "_pr_base.sh (main checkout's): the header records the pin as base=" \
        "# project=tiered issue=owner/pkg_a#111 layer=l1 base=fakefox" "$(head -n1 "$wt/.worktree-repos" 2>/dev/null)"
    assert_eq "worktree_env (main checkout's adapter): env.sh generated" "true" "$([ -f "$wt/env.sh" ] && echo true || echo false)"
    assert_eq "nothing made under the worktree the copy runs from" "false" \
        "$([ -e "$wtc/projects" ] || [ -e "$wtc/worktrees" ] && echo true || echo false)"
}

test_worktree_create_package_base_from_pin_or_refused() {
    echo "TEST: a package worktree without --base takes the pin; a pin that is no branch refuses before anything is made (issue 429)"
    local sb out rc=0 proj wt a
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    # A tag pin: origin answers, so the kind is known, and it is no branch.
    git -C "$a" tag v9
    git -C "$a" push --quiet origin v9
    write_repos_file "$proj/configs/manifest/repos/l1.repos" v9 pkg_a pkg_b
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#120 --type project --project tiered \
        --layer l1 --package-repos pkg_b,pkg_a 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-120"
    assert_eq "a tag pin, no --base: exits 1" "1" "$rc"
    assert_contains "the pin's own refusal" "pkg_a is pinned at v9 (tag); only a branch can be a base" "$out"
    assert_contains "creation says it needs a base and asks for --base" \
        "is not started from origin's default branch by omission; pass --base <branch>. Nothing was made." "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "no owning branch made" "false" \
        "$(git -C "$a" show-ref --verify --quiet refs/heads/feature/issue-120 && echo true || echo false)"
    assert_eq "no sibling branch made" "false" \
        "$(git -C "$proj/layers/main/l1_ws/src/pkg_b" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-120 && echo true || echo false)"
    # The same with --base: the override is the base.
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#120 --type project --project tiered \
        --layer l1 --package-repos pkg_b,pkg_a --base main 2>&1)" || rc=$?
    assert_eq "with --base main: exit 0" "0" "$rc"
    assert_eq "with --base main: base=main recorded" \
        "# project=tiered issue=owner/pkg_a#120 layer=l1 base=main" "$(head -n1 "$wt/.worktree-repos")"
    assert_contains "the banner says the base came from --base" "Base:       main (from --base;" "$out"
    # A worktree with no owning entry (only a sibling) has no base to resolve.
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#121 --type project --project tiered \
        --layer l1 --package-repos pkg_b 2>&1)" || rc=$?
    assert_eq "siblings only: exit 0 with the tag pin (no owning branch to start)" "0" "$rc"
    assert_eq "siblings only: no base= in the header" \
        "# project=tiered issue=owner/pkg_a#121 layer=l1" \
        "$(head -n1 "$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-121/.worktree-repos")"
}

test_worktree_create_package_existing_branch_needs_named_base() {
    echo "TEST: an owning branch that already exists gets base= only from a named --base, checked (issue 429)"
    local sb out rc=0 proj a b wt hosted_main
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    b="$proj/layers/main/l1_ws/src/pkg_b"
    # origin's main moves one commit past the pin fakefox.
    git -C "$a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "main only"
    git -C "$a" push --quiet origin main
    hosted_main="$(git -C "$a" rev-parse main)"

    # A local branch started from fakefox, with work of its own, no --base:
    # the pin is not taken for it. Refused, the sibling added first (pkg_b,
    # listed first) rolled back, the existing branch kept.
    git -C "$a" branch feature/issue-130 origin/fakefox
    git -C "$a" checkout --quiet feature/issue-130
    git -C "$a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "own work"
    git -C "$a" checkout --quiet main
    local own130; own130="$(git -C "$a" rev-parse feature/issue-130)"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#130 --type project --project tiered \
        --layer l1 --package-repos pkg_b,pkg_a 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-130"
    assert_eq "existing branch, no --base: exits 1" "1" "$rc"
    assert_contains "says why: it already existed, the pin is not taken, name the base" \
        "'feature/issue-130' already existed (locally or on origin), so this workspace cannot know which branch it started from, and does not take the pin (fakefox) for it." "$out"
    assert_contains "and how to go on" "Pass --base naming the branch it was started from, or start 'feature/issue-130' anew" "$out"
    assert_contains "the sibling added first is rolled back" "rolling back 2 already-created worktree(s)" "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "the sibling's new branch is removed" "false" \
        "$(git -C "$b" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-130 && echo true || echo false)"
    assert_eq "the sibling's worktree is removed" "1" "$(git -C "$b" worktree list --porcelain | grep -c '^worktree ')"
    assert_eq "the existing owning branch is kept as it was" "$own130" "$(git -C "$a" rev-parse feature/issue-130)"
    # ... with the --base it was started from: recorded.
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#130 --type project --project tiered \
        --layer l1 --package-repos pkg_b,pkg_a --base fakefox 2>&1)" || rc=$?
    assert_eq "with --base fakefox: exit 0" "0" "$rc"
    assert_eq "with --base fakefox: recorded" \
        "# project=tiered issue=owner/pkg_a#130 layer=l1 base=fakefox" "$(head -n1 "$wt/.worktree-repos")"

    # Started from main, named main: recorded (where it started is the
    # owner's word; the check is that origin has it and history is shared).
    git -C "$a" branch feature/issue-131 main
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#131 --type project --project tiered \
        --layer l1 --package-repos pkg_a --base main 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-131"
    assert_eq "existing branch from main, --base main: exit 0" "0" "$rc"
    assert_eq "existing branch from main, --base main: recorded" \
        "# project=tiered issue=owner/pkg_a#131 layer=l1 base=main" "$(head -n1 "$wt/.worktree-repos")"
    assert_eq "the branch is not moved" "$hosted_main" "$(git -C "$a" rev-parse feature/issue-131)"

    # A named base origin lacks: refused, rolled back.
    git -C "$a" branch feature/issue-133 main
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#133 --type project --project tiered \
        --layer l1 --package-repos pkg_a --base nosuch 2>&1)" || rc=$?
    assert_eq "existing branch, --base origin lacks: exits 1" "1" "$rc"
    assert_contains "says so" "'feature/issue-133' already existed, and --base nosuch cannot be its base: origin has no branch 'nosuch'." "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-133" ] && echo true || echo false)"

    # An orphan owning branch: no history in common with the named base.
    git -C "$a" checkout --quiet --orphan feature/issue-134
    git -C "$a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "orphan"
    git -C "$a" checkout --quiet main
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#134 --type project --project tiered \
        --layer l1 --package-repos pkg_a --base fakefox 2>&1)" || rc=$?
    assert_eq "orphan existing branch: exits 1" "1" "$rc"
    assert_contains "says there is no history in common" "'feature/issue-134' has no commit in common with origin's 'fakefox'" "$out"

    # A branch on origin only: checked out from origin, then the same rule.
    git -C "$a" push --quiet origin origin/fakefox:refs/heads/feature/issue-132
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#132 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "branch on origin only, no --base: exits 1" "1" "$rc"
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#132 --type project --project tiered \
        --layer l1 --package-repos pkg_a --base fakefox 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-132"
    assert_eq "branch on origin only, --base fakefox: exit 0" "0" "$rc"
    assert_eq "branch on origin only, --base fakefox: recorded" \
        "# project=tiered issue=owner/pkg_a#132 layer=l1 base=fakefox" "$(head -n1 "$wt/.worktree-repos")"
}

test_worktree_create_package_parent_issue_starts_from_parent() {
    echo "TEST: --parent-issue on a package worktree: the pin is not read; the branch starts from the parent's, which base= records (issue 429)"
    local sb out rc=0 proj a wt parent_tip
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    # The parent's branch on origin, one commit past main; the pin is a tag,
    # which would refuse if it were read.
    git -C "$a" checkout --quiet -b feature/issue-10
    git -C "$a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "parent work"
    git -C "$a" push --quiet origin feature/issue-10
    git -C "$a" checkout --quiet main
    git -C "$a" branch --quiet -D feature/issue-10
    parent_tip="$(git -C "$a" rev-parse refs/remotes/origin/feature/issue-10)"
    git -C "$a" tag v9
    git -C "$a" push --quiet origin v9
    write_repos_file "$proj/configs/manifest/repos/l1.repos" v9 pkg_a pkg_b
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#12 --type project --project tiered \
        --layer l1 --package-repos pkg_a --parent-issue 10 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-12"
    assert_eq "exit 0 (the tag pin is not read)" "0" "$rc"
    assert_eq "the branch starts at the parent's tip" "$parent_tip" "$(git -C "$wt/l1_ws/src/pkg_a" rev-parse HEAD)"
    assert_contains "the banner names the parent" "Parent:     #10 (feature/issue-10)" "$out"
    assert_contains "the banner names the parent's branch as the base" "Base:       feature/issue-10 (the parent's branch:" "$out"
    assert_not_contains "no pin-sourced base in the banner" "from the project's pin" "$out"
    assert_eq "base= records the parent's branch" \
        "# project=tiered issue=owner/pkg_a#12 layer=l1 base=feature/issue-10" "$(head -n1 "$wt/.worktree-repos")"
    # --base with --parent-issue stays refused.
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#13 --type project --project tiered \
        --layer l1 --package-repos pkg_a --parent-issue 10 --base main 2>&1)" || rc=$?
    assert_eq "--base with --parent-issue: exits 1" "1" "$rc"
    assert_contains "says so" "--base cannot be used with --parent-issue" "$out"
}

test_worktree_create_package_refuses_branch_and_empty_base() {
    echo "TEST: --branch and an empty or invalid --base are refused for a package worktree, before anything is made (issue 429)"
    local sb out rc=0 proj a
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#140 --type project --project tiered \
        --layer l1 --package-repos pkg_a --branch foo 2>&1)" || rc=$?
    assert_eq "--branch with --layer: exits 1" "1" "$rc"
    assert_contains "says why" "--branch is not valid for a package worktree (--layer): the adapter names each repository's branch" "$out"
    assert_eq "no branch foo made" "false" "$(git -C "$a" show-ref --verify --quiet refs/heads/foo && echo true || echo false)"
    assert_eq "no feature/issue-140 made" "false" \
        "$(git -C "$a" show-ref --verify --quiet refs/heads/feature/issue-140 && echo true || echo false)"
    local v
    for v in "" "-foo" "HEAD"; do
        rc=0
        out="$(run_worktree_create "$sb" --issue owner/pkg_a#140 --type project --project tiered \
            --layer l1 --package-repos pkg_a --base "$v" 2>&1)" || rc=$?
        assert_eq "--base '$v': exits 1" "1" "$rc"
        if [ -z "$v" ]; then
            assert_contains "--base '': refused, not ignored" "Error: --base requires a branch name" "$out"
        else
            assert_contains "--base '$v': refused" "Error: --base '$v' is not a valid branch name" "$out"
        fi
    done
    assert_eq "nothing made" "false" "$([ -e "$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-140" ] && echo true || echo false)"
}

test_worktree_create_package_hook_preflight_checks_package_repos() {
    echo "TEST: package worktree hook preflight checks the package repos that commit, not the enclosing project tree"
    local sb out rc=0 proj
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    # The enclosing workspace repo's hook is broken; the package repo's is
    # healthy. Only the package repo runs hooks for commits in this worktree.
    mkdir -p "$sb/.git/hooks" "$sb/.venv/bin"
    printf '#!/bin/sh\n' > "$sb/.venv/bin/python3"; chmod +x "$sb/.venv/bin/python3"
    printf '#!/usr/bin/env bash\n# start templated\nINSTALL_PYTHON=%s\n# end templated\nexit 0\n' \
        "$sb/gone/.venv/bin/python3" > "$sb/.git/hooks/pre-commit"
    chmod +x "$sb/.git/hooks/pre-commit"
    printf '#!/usr/bin/env bash\n# start templated\nINSTALL_PYTHON=%s\n# end templated\nexit 0\n' \
        "$sb/.venv/bin/python3" > "$proj/layers/main/l1_ws/src/pkg_a/.git/hooks/pre-commit"
    chmod +x "$proj/layers/main/l1_ws/src/pkg_a/.git/hooks/pre-commit"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#112 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_not_contains "healthy package hook: no warning about the enclosing repo's broken hook" \
        "no longer exists" "$out"
    # Now break the package repo's hook: the warning names that repo.
    printf '#!/usr/bin/env bash\n# start templated\nINSTALL_PYTHON=%s\n# end templated\nexit 0\n' \
        "$sb/gone/.venv/bin/python3" > "$proj/layers/main/l1_ws/src/pkg_a/.git/hooks/pre-commit"
    rc=0
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#113 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exit 0 (warning is advisory)" "0" "$rc"
    assert_contains "broken package hook: warning names the package repo" \
        "no longer exists ($proj/layers/main/l1_ws/src/pkg_a)" "$out"
    assert_contains "broken package hook: repair root is the package repo" \
        "make -C \"$proj/layers/main/l1_ws/src/pkg_a\" repair" "$out"
}

test_worktree_create_rolls_back_on_second_repo_failure() {
    echo "TEST: a failure on the second repo rolls back the first and leaves no aggregate dir"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    # pkg_b exists but is NOT a git repo — worktree_repos still lists it
    # (validated by adapter_worktree_repos only checking existence + git-ness
    # at read time, both present-but-non-git here), so its `git worktree add`
    # must fail and trigger rollback of pkg_a.
    mkdir -p "$proj/layers/main/l1_ws/src/pkg_b"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#222 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-222"
    assert_eq "no aggregate dir left behind" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "pkg_a's worktree removed from the origin repo" \
        "" "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" worktree list --porcelain \
            | grep -A2 "worktree $wt" || true)"
    assert_contains "captured stderr surfaced" "not a git repository" "$out"
}

# ---- The named-branch lookup's stop on the package path (#323) ----
# These run worktree_create.sh WITHOUT --allow-unverified-branch. Their
# origin URLs no longer name owner/pkg_a, so worktree_repos treats no repo
# as the issue's own and names every branch feature/pkg_a-issue-<N>.

run_worktree_create_strict() {
    local sb="$1"
    shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" "$sb/.agent/scripts/worktree_create.sh" "$@")
}

# Give a package repo a reachable bare origin holding its main.
give_bare_origin() {  # <repo> <bare>
    local repo="$1" bare="$2"
    git init --quiet --bare -b main "$bare"
    git -C "$repo" remote set-url origin "$bare"
    git -C "$repo" push --quiet origin main
    git -C "$repo" fetch --quiet origin
    git -C "$repo" remote set-head origin main >/dev/null
}

# A package-worktree project with pkg_a and pkg_b, ready for a successful run.
make_lookup_project() {  # <sb>; prints the project dir
    local sb="$1" proj
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    echo "$proj"
}

lookup_stop_message() {  # <repo> <branch> <git's line>
    printf "ERROR: cannot tell whether origin has '%s' (in %s): fetching '%s' failed (%s), and origin could not be asked whether it has '%s'; a new '%s' is not started, since it would diverge from one origin may have. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now 60s), or pass --allow-unverified-branch to start it anyway." \
        "$2" "$1" "$2" "$3" "$2" "$2"
}

test_worktree_create_lookup_unknown_first_repo() {
    echo "TEST: origin cannot tell on the first repo: stop, nothing made, the whole reason given"
    local sb out rc=0 proj a wt line
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    git -C "$a" remote set-url origin "file:///nonexistent/pkg_a.git"
    line="$(git -C "$a" fetch --quiet origin 2>&1 | head -n1)" || true
    out="$(run_worktree_create_strict "$sb" --issue owner/pkg_a#444 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-444"
    assert_eq "exits 1" "1" "$rc"
    assert_contains "the stop names the branch, the repo and the whole reason" \
        "$(lookup_stop_message "$a" feature/pkg_a-issue-444 "$line")" "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "no branch made in pkg_a" "false" \
        "$(git -C "$a" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-444 && echo true || echo false)"
}

test_worktree_create_lookup_unknown_second_repo() {
    echo "TEST: origin cannot tell on the second repo: stop, the first repo's worktree and branch rolled back"
    local sb out rc=0 proj a b wt line
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    b="$proj/layers/main/l1_ws/src/pkg_b"
    give_bare_origin "$a" "$sb/pkg_a-origin.git"
    git -C "$b" remote set-url origin "file:///nonexistent/pkg_b.git"
    line="$(git -C "$b" fetch --quiet origin 2>&1 | head -n1)" || true
    out="$(run_worktree_create_strict "$sb" --issue owner/pkg_a#445 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b 2>&1)" || rc=$?
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-445"
    assert_eq "exits 1" "1" "$rc"
    assert_contains "the stop names pkg_b's branch and the whole reason" \
        "$(lookup_stop_message "$b" feature/pkg_a-issue-445 "$line")" "$out"
    assert_contains "the rollback is reported" "rolling back 1 already-created worktree(s)" "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "pkg_a's worktree removed" "1" "$(git -C "$a" worktree list --porcelain | grep -c '^worktree ')"
    assert_eq "pkg_a's new branch removed" "false" \
        "$(git -C "$a" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-445 && echo true || echo false)"
    assert_eq "no branch made in pkg_b" "false" \
        "$(git -C "$b" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-445 && echo true || echo false)"
}

test_worktree_create_lookup_found_branch_fails_checkout() {
    echo "TEST: a branch found on origin that fails to check out: stop, no branch or worktree left"
    local sb out rc=0 proj a wt
    sb="$(make_worktree_sandbox)"
    proj="$(make_lookup_project "$sb")"
    a="$proj/layers/main/l1_ws/src/pkg_a"
    give_bare_origin "$a" "$sb/pkg_a-origin.git"
    # feature/pkg_a-issue-446 on origin only.
    git -C "$a" checkout --quiet -b feature/pkg_a-issue-446
    git -C "$a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "446 on origin"
    git -C "$a" push --quiet origin feature/pkg_a-issue-446
    git -C "$a" checkout --quiet main
    git -C "$a" branch --quiet -D feature/pkg_a-issue-446
    git -C "$a" update-ref -d refs/remotes/origin/feature/pkg_a-issue-446
    printf '#!/bin/sh\nexit 1\n' > "$a/.git/hooks/post-checkout"
    chmod +x "$a/.git/hooks/post-checkout"
    out="$(run_worktree_create_strict "$sb" --issue owner/pkg_a#446 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    rm -f "$a/.git/hooks/post-checkout"
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-446"
    assert_eq "exits 1" "1" "$rc"
    assert_contains "the failure names the repo, the destination and the branch" \
        "ERROR: could not create a worktree for $a at $wt/l1_ws/src/pkg_a (branch 'feature/pkg_a-issue-446')" "$out"
    assert_contains "the branch it made is removed again" \
        "The branch 'feature/pkg_a-issue-446' made for it was removed again." "$out"
    assert_not_contains "never started from the default instead" "Creating new branch" "$out"
    assert_eq "no aggregate dir" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "no local branch left" "false" \
        "$(git -C "$a" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-446 && echo true || echo false)"
    assert_eq "no worktree left registered" "1" "$(git -C "$a" worktree list --porcelain | grep -c '^worktree ')"
}

test_worktree_create_rollback_on_worktree_env_failure() {
    echo "TEST: worktree_env failing after a successful add rolls back the add, dir, and branch"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    # Break distro resolution (an environment problem unrelated to the add
    # itself, discovered only after the package worktree already exists —
    # worktree_env runs after every add has succeeded).
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#333 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-333"
    assert_eq "no aggregate dir left behind" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "package repo's worktree list shows only the main checkout" \
        "1" "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" worktree list --porcelain | grep -c '^worktree ')"
    assert_eq "the branch created for the (rolled-back) add does not exist" \
        "false" "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" show-ref --verify --quiet refs/heads/feature/issue-333 \
            && echo true || echo false)"
    assert_contains "reports the rollback" "rolling back" "$out"
    assert_contains "names the underlying failure" "cannot resolve the ROS distro" "$out"
}

test_worktree_remove_multi_package_dirty_refuses_all() {
    echo "TEST: dirty entry anywhere refuses the whole removal before touching anything"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    run_worktree_create "$sb" --issue owner/pkg_a#333 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b >/dev/null 2>&1
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-333"
    echo dirty >> "$wt/l1_ws/src/pkg_b/README.md"
    out="$(run_worktree_remove "$sb" --issue owner/pkg_a#333 --type project --project tiered 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the dirty entry" "l1_ws/src/pkg_b" "$out"
    assert_eq "nothing removed: pkg_a worktree still present" \
        "true" "$([ -d "$wt/l1_ws/src/pkg_a" ] && echo true || echo false)"
    assert_eq "nothing removed: pkg_b worktree still present" \
        "true" "$([ -d "$wt/l1_ws/src/pkg_b" ] && echo true || echo false)"
    rc=0
    out="$(run_worktree_remove "$sb" --issue owner/pkg_a#333 --type project --project tiered --force 2>&1)" || rc=$?
    assert_eq "--force removes it" "0" "$rc"
    assert_eq "aggregate dir gone" "false" "$([ -e "$wt" ] && echo true || echo false)"
}

test_worktree_list_json_reports_package_worktree() {
    echo "TEST: worktree_list.sh --json reports issue/project/branches/dirty for a nested worktree"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    run_worktree_create "$sb" --issue owner/pkg_a#444 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b >/dev/null 2>&1
    wt="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-444"
    echo dirty >> "$wt/l1_ws/src/pkg_b/README.md"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && "$sb/.agent/scripts/worktree_list.sh" --json)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "issue 444 reported" '"issue":444' "$out"
    assert_contains "project tiered reported as repo" '"repo":"tiered"' "$out"
    assert_contains "owning branch reported" "feature/issue-444" "$out"
    assert_contains "sibling branch reported" "feature/pkg_a-issue-444" "$out"
    assert_contains "dirty status reported" '"status":"dirty"' "$out"
}

run_worktree_enter_print_path() {
    local sb="$1"
    shift
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" "$sb/.agent/scripts/worktree_enter.sh" --print-path "$@")
}

test_worktree_enter_disambiguates_by_qualified_issue() {
    echo "TEST: qualified --issue resolves each of two same-N package worktrees; bare N errors with the hint"
    local sb out rc=0 proj wt_a wt_c
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l2 pkg_c
    run_worktree_create "$sb" --issue owner/pkg_a#555 --type project --project tiered \
        --layer l1 --package-repos pkg_a >/dev/null 2>&1
    run_worktree_create "$sb" --issue owner/pkg_c#555 --type project --project tiered \
        --layer l2 --package-repos pkg_c >/dev/null 2>&1
    wt_a="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_a-555"
    wt_c="$sb/projects/tiered/worktrees/issue-tiered-owner-pkg_c-555"
    assert_eq "pkg_a worktree exists" "true" "$([ -d "$wt_a" ] && echo true || echo false)"
    assert_eq "pkg_c worktree exists" "true" "$([ -d "$wt_c" ] && echo true || echo false)"

    out="$(run_worktree_enter_print_path "$sb" --issue owner/pkg_a#555 --type project --project tiered 2>&1)" || rc=$?
    assert_eq "qualified issue for pkg_a resolves to pkg_a's worktree" "0" "$rc"
    assert_eq "resolved path is pkg_a's" "$wt_a" "$out"

    rc=0
    out="$(run_worktree_enter_print_path "$sb" --issue owner/pkg_c#555 --type project --project tiered 2>&1)" || rc=$?
    assert_eq "qualified issue for pkg_c resolves to pkg_c's worktree" "0" "$rc"
    assert_eq "resolved path is pkg_c's" "$wt_c" "$out"

    rc=0
    out="$(run_worktree_enter_print_path "$sb" --issue 555 --type project --project tiered 2>&1)" || rc=$?
    assert_eq "bare number is ambiguous: exits nonzero" "1" "$rc"
    assert_contains "names both candidates" "issue-tiered-owner-pkg_a-555" "$out"
    assert_contains "names both candidates (2)" "issue-tiered-owner-pkg_c-555" "$out"
    assert_contains "points at the qualified form, not --repo-slug" \
        "--repo-slug cannot" "$out"
    assert_contains "gives the qualified ref for pkg_a" "--issue owner/pkg_a#555" "$out"
    assert_contains "gives the qualified ref for pkg_c" "--issue owner/pkg_c#555" "$out"
}

# Replace the sandbox's _issue_helpers.sh with a stub that records the
# --repo it's called with (issue_lookup) to $ISSUE_LOOKUP_LOG, instead of
# doing any real lookup. extract_gh_slug (still needed by
# worktree_create.sh's own remote-URL parsing) is the real one: the stub
# sources the real _issue_helpers.sh (it only defines functions), then
# replaces issue_lookup, so no copy can fall behind (issue 428).
stub_issue_lookup_recorder() {
    local sb="$1"
    printf 'source %q\n' "$REAL_ROOT/.agent/scripts/_issue_helpers.sh" > "$sb/.agent/scripts/_issue_helpers.sh"
    cat >> "$sb/.agent/scripts/_issue_helpers.sh" << 'STUBEOF'
issue_lookup() {
    local issue_num="" repo_slug="" root_dir=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --repo) repo_slug="$2"; shift 2 ;;
            --root) root_dir="$2"; shift 2 ;;
            *) issue_num="$1"; shift ;;
        esac
    done
    printf '%s\n' "$repo_slug" >> "${ISSUE_LOOKUP_LOG:?}"
    ISSUE_TITLE="stub title"
    ISSUE_STATE="OPEN"
    ISSUE_BODY=""
    return 0
}
STUBEOF
}

test_worktree_create_issue_lookup_uses_qualified_repo() {
    echo "TEST: a qualified --issue looks up its own repo, not the project/workspace remote"
    local sb out rc=0 proj log
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    # The workspace stand-in has its OWN remote — pre-#252 code would have
    # resolved the lookup repo from this (or the registered project's own
    # remote, which for ros2_colcon is the hosting dir and isn't a git repo
    # at all) instead of the issue's qualified owner/repo.
    git -C "$sb" remote add origin "git@github.com:rolker/agent_workspace.git"
    stub_issue_lookup_recorder "$sb"
    # The stub's extract_gh_slug is the real one: an scp-form origin on
    # another host gives no slug (the old copy gave "git@gitlab.com:o/r").
    assert_eq "stub's extract_gh_slug is the real one (non-GitHub origin: no slug)" "" \
        "$(source "$sb/.agent/scripts/_issue_helpers.sh" && extract_gh_slug "git@gitlab.com:o/r.git")"
    assert_eq "stub's extract_gh_slug is the real one (GitHub origin)" "o/r" \
        "$(source "$sb/.agent/scripts/_issue_helpers.sh" && extract_gh_slug "git@github.com:o/r.git")"
    log="$sb/issue_lookup.log"
    : > "$log"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" ISSUE_LOOKUP_LOG="$log" \
        "$sb/.agent/scripts/worktree_create.sh" --allow-unverified-branch --issue rolker/ros2_network_monitor#27 \
        --type project --project tiered --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "issue_lookup called with exactly the qualified repo" \
        "rolker/ros2_network_monitor" "$(< "$log")"
    assert_contains "printed issue line names the qualified ref" \
        "Issue rolker/ros2_network_monitor#27:" "$out"
    assert_not_contains "workspace remote's repo never used" "rolker/agent_workspace" "$(< "$log")"
}

# ---- Contract & validator ----

test_validator_accepts_ros2_colcon() {
    echo "TEST: validate_adapter passes with the ros2_colcon type present"
    local sb out rc=0
    sb="$(make_sandbox)"
    out="$("$sb/.agent/scripts/validate_adapter.sh" 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "ros2_colcon complete" "ros2_colcon: all 14 verbs implemented" "$out"
    assert_contains "single_project still complete" "single_project: all 14 verbs implemented" "$out"
}

# ---- Distro resolution ----

test_distro_from_bootstrap_yaml() {
    echo "TEST: distro resolves from bootstrap.yaml and locates the underlay"
    local sb out
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(run_adapter "$sb" env)" || true
    assert_contains "underlay sourced from declared distro" "rosroot/fakefox/setup.bash" "$out"
}

test_distro_from_project_config() {
    echo "TEST: a ROS_DISTRO in a retired projects.d/<name>.sh or the shared project_config.sh is not read (issue #265 part 4)"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    # The manifest declares no distro; only the retired files do.
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    echo 'ROS_DISTRO="fakefox"' > "$sb/.agent/projects.d/tiered.sh"
    echo 'ROS_DISTRO="fakefox"' > "$sb/.agent/project_config.sh"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "cannot resolve the distro" "cannot resolve the ROS distro" "$out"
    assert_contains "names the registry line" "distro=<name> on the project's line" "$out"
    assert_not_contains "never offers the retired files" "ROS_DISTRO=<name>" "$out"
    assert_not_contains "no underlay from a retired file" "rosroot/fakefox/setup.bash" "$out"
}


test_distro_from_registry() {
    echo "TEST: distro= on the registry line wins; mismatch with the manifest fails loud (#265)"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    # Manifest silent on distro; registry declares it.
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    make_underlay "$sb" regfox
    sed -i'' -e "s|^tiered ros2_colcon.*|tiered ros2_colcon $proj distro=regfox|" "$sb/.agent/projects.local"
    out="$(run_adapter "$sb" env)" || true
    assert_contains "underlay from registry distro" "rosroot/regfox/setup.bash" "$out"
    # Registry and manifest agree: fine.
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: regfox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    out="$(run_adapter "$sb" env)" || true
    assert_contains "agreeing sources resolve" "rosroot/regfox/setup.bash" "$out"
    # Registry says regfox, manifest says fakefox: hard error.
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "mismatch exits nonzero" "1" "$rc"
    assert_contains "names both values" "registry says distro 'regfox'" "$out"
    assert_contains "names the manifest value" "says 'fakefox'" "$out"
    # The reserved name worktrees on the registry line: refused (issue 629).
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    make_underlay "$sb" worktrees
    sed -i'' -e "s|^tiered ros2_colcon.*|tiered ros2_colcon $proj distro=worktrees|" "$sb/.agent/projects.local"
    rc=0; out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "registry distro=worktrees: refused" "1" "$rc"
    assert_contains "registry distro=worktrees: reserved, said why" "the distro: 'worktrees' is reserved" "$out"
    assert_not_contains "registry distro=worktrees: no underlay sourced" "rosroot/worktrees/setup.bash" "$out"
}

test_distro_unresolvable_fails() {
    echo "TEST: undeclared distro fails loudly (no silent default)"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\n' \
        > "$proj/configs/manifest/bootstrap.yaml"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "explains how to declare" "cannot resolve the ROS distro" "$out"
}

test_missing_underlay_fails() {
    echo "TEST: missing distro underlay fails naming the expected path"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    rm -rf "$sb/rosroot/fakefox"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing underlay" "rosroot/fakefox/setup.bash" "$out"
}

test_missing_manifest_fails() {
    echo "TEST: hosting dir without a manifest fails with guidance"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    mkdir -p "$sb/projects/tiered"
    echo "tiered ros2_colcon projects/tiered" >> "$sb/.agent/projects.local"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "points at the expected manifest" "configs/manifest" "$out"
}

test_empty_layers_fails() {
    echo "TEST: an empty/comment-only layers.txt fails loudly instead of no-op success"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    printf '# no layers yet\n\n' > "$proj/configs/manifest/layers.txt"
    out="$(run_adapter "$sb" build 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the empty manifest" "defines no layers" "$out"
    assert_not_contains "no phantom success" "All layers built successfully" "$out"
}

test_traversal_layer_name_fails() {
    echo "TEST: a path-traversal layer name in layers.txt is rejected"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    printf 'l1\n../../escape\n' > "$proj/configs/manifest/layers.txt"
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the offending entry" "invalid layer name '../../escape'" "$out"
    assert_eq "nothing imported before the check" \
        "no" "$([ -f "$sb/vcs.log" ] && echo yes || echo no)"
}

test_broken_config_fails() {
    echo "TEST: ROS_ROOT_DIR comes from the environment (default /opt/ros); a retired config file is never sourced (issue #265 part 4)"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    # A retired config that would fail if sourced, and would point
    # ROS_ROOT_DIR elsewhere: neither happens.
    {
        echo "ROS_ROOT_DIR=\"$sb/elsewhere\""
        echo "false"
    } > "$sb/.agent/projects.d/tiered.sh"
    cp "$sb/.agent/projects.d/tiered.sh" "$sb/.agent/project_config.sh"
    out="$(run_adapter "$sb" env 2>&1)" || rc=$?
    assert_eq "exit 0: the config is not sourced" "0" "$rc"
    assert_contains "the underlay from the environment's ROS_ROOT_DIR" "$sb/rosroot/fakefox/setup.bash" "$out"
    assert_not_contains "no 'failed to source'" "failed to source" "$out"
    # Unset: the default /opt/ros (a fakefox underlay there never exists).
    rc=0
    out="$(cd "$sb" && unset ROS_ROOT_DIR && PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --project tiered env 2>&1)" || rc=$?
    assert_eq "unset: exits nonzero" "1" "$rc"
    assert_contains "unset: names the default underlay" "/opt/ros/fakefox/setup.bash" "$out"
    assert_contains "unset: says how to point it elsewhere" "set ROS_ROOT_DIR in the environment" "$out"
}

# ---- env verb ----

test_env_chain_order() {
    echo "TEST: env emits scrub + underlay + built layers in layers.txt order"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    # l1 and l2 are built; l3 is not (no install/).
    mkdir -p "$proj/layers/main/l1_ws/install" "$proj/layers/main/l2_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    touch "$proj/layers/main/l2_ws/install/local_setup.bash"
    out="$(run_adapter "$sb" env)" || true
    assert_contains "prefix-path scrub first" "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH" "$out"
    local expected
    expected="unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
source $proj/layers/main/l1_ws/install/local_setup.bash
source $proj/layers/main/l2_ws/install/local_setup.bash"
    assert_eq "exact chain, in order, unbuilt layer omitted" "$expected" "$out"
}

# ---- setup verb ----

test_setup_imports_each_layer() {
    echo "TEST: setup imports every layer's repos via vcs into src/"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "three imports logged in layer order" \
        "VCS_IMPORT:$proj/layers/main/l1_ws/src
VCS_IMPORT:$proj/layers/main/l2_ws/src
VCS_IMPORT:$proj/layers/main/l3_ws/src" "$(cat "$sb/vcs.log")"
    assert_contains "l1 got its own repos file" "pkg_a" "$(cat "$proj/layers/main/l1_ws/src/.vcs_input")"
    assert_contains "l2 got its own repos file" "pkg_c" "$(cat "$proj/layers/main/l2_ws/src/.vcs_input")"
}

test_setup_optional_layer_failure_tolerated() {
    echo "TEST: optional layer import failure warns and continues"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" VCS_FAIL_LAYERS="l3" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "setup still exits 0" "0" "$rc"
    assert_contains "warns about the optional layer" "optional layer 'l3'" "$out"
}

test_setup_required_layer_failure_aborts() {
    echo "TEST: non-optional layer import failure aborts setup"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" VCS_FAIL_LAYERS="l2" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the failing layer" "vcs import failed for layer 'l2'" "$out"
}

test_setup_requires_vcs() {
    echo "TEST: setup without vcstool fails loudly"
    local sb out rc=0 tool
    sb="$(make_sandbox)"
    make_colcon_project "$sb" >/dev/null
    # The host may have real vcstool installed, so an isolated PATH with
    # only the tools the dispatcher/adapter need — and no vcs — is the
    # only deterministic way to exercise the not-found branch.
    mkdir -p "$sb/isolatedbin"
    for tool in bash sh git grep sed awk cut head tail cat mkdir rm mv ln \
        basename dirname printf env ls sort wc; do
        command -v "$tool" >/dev/null 2>&1 \
            && ln -s "$(command -v "$tool")" "$sb/isolatedbin/$tool"
    done
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/isolatedbin" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing tool" "'vcs' (vcstool) not found" "$out"
}

# The real-tool test with no vcs on PATH: a loud skip, counted, when
# ROS2_COLCON_TESTS_REQUIRE_VCS is unset; a failure when it is set. Each
# case runs in a subshell with an empty PATH (the function returns before
# it needs any external tool) and sets or unsets the variable there, as this
# suite itself runs in CI with the variable set. The subshell prints its
# counters, so the suite's own PASS, FAIL and TOOL_SKIPPED stay untouched.
test_real_tool_case_without_vcs() {
    echo "TEST: the real-tool test without vcs skips, or fails where vcs is required"
    local emptybin out
    emptybin="$(mktemp -d -p "$SANDBOX")"
    out="$(unset ROS2_COLCON_TESTS_REQUIRE_VCS; PATH="$emptybin"; TOOL_SKIPPED=0; FAIL=0
        test_tool_real_init_and_sync
        echo "counters: TOOL_SKIPPED=$TOOL_SKIPPED FAIL=$FAIL")"
    assert_contains "variable unset: skips, saying so" "SKIPPED: vcs is not on PATH" "$out"
    assert_contains "variable unset: the skip is counted, no failure" \
        "counters: TOOL_SKIPPED=1 FAIL=0" "$out"
    out="$(export ROS2_COLCON_TESTS_REQUIRE_VCS=1; PATH="$emptybin"; TOOL_SKIPPED=0; FAIL=0
        test_tool_real_init_and_sync
        echo "counters: TOOL_SKIPPED=$TOOL_SKIPPED FAIL=$FAIL")"
    assert_contains "variable set: fails, naming vcs" \
        "FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS" "$out"
    assert_contains "variable set: counted as a failure, not a skip" \
        "counters: TOOL_SKIPPED=0 FAIL=1" "$out"
}

# ---- setup: manifest bootstrap (#237) ----

# A local "remote" manifest repo (git, branch fakefox) whose config dir holds
# a one-layer manifest, plus a bootstrap.yaml served via file:// (curl
# handles file URLs, so no network and no stub). Pattern B when a layer is
# given, Pattern A otherwise. Prints the bootstrap.yaml URL.
make_manifest_remote() {
    local sb="$1" layer="${2:-}" config_path="${3:-config}"
    local repo="$sb/remote/manifest_repo"
    mkdir -p "$repo/$config_path/repos"
    printf 'l1\n' > "$repo/$config_path/layers.txt"
    printf 'distro: fakefox\n' > "$repo/$config_path/bootstrap.yaml"
    write_repos_file "$repo/$config_path/repos/l1.repos" fakefox pkg_a
    git -C "$repo" init --quiet -b fakefox
    git -C "$repo" -c user.name=t -c user.email=t@t add -A
    git -C "$repo" -c user.name=t -c user.email=t@t commit --quiet -m init
    {
        echo "git_url: file://$repo"
        echo "branch: fakefox"
        [ -n "$layer" ] && echo "layer: $layer"
        [ "$config_path" != "config" ] && echo "config_path: $config_path"
        true
    } > "$sb/remote/bootstrap.yaml"
    echo "file://$sb/remote/bootstrap.yaml"
}

# Fresh (empty) hosting dir registered as tiered with the sandbox underlay.
make_fresh_project() {
    local sb="$1"
    mkdir -p "$sb/projects/tiered"
    echo "tiered ros2_colcon projects/tiered" >> "$sb/.agent/projects.local"
    make_underlay "$sb"
    echo "$sb/projects/tiered"
}

test_setup_bootstraps_manifest_pattern_b() {
    echo "TEST: setup on a fresh hosting dir bootstraps a Pattern B manifest from the settings file's bootstrap_url"
    local sb out rc=0 proj url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" l1)"
    printf 'bootstrap_url=%s\n' "$url" > "$sb/.agent/projects.d/tiered"
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "reports Pattern B" "Pattern B: layer=l1" "$out"
    assert_eq "manifest repo cloned into the layer's src" \
        "true" "$([ -d "$proj/layers/main/l1_ws/src/manifest_repo/.git" ] && echo true || echo false)"
    assert_eq "configs/manifest is a relative symlink into the clone" \
        "../layers/main/l1_ws/src/manifest_repo/config" "$(readlink "$proj/configs/manifest")"
    assert_eq "layer import ran after bootstrap" \
        "VCS_IMPORT:$proj/layers/main/l1_ws/src" "$(cat "$sb/vcs.log")"
    # Idempotent: a second setup must not re-fetch or re-clone.
    rc=0
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "second setup exits 0" "0" "$rc"
    assert_not_contains "second setup does not fetch again" "Fetching bootstrap" "$out"
}

test_setup_bootstraps_pattern_a_from_url_file() {
    echo "TEST: bootstrap falls back to configs/project_bootstrap.url; Pattern A clones standalone"
    local sb out rc=0 proj url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" "" manifests/site)"
    mkdir -p "$proj/configs"
    printf '  %s \n' "$url" > "$proj/configs/project_bootstrap.url"
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "reports Pattern A" "Pattern A" "$out"
    assert_eq "clone lands under configs/manifest_repo" \
        "true" "$([ -d "$proj/configs/manifest_repo/manifest_repo/.git" ] && echo true || echo false)"
    assert_eq "symlink honours config_path" \
        "manifest_repo/manifest_repo/manifests/site" "$(readlink "$proj/configs/manifest")"
}

test_setup_bootstrap_env_url_wins() {
    echo "TEST: BOOTSTRAP_URL in the environment overrides the settings file and the url file"
    local sb out rc=0 proj url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" l1)"
    printf 'bootstrap_url=file:///nonexistent/config.yaml\n' > "$sb/.agent/projects.d/tiered"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "fetched the env URL" "Fetching bootstrap config from $url" "$out"
    assert_eq "manifest present" "true" "$([ -f "$proj/configs/manifest/layers.txt" ] && echo true || echo false)"
}

test_setup_bootstrap_shared_url_is_reported() {
    echo "TEST: a MANIFEST_BOOTSTRAP_URL in the shared project_config.sh or a legacy .sh is not read; the settings file's is (issue #265 part 4)"
    local sb out rc url

    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_fresh_project "$sb" >/dev/null
    url="$(make_manifest_remote "$sb" l1)"
    printf 'MANIFEST_BOOTSTRAP_URL="%s"\n' "$url" > "$sb/.agent/project_config.sh"
    printf 'MANIFEST_BOOTSTRAP_URL="%s"\n' "$url" > "$sb/.agent/projects.d/tiered.sh"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "retired files only: exit 1" "1" "$rc"
    assert_contains "retired files only: no bootstrap URL" "no bootstrap URL to fetch one" "$out"
    assert_not_contains "retired files only: not fetched" "Fetching bootstrap config" "$out"
    assert_contains "retired files only: the settings command is offered" "project_setting.sh set tiered bootstrap_url=<url>" "$out"

    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_fresh_project "$sb" >/dev/null
    url="$(make_manifest_remote "$sb" l1)"
    printf 'MANIFEST_BOOTSTRAP_URL="file:///nonexistent/shared.yaml"\n' > "$sb/.agent/project_config.sh"
    printf 'bootstrap_url=%s\n' "$url" > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "settings-file URL: exit 0" "0" "$rc"
    assert_contains "settings-file URL: fetched" "Fetching bootstrap config from $url" "$out"
}

test_setup_fresh_dir_without_url_fails() {
    echo "TEST: fresh hosting dir with no bootstrap URL fails with guidance"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_fresh_project "$sb" >/dev/null
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing URL" "no bootstrap URL" "$out"
    assert_contains "names the settings command" "project_setting.sh set tiered bootstrap_url=<url>" "$out"
    assert_not_contains "never offers a retired config file" "MANIFEST_BOOTSTRAP_URL" "$out"
}

test_setup_bootstrap_rejects_unsafe_fields() {
    echo "TEST: bootstrap rejects traversal in config_path and invalid layer names"
    local sb out rc=0 proj url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" l1)"
    printf 'git_url: file://%s/remote/manifest_repo\nbranch: fakefox\nconfig_path: ../../etc\n' "$sb" \
        > "$sb/remote/bootstrap.yaml"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "traversal config_path exits nonzero" "1" "$rc"
    assert_contains "names config_path" "invalid 'config_path'" "$out"
    assert_eq "nothing cloned" "false" "$([ -e "$proj/configs/manifest_repo" ] && echo true || echo false)"
    printf 'git_url: file://%s/remote/manifest_repo\nbranch: fakefox\nlayer: ../x\n' "$sb" \
        > "$sb/remote/bootstrap.yaml"
    rc=0
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "bad layer exits nonzero" "1" "$rc"
    assert_contains "names layer" "invalid 'layer'" "$out"
}

test_setup_bootstrap_missing_fields_fails() {
    echo "TEST: bootstrap.yaml without git_url/branch fails before cloning"
    local sb out rc=0 url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_fresh_project "$sb" >/dev/null
    url="$(make_manifest_remote "$sb" l1)"
    printf 'branch: fakefox\n' > "$sb/remote/bootstrap.yaml"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the fields" "must define 'git_url' and 'branch'" "$out"
}

test_setup_bootstrap_config_path_dotdot_component_only() {
    echo "TEST: config_path rejects '..' only as a path component ('config..d' is accepted)"
    local sb out rc=0 proj url
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" "" config..d)"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "config..d exits 0" "0" "$rc"
    assert_eq "symlink targets config..d" \
        "manifest_repo/manifest_repo/config..d" "$(readlink "$proj/configs/manifest")"
    # A real '..' component nested inside the path is still rejected.
    printf 'git_url: file://%s/remote/manifest_repo\nbranch: fakefox\nconfig_path: config/../../etc\n' "$sb" \
        > "$sb/remote/bootstrap.yaml"
    rm -rf "$proj/configs"
    rc=0
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "nested .. component exits nonzero" "1" "$rc"
    assert_contains "names config_path" "invalid 'config_path'" "$out"
}

test_setup_bootstrap_reuse_requires_matching_origin() {
    echo "TEST: an existing clone dir is reused only when its origin matches git_url"
    local sb out rc=0 proj url clone_dir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" l1)"
    clone_dir="$proj/layers/main/l1_ws/src/manifest_repo"
    # Leftover from a bootstrap that pointed at a different repo.
    mkdir -p "$clone_dir"
    git -C "$clone_dir" init --quiet
    git -C "$clone_dir" remote add origin "file:///elsewhere/other_manifest.git"
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "mismatched origin exits nonzero" "1" "$rc"
    assert_contains "names both repos" "is a checkout of file:///elsewhere/other_manifest.git, not file://$sb/remote/manifest_repo" "$out"
    assert_eq "no symlink created" "false" "$([ -e "$proj/configs/manifest" ] && echo true || echo false)"
    # A non-git directory at the clone path is refused too.
    rm -rf "$clone_dir" && mkdir -p "$clone_dir"
    rc=0
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "non-git dir exits nonzero" "1" "$rc"
    assert_contains "says it is not a checkout" "not a git checkout" "$out"
}

test_setup_bootstrap_reuse_warns_on_branch_mismatch() {
    echo "TEST: a matching checkout on another branch is reused with a warning"
    local sb out rc=0 proj url clone_dir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_fresh_project "$sb")"
    url="$(make_manifest_remote "$sb" l1)"
    clone_dir="$proj/layers/main/l1_ws/src/manifest_repo"
    mkdir -p "$(dirname "$clone_dir")"
    git clone -q -b fakefox "file://$sb/remote/manifest_repo" "$clone_dir"
    git -C "$clone_dir" checkout -q -b feature/work
    out="$(cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" VCS_LOG="$sb/vcs.log" BOOTSTRAP_URL="$url" \
        run_in_ws "$sb" "$sb/.agent/scripts/adapter" --project tiered setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "warns with both branches" "on 'feature/work', bootstrap pins 'fakefox'" "$out"
    assert_eq "checkout left on its branch" "feature/work" "$(git -C "$clone_dir" branch --show-current)"
    assert_eq "manifest linked" "true" "$([ -f "$proj/configs/manifest/layers.txt" ] && echo true || echo false)"
}

test_setup_existing_manifest_skips_bootstrap() {
    echo "TEST: a hand-placed configs/manifest dir is used as-is (no fetch)"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    printf 'bootstrap_url=file:///nonexistent/config.yaml\n' > "$sb/.agent/projects.d/tiered"
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_not_contains "no fetch attempted" "Fetching bootstrap" "$out"
}

# ---- build verb ----

test_build_layer_order_and_cascade() {
    echo "TEST: build runs layers in order with cascading overlay environment"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a pkg_b
    populate_layer "$proj" l2 pkg_c
    populate_layer "$proj" l3 pkg_priv
    out="$(run_adapter "$sb" build 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "each layer built once, in order, seeing the layers below it" \
        "COLCON_RAN_IN:$proj/layers/main/l1_ws CMD:build SOURCED:base
COLCON_RAN_IN:$proj/layers/main/l2_ws CMD:build SOURCED:base+l1_ws
COLCON_RAN_IN:$proj/layers/main/l3_ws CMD:build SOURCED:base+l1_ws+l2_ws" \
        "$(cat "$sb/colcon.log")"
}

test_build_skips_layer_without_src() {
    echo "TEST: build skips layers with no src directory"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a
    populate_layer "$proj" l3 pkg_priv
    out="$(run_adapter "$sb" build 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "l2 skipped" "Skipping layer l2 (no src directory)" "$out"
    assert_not_contains "l2 never built" "l2_ws CMD:build" "$(cat "$sb/colcon.log")"
}

test_build_stops_on_failure() {
    echo "TEST: build stops at the failing layer and propagates its exit code"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a
    populate_layer "$proj" l2 pkg_c
    populate_layer "$proj" l3 pkg_priv
    mkdir -p "$proj/layers/main/l2_ws"
    touch "$proj/layers/main/l2_ws/.colcon_fail"
    out="$(run_adapter "$sb" build 2>&1)" || rc=$?
    assert_eq "colcon's exit code propagated" "3" "$rc"
    assert_contains "names the failing layer" "build failed for layer: l2" "$out"
    assert_not_contains "l3 never attempted" "l3_ws CMD:build" "$(cat "$sb/colcon.log")"
}

# ---- test verb ----

test_test_continues_past_failures() {
    echo "TEST: test verb runs every layer and reports all failures at the end"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a
    populate_layer "$proj" l2 pkg_c
    populate_layer "$proj" l3 pkg_priv
    mkdir -p "$proj/layers/main/l1_ws"
    touch "$proj/layers/main/l1_ws/.colcon_fail"
    out="$(run_adapter "$sb" test 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "l1 failure reported" "tests failed for layer: l1" "$out"
    assert_contains "later layers still tested" "l3_ws CMD:test" "$(cat "$sb/colcon.log")"
    assert_contains "summary lists the failed layer" "Tests failed in layers: l1" "$out"
}

# ---- repos / scope_for_pr ----

test_repos_lists_packages_across_layers() {
    echo "TEST: repos emits name:path for every package repo in every layer"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    populate_layer "$proj" l2 --git pkg_c
    # A non-git dir in src must not be listed.
    mkdir -p "$proj/layers/main/l2_ws/src/scratch"
    out="$(run_adapter "$sb" repos)" || true
    assert_eq "all package repos, layer order" \
        "pkg_a:$proj/layers/main/l1_ws/src/pkg_a
pkg_b:$proj/layers/main/l1_ws/src/pkg_b
pkg_c:$proj/layers/main/l2_ws/src/pkg_c" "$out"
}

test_repos_unconfigured_fails() {
    echo "TEST: repos fails before setup has run"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(run_adapter "$sb" repos 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "points at setup" "run: adapter setup" "$out"
}

test_scope_for_pr_nested_package() {
    echo "TEST: scope_for_pr resolves the owning package repo from a nested path"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a
    mkdir -p "$proj/layers/main/l1_ws/src/pkg_a/src/deep"
    out="$(run_adapter "$sb" scope_for_pr "$proj/layers/main/l1_ws/src/pkg_a/src/deep")" || true
    assert_eq "owner/repo of the package, not the layer" "owner/pkg_a" "$out"
    # A file path (package.xml) must resolve from its directory (#237).
    touch "$proj/layers/main/l1_ws/src/pkg_a/package.xml"
    out="$(run_adapter "$sb" scope_for_pr "$proj/layers/main/l1_ws/src/pkg_a/package.xml")" || true
    assert_eq "file path resolves via its parent dir" "owner/pkg_a" "$out"
}

# ---- worktree_repos / worktree_env (ADR-0012) ----

test_worktree_repos_requires_qualified_issue() {
    echo "TEST: ros2_colcon worktree_repos rejects a bare issue number"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a
    out="$(run_adapter "$sb" worktree_repos --issue 111 --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the qualified form" "requires a qualified --issue owner/repo#N" "$out"
}

test_worktree_repos_requires_layer_and_packages() {
    echo "TEST: ros2_colcon worktree_repos requires both --layer and --package-repos"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a
    out="$(run_adapter "$sb" worktree_repos --issue owner/repo#111 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names both flags" "requires both --layer" "$out"
}

test_worktree_repos_owning_and_sibling_branches() {
    echo "TEST: worktree_repos names the issue's own repo feature/issue-N, siblings qualified"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    out="$(run_adapter "$sb" worktree_repos --issue owner/pkg_a#111 --layer l1 --package-repos pkg_a,pkg_b)" || true
    assert_eq "owning repo plain, sibling qualified" \
        "$proj/layers/main/l1_ws/src/pkg_a	l1_ws/src/pkg_a	feature/issue-111
$proj/layers/main/l1_ws/src/pkg_b	l1_ws/src/pkg_b	feature/pkg_a-issue-111" "$out"
}

test_worktree_repos_unknown_package_fails() {
    echo "TEST: worktree_repos names an unknown package repo"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a
    out="$(run_adapter "$sb" worktree_repos --issue owner/pkg_a#111 --layer l1 --package-repos pkg_a,pkg_ghost 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing package" "package repo 'pkg_ghost' not found under layer 'l1'" "$out"
}

test_worktree_repos_wrong_layer_fails() {
    echo "TEST: worktree_repos names the layer a package actually lives in"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a
    populate_layer "$proj" l2 --git pkg_c
    out="$(run_adapter "$sb" worktree_repos --issue owner/pkg_a#111 --layer l1 --package-repos pkg_c 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the real layer" "'pkg_c' is in layer 'l2', not 'l1'" "$out"
}

test_worktree_env_for_package_worktree() {
    echo "TEST: worktree_env sources below-layer installs, same-layer install, then the worktree's own"
    local sb out proj wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    wt="$sb/wt"
    mkdir -p "$wt/l2_ws/install"
    touch "$wt/l2_ws/install/local_setup.bash"
    out="$(run_adapter "$sb" worktree_env --worktree "$wt")" || true
    local expected
    expected="unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $proj/layers/main/l1_ws/install/local_setup.bash ]; then source $proj/layers/main/l1_ws/install/local_setup.bash; fi
if [ -f $proj/layers/main/l2_ws/install/local_setup.bash ]; then source $proj/layers/main/l2_ws/install/local_setup.bash; fi
if [ -f $wt/l2_ws/install/local_setup.bash ]; then source $wt/l2_ws/install/local_setup.bash; fi"
    assert_eq "below-layer, same-layer (hosted, not built), worktree's own — all runtime-guarded" "$expected" "$out"
    # ADR-0012: the colcon-specific COLCON_IGNORE marker for the worktrees dir
    # is written here by the adapter, not by the generic worktree helpers.
    assert_eq "worktree_env writes an empty COLCON_IGNORE in the worktree's parent dir" \
        "yes" "$([ -f "$sb/COLCON_IGNORE" ] && [ ! -s "$sb/COLCON_IGNORE" ] && echo yes || echo no)"
    out="$(run_adapter "$sb" worktree_env --worktree "$wt")" || true
    assert_eq "second worktree_env call is idempotent (marker still present, output unchanged)" "$expected" "$out"

    local wt_env="$sb/wt_env.sh"
    printf '%s\n' "$out" > "$wt_env"
    assert_eq "sourcing under set -e with no missing-file install exits 0 (l2's own is built here)" \
        "ok" "$(bash -c "set -e; source '$wt_env'; echo ok" 2>&1)"
}

test_worktree_env_last_line_never_fails_under_set_e() {
    echo "TEST: env.sh's last line is always a zero-exit guard, even when no install exists at all"
    local sb out proj wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    # No installs anywhere — the worst case: every conditional line's
    # [ -f ] test is false, including whichever one is last.
    wt="$sb/wt"
    mkdir -p "$wt/l1_ws"
    out="$(run_adapter "$sb" worktree_env --worktree "$wt")" || true
    local env_file="$sb/env.sh"
    printf '%s\n' "$out" > "$env_file"
    local result
    result="$(bash -c "set -e; source '$env_file'; echo ok" 2>&1)"
    assert_eq "'source env.sh' under set -e still reaches 'echo ok'" "ok" "$result"
}

test_worktree_env_runtime_guard_picks_up_install_built_after_generation() {
    echo "TEST: env.sh's own-install line is a runtime guard, not a generation-time snapshot"
    local sb out proj wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    wt="$sb/wt"
    mkdir -p "$wt/l1_ws"
    # Generate env.sh before the worktree's own install exists at all —
    # this is exactly worktree_create.sh's ordering (env.sh is written once,
    # before any build.sh/test.sh run).
    out="$(run_adapter "$sb" worktree_env --worktree "$wt")" || true
    local env_file="$sb/env.sh"
    printf '%s\n' "$out" > "$env_file"
    assert_not_contains "no install exists yet: nothing marks itself built" \
        "MARKER_SET" "$(bash -c "MARKER=unset; source '$env_file' >/dev/null 2>&1; echo \$MARKER")"

    # Now "build": create the worktree's own install with a stub
    # local_setup.bash that sets a marker. Re-sourcing the SAME env.sh
    # (never regenerated) must now pick it up.
    mkdir -p "$wt/l1_ws/install"
    echo 'export MARKER=MARKER_SET' > "$wt/l1_ws/install/local_setup.bash"
    local after
    after="$(bash -c "MARKER=unset; source '$env_file' >/dev/null 2>&1; echo \$MARKER")"
    assert_eq "the pre-generated env.sh now sources the freshly built install" "MARKER_SET" "$after"
}

test_worktree_env_no_layer_ws_fails() {
    echo "TEST: worktree_env fails when no <layer>_ws directory exists under the worktree"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(run_adapter "$sb" worktree_env --worktree "$sb/empty_wt" 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing dir" "no <layer>_ws directory found" "$out"
}

# ---- sync verb ----

test_sync_pull_skip_fetch() {
    echo "TEST: sync pulls on the pinned branch, skips dirty, fetches elsewhere"
    local sb out rc=0 proj mdir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    mdir="$proj/configs/manifest"
    write_repos_file "$mdir/repos/l1.repos" fakefox pkg_pull pkg_dirty pkg_feature
    printf 'l1\n' > "$mdir/layers.txt"
    : > "$mdir/optional_layers.txt"

    # Local origin with a 'fakefox' branch and one extra upstream commit.
    local origin="$sb/origin_pkg_pull"
    git -C "$(mkdir -p "$origin" && echo "$origin")" init --quiet -b fakefox
    (cd "$origin" && echo v1 > f.txt && git add f.txt \
        && git -c user.name=t -c user.email=t@t commit -qm v1)
    local src="$proj/layers/main/l1_ws/src"
    mkdir -p "$src"
    git clone --quiet "$origin" "$src/pkg_pull" 2>/dev/null
    git -C "$src/pkg_pull" config user.name t
    git -C "$src/pkg_pull" config user.email t@t
    (cd "$origin" && echo v2 > f.txt \
        && git -c user.name=t -c user.email=t@t commit -qam v2)

    # Dirty checkout on the pinned branch.
    git clone --quiet "$origin" "$src/pkg_dirty" 2>/dev/null
    echo local-edit >> "$src/pkg_dirty/f.txt"

    # Clean checkout on a feature branch.
    git clone --quiet "$origin" "$src/pkg_feature" 2>/dev/null
    git -C "$src/pkg_feature" checkout --quiet -b feature/x

    out="$(run_adapter "$sb" sync 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "pinned-branch repo pulled the upstream commit" \
        "v2" "$(cat "$src/pkg_pull/f.txt")"
    assert_contains "dirty repo skipped" "pkg_dirty: skipped (uncommitted changes)" "$out"
    assert_eq "dirty repo untouched" \
        "yes" "$(grep -q local-edit "$src/pkg_dirty/f.txt" && echo yes || echo no)"
    assert_contains "feature-branch repo fetched, not pulled" \
        "pkg_feature: on 'feature/x' (pinned: fakefox) — fetching" "$out"
}

# ---- validate verb ----

test_validate_passes_matching_checkout() {
    echo "TEST: validate passes when the checkout matches the manifest"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a pkg_b
    populate_layer "$proj" l2 pkg_c
    # l3 is optional and absent — allowed.
    out="$(run_adapter "$sb" validate 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "reports success" "matches the manifest" "$out"
}

test_validate_flags_missing_repo() {
    echo "TEST: validate flags a pinned repo that is not checked out"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a
    populate_layer "$proj" l2 pkg_c
    out="$(run_adapter "$sb" validate 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "names the missing repo" "repo 'pkg_b' pinned in l1.repos but not checked out" "$out"
}

test_validate_flags_unsetup_layer() {
    echo "TEST: validate flags a required layer that was never set up"
    local sb out rc=0 proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a pkg_b
    out="$(run_adapter "$sb" validate 2>&1)" || rc=$?
    assert_eq "exits nonzero" "1" "$rc"
    assert_contains "points at setup" "layer 'l2': not set up" "$out"
}

# ---- install / dispatcher integration ----

test_install_noop_by_default() {
    echo "TEST: install no-ops without INSTALL_CMD (colcon installs during build)"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(run_adapter "$sb" install 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "explains the no-op" "nothing to install" "$out"
}

test_cwd_discovery_resolves_colcon_project() {
    echo "TEST: cwd inside the hosting dir resolves the ros2_colcon project"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 pkg_a
    out="$(cd "$proj/layers/main/l1_ws" && "$sb/.agent/scripts/adapter" project_root)" || true
    assert_eq "resolved from deep inside a layer" "$proj" "$out"
}

# ---- repo_pin (ADR-0019) ----

# Write a .repos file from name=version pairs; the version is written as
# given, so a test can quote it.
write_pin_repos() {  # <file> <name=version>...
    local file="$1" pair
    shift
    {
        echo "repositories:"
        for pair in "$@"; do
            echo "  ${pair%%=*}:"
            echo "    type: git"
            echo "    url: file:///nonexistent/${pair%%=*}.git"
            echo "    version: ${pair#*=}"
        done
    } > "$file"
}

# A committed package checkout under <layer>/src/<name> whose origin is a
# local bare repo holding main, a branch "pinned" and a tag "v1.0". Prints
# the full sha of main's commit.
make_pin_pkg() {  # <sb> <proj> <layer> <name>
    local sb="$1" proj="$2" layer="$3" name="$4" dir
    dir="$proj/layers/main/${layer}_ws/src/$name"
    make_committed_pkg_repo "$proj" "$layer" "$name"
    git init --quiet --bare -b main "$sb/${name}_origin.git"
    git -C "$dir" remote set-url origin "$sb/${name}_origin.git"
    git -C "$dir" branch --quiet pinned
    git -C "$dir" tag v1.0
    git -C "$dir" push --quiet origin main pinned v1.0
    git -C "$dir" fetch --quiet origin
    git -C "$dir" rev-parse HEAD
}

test_repo_pin_kinds_online() {
    echo "TEST: repo_pin prints the pinned ref and its kind, judged by origin"
    local sb out rc proj sha
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    sha="$(make_pin_pkg "$sb" "$proj" l1 pkg_a)"
    local kind ref pair
    # An uppercase sha is a commit too: git reads object names in either case.
    for pair in "pinned=branch" "v1.0=tag" "$sha=commit" "${sha^^}=commit" "nowhere=unknown"; do
        ref="${pair%%=*}"
        kind="${pair#*=}"
        write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=$ref" "pkg_b=fakefox"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "$kind: exit 0" "0" "$rc"
        assert_eq "$kind: ref and kind" "$ref	$kind" "$out"
    done
}

test_repo_pin_branch_before_tag() {
    echo "TEST: repo_pin calls a ref that is both a branch and a tag on origin a branch"
    local sb out proj dir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    git -C "$dir" tag pinned main
    git -C "$dir" push --quiet origin refs/tags/pinned
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>/dev/null)" || true
    assert_eq "branch wins" "pinned	branch" "$out"
}

test_repo_pin_strips_quotes() {
    echo "TEST: repo_pin strips YAML quoting around the ref"
    local sb out proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    make_pin_pkg "$sb" "$proj" l1 pkg_b >/dev/null
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" 'pkg_a="pinned"' "pkg_b='v1.0'"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>/dev/null)" || true
    assert_eq "double quotes stripped" "pinned	branch" "$out"
    out="$(run_adapter "$sb" repo_pin pkg_b 2>/dev/null)" || true
    assert_eq "single quotes stripped" "v1.0	tag" "$out"
}

test_repo_pin_reads_version_as_yaml() {
    echo "TEST: repo_pin keeps a '#' inside a ref, drops a comment and a CRLF, refuses a stray quote"
    local sb out rc proj dir f
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    # Both "fix" and "fix#12" are branches on origin: cutting at the "#"
    # would answer with the wrong, existing branch.
    git -C "$dir" branch --quiet fix
    git -C "$dir" branch --quiet 'fix#12'
    git -C "$dir" push --quiet origin fix 'fix#12'
    f="$proj/configs/manifest/repos/l1.repos"
    local pair want
    for pair in 'fix#12|fix#12	branch' '"fix#12"|fix#12	branch' \
        '"fix#12" # pinned for #12|fix#12	branch' 'fix # a comment|fix	branch'; do
        write_pin_repos "$f" "pkg_a=${pair%%|*}"
        want="${pair#*|}"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[${pair%%|*}]: exit 0" "0" "$rc"
        assert_eq "[${pair%%|*}]: ref and kind" "$want" "$out"
    done
    # A CRLF file: the CR is a line end, not part of the ref.
    printf 'repositories:\r\n  pkg_a:\r\n    type: git\r\n    version: pinned\r\n' > "$f"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "CRLF: exit 0" "0" "$rc"
    assert_eq "CRLF: no CR in the ref" "pinned	branch" "$out"
    # A comment right after the key is no ref: the value is empty, refused.
    for pair in ' # TODO pin' '#main'; do
        write_pin_repos "$f" "pkg_a=$pair"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[$pair]: exit 1" "1" "$rc"
        assert_contains "[$pair]: empty version" "has an empty version: in layer 'l1'" "$out"
    done
    # A quote that does not close the value cleanly, or a backslash escape
    # the parser does not decode ("a\" #b" is YAML's 'a" #b', "v\x31.0"
    # its 'v1.0'), is refused, not cut to a ref nobody pinned.
    for pair in '"fix' "fix'" 'fi"x' "'stable''next'" '"main" extra' '"x\"y"' '"main"#c' \
        '"a\" #b"' '"v\x31.0"' "'a\\b'"; do
        write_pin_repos "$f" "pkg_a=$pair"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[$pair]: exit 1" "1" "$rc"
        assert_contains "[$pair]: says why" \
            "cannot be read as a ref (a stray quote, a backslash escape or a carriage return)" "$out"
    done
}

test_repo_pin_refuses_yaml_typed_plain_pins() {
    echo "TEST: repo_pin refuses an unquoted pin only when YAML's reading changes the text"
    local sb out rc proj dir f row val what got
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    git -C "$dir" tag 1.10
    git -C "$dir" branch --quiet 2.0
    git -C "$dir" branch --quiet True
    git -C "$dir" push --quiet origin refs/tags/1.10 2.0 True
    f="$proj/configs/manifest/repos/l1.repos"
    # value|what YAML reads it as|what vcstool (str() of it) checks out;
    # an empty "checks out" means the shell cannot work it out exactly.
    local -a refused=(
        '1.10|the number 1.1|1.1'
        '1.50|the number 1.5|1.5'
        '017|the number 15|15'
        '+5|the number 5|5'
        '1_000|the number 1000|1000'
        '0x1F|the number 31|31'
        'yes|the bool True|True'
        'true|the bool True|True'
        'TRUE|the bool True|True'
        'Off|the bool False|False'
        'false|the bool False|False'
        'FALSE|the bool False|False'
        '~|null|None'
        'Null|null|None'
        '.inf|the float inf|inf'
        '1.5e+3|a float|'
        '0.00001|a float|'
        "!tag|YAML syntax, not text ('!' starts it)|"
        "&anchor|YAML syntax, not text ('&' starts it)|"
        "@x|YAML syntax, not text ('@' starts it)|"
    )
    for row in "${refused[@]}"; do
        val="${row%%|*}"
        what="${row#*|}"
        got="${what#*|}"
        what="${what%|*}"
        write_pin_repos "$f" "pkg_a=$val"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[$val]: exit 1" "1" "$rc"
        assert_contains "[$val]: says what YAML reads" "unquoted, which YAML reads as $what," "$out"
        if [ -n "$got" ]; then
            assert_contains "[$val]: says what vcstool checks out" \
                "so vcstool would check out '$got', not '$val'" "$out"
        fi
        assert_contains "[$val]: asks for quotes" "quote it: version: \"$val\"" "$out"
    done
    # str() gives these back as written, so vcstool checks out the text:
    # accepted unquoted. 1e+5 has no dot, so PyYAML keeps it a string;
    # True and False are bools whose str() is the same text.
    local -a kept=(2.0 1.0 1.5 0.3 2024 0 -5 1e+5 True False
        1234567890123456789012345678901234567890)
    for val in "${kept[@]}"; do
        write_pin_repos "$f" "pkg_a=$val"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[$val]: exit 0" "0" "$rc"
        assert_eq "[$val]: the ref as written" "$val" "${out%%$'\t'*}"
    done
    write_pin_repos "$f" "pkg_a=2.0"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>/dev/null)" || true
    assert_eq "an unquoted release branch 2.0 is that branch" "2.0	branch" "$out"
    write_pin_repos "$f" "pkg_a=True"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>/dev/null)" || true
    assert_eq "an unquoted branch True is that branch" "True	branch" "$out"
    for val in '"1.10"' "'1.10'"; do
        write_pin_repos "$f" "pkg_a=$val"
        rc=0
        out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
        assert_eq "[$val]: exit 0" "0" "$rc"
        assert_eq "[$val]: the tag as written" "1.10	tag" "$out"
    done
    # The same ref, quoted in one layer and plain in another: the plain
    # one is still read as 1.1 there, so it is refused, naming that layer.
    write_pin_repos "$f" 'pkg_a="1.10"'
    write_pin_repos "$proj/configs/manifest/repos/l2.repos" "pkg_a=1.10"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "plain in l2 only: exit 1" "1" "$rc"
    assert_contains "plain in l2 only: names l2" "in layer 'l2' unquoted" "$out"
}

# The full input table for the .repos parser that repo_pin, sync and
# validate share: each "version:" text (after "    version:"), the value
# _rc_repos_entries emits for it, and the form --detail adds (quoted or
# plain; repo_pin refuses a plain value YAML types as a non-string). sync
# reads the plain "<name>\t<value>" output, which must not change for any
# row (an unquoted 1.10 stays "1.10" there); validate reads only the
# names, so every row must still emit its name.
test_repos_entries_parser_table() {
    echo "TEST: _rc_repos_entries reads each version: form as the table says"
    local sb f i=0 row input want form got
    sb="$(make_sandbox)"
    f="$sb/table.repos"
    local -a rows=(
        ' pinned|pinned|plain'
        ' fix#12|fix#12|plain'
        ' fix # a comment|fix|plain'
        ' "fix#12"|fix#12|quoted'
        " 'v1.0'|v1.0|quoted"
        ' "fix#12" # pinned for #12|fix#12|quoted'
        "  'v1.0'   |v1.0|quoted"
        '  # TODO pin||plain'
        ' #main||plain'
        '||plain'
        ' ""||quoted'
        $' dev\r|dev|plain'
        $' "dev"\r|dev|quoted'
        $' dev # c\r|dev|plain'
        ' "fix|"fix|plain'
        " fix'|fix'|plain"
        ' fi"x|fi"x|plain'
        " 'stable''next'|'stable''next'|plain"
        ' "main" extra|"main" extra|plain'
        ' "x\"y"|"x\"y"|plain'
        ' "main"#c|"main"#c|plain'
        ' "a\" #b"|"a\"|plain'
        ' "v\x31.0"|"v\x31.0"|plain'
        " 'a\\b'|a\\b|quoted"
        ' 1.10|1.10|plain'
        ' "1.10"|1.10|quoted'
        " '1.10'|1.10|quoted"
        ' yes|yes|plain'
        ' True|True|plain'
        ' false|false|plain'
        ' ~|~|plain'
        ' 0x1F|0x1F|plain'
        ' .inf|.inf|plain'
        ' !tag|!tag|plain'
        ' 2024-01-01|2024-01-01|plain'
        ' 2.0|2.0|plain'
        ' 2024|2024|plain'
        ' 1.50|1.50|plain'
        ' 017|017|plain'
    )
    {
        echo "repositories:"
        for row in "${rows[@]}"; do
            i=$((i + 1))
            printf '  r%d:\n    type: git\n    version:%s\n' "$i" "${row%%|*}"
        done
        printf '  noversion:\n    type: git\n'
    } > "$f"
    local parsed detailed
    parsed="$(bash -c 'source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_repos_entries "$2"' \
        _ "$sb" "$f")"
    detailed="$(bash -c 'source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_repos_entries "$2" --detail' \
        _ "$sb" "$f")"
    i=0
    for row in "${rows[@]}"; do
        i=$((i + 1))
        input="${row%%|*}"
        want="${row#*|}"
        form="${want#*|}"
        want="${want%|*}"
        got="$(awk -F'\t' -v n="r$i" '$1 == n { print; f = 1 } END { if (!f) print "<missing>" }' <<< "$parsed")"
        assert_eq "version:${input//$'\r'/\\r} -> [$want]" "r$i	$want" "$got"
        got="$(awk -F'\t' -v n="r$i" '$1 == n { print; f = 1 } END { if (!f) print "<missing>" }' <<< "$detailed")"
        assert_eq "version:${input//$'\r'/\\r} --detail -> [$want] $form" "r$i	$want	$form" "$got"
    done
    assert_not_contains "no version: key: left out without --detail" "noversion" "$parsed"
    assert_contains "no version: key: form none with --detail" $'\nnoversion\t\tnone' $'\n'"$detailed"
}

test_sync_reads_quoted_and_commented_pins() {
    echo "TEST: sync sees a quoted, commented pin as the branch, and a comment-only pin as none"
    local sb out rc=0 proj mdir origin src
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    mdir="$proj/configs/manifest"
    printf 'l1\n' > "$mdir/layers.txt"
    : > "$mdir/optional_layers.txt"
    printf 'repositories:\n  pkg_q:\n    type: git\n    version: "fakefox" # pinned\n  pkg_c:\n    type: git\n    version:  # TODO pin\n' \
        > "$mdir/repos/l1.repos"
    origin="$sb/origin_q"
    git -C "$(mkdir -p "$origin" && echo "$origin")" init --quiet -b fakefox
    (cd "$origin" && echo v1 > f.txt && git add f.txt \
        && git -c user.name=t -c user.email=t@t commit -qm v1)
    src="$proj/layers/main/l1_ws/src"
    mkdir -p "$src"
    git clone --quiet "$origin" "$src/pkg_q" 2>/dev/null
    git clone --quiet "$origin" "$src/pkg_c" 2>/dev/null
    out="$(run_adapter "$sb" sync 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "quoted pin with a comment: on its branch, pulled" "pkg_q: on 'fakefox' — pulling" "$out"
    assert_contains "comment-only pin: no branch, fetched" "pkg_c: on 'fakefox' (pinned: ) — fetching" "$out"
    rc=0
    out="$(run_adapter "$sb" validate 2>&1)" || rc=$?
    assert_contains "validate sees both repos checked out" "checkout matches the manifest" "$out"

    # A detached checkout has no branch: an empty pin (comment-only, or
    # "") must not match it. Sync fetches, so origin's new commit arrives.
    local pin new
    for pin in '  # TODO pin' ' ""'; do
        rm -rf "$src/pkg_d"
        git clone --quiet "$origin" "$src/pkg_d" 2>/dev/null
        git -C "$src/pkg_d" checkout --quiet --detach
        (cd "$origin" && echo "$pin" >> f.txt \
            && git -c user.name=t -c user.email=t@t commit -qam more)
        new="$(git -C "$origin" rev-parse HEAD)"
        printf 'repositories:\n  pkg_d:\n    type: git\n    version:%s\n' "$pin" > "$mdir/repos/l1.repos"
        rc=0
        out="$(run_adapter "$sb" sync 2>&1)" || rc=$?
        assert_eq "detached, pin [$pin]: exit 0" "0" "$rc"
        assert_contains "detached, pin [$pin]: fetched" "pkg_d: on 'detached' (pinned: ) — fetching" "$out"
        assert_not_contains "detached, pin [$pin]: not pulled" "pull failed" "$out"
        assert_eq "detached, pin [$pin]: origin's new commit fetched" "$new" \
            "$(git -C "$src/pkg_d" rev-parse refs/remotes/origin/fakefox)"
    done
}

test_repo_pin_deleted_upstream_branch_is_not_a_branch() {
    echo "TEST: repo_pin does not call a branch deleted on origin a branch, though a stale remote ref is left"
    local sb out err proj dir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    git --git-dir="$sb/pkg_a_origin.git" branch --quiet -D pinned
    # Not pruned: refs/remotes/origin/pinned is still there.
    git -C "$dir" show-ref --verify --quiet refs/remotes/origin/pinned
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned"
    err="$sb/err"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>"$err")" || true
    assert_eq "unknown, not branch" "pinned	unknown" "$out"
    assert_not_contains "online: no unverified note" "unverified" "$(< "$err")"
}

test_repo_pin_offline_uses_local_refs() {
    echo "TEST: repo_pin falls back to local refs when origin cannot be reached, and says so"
    local sb out err proj dir
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    git -C "$dir" remote set-url origin "$sb/gone.git"
    err="$sb/err"
    local pair ref kind
    for pair in "pinned=branch" "v1.0=tag" "nowhere=unknown"; do
        ref="${pair%%=*}"
        kind="${pair#*=}"
        write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=$ref"
        out="$(run_adapter "$sb" repo_pin pkg_a 2>"$err")" || true
        assert_eq "offline $kind" "$ref	$kind" "$out"
        assert_contains "offline $kind: says unverified" "could not be reached" "$(< "$err")"
    done
    # A local branch of that name is not origin's: not enough offline either.
    git -C "$dir" branch --quiet localonly
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=localonly"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>/dev/null)" || true
    assert_eq "a local-only branch is unknown" "localonly	unknown" "$out"
}

test_repo_pin_hanging_origin_is_bounded() {
    echo "TEST: repo_pin bounds its origin query and falls back to local refs when origin hangs"
    if ! command -v timeout >/dev/null 2>&1; then
        echo "  SKIP: no timeout command"
        return 0
    fi
    local sb out err proj dir shim pidfile started elapsed
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    dir="$proj/layers/main/l1_ws/src/pkg_a"
    # An ssh origin whose "ssh" blocks, as a passphrase or host-key prompt
    # or a stalled host would. Only WT_FETCH_TIMEOUT can end it; the
    # ceiling below is far above the 2s limit and far below the block.
    shim="$sb/hang-ssh"
    pidfile="$sb/hang-ssh.pid"
    printf '#!/usr/bin/env bash\necho $$ > "%s"\nexec sleep 300\n' "$pidfile" > "$shim"
    chmod +x "$shim"
    git -C "$dir" remote set-url origin "ssh://git@example.invalid/pkg_a.git"
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned"
    err="$sb/err"
    started=$SECONDS
    out="$(GIT_SSH_COMMAND="$shim" WT_FETCH_TIMEOUT=2 run_adapter "$sb" repo_pin pkg_a 2>"$err")" || true
    elapsed=$((SECONDS - started))
    local reached=no
    if [ -s "$pidfile" ]; then
        reached=yes
        kill "$(< "$pidfile")" 2>/dev/null || true
    fi
    assert_eq "the hanging ssh was reached" "yes" "$reached"
    assert_eq "local answer: branch" "pinned	branch" "$out"
    assert_contains "names the timeout" "did not answer within 2s" "$(< "$err")"
    assert_contains "says unverified" "(unverified)" "$(< "$err")"
    assert_eq "ended by WT_FETCH_TIMEOUT, not by the block (${elapsed}s < 60s)" "yes" \
        "$([ "$elapsed" -lt 60 ] && echo yes || echo no)"
}

test_repo_pin_not_cloned() {
    echo "TEST: repo_pin for a repo not cloned yet: unknown (or commit for a full sha), unverified"
    local sb out err proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    err="$sb/err"
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned" \
        "pkg_b=0123456789abcdef0123456789abcdef01234567"
    out="$(run_adapter "$sb" repo_pin pkg_a 2>"$err")" || true
    assert_eq "unknown" "pinned	unknown" "$out"
    assert_contains "says not cloned" "not a cloned repository" "$(< "$err")"
    out="$(run_adapter "$sb" repo_pin pkg_b 2>/dev/null)" || true
    assert_eq "full sha is a commit" "0123456789abcdef0123456789abcdef01234567	commit" "$out"
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" \
        "pkg_b=0123456789ABCDEF0123456789ABCDEF01234567"
    out="$(run_adapter "$sb" repo_pin pkg_b 2>/dev/null)" || true
    assert_eq "uppercase full sha is a commit" "0123456789ABCDEF0123456789ABCDEF01234567	commit" "$out"
}

test_repo_pin_not_found() {
    echo "TEST: repo_pin names the known repos when the name is not pinned"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    out="$(run_adapter "$sb" repo_pin pkg_ghost 2>&1)" || rc=$?
    assert_eq "exits 1" "1" "$rc"
    assert_contains "names the known repos" \
        "no repository 'pkg_ghost' pinned in the manifest (known: pkg_a pkg_b pkg_c pkg_priv)" "$out"
    rc=0
    out="$(run_adapter "$sb" repo_pin 2>&1)" || rc=$?
    assert_eq "no name exits 1" "1" "$rc"
    assert_contains "names the usage" "repo_pin requires a repository name" "$out"
}

test_repo_pin_entry_without_version() {
    echo "TEST: repo_pin names an entry with no version: key, rather than calling it not pinned"
    local sb out rc proj f
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    f="$proj/configs/manifest/repos/l1.repos"
    printf 'repositories:\n  pkg_a:\n    type: git\n    url: file:///nonexistent/pkg_a.git\n  pkg_b:\n    type: git\n    version: main\n' > "$f"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "no version: exit 1" "1" "$rc"
    assert_contains "no version: its own message" "'pkg_a' has no version: key in layer 'l1'" "$out"
    assert_not_contains "no version: not 'not pinned'" "no repository 'pkg_a'" "$out"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_ghost 2>&1)" || rc=$?
    assert_eq "unknown name: exit 1" "1" "$rc"
    assert_contains "the versionless entry is a known repo" "known: pkg_a pkg_b" "$out"
    # Pinned in one layer, unpinned in another: the refs differ.
    write_pin_repos "$proj/configs/manifest/repos/l2.repos" "pkg_a=main"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "pinned in one layer only: exit 1" "1" "$rc"
    assert_contains "names both" "l1 (no version:), l2 (main); pass --layer <l>" "$out"
}

test_repo_pin_two_layers() {
    echo "TEST: repo_pin for a repo pinned in two layers: same ref answers, different refs need --layer"
    local sb out rc proj
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    make_pin_pkg "$sb" "$proj" l1 pkg_a >/dev/null
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned"
    write_pin_repos "$proj/configs/manifest/repos/l2.repos" "pkg_a=pinned" "pkg_c=fakefox"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "same ref: exit 0" "0" "$rc"
    assert_eq "same ref: one answer" "pinned	branch" "$out"
    write_pin_repos "$proj/configs/manifest/repos/l2.repos" "pkg_a=v1.0" "pkg_c=fakefox"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a 2>&1)" || rc=$?
    assert_eq "different refs: exit 1" "1" "$rc"
    assert_contains "names both layers and refs" "l1 (pinned), l2 (v1.0); pass --layer <l>" "$out"
    out="$(run_adapter "$sb" repo_pin pkg_a --layer l1 2>/dev/null)" || true
    assert_eq "--layer l1 answers" "pinned	branch" "$out"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_c --layer l1 2>&1)" || rc=$?
    assert_eq "not in that layer: exit 1" "1" "$rc"
    assert_contains "names the layer" "no repository 'pkg_c' pinned in layer 'l1' of the manifest" "$out"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_a --layer nolayer 2>&1)" || rc=$?
    assert_eq "unknown layer: exit 1" "1" "$rc"
    assert_contains "names the bad layer" "layer 'nolayer' is not defined" "$out"
    # The same ref in two layers, cloned only in the later one: the kind is
    # judged where it is cloned, as --layer l2 would judge it.
    make_pin_pkg "$sb" "$proj" l2 pkg_b >/dev/null
    [ ! -e "$proj/layers/main/l1_ws/src/pkg_b" ] || rm -rf "$proj/layers/main/l1_ws/src/pkg_b"
    write_pin_repos "$proj/configs/manifest/repos/l1.repos" "pkg_a=pinned" "pkg_b=pinned"
    write_pin_repos "$proj/configs/manifest/repos/l2.repos" "pkg_b=pinned"
    local err="$sb/err"
    rc=0
    out="$(run_adapter "$sb" repo_pin pkg_b 2>"$err")" || rc=$?
    assert_eq "cloned in l2 only: exit 0" "0" "$rc"
    assert_eq "cloned in l2 only: judged there" "pinned	branch" "$out"
    assert_not_contains "cloned in l2 only: verified" "unverified" "$(< "$err")"
    out="$(run_adapter "$sb" repo_pin pkg_b --layer l2 2>/dev/null)" || true
    assert_eq "--layer l2 agrees" "pinned	branch" "$out"
}

# ---- toolchain for the tool-route tests ----
#
# The resolver these tests run is the installed repos-manifest: the tool
# lives in its own repository (https://github.com/rolker/repos-manifest)
# since #675, and the workspace installs it at the pin in
# .agent/repos-manifest.version. The interpreter is REPOS_MANIFEST_TEST_PYTHON
# when that is set (the nightly test-suite check sets it to the main
# checkout's venv Python, since its copy of the workspace has no venv), and
# otherwise the first that imports both yaml and repos_manifest: the main
# checkout's .venv python (the tool the adapter runs), the python of a
# repos-manifest on PATH (CI installs one), then python3 (probed with -E, not -I, so a tool in the user's
# site-packages counts as it does on PATH). When none can, the tests are
# SKIPPED loudly, and that is a FAILURE where the resolver is meant to be
# present: REPOS_MANIFEST_TEST_PYTHON set, a repos-manifest on PATH, a
# main-checkout .venv/bin/repos-manifest, or CI set (both CI jobs that run
# this suite install the resolver, so a quiet skip there would pass the job
# without running these tests).

MR_PY=""
MR_SKIPPED=0
mr_pick_python() {
    local c onpath shebang line2 common
    local -a cands=()
    # The interpreter named by REPOS_MANIFEST_TEST_PYTHON (the nightly
    # check names the main checkout's venv Python): that one alone. It must
    # be an executable path, as in the register suites: a bare name would
    # pass the import and leave a python3 -> python3 link in a sandbox.
    if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ]; then
        if [ -x "$REPOS_MANIFEST_TEST_PYTHON" ] \
            && (cd / && "$REPOS_MANIFEST_TEST_PYTHON" -E -c 'import yaml, repos_manifest') 2>/dev/null; then
            MR_PY="$REPOS_MANIFEST_TEST_PYTHON"
            return 0
        fi
        return 1
    fi
    # The main checkout's venv first: it is the tool the adapter runs (a
    # REPOS_MANIFEST_SRC editable install included), not a pipx or
    # user-local copy that happens to be on PATH.
    common="$(git -C "$REAL_ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    [ -n "$common" ] && cands+=("${common%/.git}/.venv/bin/python3")
    onpath="$(command -v repos-manifest 2>/dev/null || true)"
    # pip writes a #!/bin/sh wrapper when the Python's path is long or has
    # a space; its second line execs the Python ('''exec' <python> ...,
    # the path quoted only when it has a space), read as the Makefile's
    # probe reads it: the first word after '''exec' .
    line2=""
    if [ -n "$onpath" ] && { IFS= read -r shebang && IFS= read -r line2 || true; } < "$onpath" && [[ "$shebang" == '#!'* ]]; then
        shebang="${shebang#\#!}"
        if [[ "${shebang%%[[:space:]]}" == /bin/sh && "$line2" == "'''exec' "* ]]; then
            line2="${line2#"'''exec' "}"
            if [[ "$line2" == \"* ]]; then
                line2="${line2#\"}"
                shebang="${line2%%\"*}"
            else
                shebang="${line2%%[[:space:]]*}"
            fi
        fi
        case "$shebang" in
            "/usr/bin/env "*) cands+=("$(command -v "${shebang#/usr/bin/env }" 2>/dev/null || true)") ;;
            *) cands+=("$shebang") ;;
        esac
    fi
    cands+=("$(command -v python3 2>/dev/null || true)")
    for c in "${cands[@]}"; do
        [ -n "$c" ] && [ -x "$c" ] || continue
        if (cd / && "$c" -E -c 'import yaml, repos_manifest') 2>/dev/null; then
            MR_PY="$c"
            return 0
        fi
    done
    return 1
}
if ! mr_pick_python; then
    _mr_common="$(git -C "$REAL_ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    if [ -n "${REPOS_MANIFEST_TEST_PYTHON:-}" ] || command -v repos-manifest >/dev/null 2>&1 || [ -n "${CI:-}" ] \
        || { [ -n "$_mr_common" ] && [ -x "${_mr_common%/.git}/.venv/bin/repos-manifest" ]; }; then
        echo "  FAIL: tool-route tests: no python imports both yaml and repos_manifest, though the resolver is meant to be present here (REPOS_MANIFEST_TEST_PYTHON set, a repos-manifest on PATH, a main-checkout .venv/bin/repos-manifest, or CI)${REPOS_MANIFEST_TEST_PYTHON:+; REPOS_MANIFEST_TEST_PYTHON is $REPOS_MANIFEST_TEST_PYTHON}; install it with make install-repos-manifest from the main checkout"
        FAIL=$((FAIL + 1))
    fi
fi

# Run a tool-route test function, or skip it loudly.
mr_test() {
    if [ -z "$MR_PY" ]; then
        echo "TEST: $1"
        echo "  SKIPPED: no python imports both yaml and repos_manifest; install the tool (make install-repos-manifest)"
        MR_SKIPPED=$((MR_SKIPPED + 1))
        return 0
    fi
    "$1"
}

# ---- A project root in no git repository (issue 503 part 1A) ----

# The "tiered" project of make_colcon_project, in today's layout, but with
# its root outside every git repository: <outer>/projects/tiered, where
# <outer> is a sibling of the git-initialised workspace sandbox (both under
# $SANDBOX, which is no repository), registered by its absolute path. Its
# clones' origins are served from <outer>/fake_remotes (make_committed_pkg_repo).
make_outside_git_colcon_project() {  # <sb>; prints the project dir
    local sb="$1" outer proj mdir
    outer="$(mktemp -d -p "$SANDBOX")"
    proj="$outer/projects/tiered"
    mdir="$proj/configs/manifest"
    mkdir -p "$mdir/repos"
    printf 'l1\nl2\nl3\n' > "$mdir/layers.txt"
    printf 'l3\n' > "$mdir/optional_layers.txt"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' \
        > "$mdir/bootstrap.yaml"
    write_repos_file "$mdir/repos/l1.repos" fakefox pkg_a pkg_b
    write_repos_file "$mdir/repos/l2.repos" fakefox pkg_c
    write_repos_file "$mdir/repos/l3.repos" fakefox pkg_priv
    echo "tiered ros2_colcon $proj" >> "$sb/.agent/projects.local"
    make_underlay "$sb"
    echo "$proj"
}

test_worktree_create_package_root_outside_git() {
    echo "TEST: a package worktree on a multi-repo root in no git repository is made (issue 503)"
    local sb out rc=0 proj wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_outside_git_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    make_committed_pkg_repo "$proj" l1 pkg_b
    mkdir -p "$proj/layers/main/l1_ws/install"
    touch "$proj/layers/main/l1_ws/install/local_setup.bash"
    assert_eq "precondition: the root is in no git repository" "outside" \
        "$(git -C "$proj" rev-parse --git-dir >/dev/null 2>&1 && echo inside || echo outside)"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#503 --type project --project tiered \
        --layer l1 --package-repos pkg_a 2>&1)" || rc=$?
    wt="$proj/worktrees/issue-tiered-owner-pkg_a-503"
    assert_eq "exit 0" "0" "$rc"
    assert_not_contains "no refusal of the root" "project checkout is not a git repository" "$out"
    assert_eq "worktree checked out on feature/issue-503" \
        "feature/issue-503" "$(git -C "$wt/l1_ws/src/pkg_a" branch --show-current 2>/dev/null)"
    assert_eq "the header records the pin as base=" \
        "# project=tiered issue=owner/pkg_a#503 layer=l1 base=fakefox" "$(head -n1 "$wt/.worktree-repos" 2>/dev/null)"
    assert_eq "the owning branch starts at origin's fakefox" \
        "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" rev-parse refs/remotes/origin/fakefox)" \
        "$(git -C "$wt/l1_ws/src/pkg_a" rev-parse HEAD 2>/dev/null)"
    assert_eq "env.sh sources the underlay, the root's l1 install, then the worktree's" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $proj/layers/main/l1_ws/install/local_setup.bash ]; then source $proj/layers/main/l1_ws/install/local_setup.bash; fi
if [ -f $wt/l1_ws/install/local_setup.bash ]; then source $wt/l1_ws/install/local_setup.bash; fi" \
        "$(cat "$wt/env.sh" 2>/dev/null)"
    assert_eq "build.sh generated and executable" "true" "$([ -x "$wt/build.sh" ] && echo true || echo false)"
    assert_eq "test.sh generated and executable" "true" "$([ -x "$wt/test.sh" ] && echo true || echo false)"
    assert_eq "COLCON_IGNORE written in the root's worktrees/" "true" \
        "$([ -f "$proj/worktrees/COLCON_IGNORE" ] && echo true || echo false)"
}

test_worktree_create_package_root_outside_git_repo_not_git_refused() {
    echo "TEST: on a root in no git repository, a named repo that is no git repository is refused before anything is made (issue 503)"
    local sb out rc=0 proj
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_outside_git_colcon_project "$sb")"
    make_committed_pkg_repo "$proj" l1 pkg_a
    populate_layer "$proj" l1 pkg_b
    assert_eq "precondition: the root is in no git repository" "outside" \
        "$(git -C "$proj" rev-parse --git-dir >/dev/null 2>&1 && echo inside || echo outside)"
    out="$(run_worktree_create "$sb" --issue owner/pkg_a#504 --type project --project tiered \
        --layer l1 --package-repos pkg_a,pkg_b 2>&1)" || rc=$?
    assert_eq "exits 1" "1" "$rc"
    assert_contains "names the repo that is no git repository" "pkg_b" "$out"
    assert_eq "no worktrees/ made under the root" "false" \
        "$([ -e "$proj/worktrees" ] && echo true || echo false)"
    assert_eq "no owning branch made" "false" \
        "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" show-ref --verify --quiet refs/heads/feature/issue-504 && echo true || echo false)"
    assert_eq "no worktree added to pkg_a" "1" \
        "$(git -C "$proj/layers/main/l1_ws/src/pkg_a" worktree list --porcelain | grep -c '^worktree ')"
}

# ---- the home lookup, records_home_root (issue 726) ----

# records_home_root <dir> in sandbox <sb>, with the records helper copied in
# beside the dispatcher and the stub toolchain first on PATH.
home_of() {  # <sb> <dir>
    local sb="$1" dir="$2"
    cp "$REAL_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" "$sb/.agent/scripts/"
    # shellcheck disable=SC1091 # a sandbox copy, sourced in a subshell
    (cd "$sb" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" \
        COLCON_LOG="$sb/colcon.log" VCS_LOG="$sb/vcs.log" \
        && source "$sb/.agent/scripts/_resolve_work_plans_dir.sh" && records_home_root "$dir")
}

test_tool_records_home_root() {
    echo "TEST: records_home_root on a distro-dirs tool root (make_tool_root fakefox): home_repo resolved through repos, every miss refused"
    local sb root out rc
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    rc=0; out="$(home_of "$sb" "$root" 2>&1)" || rc=$?
    assert_eq "unset on a non-git root: refused (rc)" "1" "$rc"
    assert_contains "the refusal names home_repo" "'toolsys' sets no home_repo" "$out"
    assert_contains "the refusal says how to set it" "project_setting.sh set toolsys home_repo=<repo>" "$out"
    printf 'home_repo=pkg_a\n' > "$sb/.agent/projects.d/toolsys"
    rc=0; out="$(home_of "$sb" "$root" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_a from the root: exit 0" "0" "$rc"
    assert_eq "home_repo=pkg_a from the root: the core checkout" "$root/fakefox/core/src/pkg_a" "$out"
    printf 'home_repo=pkg_x\n' > "$sb/.agent/projects.d/toolsys"
    rc=0; out="$(home_of "$sb" "$root" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_x: refused (rc)" "1" "$rc"
    assert_contains "the refusal lists the names repos printed" "lists: pkg_u pkg_a pkg_b pkg_c." "$out"
    mkdir -p "$root/fakefox/core/src/pkg_x"
    rc=0; out="$(home_of "$sb" "$root" 2>&1)" || rc=$?
    assert_eq "a plain folder pkg_x is not listed: still refused (rc)" "1" "$rc"
    assert_contains "the refusal says a non-repository folder is not listed" "A folder git does not see as a repository is not listed" "$out"
}

test_tool_records_home_root_two_distros() {
    echo "TEST: records_home_root on a root of two distros (make_tool_root fakefox fakefox2): refused from the root, the calling directory's distro from inside one"
    local sb root out rc
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    printf 'home_repo=pkg_a\n' > "$sb/.agent/projects.d/toolsys"
    rc=0; out="$(home_of "$sb" "$root" 2>&1)" || rc=$?
    assert_eq "from the root: refused (rc)" "1" "$rc"
    assert_contains "the adapter's several-distros message is passed on" "holds several distros" "$out"
    assert_contains "and the lookup's own line follows" "home_repo=pkg_a, but" "$out"
    # list resolves from the root: the line cannot resolve there, and a
    # second line points to the check from inside one distro's folder.
    cp "$REAL_ROOT/.agent/scripts/project_setting.sh" "$sb/.agent/scripts/"
    out="$(cd "$sb" && PATH="$sb/bin:$PATH" COLCON_LOG="$sb/colcon.log" VCS_LOG="$sb/vcs.log" \
        bash "$sb/.agent/scripts/project_setting.sh" list toolsys 2>&1)" || true
    assert_contains "list from the root: not resolved" "# home_repo: not resolved: " "$out"
    assert_contains "list from the root: says why the line cannot resolve" \
        "# home_repo: list resolves from the root, which holds several distros, so this line cannot resolve here" "$out"
    assert_contains "list from the root: points to the check from a distro folder" \
        "cd $root/<distro> && records_home_root" "$out"
    rc=0; out="$(home_of "$sb" "$root/fakefox2" 2>&1)" || rc=$?
    assert_eq "from inside fakefox2: exit 0" "0" "$rc"
    assert_eq "from inside fakefox2: that distro's checkout" "$root/fakefox2/core/src/pkg_a" "$out"
}

test_records_home_root_bootstrap_route() {
    echo "TEST: records_home_root on the bootstrap route (make_colcon_project): a name in two layers is refused with both paths; a unique one resolves"
    local sb proj out rc
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    populate_layer "$proj" l2 --git pkg_c pkg_a
    printf 'home_repo=pkg_a\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_a in two layers: refused (rc)" "1" "$rc"
    assert_contains "names the count" "home_repo=pkg_a names 2 repositories" "$out"
    assert_contains "lists the l1 path" "$proj/layers/main/l1_ws/src/pkg_a" "$out"
    assert_contains "lists the l2 path" "$proj/layers/main/l2_ws/src/pkg_a" "$out"
    printf 'home_repo=pkg_c\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_c: exit 0" "0" "$rc"
    assert_eq "home_repo=pkg_c: the l2 checkout" "$proj/layers/main/l2_ws/src/pkg_c" "$out"
    # An inherited GIT_DIR (the sandbox's own repository) does not reach
    # the adapter run or the lookup's git calls.
    git -C "$sb" init --quiet
    rc=0; out="$(export GIT_DIR="$sb/.git" GIT_WORK_TREE="$sb"; home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "with GIT_DIR set: exit 0" "0" "$rc"
    assert_eq "with GIT_DIR set: still the l2 checkout" "$proj/layers/main/l2_ws/src/pkg_c" "$out"
}

test_records_home_root_plain_folder_not_counted() {
    echo "TEST: records_home_root: a plain folder in one layer and a repository of the same name in another is the repository, not 'names 2'"
    local sb proj out rc
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    populate_layer "$proj" l2 pkg_a pkg_p
    # A git-backed root: repos lists every folder inside it, plain ones too.
    git -C "$proj" init --quiet
    printf 'home_repo=pkg_a\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_a, plain in l2: exit 0" "0" "$rc"
    assert_eq "home_repo=pkg_a, plain in l2: the l1 repository" "$proj/layers/main/l1_ws/src/pkg_a" "$out"
    printf 'home_repo=pkg_p\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_p, only a plain folder: refused (rc)" "1" "$rc"
    assert_contains "the refusal says it is not a repository's top" \
        "home_repo=pkg_p resolves to $proj/layers/main/l2_ws/src/pkg_p, which is not the top of its own git repository" "$out"
    # Plain folders of the name in two layers: the refusal names each.
    mkdir -p "$proj/layers/main/l1_ws/src/pkg_q" "$proj/layers/main/l2_ws/src/pkg_q"
    printf 'home_repo=pkg_q\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "home_repo=pkg_q, plain in two layers: refused (rc)" "1" "$rc"
    assert_contains "the refusal counts them" "home_repo=pkg_q names 2 folders, and none is the top of its own git repository" "$out"
    assert_contains "the refusal names the l1 folder" "$proj/layers/main/l1_ws/src/pkg_q" "$out"
    assert_contains "the refusal names the l2 folder" "$proj/layers/main/l2_ws/src/pkg_q" "$out"
}

test_records_home_root_adapter_failure_named() {
    echo "TEST: records_home_root when repos fails (setup not run): the refusal repeats the adapter's reason, and project_setting.sh list shows it"
    local sb out rc line
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    printf 'home_repo=pkg_a\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$sb/projects/tiered" 2>&1)" || rc=$?
    assert_eq "repos fails: refused (rc)" "1" "$rc"
    line="$(grep -m1 '^ERROR: records_home_root: ' <<< "$out" || true)"
    assert_contains "the refusal line says repos failed" "home_repo=pkg_a, but" "$line"
    assert_contains "the refusal line carries the adapter's reason" "run: adapter setup" "$line"
    cp "$REAL_ROOT/.agent/scripts/project_setting.sh" "$sb/.agent/scripts/"
    out="$(cd "$sb" && PATH="$sb/bin:$PATH" COLCON_LOG="$sb/colcon.log" VCS_LOG="$sb/vcs.log" \
        bash "$sb/.agent/scripts/project_setting.sh" list tiered 2>&1)" || true
    line="$(grep -m1 '^# home_repo: ' <<< "$out" || true)"
    assert_contains "list: not resolved" "# home_repo: not resolved: home_repo=pkg_a, but" "$line"
    assert_contains "list: the adapter's reason is shown" "run: adapter setup" "$line"
}

test_records_home_root_symlink_outside_root_refused() {
    echo "TEST: records_home_root: a repository in a layer's src that is a symbolic link to a checkout outside the root is refused"
    local sb proj out rc ext
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    populate_layer "$proj" l2 --git pkg_c
    ext="$sb/elsewhere/pkg_s"
    mkdir -p "$ext"
    git -C "$ext" init --quiet
    ln -s "$ext" "$proj/layers/main/l2_ws/src/pkg_s"
    printf 'home_repo=pkg_s\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "a link to outside the root: refused (rc)" "1" "$rc"
    assert_contains "the refusal says it lies outside the root" "outside the root" "$out"
    assert_contains "the refusal names where it lies" "$(cd "$ext" && pwd -P)" "$out"
    # A link that stays under the root is still the checkout it reaches.
    ln -s "$proj/layers/main/l1_ws/src/pkg_b" "$proj/layers/main/l2_ws/src/pkg_l"
    printf 'home_repo=pkg_l\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "a link inside the root: exit 0" "0" "$rc"
}

test_records_home_root_linked_worktree_refused() {
    echo "TEST: records_home_root: a linked worktree at the home_repo path is refused (the home is the repository's main checkout)"
    local sb proj out rc src
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    populate_layer "$proj" l1 --git pkg_a pkg_b
    src="$proj/layers/main/l1_ws/src/pkg_b"
    echo b > "$src/README.md"
    git -C "$src" add README.md
    git -C "$src" -c user.name=t -c user.email=t@t commit --quiet -m init
    mkdir -p "$proj/layers/main/l2_ws/src"
    git -C "$src" worktree add --quiet -b wt "$proj/layers/main/l2_ws/src/pkg_w"
    printf 'home_repo=pkg_w\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "a linked worktree: refused (rc)" "1" "$rc"
    assert_contains "the refusal says it is a linked worktree" "which is a linked worktree" "$out"
    printf 'home_repo=pkg_b\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(home_of "$sb" "$proj" 2>&1)" || rc=$?
    assert_eq "its main checkout: exit 0" "0" "$rc"
    assert_eq "its main checkout: the path" "$src" "$out"
}

TOOL_SKIPPED=0
LOCALE_SKIPPED=0

# ---- A root the manifest tool set up (issue 503 part 1B) ----

# A system directory of the manifest tool, outside every git repository:
# <outer>/toolsys, where <outer> is a sibling of the workspace sandbox
# (both under $SANDBOX, which is no repository), registered as toolsys by
# its absolute path. Its manifest, in the format of the tool's spec
# (https://github.com/rolker/repos-manifest, docs/spec.md), has distros fakefox and fakefox2 and
# layers core and extra: pkg_u in the unnamed layer, pkg_a in core (pinned
# at the branch fakefox for fakefox, main otherwise), pkg_b in core and
# optional, pkg_c in extra. Each distro given is resolved by the
# installed resolver into .repos-manifest/resolved/<distro>/ (the tool's
# own output), and each repo is cloned at <outer>/toolsys/<distro>/<layer>/src
# (the unnamed layer's at <distro>/src) from a bare remote in
# <outer>/fake_remotes, with origin git@github.com:owner/<name>.git, which
# the fakessh stub serves. The colcon stub is replaced by one that also
# records its arguments; curl, when reached, records the call; and
# <sb>/.venv/bin/repos-manifest is a stub tool recording its directory,
# arguments and exit status. With --flat (issue 625), the system has no
# directory per distro, as the tool's init without --distro-dirs makes it:
# the one distro given is resolved into .repos-manifest/resolved/ and each
# repo cloned at <outer>/toolsys/<layer>/src (the unnamed layer's at src).
# Usage: make_tool_root <sb> [--flat] [distro...]; prints the root.
make_tool_root() {
    local sb="$1" outer root name bare work d layer dir pin flat=""
    shift
    if [ "${1:-}" = --flat ]; then
        flat=1
        shift
    fi
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    mkdir -p "$root/.repos-manifest/resolved"
    cat > "$outer/m.manifest.yaml" <<'EOF'
format: 1
distros: [fakefox, fakefox2]
layers: [core, extra]
repositories:
  pkg_u:
    type: git
    url: git@github.com:owner/pkg_u.git
    version: main
  pkg_a:
    type: git
    url: git@github.com:owner/pkg_a.git
    version: main
    layer: core
    distros:
      fakefox: {version: fakefox}
  pkg_b:
    type: git
    url: git@github.com:owner/pkg_b.git
    version: main
    layer: core
    optional: true
  pkg_c:
    type: git
    url: git@github.com:owner/pkg_c.git
    version: main
    layer: extra
EOF
    # config.yaml as the tool's init writes it (system.config_text): the
    # layout, flat or distro-dirs, and each distro given under distros.
    {
        printf 'manifest: ../m.manifest.yaml\nlayout: %s\n' "$([ -n "$flat" ] && echo flat || echo distro-dirs)"
        if [ "$#" -gt 0 ]; then
            echo 'distros:'
            for d in "$@"; do printf '  %s: {}\n' "$d"; done
        fi
    } > "$root/.repos-manifest/config.yaml"
    for name in pkg_u pkg_a pkg_b pkg_c; do
        work="$outer/work/$name"
        bare="$outer/fake_remotes/github.com/owner/$name.git"
        mkdir -p "$work" "$(dirname "$bare")"
        git -C "$work" init --quiet -b main
        echo "$name" > "$work/README.md"
        git -C "$work" add README.md
        git -C "$work" -c user.name=t -c user.email=t@t commit --quiet -m init
        git init --quiet --bare -b main "$bare"
        git -C "$work" push --quiet "$bare" main main:fakefox
    done
    # One distro's part of the fixture (its resolve, its clones and its
    # underlay), a script of its own so the stub tool's add-distro runs it
    # too. Usage: [FLAT_BODY=1] distro_body.sh <distro>; FLAT_BODY=1 for
    # the flat layout.
    cat > "$sb/distro_body.sh" <<EOF
#!/usr/bin/env bash
set -e
d="\$1"
out="$root/.repos-manifest/resolved/\$d"
base="$root/\$d"
if [ -n "\${FLAT_BODY:-}" ]; then
    out="$root/.repos-manifest/resolved"
    base="$root"
fi
(cd "$outer" && "$MR_PY" -m repos_manifest.cli resolve \\
    --manifest m.manifest.yaml --distro "\$d" --out "\$out" >/dev/null)
for name in pkg_u pkg_a pkg_b pkg_c; do
    case "\$name" in
        pkg_u) layer="" ;;
        pkg_c) layer=extra ;;
        *) layer=core ;;
    esac
    dir="\$base\${layer:+/\$layer}/src/\$name"
    pin=main
    [ "\$name/\$d" = pkg_a/fakefox ] && pin=fakefox
    mkdir -p "\$(dirname "\$dir")"
    git clone --quiet --branch "\$pin" "$outer/fake_remotes/github.com/owner/\$name.git" "\$dir"
    git -C "\$dir" remote set-url origin "git@github.com:owner/\$name.git"
    git -C "\$dir" fetch --quiet origin
    git -C "\$dir" remote set-head origin main >/dev/null
done
mkdir -p "$sb/rosroot/\$d"
echo 'export SOURCED_LAYERS="base"' > "$sb/rosroot/\$d/setup.bash"
EOF
    for d in "$@"; do
        FLAT_BODY="$flat" bash "$sb/distro_body.sh" "$d"
    done
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    mkdir -p "$sb/bin" "$sb/.venv/bin"
    cat > "$sb/bin/colcon" <<'EOF'
#!/usr/bin/env bash
here="$(pwd -P)"
echo "COLCON_RAN_IN:$here CMD:$1 SOURCED:${SOURCED_LAYERS:-none}" >> "${COLCON_LOG:?}"
echo "COLCON_ARGS:$here $*" >> "${COLCON_LOG:?}.args"
if [ "$1" = "build" ]; then
    mkdir -p "$here/install"
    layer="$(basename "$here")"
    printf 'export SOURCED_LAYERS="${SOURCED_LAYERS:-}+%s"\n' "$layer" \
        > "$here/install/local_setup.bash"
fi
exit 0
EOF
    printf '#!/usr/bin/env bash\necho "CURL_RAN:$*" >> "%s"\nexit 1\n' "$sb/curl.log" > "$sb/bin/curl"
    cat > "$sb/.venv/bin/repos-manifest" <<EOF
#!/usr/bin/env bash
# A stub of the manifest tool: records where it ran, its arguments and the
# exit status it gives (TOOL_EXIT, default 0); TOOL_NEW_LAYER adds a layer
# to every resolved layers.txt, as a sync of a changed manifest would.
# status: prints the file TOOL_STATUS_FILE names and exits TOOL_EXIT; with
# no TOOL_STATUS_FILE, a format 1 document made from the last resolve and
# what is on disk (status_stub.py) and its exit status. build: records the
# underlay's SOURCED_LAYERS, COLCON_PREFIX_PATH and GIT_DIR as well, and
# prints TOOL_STDERR on stderr; with TOOL_HOLD (a file's path), writes
# what is in TMPDIR to tool.started (written whole, then moved into place)
# and waits for that file to exist, at most 10 seconds, before going on.
# --version prints TOOL_VERSION, default the adapter's floor (its version
# check).
case "\${1:-}" in
    --version) echo "\${TOOL_VERSION:-0.1.0}"; exit 0 ;;
    status)
        echo "STATUS_RAN_IN:\$(pwd -P) ARGS:\$*" >> "$sb/status.log"
        if [ -n "\${TOOL_STATUS_FILE:-}" ]; then
            cat "\$TOOL_STATUS_FILE"
            exit "\${TOOL_EXIT:-0}"
        fi
        exec "$MR_PY" -I "$sb/status_stub.py" "\$@"
        ;;
    add-distro)
        # add-distro <name> --yes: TOOL_ADD_REFUSE=1 refuses with one
        # ERROR: line, nothing made; TOOL_ADD_RECORDED=1 refuses as the tool
        # does for a distro recorded already (nothing made here: recorded by
        # an earlier run that stopped before resolving); otherwise
        # <root>/<name> and its resolve and clones are made (distro_body.sh),
        # and TOOL_ADD_FAIL=1 then exits 1, as a first sync that did not
        # finish, with the tool's line naming its sync.
        rc=0
        if [ -n "\${TOOL_ADD_REFUSE:-}" ]; then
            echo "ERROR: add-distro stub: refused" >&2
            rc=1
        elif [ -n "\${TOOL_ADD_RECORDED:-}" ]; then
            echo "ERROR: distro \$2 is already recorded in this system" >&2
            echo 'Run \`repos-manifest sync --distro '"\$2"'\` to bring it in line with its manifest' >&2
            rc=1
        else
            mkdir "\$PWD/\$2"
            bash "$sb/distro_body.sh" "\$2"
            if [ -n "\${TOOL_ADD_FAIL:-}" ]; then
                echo 'Distro '"\$2"' is recorded, and its first sync did not finish; once the ERROR lines above are dealt with, run \`repos-manifest sync --distro '"\$2"'\` to finish.'
                rc=1
            else
                echo "Distro \$2 is added."
            fi
        fi
        echo "TOOL_RAN_IN:\$(pwd -P) ARGS:\$* EXIT:\$rc" >> "$sb/tool.log"
        exit "\$rc"
        ;;
    build)
        echo "build stub: ran"
        [ -n "\${TOOL_STDERR:-}" ] && echo "\$TOOL_STDERR" >&2
        if [ -n "\${TOOL_HOLD:-}" ]; then
            ls -A "\${TMPDIR:-/tmp}" > "$sb/tool.started.part"
            mv "$sb/tool.started.part" "$sb/tool.started"
            n=0
            while [ ! -e "\$TOOL_HOLD" ] && [ "\$n" -lt 200 ]; do sleep 0.05; n=\$((n + 1)); done
        fi
        echo "TOOL_RAN_IN:\$(pwd -P) ARGS:\$* EXIT:\${TOOL_EXIT:-0} SOURCED:\${SOURCED_LAYERS:-none} PREFIX:\${COLCON_PREFIX_PATH:-unset} GIT_DIR:\${GIT_DIR:-unset}" >> "$sb/tool.log"
        exit "\${TOOL_EXIT:-0}"
        ;;
esac
if [ -n "\${TOOL_NEW_LAYER:-}" ]; then
    for f in "\$PWD"/.repos-manifest/resolved/*/layers.txt; do echo "\$TOOL_NEW_LAYER" >> "\$f"; done
fi
echo "distro stub: present, not touched"
echo "TOOL_RAN_IN:\$(pwd -P) ARGS:\$* EXIT:\${TOOL_EXIT:-0}" >> "$sb/tool.log"
exit "\${TOOL_EXIT:-0}"
EOF
    # The stub status: each repo of the last resolve, by layer, as the real
    # status names it (path relative to the root, the unnamed layer
    # "_unnamed"): missing or skipped (optional) when its place is not
    # there, not-a-directory, unusable when it has no .git, else expected.
    # The document's layout and recorded_distros are read from config.yaml
    # (as make_tool_root writes it); with no config.yaml, the tool's error
    # and exit 1, no document. With no --distro, the document only, its
    # distros list empty, exit 0.
    cat > "$sb/status_stub.py" <<'EOF'
import json, os, re, sys
args = sys.argv[1:]
config = os.path.join(".repos-manifest", "config.yaml")
if not os.path.isfile(config):
    print("repos-manifest: error: %s: not found" % config, file=sys.stderr)
    sys.exit(1)
layout, recorded = None, None
with open(config) as fh:
    for l in fh:
        m = re.match(r"^layout: (\S+)\s*$", l)
        if m:
            layout = m.group(1)
        elif re.match(r"^distros:\s*$", l):
            recorded = []
        elif recorded is not None:
            m = re.match(r"^  ([a-z0-9_]+): \{\}\s*$", l)
            if m:
                recorded.append(m.group(1))
top_fields = {"layout": layout, "recorded_distros": recorded}
if "--distro" not in args:
    print(json.dumps(dict({"format": 1, "ok": True}, **top_fields, distros=[]), indent=2))
    sys.exit(0)
distro = args[args.index("--distro") + 1]
res = os.path.join(".repos-manifest", "resolved", distro)
top = [distro]
# A flat system (issue 625): its resolve in resolved/, its layers at the top.
if os.path.isfile(os.path.join(".repos-manifest", "resolved", "layers.txt")):
    res = os.path.join(".repos-manifest", "resolved")
    top = []
if not os.path.isfile(os.path.join(res, "layers.txt")):
    print("repos-manifest: error: distro %s: this system does not record it" % distro, file=sys.stderr)
    sys.exit(1)
def lines(path):
    if not os.path.isfile(path):
        return []
    with open(path) as fh:
        return [l.strip() for l in fh if l.strip() and not l.strip().startswith("#")]
optional = set(lines(os.path.join(res, "optional.txt")))
repos, ok = [], True
for layer in lines(os.path.join(res, "layers.txt")):
    path = os.path.join(res, layer + ".repos")
    keys = []
    if os.path.isfile(path):
        with open(path) as fh:
            for l in fh:
                m = re.match(r"^  ('?)([^ '#][^']*?)\1:\s*$", l)
                if m:
                    keys.append(m.group(2))
    for key in keys:
        place = "/".join(top + ([] if layer == "_unnamed" else [layer]) + ["src", key])
        opt = key in optional
        if not os.path.lexists(place):
            state, detail = ("skipped" if opt else "missing"), "is not there; sync clones it"
        elif not os.path.isdir(place):
            state, detail = "not-a-directory", "is there and is not a directory"
        elif not os.path.exists(os.path.join(place, ".git")):
            state, detail = "unusable", "is not a git repository of its own"
        else:
            state, detail = "expected", "on the manifest's version"
        if not opt and state in ("missing", "not-a-directory", "unusable"):
            ok = False
        repos.append({"key": key, "path": place, "layer": layer, "optional": opt, "state": state,
                      "detail": detail, "changes": 0, "unpushed": 0})
doc = dict({"format": 1, "ok": ok}, **top_fields,
           distros=[{"distro": distro, "ok": ok, "problem": None, "repos": repos, "not_in_manifest": []}])
print(json.dumps(doc, indent=2))
sys.exit(0 if ok else 1)
EOF
    ln -sf "$MR_PY" "$sb/.venv/bin/python3"
    chmod +x "$sb/bin/colcon" "$sb/bin/curl" "$sb/.venv/bin/repos-manifest"
    echo "$root"
}

# The adapter on toolsys, called from <dir> (its cwd, and so the directory
# the call comes from), with the stub toolchain first on PATH.
run_tool() {  # <sb> <dir> <verb and args...>
    local sb="$1" dir="$2"
    shift 2
    (cd "$dir" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/bin:$PATH" COLCON_LOG="$sb/colcon.log" \
        VCS_LOG="$sb/vcs.log" "$sb/.agent/scripts/adapter" --project toolsys "$@")
}

# The adapter's build with selection on toolsys from <root>, TMPDIR
# <sb>/tmp, the stub tool held until <sb>/tool.release exists; TERM goes
# to the dispatcher (the background job itself, through exec) once the
# stub has started, waited for at most 5 seconds, and only then is the
# stub released, so the signal is always sent while the tool runs. Prints
# the run's exit status.
tool_build_interrupted() {  # <sb> <root>
    local sb="$1" root="$2" pid n=0 rc=0
    rm -f "$sb/tool.started" "$sb/tool.release"
    (cd "$root" && export ROS_ROOT_DIR="$sb/rosroot" TMPDIR="$sb/tmp" TOOL_HOLD="$sb/tool.release" PATH="$sb/bin:$PATH" \
        COLCON_LOG="$sb/colcon.log" VCS_LOG="$sb/vcs.log" \
        && exec "$sb/.agent/scripts/adapter" --project toolsys build --packages-select pkg_a) >/dev/null 2>&1 &
    pid=$!
    while [ ! -e "$sb/tool.started" ] && [ "$n" -lt 100 ]; do sleep 0.05; n=$((n + 1)); done
    kill -TERM "$pid" 2>/dev/null || true
    : > "$sb/tool.release"
    wait "$pid" || rc=$?
    echo "$rc"
}

# The tool's sync step a message printed (`cd <root> && <tool> sync
# [--distro <d>]`), to run literally.
tool_step_of() {  # <output>
    { grep -oE 'cd [^ ]+ && [^ ]+ sync( --distro [a-z0-9_]+)?' <<< "$1" || true; } | head -n1
}

tool_outside_git() {  # <root>: "outside" when no git repository holds it
    git -C "$1" rev-parse --git-dir >/dev/null 2>&1 && echo inside || echo outside
}

test_tool_route_order() {
    echo "TEST: tool route: .repos-manifest/ at the root is taken before source and the bootstrap route; validate names each second record"
    local sb root out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    assert_eq "precondition: the root is in no git repository" "outside" "$(tool_outside_git "$root")"
    printf 'source=%s\n' "$root/m.yaml" > "$sb/.agent/projects.d/toolsys"
    sed -i "s|^toolsys ros2_colcon $root\$|toolsys ros2_colcon $root role=dev distro=fakefox|" "$sb/.agent/projects.local"
    out="$(run_tool "$sb" "$sb" env 2>&1)" || rc=$?
    assert_eq "env: exit 0 with source set" "0" "$rc"
    assert_contains "env: the tool route's underlay" "rosroot/fakefox/setup.bash" "$out"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "validate: exit 1" "1" "$rc"
    assert_contains "validate names role= and distro= on the registry line" "carries role=dev distro=fakefox" "$out"
    assert_contains "validate names source and how to remove it" "project_setting.sh unset toolsys source" "$out"
    local verb
    for verb in setup sync; do
        rc=0; out="$(run_tool "$sb" "$sb" "$verb" 2>&1)" || rc=$?
        assert_eq "$verb with source set: exit 0" "0" "$rc"
        assert_not_contains "$verb with source set: not refused" "source no longer selects a route" "$out"
        assert_eq "$verb with source set: the tool's sync ran in the root" \
            "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
        rm -f "$sb/tool.log"
    done
    printf 'bootstrap_url=file:///nonexistent/bootstrap.yaml\n' > "$sb/.agent/projects.d/toolsys"
    rc=0; out="$(run_tool "$sb" "$sb" setup 2>&1)" || rc=$?
    assert_eq "setup with bootstrap_url set: the tool's sync, exit 0" "0" "$rc"
    assert_eq "setup with bootstrap_url set: the tool ran in the root" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_contains "validate names bootstrap_url and how to remove it" "project_setting.sh unset toolsys bootstrap_url" "$out"
    assert_eq "no fetch: curl not reached" "false" "$([ -e "$sb/curl.log" ] && echo true || echo false)"
    assert_eq "no configs/ made in the root" "false" "$([ -e "$root/configs" ] && echo true || echo false)"
    assert_eq "the tool was not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
}

# The control is test_tool_route_order: the same source setting on a root
# with .repos-manifest/ takes the tool route.
test_source_without_tool_root_refused() {
    echo "TEST: source set on a root without .repos-manifest/: setup, sync and every verb that reads the manifest are refused, nothing fetched or imported (issue 569)"
    local sb fresh proj out rc verb label
    local -a verbs=(setup sync build test validate env repos
        "worktree_repos --issue owner/repo#1 --layer l1 --package-repos pkg_a"
        "worktree_env --worktree WT" "repo_pin pkg_a")
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    printf '#!/usr/bin/env bash\necho "CURL_RAN:$*" >> "%s"\nexit 1\n' "$sb/curl.log" > "$sb/bin/curl"; chmod +x "$sb/bin/curl"
    proj="$(make_colcon_project "$sb")"
    printf 'source=%s\n' "$sb/m.yaml" > "$sb/.agent/projects.d/tiered"
    # A root with a manifest the bootstrap route would read: each verb would
    # otherwise import, build or test.
    for verb in "${verbs[@]}"; do
        label="${verb%% *}"
        rc=0
        # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
        out="$(run_adapter "$sb" ${verb//WT/$sb/wt} 2>&1)" || rc=$?
        assert_eq "$label: exit 1" "1" "$rc"
        assert_contains "$label: says source selects no route" "source no longer selects a route" "$out"
        assert_contains "$label: names the manifest tool's init" "init <manifest> --distro <distro>" "$out"
        assert_contains "$label: names the unset" "project_setting.sh unset tiered source source_ref source_path" "$out"
        assert_contains "$label: says the manifest must list distros" "from a manifest that lists its distros (add --distro-dirs for a directory per distro)" "$out"
        assert_contains "$label: points at the design's section" "More in docs/manifest/design.md, under \"A root that sets source\"" "$out"
        assert_not_contains "$label: a path source gets no git-form line" "init reads the manifest from its repo" "$out"
    done
    assert_eq "nothing imported: vcs not run" "" "$(cat "$sb/vcs.log" 2>/dev/null)"
    assert_eq "nothing built or tested: colcon not run" "false" "$([ -e "$sb/colcon.log" ] && echo true || echo false)"
    # The same project, its root emptied, with a bootstrap URL in the
    # environment: setup would otherwise curl it.
    rm -rf "$proj"
    mkdir -p "$proj"
    fresh="$proj"
    for verb in setup sync; do
        rc=0
        out="$(BOOTSTRAP_URL=file:///nonexistent/bootstrap.yaml run_adapter "$sb" "$verb" 2>&1)" || rc=$?
        assert_eq "fresh root, $verb: exit 1" "1" "$rc"
        assert_contains "fresh root, $verb: refused" "source no longer selects a route" "$out"
        assert_not_contains "fresh root, $verb: no old checkouts named" "init does not read the old checkouts" "$out"
    done
    # A root the removed route set up: its checkouts or its generated
    # directory are named as left unread by init.
    mkdir -p "$fresh/layers/main/l1_ws/src/pkg_a"
    out="$(run_adapter "$sb" setup 2>&1)" || true
    assert_contains "old checkouts: named as unread by init" \
        "init does not read the old checkouts under $fresh/layers/main/<layer>_ws/src or $fresh/configs/manifest-resolved*: it clones again under $fresh (under $fresh/<distro>/ with --distro-dirs), so push work in them first" "$out"
    rm -rf "$fresh/layers"
    mkdir -p "$fresh/configs"
    ln -s manifest-resolved.gen-abc123 "$fresh/configs/manifest-resolved"
    out="$(run_adapter "$sb" setup 2>&1)" || true
    assert_contains "a dangling manifest-resolved link alone: named too" "init does not read the old checkouts" "$out"
    rm -rf "$fresh/configs"
    # A URL source: the tool reads the manifest from its repo, so the
    # message gives init the git form: the url, --manifest-ref when
    # source_ref is set, and --manifest-path (manifest.yaml by default).
    printf 'source=https://example.invalid/m.git\nsource_ref=v1\nsource_path=sys/m.yaml\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "URL source, setup: exit 1" "1" "$rc"
    assert_contains "URL source: init in the git form" \
        "For this URL source, init reads the manifest from its repo, afresh at every sync, so no clone is kept by hand: in $fresh, run " "$out"
    assert_contains "URL source: the url, the ref and the path" \
        "init https://example.invalid/m.git --manifest-ref v1 --manifest-path sys/m.yaml --distro <distro> [--role <role>]" "$out"
    assert_not_contains "URL source: no clone kept by hand" "init reads a local file only" "$out"
    assert_not_contains "a tag: no commit sentence" "source_ref is a commit" "$out"
    assert_contains "URL source: a new directory is set up with that init and registered without --manifest" \
        "Or set the instance up in a new, empty directory: run the init above for this URL source there, then register <dir> without --manifest (registration with --manifest takes a file on the local disk)" "$out"
    assert_not_contains "URL source: no one-step --manifest registration offered" "registering <dir> with --manifest <file>" "$out"
    printf 'source=https://example.invalid/m.git\nsource_ref=v1\n' > "$sb/.agent/projects.d/tiered"
    out="$(run_adapter "$sb" setup 2>&1)" || true
    assert_contains "URL source without source_path: the file is manifest.yaml" \
        "init https://example.invalid/m.git --manifest-ref v1 --manifest-path manifest.yaml --distro <distro>" "$out"
    printf 'source=https://example.invalid/m.git\nsource_ref=0123456789abcdef0123456789abcdef01234567\n' > "$sb/.agent/projects.d/tiered"
    out="$(run_adapter "$sb" setup 2>&1)" || true
    assert_contains "a commit as source_ref: said the tool takes a branch or tag" \
        "source_ref is a commit, and the tool reads a manifest at a branch or a tag only, not yet at a commit: give --manifest-ref a branch or tag that holds it" "$out"
    # A URL source holding characters the shell expands: the value quoted
    # in the printed command, as one word (issue 652).
    printf 'source=https://example.invalid/m$HOME;x.git\nsource_ref=v1\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "a source the shell would expand: exit 1" "1" "$rc"
    assert_contains "a source the shell would expand: printed in single quotes" \
        "init 'https://example.invalid/m\$HOME;x.git' --manifest-ref v1 --manifest-path manifest.yaml --distro <distro> [--role <role>]" "$out"
    # A token in the URL: the settings file refuses it before the adapter
    # runs, so the refusal is called directly, as the dispatcher would with
    # such a source: printed masked, the token nowhere.
    rc=0; out="$(ACTIVE_PROJECT_ROOT="$fresh" ACTIVE_PROJECT_NAME=tiered WORKSPACE_ROOT="$sb" \
        ACTIVE_PROJECT_SOURCE='https://user:s3cr3tT0ken@example.invalid/m.git' ACTIVE_PROJECT_SOURCE_REF=v1 \
        bash -c 'source "$1/.agent/scripts/_project_registry.sh"; source "$1/.agent/project_types/ros2_colcon/adapter.sh"
            _rc_refuse_removed_source bootstrap' _ "$sb" 2>&1)" || rc=$?
    assert_eq "a token in the URL: refused, exit 1" "1" "$rc"
    assert_contains "a token in the URL: the git form masked" \
        "init 'https://***@example.invalid/m.git' --manifest-ref v1 --manifest-path manifest.yaml --distro <distro> [--role <role>]" "$out"
    assert_not_contains "a token in the URL: the token printed nowhere" "s3cr3tT0ken" "$out"
    # A token and an '@' in the path: only the part before the path masked.
    rc=0; out="$(ACTIVE_PROJECT_ROOT="$fresh" ACTIVE_PROJECT_NAME=tiered WORKSPACE_ROOT="$sb" \
        ACTIVE_PROJECT_SOURCE='https://user:s3cr3tT0ken@example.invalid/team/repo@v2.git' ACTIVE_PROJECT_SOURCE_REF=v1 \
        bash -c 'source "$1/.agent/scripts/_project_registry.sh"; source "$1/.agent/project_types/ros2_colcon/adapter.sh"
            _rc_refuse_removed_source bootstrap' _ "$sb" 2>&1)" || rc=$?
    assert_contains "a token and an '@' in the path: the path kept, the token masked" \
        "init 'https://***@example.invalid/team/repo@v2.git' --manifest-ref v1" "$out"
    assert_not_contains "a token and an '@' in the path: the token printed nowhere" "s3cr3tT0ken" "$out"
    # An '@' in the path of a source the settings file accepts: printed
    # whole, as the command to run (issue 652).
    printf 'source=https://example.invalid/team/repo@v2.git\nsource_ref=v1\n' > "$sb/.agent/projects.d/tiered"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "an '@' in the path: refused, exit 1" "1" "$rc"
    assert_contains "an '@' in the path: the URL printed whole" \
        "init https://example.invalid/team/repo@v2.git --manifest-ref v1 --manifest-path manifest.yaml --distro <distro> [--role <role>]" "$out"
    assert_not_contains "an '@' in the path: nothing masked" "***" "$out"
    printf 'source=%s\n' "$sb/m.yaml" > "$sb/.agent/projects.d/tiered"
    # The registry line's distro and role go into the init command, and
    # the unset names them as fields to remove; without them, placeholders
    # (the runs above) and no fields named.
    assert_not_contains "no fields on the line: none named to remove" "from its line in .agent/projects.local" "$out"
    sed -i 's|^tiered ros2_colcon projects/tiered$|tiered ros2_colcon projects/tiered distro=fakefox role=sim|' "$sb/.agent/projects.local"
    rc=0; out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "distro and role on the line, setup: exit 1" "1" "$rc"
    assert_contains "the line's distro and role in the init command" "init <manifest> --distro fakefox --role sim" "$out"
    assert_contains "a path source: the one-step registration with --manifest, with the line's distro and role" \
        "Or set the instance up in a new, empty directory and register it in one step, registering <dir> with --manifest <file> --distro fakefox --role sim" "$out"
    assert_contains "the line's fields named to remove" "unset tiered source source_ref source_path, and role= and distro= from its line in .agent/projects.local" "$out"
    sed -i 's|^tiered ros2_colcon projects/tiered distro=fakefox role=sim$|tiered ros2_colcon projects/tiered distro=fakefox|' "$sb/.agent/projects.local"
    out="$(run_adapter "$sb" setup 2>&1)" || true
    assert_contains "distro only: the distro, and a placeholder role" "init <manifest> --distro fakefox [--role <role>]" "$out"
    assert_contains "distro only: distro= named to remove" "source_path, and distro= from its line" "$out"
    sed -i 's|^tiered ros2_colcon projects/tiered distro=fakefox$|tiered ros2_colcon projects/tiered|' "$sb/.agent/projects.local"
    assert_eq "nothing fetched: curl not run" "false" "$([ -e "$sb/curl.log" ] && echo true || echo false)"
    assert_eq "fresh root: no configs/ made" "false" "$([ -e "$fresh/configs" ] && echo true || echo false)"
    # Verbs that never read the manifest are not refused.
    for verb in install project_root "scope_for_pr $fresh"; do
        # shellcheck disable=SC2086  # the verb and its argument
        out="$(run_adapter "$sb" $verb 2>&1)" || true
        assert_not_contains "${verb%% *}: not refused" "source no longer selects a route" "$out"
    done
    rc=0; out="$(run_adapter "$sb" project_root 2>&1)" || rc=$?
    assert_eq "project_root: exit 0" "0" "$rc"
    rc=0; out="$(run_adapter "$sb" install 2>&1)" || rc=$?
    assert_eq "install: exit 0" "0" "$rc"
}

test_tool_unusable_root_is_an_error_never_a_fetch() {
    echo "TEST: tool route: a .repos-manifest/ the adapter cannot use is an error naming the next step, never the bootstrap route"
    local sb root out rc verb
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb")"
    printf 'bootstrap_url=file:///nonexistent/bootstrap.yaml\n' > "$sb/.agent/projects.d/toolsys"
    # Nothing resolved yet.
    for verb in validate env build test repos "repo_pin pkg_a" "worktree_repos --issue owner/pkg_a#1 --layer core --package-repos pkg_a"; do
        rc=0
        # shellcheck disable=SC2086
        out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "nothing resolved: $verb exits 1" "1" "$rc"
        assert_contains "nothing resolved: $verb says what is wrong" "holds nothing resolved for any distro yet" "$out"
        assert_contains "nothing resolved: $verb names the tool's own sync in the root" \
            "cd $root && $sb/.venv/bin/repos-manifest sync" "$out"
        assert_not_contains "nothing resolved: $verb names no adapter verb" "--project toolsys sync" "$out"
    done
    # The printed next step, run literally from elsewhere: the tool's sync in the root.
    out="$(run_tool "$sb" "$root" validate 2>&1)" || true
    rm -f "$sb/tool.log"
    (cd / && bash -c "$(tool_step_of "$out")") >/dev/null 2>&1
    assert_eq "nothing resolved: the printed step, run literally, runs the tool's sync in the root" \
        "TOOL_RAN_IN:$root ARGS:sync EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    # Not a directory, a link to nothing, unreadable: said so; the way out
    # is fixing or removing it and setting up again, not a sync (the tool's
    # sync would refuse such a path too).
    mv "$root/.repos-manifest" "$root/.rm.aside"
    for kind in file dangling unreadable; do
        rm -rf "$root/.repos-manifest"
        case "$kind" in
            file) echo x > "$root/.repos-manifest"; want="is not a directory" ;;
            dangling) ln -s "$root/nowhere" "$root/.repos-manifest"; want="is a link to nothing" ;;
            unreadable) mkdir -p "$root/.repos-manifest/resolved"; chmod 000 "$root/.repos-manifest"; want="cannot be read" ;;
        esac
        if [ "$kind" = unreadable ] && [ -r "$root/.repos-manifest" ]; then
            chmod 755 "$root/.repos-manifest"
            echo "  SKIPPED: an unreadable directory is readable here (running as root)"
            continue
        fi
        for verb in validate env "setup --distro fakefox2"; do
            rc=0
            # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
            out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
            assert_eq "$kind: $verb exits 1" "1" "$rc"
            assert_contains "$kind: $verb says what is wrong" "$root/.repos-manifest $want" "$out"
            assert_contains "$kind: $verb names fixing or removing it" "Fix $root/.repos-manifest" "$out"
            assert_contains "$kind: $verb names setting up again with init" \
                "$sb/.venv/bin/repos-manifest init <manifest> --distro <distro> [--distro-dirs]" "$out"
            assert_not_contains "$kind: $verb names no sync" "repos-manifest sync" "$out"
        done
        [ "$kind" = unreadable ] && chmod 755 "$root/.repos-manifest"
    done
    rm -rf "$root/.repos-manifest"
    mv "$root/.rm.aside" "$root/.repos-manifest"
    assert_eq "the tool was not run on an unusable root" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_eq "no fetch: curl not reached" "false" "$([ -e "$sb/curl.log" ] && echo true || echo false)"
    assert_eq "no vcs import" "false" "$([ -e "$sb/vcs.log" ] && echo true || echo false)"
    assert_eq "no configs/ made in the root" "false" "$([ -e "$root/configs" ] && echo true || echo false)"
}

# A flat root (issue 625): the tool's init without --distro-dirs, its
# resolve in .repos-manifest/resolved/, a layer L at <root>/L and the
# unnamed layer at <root>. The adapter reads the layout and the one distro
# from resolved/layers.txt and its "# distro:" head comment.
test_tool_flat_root() {
    echo "TEST: tool route, a flat root: every verb works, the layer directories at the root, the distro from the head comment"
    local sb root out rc=0 verb wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" --flat fakefox)"
    assert_eq "fixture: flat, resolved/layers.txt names the distro" "true true" \
        "$([ -f "$root/.repos-manifest/resolved/layers.txt" ] && echo true || echo false) $(grep -qx '# distro: fakefox' "$root/.repos-manifest/resolved/layers.txt" && echo true || echo false)"
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-9"
    mkdir -p "$wt/core_ws/src"
    # Every verb, from the root: exit 0.
    local -a verbs=(setup sync build test validate install env repos "repo_pin pkg_a"
        "worktree_repos --issue owner/pkg_a#1 --layer core --package-repos pkg_a"
        "worktree_env --worktree $wt" session_distro "scope_for_pr $root/core/src/pkg_a" project_root)
    for verb in "${verbs[@]}"; do
        rm -f "$sb/tool.log"
        rc=0
        # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
        out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "flat: ${verb%% *} exits 0" "0" "$rc"
        case "${verb%% *}" in
            setup|sync) assert_eq "flat: $verb runs the tool's sync for the one distro, in the root" \
                "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)" ;;
            build) assert_contains "flat: build runs the tool's build for the one distro, in the root" \
                "TOOL_RAN_IN:$root ARGS:build --distro fakefox -- " "$(cat "$sb/tool.log" 2>/dev/null)" ;;
            test) assert_contains "flat: test runs colcon in the unnamed layer, at the root" "COLCON_RAN_IN:$root CMD:test" "$(cat "$sb/colcon.log")"
                  assert_contains "flat: test runs colcon in core, at <root>/core" "COLCON_RAN_IN:$root/core CMD:test" "$(cat "$sb/colcon.log")"
                  assert_contains "flat: test runs colcon in extra, at <root>/extra" "COLCON_RAN_IN:$root/extra CMD:test" "$(cat "$sb/colcon.log")" ;;
            validate) assert_contains "flat: validate reads status for the one distro" "for distro fakefox (repos-manifest status: 4 repo(s), 4 as expected" "$out" ;;
            env) assert_contains "flat: env sources the distro's underlay" "rosroot/fakefox/setup.bash" "$out" ;;
            repos) assert_contains "flat: repos lists the unnamed layer's clone at <root>/src" "pkg_u:$root/src/pkg_u" "$out"
                   assert_contains "flat: repos lists core's clone at <root>/core/src" "pkg_a:$root/core/src/pkg_a" "$out"
                   assert_contains "flat: repos lists extra's clone at <root>/extra/src" "pkg_c:$root/extra/src/pkg_c" "$out" ;;
            repo_pin) assert_eq "flat: repo_pin reads the pin from resolved/core.repos" "fakefox" "$(head -n1 <<< "$out" | grep -v '^NOTE' | cut -f1)" ;;
            worktree_repos) assert_contains "flat: worktree_repos names the clone at <root>/core/src" \
                "$root/core/src/pkg_a"$'\t'"core_ws/src/pkg_a"$'\t'"feature/issue-1" "$out" ;;
            worktree_env) assert_contains "flat: worktree_env sources the unnamed layer's install at the root" \
                "if [ -f $root/install/local_setup.bash ]; then source $root/install/local_setup.bash; fi" "$out"
                          assert_contains "flat: worktree_env sources core's install at <root>/core" \
                "if [ -f $root/core/install/local_setup.bash ]; then source $root/core/install/local_setup.bash; fi" "$out" ;;
            session_distro) assert_eq "flat: session_distro from the root" "fakefox" "$out" ;;
            scope_for_pr) assert_eq "flat: scope_for_pr" "owner/pkg_a" "$out" ;;
            project_root) assert_eq "flat: project_root" "$root" "$out" ;;
        esac
    done
    # env after the layers are built: each layer's install, in order, the
    # unnamed layer's at the root.
    mkdir -p "$root/install" "$root/core/install"
    : > "$root/install/local_setup.bash"
    : > "$root/core/install/local_setup.bash"
    out="$(run_tool "$sb" "$root" env 2>/dev/null)"
    assert_eq "flat: env sources the unnamed layer's install at the root, then core's" \
        "source $root/install/local_setup.bash|source $root/core/install/local_setup.bash" \
        "$(grep '/install/local_setup.bash' <<< "$out" | tr '\n' '|' | sed 's/|$//')"
    # A layer's directory is not a distro's: calls from it, and from the
    # workspace, choose the one distro.
    rc=0; out="$(run_tool "$sb" "$root/core/src/pkg_a" session_distro 2>&1)" || rc=$?
    assert_eq "flat: session_distro from inside <root>/core" "0 fakefox" "$rc $out"
    rc=0; out="$(run_tool "$sb" "$sb" session_distro 2>&1)" || rc=$?
    assert_eq "flat: session_distro from the workspace" "0 fakefox" "$rc $out"
    # A package worktree: one recording the root's distro is read; one
    # recording another is refused.
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main distro=fakefox\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "flat: from a worktree recording distro=fakefox" "0 fakefox" "$rc $out"
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main distro=fakefox2\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_eq "flat: from a worktree recording distro=fakefox2: refused" "1" "$rc"
    assert_contains "flat: the worktree's distro and the root's named" \
        "records distro=fakefox2 in its .worktree-repos, and $root, with no directory per distro, holds distro fakefox only; recreate the worktree from inside $root" "$out"
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main distro=\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_contains "flat: an empty distro= names recreating it from the root" \
        "is empty; recreate the worktree from inside $root" "$out"
    rm -f "$wt/.worktree-repos"
    # setup --distro: the root's distro is its sync; another is refused
    # before the tool runs, printing the tool's add-distro, which moves the
    # root's distro first (the adapter never runs the move).
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "flat: setup --distro fakefox: the tool's sync" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "flat: setup --distro fakefox2: exit 1" "1" "$rc"
    assert_contains "flat: setup --distro fakefox2: says the root holds one distro" \
        "has no directory per distro (the manifest tool set it up without --distro-dirs) and holds one distro, fakefox" "$out"
    assert_contains "flat: setup --distro fakefox2: says the move asks and removes build output" \
        "which the adapter does not run for you: it asks its own question and removes build/, install/ and log/, so a full rebuild of fakefox follows" "$out"
    assert_contains "flat: setup --distro fakefox2: prints the tool's add-distro, in the root" \
        "To move it and add distro fakefox2, run: cd $root && " "$out"
    assert_contains "flat: setup --distro fakefox2: the tool's add-distro of fakefox2" \
        "/repos-manifest add-distro fakefox2" "$out"
    assert_not_contains "flat: setup --distro fakefox2: no --yes" "--yes" "$out"
    assert_eq "flat: setup --distro fakefox2: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # The set-up refusal on a flat root prints no setup --distro command
    # (refused here, above): it names the tool's add-distro <distro>. Both
    # forms that reach it (--distro with other arguments, and --manifest).
    local mfile extra
    mfile="$(dirname "$root")/m.manifest.yaml"
    for extra in "--distro fakefox2 --role dev" "--manifest $mfile --distro fakefox2"; do
        rm -f "$sb/tool.log"
        # shellcheck disable=SC2086  # the arguments, split on purpose
        rc=0; out="$(run_tool "$sb" "$root" setup $extra 2>&1)" || rc=$?
        assert_eq "flat: setup $extra: exit 1" "1" "$rc"
        assert_contains "flat: setup $extra: the set-up refusal says the root holds one distro" \
            "is set up already (it holds .repos-manifest/): the manifest tool's init is for a directory that is not set up yet. It has no directory per distro (the manifest tool set it up without --distro-dirs) and holds one distro." "$out"
        assert_contains "flat: setup $extra: names the tool's add-distro <distro> in the root" \
            "the manifest tool moves that one into a directory of its own first, asking its own question: cd $root && " "$out"
        assert_contains "flat: setup $extra: add-distro with the placeholder" "/repos-manifest add-distro <distro>" "$out"
        assert_not_contains "flat: setup $extra: no setup --distro command printed" "setup --distro" "$out"
        assert_eq "flat: setup $extra: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
    # A move the tool began and that was stopped (its moving.yaml): every
    # verb that reads the root refuses, naming the tool's add-distro that
    # finishes it; install, scope_for_pr and project_root read nothing of
    # the tool's and go on (project_root keeps a session startable there).
    printf 'distro: fakefox\nadding: fakefox2\nmove: [core]\nconfig: x\n' > "$root/.repos-manifest/moving.yaml"
    for verb in "${verbs[@]}"; do
        case "$verb" in
            install|scope_for_pr*|project_root)
                rc=0
                # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
                out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
                assert_eq "moving.yaml: ${verb%% *} reads nothing of the tool's: exit 0" "0" "$rc"
                continue ;;
        esac
        rm -f "$sb/tool.log"
        rc=0
        # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
        out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "moving.yaml: ${verb%% *} exits 1" "1" "$rc"
        assert_contains "moving.yaml: ${verb%% *} names the tool's add-distro that finishes the move" \
            "To finish it, run: cd $root && " "$out"
        assert_contains "moving.yaml: ${verb%% *}: add-distro fakefox2" "/repos-manifest add-distro fakefox2" "$out"
        assert_eq "moving.yaml: ${verb%% *}: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
    printf 'adding: [not a name]\n' > "$root/.repos-manifest/moving.yaml"
    rc=0; out="$(run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_contains "moving.yaml with no readable name: the placeholder" "/repos-manifest add-distro <distro>" "$out"
    rm -f "$root/.repos-manifest/moving.yaml"
    local file="$root/.repos-manifest/resolved/layers.txt"
    cp "$file" "$sb/layers.aside"
    # The head comment: (none) refused; no "# distro:" line refused.
    sed -i 's/^# distro: fakefox$/# distro: (none)/' "$file"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "flat: '# distro: (none)': refused" "1" "$rc"
    assert_contains "flat: (none) named with the file" "$file says '# distro: (none)'" "$out"
    assert_contains "flat: (none): set up again with a distro" "init <manifest> --distro <distro>" "$out"
    sed -i '/^# distro: /d' "$file"
    rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
    assert_eq "flat: no '# distro:' line: refused" "1" "$rc"
    assert_contains "flat: no '# distro:' line, named with the file" "$file has no '# distro:' line" "$out"
    # A "# distro:" line below the head comment is not read.
    printf 'core\n# distro: fakefox\n' > "$file"
    rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
    assert_eq "flat: a '# distro:' line after the first layer is not the head comment's" "1" "$rc"
    cp "$sb/layers.aside" "$file"
    # A layers.txt that cannot be read is refused as such, never reported
    # as having no '# distro:' line (issue 652).
    if [ "$(id -u)" -ne 0 ]; then
        chmod 000 "$file"
        rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
        assert_eq "flat: unreadable layers.txt: refused" "1" "$rc"
        assert_contains "flat: unreadable layers.txt, named as unreadable" "$file cannot be read (permissions)" "$out"
        assert_not_contains "flat: unreadable layers.txt: not called a missing line" "no '# distro:' line" "$out"
        chmod 644 "$file"
    else
        echo "  SKIP: the unreadable layers.txt case (running as root, which reads any file)"
    fi
    # A layer named worktrees: refused, naming it.
    echo worktrees >> "$file"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "flat: a layer named worktrees: refused" "1" "$rc"
    assert_contains "flat: the layer named, and why" "lists a layer named worktrees: on a root with no directory per distro its directory would be $root/worktrees" "$out"
    assert_contains "flat: a layer named worktrees: rename it, then the tool's sync" \
        "Give the layer another name in the manifest, then run: cd $root && $sb/.venv/bin/repos-manifest sync (it writes the file again)" "$out"
    # The way out is not a dead end: the manifest changed (a stand-in for
    # the rename; the stub reads no manifest and does not rewrite
    # layers.txt, so the check would refuse these if it ran), the adapter's
    # sync and setup reach the tool.
    sed -i 's/^layers: \[core, extra\]$/layers: [core, extra, wt_renamed]/' "$(dirname "$root")/m.manifest.yaml"
    for verb in sync setup; do
        rm -f "$sb/tool.log"
        rc=0; out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "flat: a layer named worktrees: $verb reaches the tool's sync" \
            "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    done
    # The printed command, run as printed, reaches the tool too.
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    local printed="${out##*then run: }"
    printed="${printed% (it writes the file again)}"
    rc=0; (cd "$sb" && eval "$printed") >/dev/null 2>&1 || rc=$?
    assert_eq "flat: a layer named worktrees: the printed sync runs as printed" \
        "0 TOOL_RAN_IN:$root ARGS:sync EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    sed -i 's/^layers: \[core, extra, wt_renamed\]$/layers: [core, extra]/' "$(dirname "$root")/m.manifest.yaml"
    cp "$sb/layers.aside" "$file"
    # The resolve set aside by a sync (no resolved/): a call is refused,
    # saying a sync runs or was stopped; sync runs the tool's sync with no
    # --distro.
    mv "$root/.repos-manifest/resolved" "$root/.repos-manifest/.resolved.old-4242-abcd_123"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "flat, set aside: env refused" "1" "$rc"
    assert_contains "flat, set aside: says a sync is running or was stopped" \
        "has no resolved/, only what the manifest tool set aside while replacing it" "$out"
    assert_contains "flat, set aside: names the tool's sync" "cd $root && $sb/.venv/bin/repos-manifest sync" "$out"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "flat, set aside: setup --distro fakefox refused" "1" "$rc"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_eq "flat, set aside: sync runs the tool's sync with no --distro" \
        "0 TOOL_RAN_IN:$root ARGS:sync EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    mv "$root/.repos-manifest/.resolved.old-4242-abcd_123" "$root/.repos-manifest/resolved"
    # A set-aside new copy beside resolved/ (a sync writing it): still flat.
    mkdir "$root/.repos-manifest/.resolved.new-4242-abcd_123"
    rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
    assert_eq "flat, a new copy beside resolved/: the one distro" "0 fakefox" "$rc $out"
}

test_tool_nested_key_refused_by_name() {
    echo "TEST: tool route: a repo key with a directory in it is refused by name in validate and the worktree verbs"
    local sb root out rc verb key
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # Every key line the reader cannot read is refused by name, not only
    # one with a directory in it: a quoted key with a space, a key with
    # another character.
    for key in "'pkg q'" 'pkg+x'; do
        cp "$root/.repos-manifest/resolved/fakefox/extra.repos" "$sb/extra.repos.aside"
        printf '  %s:\n    type: git\n    url: git@github.com:owner/pkg_q.git\n    version: main\n' "$key" \
            >> "$root/.repos-manifest/resolved/fakefox/extra.repos"
        for verb in validate repos "repo_pin pkg_a"; do
            rc=0
            # shellcheck disable=SC2086
            out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
            assert_eq "key $key: $verb exits 1" "1" "$rc"
            assert_contains "key $key: $verb names it and its layer" "extra: $key" "$out"
        done
        mv "$sb/extra.repos.aside" "$root/.repos-manifest/resolved/fakefox/extra.repos"
    done
    printf '  grp/pkg_n:\n    type: git\n    url: git@github.com:owner/pkg_n.git\n    version: main\n' \
        >> "$root/.repos-manifest/resolved/fakefox/core.repos"
    for verb in validate repos "repo_pin pkg_a" "worktree_repos --issue owner/pkg_a#1 --layer core --package-repos pkg_a" "worktree_env --worktree $root/worktrees/x"; do
        rc=0
        # shellcheck disable=SC2086
        out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "$verb exits 1" "1" "$rc"
        assert_contains "$verb names the key and its layer" "core: grp/pkg_n" "$out"
    done
}

test_tool_distro_rule() {
    echo "TEST: tool route: the calling directory chooses the distro; one distro is that one; several from elsewhere are refused, listed"
    local sb root out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "from the root, two distros: env exit 1" "1" "$rc"
    assert_contains "the refusal lists both" "several distros (fakefox, fakefox2)" "$out"
    assert_contains "the refusal says how to choose" "Run the command from inside $root/<distro>/" "$out"
    assert_contains "--from named as the adapter's own option" "a call to .agent/scripts/adapter itself may instead give its own --from" "$out"
    # validate with no distro chosen covers every one, one after another.
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "from the root, two distros: validate exit 0" "0" "$rc"
    assert_contains "validate checked fakefox" "for distro fakefox (" "$out"
    assert_contains "validate checked fakefox2" "for distro fakefox2 (" "$out"
    mv "$root/fakefox2/extra/src/pkg_c" "$(dirname "$root")/pkg_c.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "from the workspace, fakefox2 broken: validate exit 1" "1" "$rc"
    assert_contains "the failing distro named" "(failing distro: fakefox2)" "$out"
    assert_contains "fakefox still checked and passed" "for distro fakefox (" "$out"
    assert_not_contains "no success line for fakefox2" "for distro fakefox2 (" "$out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox" validate 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox: validate covers fakefox alone, exit 0" "0" "$rc"
    assert_not_contains "from inside <root>/fakefox: fakefox2 not checked" "fakefox2" "$out"
    mv "$(dirname "$root")/pkg_c.aside" "$root/fakefox2/extra/src/pkg_c"
    for verb in build test sync repos "repo_pin pkg_a"; do
        rc=0
        # shellcheck disable=SC2086
        out="$(run_tool "$sb" "$root" $verb 2>&1)" || rc=$?
        assert_eq "from the root, two distros: $verb refused" "1" "$rc"
        assert_contains "from the root: $verb lists the distros" "several distros (fakefox, fakefox2)" "$out"
    done
    rc=0; out="$(run_tool "$sb" "$sb" env 2>&1)" || rc=$?
    assert_eq "from the workspace, two distros: refused" "1" "$rc"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" validate 2>&1)" || rc=$?
    assert_eq "from <root>/fakefox2: validate exit 0" "0" "$rc"
    assert_contains "from <root>/fakefox2: checked fakefox2" "for distro fakefox2" "$out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox/core/src/pkg_a" env 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox: env exit 0" "0" "$rc"
    assert_contains "from inside <root>/fakefox: fakefox's underlay" "rosroot/fakefox/setup.bash" "$out"
    rc=0; out="$(run_tool "$sb" "$sb" --from "$root/fakefox2/extra" repo_pin pkg_a 2>/dev/null)" || rc=$?
    assert_eq "--from <root>/fakefox2/extra: repo_pin reads fakefox2's pin" "main" "${out%%$'\t'*}"
    rc=0; out="$(run_tool "$sb" "$root/fakefox" repo_pin pkg_a 2>/dev/null)" || rc=$?
    assert_eq "from <root>/fakefox: repo_pin reads fakefox's pin" $'fakefox\tbranch' "$out"
    # A registered path through a link: the calling directory is physical,
    # and so is the distro's directory it is compared with.
    ln -s "$root" "$(dirname "$root")/linked"
    sed -i "s|^toolsys ros2_colcon $root\$|toolsys ros2_colcon $(dirname "$root")/linked|" "$sb/.agent/projects.local"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" validate 2>&1)" || rc=$?
    assert_eq "registered through a link, called from the physical fakefox2: exit 0" "0" "$rc"
    assert_contains "registered through a link: fakefox2 chosen" "for distro fakefox2" "$out"
    rc=0; out="$(run_tool "$sb" "$(dirname "$root")/linked/fakefox" validate 2>&1)" || rc=$?
    assert_contains "called through the link's fakefox: fakefox chosen" "for distro fakefox " "$out"
}

test_tool_setup_and_sync_run_the_tool() {
    echo "TEST: tool route: setup and sync run the tool's sync in the root and pass its status through; nothing else"
    local sb root out rc=0 before
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # A clone behind its origin: the adapter must leave it where it is.
    git -C "$(dirname "$root")/work/pkg_c" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m later
    git -C "$(dirname "$root")/work/pkg_c" push --quiet "$(dirname "$root")/fake_remotes/github.com/owner/pkg_c.git" main
    before="$(git -C "$root/fakefox/extra/src/pkg_c" rev-parse HEAD)"
    out="$(run_tool "$sb" "$sb" setup 2>&1)" || rc=$?
    assert_eq "setup: exit 0" "0" "$rc"
    assert_eq "setup: the tool's sync for the distro, run in the root" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log")"
    assert_contains "setup: the tool's output passed through" "distro stub: present, not touched" "$out"
    : > "$sb/tool.log"
    rc=0; out="$(TOOL_EXIT=1 run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_eq "sync: the tool's exit status 1 passed through" "1" "$rc"
    assert_eq "sync: run in the root" "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:1" "$(cat "$sb/tool.log")"
    rc=0; out="$(TOOL_EXIT=130 run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_eq "sync: a signal's status 130 passed through" "130" "$rc"
    assert_eq "no vcs import on the tool route" "false" "$([ -e "$sb/vcs.log" ] && echo true || echo false)"
    assert_eq "the clone behind origin is where it was" "$before" "$(git -C "$root/fakefox/extra/src/pkg_c" rev-parse HEAD)"
    assert_eq "nothing fetched into it either" "" \
        "$(git -C "$root/fakefox/extra/src/pkg_c" rev-list HEAD..origin/main 2>/dev/null)"
    rc=0; out="$(TOOL_NEW_LAYER=late run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_contains "sync: a change in the layers is said, with what to do" \
        "the layers of distro fakefox changed; existing package worktrees keep their old env.sh; recreate them" "$out"
    rc=0; out="$(run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_not_contains "sync: no such line when the layers are the same" "layers of distro" "$out"
    # Nothing resolved yet (an init cut short): sync with no --distro.
    rm -rf "$root/.repos-manifest/resolved/fakefox"
    : > "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" sync 2>&1)" || rc=$?
    assert_eq "nothing resolved: sync exit 0" "0" "$rc"
    assert_eq "nothing resolved: the tool's sync with no --distro" "TOOL_RAN_IN:$root ARGS:sync EXIT:0" "$(cat "$sb/tool.log")"
    rm -f "$sb/.venv/bin/repos-manifest"
    rc=0; out="$(run_tool "$sb" "$root" setup 2>&1)" || rc=$?
    assert_eq "tool not installed: exit 1" "1" "$rc"
    assert_contains "tool not installed: says how to install it" "make install-repos-manifest" "$out"
    assert_eq "no fetch: curl not reached" "false" "$([ -e "$sb/curl.log" ] && echo true || echo false)"
}

# Issue 503 part 3b: setup --distro <x> adds a distro through the tool's
# add-distro, or syncs one the tool has resolved.
test_tool_setup_distro_adds_a_distro() {
    echo "TEST: tool route: setup --distro <x> runs the tool's add-distro for a distro not resolved, its sync for one that is; the calling directory still chooses (issue 503 part 3b)"
    local sb root out rc=0 bad wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # A bad name, a second --distro, an extra argument: exit 2, the tool not run.
    for bad in -x A "" "fakefox2 --distro fakefox" "fakefox2 extra" worktrees; do
        rc=0
        # shellcheck disable=SC2086  # the extra arguments, split on purpose
        out="$(run_tool "$sb" "$root" setup --distro ${bad:-""} 2>&1)" || rc=$?
        assert_eq "bad '$bad': exit 2" "2" "$rc"
        assert_eq "bad '$bad': the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
    rc=0; out="$(run_tool "$sb" "$root" setup --distro -x 2>&1)" || rc=$?
    assert_contains "a name starting with '-': refused as a name, never an option" "'-x' is not a distro name the adapter reads" "$out"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro A 2>&1)" || rc=$?
    assert_contains "a bad name: said to be the adapter's rule" "is not a distro name the adapter reads (the adapter's rule: lowercase letters, digits and '_')" "$out"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro "" 2>&1)" || rc=$?
    assert_contains "an empty name: refused as a name" "'' is not a distro name the adapter reads" "$out"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro worktrees 2>&1)" || rc=$?
    assert_contains "worktrees: reserved, said why" \
        "ERROR: setup --distro: 'worktrees' is reserved: $root/worktrees is the default worktrees directory, so a distro cannot have that name" "$out"
    # A distro that is set up: the tool's sync for it, as setup does today.
    rc=0; out="$(run_tool "$sb" "$sb" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "set up: exit 0" "0" "$rc"
    assert_eq "set up: the tool's sync --distro, no add-distro" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log")"
    rm -f "$sb/tool.log"
    # The tool's refusal (a stray, unrecorded <root>/fakefox2): passed
    # through, add-distro run, never a sync.
    mkdir "$root/fakefox2"
    rc=0; out="$(TOOL_ADD_REFUSE=1 run_tool "$sb" "$sb" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "a stray <root>/fakefox2: the tool's exit 1 passed through" "1" "$rc"
    assert_contains "a stray <root>/fakefox2: the tool's refusal shown" "ERROR: add-distro stub: refused" "$out"
    assert_contains "a stray <root>/fakefox2: the sync step that works anywhere, worded for the case" \
        "If the output above names \`repos-manifest sync --distro fakefox2\`, that step works from any directory as: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox2" "$out"
    assert_eq "a stray <root>/fakefox2: add-distro run, no sync" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log")"
    assert_eq "a stray <root>/fakefox2: nothing resolved for it" "false" \
        "$([ -e "$root/.repos-manifest/resolved/fakefox2" ] && echo true || echo false)"
    rmdir "$root/fakefox2"
    rm -f "$sb/tool.log"
    # A distro recorded already but not resolved (an earlier add-distro
    # stopped between recording and resolving): the tool's refusal names a
    # bare sync, which works only in the root; the adapter adds the step
    # that works from anywhere.
    rc=0; out="$(TOOL_ADD_RECORDED=1 run_tool "$sb" "$sb" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "recorded, not resolved: the tool's exit 1 passed through" "1" "$rc"
    assert_contains "recorded, not resolved: the tool's refusal shown" "ERROR: distro fakefox2 is already recorded in this system" "$out"
    assert_contains "recorded, not resolved: the sync step that works anywhere" \
        "that step works from any directory as: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox2" "$out"
    assert_eq "recorded, not resolved: add-distro only, no sync run" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log")"
    assert_eq "recorded, not resolved: nothing resolved for it" "false" \
        "$([ -e "$root/.repos-manifest/resolved/fakefox2" ] && echo true || echo false)"
    rm -f "$sb/tool.log"
    # From inside the first distro's directory: refused, the calling
    # directory chooses the distro; the tool not run.
    rc=0; out="$(run_tool "$sb" "$root/fakefox/core" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox: exit 2" "2" "$rc"
    assert_contains "from inside <root>/fakefox: both distros named" "setup --distro fakefox2: the call comes from $root/fakefox/core, which is distro fakefox's" "$out"
    assert_contains "from inside <root>/fakefox: where to run it from" \
        "Run it from $root, or from the workspace checkout or a directory inside another registered root, with --project toolsys: cd " "$out"
    assert_not_contains "from inside <root>/fakefox: never 'from outside the root' (the dispatcher refuses that)" "from outside $root" "$out"
    assert_eq "from inside <root>/fakefox: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # What the hint says, as the dispatcher has it: from a directory inside
    # another registered root, with --project, accepted; from a directory
    # inside neither the workspace nor a registered root, refused before
    # the adapter runs.
    local other
    other="$(mktemp -d -p "$SANDBOX")/otherroot"
    mkdir -p "$other/sub"
    echo "otherroot ros2_colcon $other" >> "$sb/.agent/projects.local"
    TOOL_ADD_REFUSE=1 run_tool "$sb" "$other/sub" setup --distro fakefox2 >/dev/null 2>&1 || true
    assert_eq "from inside another registered root, with --project: accepted, add-distro run" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$(dirname "$other")" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from a directory inside no registered root and not the workspace: exit 1" "1" "$rc"
    assert_contains "from outside every root: the dispatcher's refusal" "is neither inside the workspace" "$out"
    assert_eq "from outside every root: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # From a package worktree recorded for fakefox: refused the same way.
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-9"
    mkdir -p "$wt"
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main distro=fakefox\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from a worktree recorded for fakefox: exit 2" "2" "$rc"
    assert_contains "from a worktree recorded for fakefox: names fakefox" "which is distro fakefox's" "$out"
    assert_eq "from a worktree: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # From a worktree that records no distro= (made before the field): no
    # distro chosen, so the distro named is added (the tool's refusal kept
    # here so nothing is made).
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main\n' > "$wt/.worktree-repos"
    rc=0; out="$(TOOL_ADD_REFUSE=1 run_tool "$sb" "$wt" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from a worktree with no distro=: accepted, add-distro run" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log" 2>/dev/null)"
    assert_not_contains "from a worktree with no distro=: not refused as another distro's" "which is distro" "$out"
    rm -f "$sb/tool.log"
    # The tool not installed: refused, naming its install, nothing run.
    mv "$sb/.venv/bin/repos-manifest" "$sb/repos-manifest.aside"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    mv "$sb/repos-manifest.aside" "$sb/.venv/bin/repos-manifest"
    assert_eq "the tool not installed: exit 1" "1" "$rc"
    assert_contains "the tool not installed: names its install" "the manifest tool is not installed at $sb/.venv/bin/repos-manifest; run: make install-repos-manifest" "$out"
    assert_eq "the tool not installed: nothing run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # A first sync that did not finish: exit 1 passed through; the same
    # command again runs the tool's sync (resolved/fakefox2/ is there).
    rc=0; out="$(TOOL_ADD_FAIL=1 run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "failed first sync: exit 1 passed through" "1" "$rc"
    assert_contains "failed first sync: the tool's line shown" "Distro fakefox2 is recorded, and its first sync did not finish" "$out"
    assert_contains "failed first sync: the sync step that works anywhere" \
        "that step works from any directory as: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox2" "$out"
    assert_eq "failed first sync: add-distro in the root" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log")"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "re-run: exit 0" "0" "$rc"
    assert_eq "re-run: the tool's sync --distro fakefox2, not add-distro" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$(cat "$sb/tool.log")"
    rm -f "$sb/tool.log"
    # From a worktree recorded for fakefox2 itself: the same distro, accepted: its sync.
    printf '# project=toolsys issue=owner/pkg_a#9 layer=core base=main distro=fakefox2\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from a worktree recorded for fakefox2, --distro fakefox2: accepted, its sync" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$rc $(cat "$sb/tool.log")"
    # A one-distro root, from the root: exactly add-distro, nothing else.
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "add: exit 0" "0" "$rc"
    assert_eq "add: exactly add-distro fakefox2 --yes in the root, no sync" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:0" "$(cat "$sb/tool.log")"
    assert_contains "add: the tool's output passed through" "Distro fakefox2 is added." "$out"
    assert_contains "add: the command printed" "Running: $sb/.venv/bin/repos-manifest add-distro fakefox2 --yes (in $root)" "$out"
    assert_not_contains "add: no line added after a success" "If the output above names" "$out"
    # Two distros now: validate from the root covers both, and a session in
    # the second distro's directory answers it.
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "two distros: validate exit 0" "0" "$rc"
    assert_contains "two distros: validate checked fakefox" "for distro fakefox (" "$out"
    assert_contains "two distros: validate checked fakefox2" "for distro fakefox2 (" "$out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" session_distro 2>&1)" || rc=$?
    assert_eq "two distros: session_distro from <root>/fakefox2" "0 fakefox2" "$rc $out"
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox2, --distro fakefox2: the same distro, accepted: its sync" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$rc $(cat "$sb/tool.log")"
    # setup --manifest ... --distro on a set-up root: still refused, naming setup --distro.
    rc=0; out="$(run_tool "$sb" "$sb" setup --manifest "$(dirname "$root")/m.manifest.yaml" --distro fakefox2 2>&1)" || rc=$?
    assert_eq "setup --manifest on a set-up root: exit 1" "1" "$rc"
    assert_contains "setup --manifest on a set-up root: names setup --distro, from the root by full paths" \
        "To add a distro it does not have yet: cd $root && $sb/.agent/scripts/adapter --project toolsys setup --distro <distro>" "$out"
    assert_not_contains "setup --manifest on a set-up root: no sentence on setup with no arguments" "Setup with no arguments" "$out"
    assert_not_contains "setup --manifest on a set-up root: no bare relative adapter path" " .agent/scripts/adapter" "$out"
    # --distro with other arguments but no --manifest, on a set-up root:
    # the set-up refusal (exit 1), never "needs --manifest".
    local extra
    for extra in "--role dev" "--with g" "--role dev --with g"; do
        rm -f "$sb/tool.log"
        rc=0
        # shellcheck disable=SC2086  # the extra arguments, split on purpose
        out="$(run_tool "$sb" "$sb" setup --distro fakefox2 $extra 2>&1)" || rc=$?
        assert_eq "setup --distro fakefox2 $extra on a set-up root: exit 1" "1" "$rc"
        assert_contains "setup --distro fakefox2 $extra: set up already" "is set up already (it holds .repos-manifest/)" "$out"
        assert_contains "setup --distro fakefox2 $extra: names setup --distro, from the root by full paths" \
            "To add a distro it does not have yet: cd $root && $sb/.agent/scripts/adapter --project toolsys setup --distro <distro>" "$out"
        assert_not_contains "setup --distro fakefox2 $extra: no sync command for fakefox2" "sync --distro fakefox2" "$out"
        assert_not_contains "setup --distro fakefox2 $extra: no sentence on setup with no arguments" "Setup with no arguments" "$out"
        assert_not_contains "setup --distro fakefox2 $extra: no bare relative adapter path" " .agent/scripts/adapter" "$out"
        assert_not_contains "setup --distro fakefox2 $extra: not 'needs --manifest'" "needs --manifest" "$out"
        assert_not_contains "setup --distro fakefox2 $extra: no flat-root sentence on a root with a directory per distro" "cannot gain another" "$out"
        assert_eq "setup --distro fakefox2 $extra: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
    # The command the refusal prints runs as printed (issue 629): taken
    # from its output, <distro> replaced, run from the root on this
    # two-distro root. fakefox2 is resolved here, so it is its sync.
    _rc_run_printed() {  # <sb> <start dir> <refusal output> <distro>
        local line cmd
        line="$(grep -m1 'is set up already' <<< "$3")"
        cmd="${line##*: }"
        cmd="${cmd//<distro>/$4}"
        (cd "$2" && export ROS_ROOT_DIR="$1/rosroot" && PATH="$1/bin:$PATH" COLCON_LOG="$1/colcon.log" \
            VCS_LOG="$1/vcs.log" && eval "$cmd")
    }
    out="$(run_tool "$sb" "$sb" setup --distro fakefox2 --role dev 2>&1)" || true
    rm -f "$sb/tool.log"
    rc=0; _rc_run_printed "$sb" "$root" "$out" fakefox2 >/dev/null 2>&1 || rc=$?
    assert_eq "the refusal's command, run as printed on a two-distro root: exit 0, the tool's sync --distro fakefox2" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    # And for a distro the root does not have: on a one-distro root, the
    # printed command with fakefox2 runs the tool's add-distro.
    local sb1 root1
    sb1="$(make_sandbox)"
    make_toolchain_stubs "$sb1"
    root1="$(make_tool_root "$sb1" fakefox)"
    out="$(run_tool "$sb1" "$sb1" setup --distro fakefox2 --role dev 2>&1)" || true
    rm -f "$sb1/tool.log"
    rc=0; _rc_run_printed "$sb1" "$root1" "$out" fakefox2 >/dev/null 2>&1 || rc=$?
    assert_eq "the refusal's command, run as printed for a new distro: exit 0, the tool's add-distro fakefox2" \
        "0 TOOL_RAN_IN:$root1 ARGS:add-distro fakefox2 --yes EXIT:0" "$rc $(cat "$sb1/tool.log" 2>/dev/null)"
    # --role alone (no --distro): still needs --manifest and --distro.
    rc=0; out="$(run_tool "$sb" "$sb" setup --role dev 2>&1)" || rc=$?
    assert_eq "setup --role alone on a set-up root: exit 2" "2" "$rc"
    assert_contains "setup --role alone: needs --manifest and --distro" "setup from a manifest needs --manifest <file> and --distro <distro>" "$out"
    # The bootstrap route: setup --distro alone still needs --manifest.
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_colcon_project "$sb" >/dev/null
    rc=0; out="$(run_adapter "$sb" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "bootstrap route: setup --distro alone exits 2" "2" "$rc"
    assert_contains "bootstrap route: needs --manifest" "setup from a manifest needs --manifest <file> and --distro <distro>" "$out"
    rc=0; out="$(run_adapter "$sb" setup --distro fakefox --role dev 2>&1)" || rc=$?
    assert_eq "bootstrap route: setup --distro --role exits 2" "2" "$rc"
    assert_contains "bootstrap route: --distro --role needs --manifest" "setup from a manifest needs --manifest <file> and --distro <distro>" "$out"
}

# setup --distro <x> on a root whose resolved files read as a directory per
# distro (nothing resolved for <x>): the adapter asks the tool's status
# --json for the layout before it runs add-distro (issue 652). A flat root
# whose resolved/ is gone is refused, naming the recorded distro's sync;
# a distro-dirs answer on exit 0 or 1 runs add-distro; no answer refuses.
test_tool_setup_distro_asks_the_tool_for_the_layout() {
    echo "TEST: tool route: setup --distro <x> runs add-distro only when the tool's status says distro-dirs (a flat root with no resolved files is refused, issue 652)"
    local sb root out rc=0 doc
    # A flat root, resolved/ removed: refused, the recorded distro's sync named.
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" --flat fakefox)"
    mkdir -p "$root/core/build" "$root/core/install" "$root/core/log"
    rm -rf "$root/.repos-manifest/resolved"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "flat, no resolved files: exit 1" "1" "$rc"
    assert_eq "flat, no resolved files: add-distro not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_eq "flat, no resolved files: the tool's status asked, in the root, with no --distro" \
        "STATUS_RAN_IN:$root ARGS:status --json" "$(cat "$sb/status.log" 2>/dev/null)"
    assert_contains "flat, no resolved files: says the tool's config.yaml is flat, naming its distro" \
        "ERROR: setup --distro fakefox2: $root has no directory per distro by the manifest tool's own config.yaml (it was set up without --distro-dirs; it records distro fakefox), and holds no resolved files" "$out"
    assert_contains "flat, no resolved files: says why add-distro is not run" \
        "with no question under --yes, and removes build/, install/ and log/" "$out"
    assert_contains "flat, no resolved files: the recorded distro's sync step" \
        "Run the manifest tool's sync to write the resolved files again: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox; then run setup --distro fakefox2 again" "$out"
    assert_not_contains "flat, no resolved files: never the new distro's sync (the tool refuses it)" "sync --distro fakefox2" "$out"
    assert_not_contains "flat, no resolved files: no empty distro inserted" "distro ," "$out"
    assert_eq "flat, no resolved files: the build output untouched" "true true true" \
        "$([ -d "$root/core/build" ] && echo true) $([ -d "$root/core/install" ] && echo true) $([ -d "$root/core/log" ] && echo true)"
    # The same, for the root's own distro: refused too, naming its sync.
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "flat, no resolved files, its own distro: exit 1, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_contains "flat, no resolved files, its own distro: its sync named" "sync --distro fakefox;" "$out"
    # A flat system that records no distro: a bare sync named.
    printf 'manifest: ../m.manifest.yaml\nlayout: flat\n' > "$root/.repos-manifest/config.yaml"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "flat, no distro recorded: exit 1" "1" "$rc"
    assert_contains "flat, no distro recorded: a bare sync" \
        "(it was set up without --distro-dirs), and holds no resolved files" "$out"
    assert_contains "flat, no distro recorded: the bare sync step" \
        "write the resolved files again: cd $root && $sb/.venv/bin/repos-manifest sync; then" "$out"
    # An init cut short (config.yaml alone, flat, recording the distro): flat, refused.
    printf 'manifest: ../m.manifest.yaml\nlayout: flat\ndistros:\n  fakefox: {}\n' > "$root/.repos-manifest/config.yaml"
    rm -rf "$root/src" "$root/core" "$root/extra"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "an init cut short: refused as flat, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_contains "an init cut short: names the recorded distro's sync" "sync --distro fakefox;" "$out"
    # No config.yaml: status exits 1 with no document: no answer, refused.
    rm -f "$root/.repos-manifest/config.yaml" "$sb/status.log"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "no config.yaml: exit 1, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_contains "no config.yaml: the tool's own message passed through" "config.yaml: not found" "$out"
    assert_contains "no config.yaml: says the layout could not be read, and why" \
        "ERROR: setup --distro fakefox2: the adapter could not read the layout of $root from the manifest tool (repos-manifest status gave no document (exit 1); its own message, if any, is above)" "$out"
    assert_contains "no config.yaml: the next step" "Deal with what the tool reports (cd $root && $sb/.venv/bin/repos-manifest status), then run setup --distro fakefox2 again" "$out"
    # A distro-dirs root, fakefox2 not resolved: add-distro runs, after status.
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    rc=0; out="$(TOOL_ADD_REFUSE=1 run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "distro-dirs: status asked, in the root, with no --distro" \
        "STATUS_RAN_IN:$root ARGS:status --json" "$(cat "$sb/status.log" 2>/dev/null)"
    assert_eq "distro-dirs: add-distro run" "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    # status exits 1 (a repo missing) and prints a distro-dirs document: read, add-distro runs.
    doc="$sb/layout.json"
    printf '{"format": 1, "ok": false, "layout": "distro-dirs", "recorded_distros": ["fakefox"], "distros": [{"distro": "fakefox", "ok": false, "problem": null, "repos": [], "not_in_manifest": []}]}\n' > "$doc"
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=1 TOOL_ADD_REFUSE=1 run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "status exit 1 with a distro-dirs document: add-distro run" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:1" "$(cat "$sb/tool.log" 2>/dev/null)"
    assert_not_contains "status exit 1 with a distro-dirs document: not refused for the layout" "could not read the layout" "$out"
    rm -f "$sb/tool.log"
    # status exits 2 (a document or not): no answer, refused.
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=2 run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "status exit 2: exit 1, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_contains "status exit 2: says so" "(repos-manifest status exited 2 (it exits 0 or 1);" "$out"
    # A document with no layout, or another, or not of format 1, or not JSON: refused.
    local body label
    for body in '{"format": 1, "ok": true, "distros": []}' \
        '{"format": 1, "ok": true, "layout": "other", "distros": []}' \
        '{"format": 2, "ok": true, "layout": "distro-dirs", "distros": []}' \
        'not json' ''; do
        label="${body:-an empty output}"
        printf '%s' "$body" > "$doc"
        rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=0 run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
        assert_eq "status printed $label: exit 1, add-distro not run" "1 false" \
            "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
        assert_contains "status printed $label: the layout could not be read" "the adapter could not read the layout of $root from the manifest tool (repos-manifest status " "$out"
    done
    # status says flat on a root whose resolved files read as distro-dirs: refused.
    printf '{"format": 1, "ok": true, "layout": "flat", "recorded_distros": ["fakefox"], "distros": []}' > "$doc"
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "status says flat: exit 1, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    # The venv's Python gone: no answer, refused.
    mv "$sb/.venv/bin/python3" "$sb/python3.aside"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    mv "$sb/python3.aside" "$sb/.venv/bin/python3"
    assert_eq "the venv's Python gone: exit 1, add-distro not run" "1 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    assert_contains "the venv's Python gone: names it, with the step that makes the venv again" \
        "($sb/.venv/bin/python3, the venv's Python that runs it and reads status's document, is missing (the Python the venv was made from was moved or removed); make the venv again: remove the directory $sb/.venv" "$out"
    # ... and so with a tool whose shebang is that Python, as pip writes
    # it: its `--version` cannot run (exit 127), and the advice is still to
    # make the venv again, not to install the tool again (issue 675).
    cp "$sb/.venv/bin/repos-manifest" "$sb/repos-manifest.bash"
    printf '#!%s\nprint("0.1.0")\n' "$sb/.venv/bin/python3" > "$sb/.venv/bin/repos-manifest"
    mv "$sb/.venv/bin/python3" "$sb/python3.aside"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox2 2>&1)" || rc=$?
    mv "$sb/python3.aside" "$sb/.venv/bin/python3"
    cp "$sb/repos-manifest.bash" "$sb/.venv/bin/repos-manifest"
    assert_eq "a python-shebang tool, its Python gone: exit 1" "1" "$rc"
    assert_contains "a python-shebang tool, its Python gone: make the venv again" \
        "ERROR: the manifest tool is at $sb/.venv/bin/repos-manifest, but $sb/.venv/bin/python3, the venv's Python that runs it and reads status's document, is missing (the Python the venv was made from was moved or removed); make the venv again: remove the directory $sb/.venv" "$out"
    assert_not_contains "a python-shebang tool, its Python gone: not read as a tool without a version" "did not print its version" "$out"
    # A distro that is resolved: its sync, status not asked.
    rm -f "$sb/status.log"
    rc=0; out="$(run_tool "$sb" "$root" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "a resolved distro: its sync, status not asked" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0 false" \
        "$rc $(cat "$sb/tool.log" 2>/dev/null) $([ -e "$sb/status.log" ] && echo true || echo false)"
}

test_tool_setup_distro_from_a_plain_directory() {
    echo "TEST: tool route: setup --distro <x> from an unresolved <root>/<y>/ (<root>/docs) adds or syncs <x>; every other verb from there still refuses it as a distro (issue 629)"
    local sb root out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    mkdir -p "$root/docs/sub"
    # What stays: the other verbs take <root>/docs as a distro and refuse it.
    rc=0; out="$(run_tool "$sb" "$root/docs" validate 2>&1)" || rc=$?
    assert_eq "validate from <root>/docs: refused as on main" "1" "$rc"
    assert_contains "validate from <root>/docs: not a distro the tool resolved" "docs is not a distro the manifest tool has resolved" "$out"
    rc=0; out="$(run_tool "$sb" "$root/docs" session_distro 2>&1)" || rc=$?
    assert_eq "session_distro from <root>/docs: refused as on main" "1" "$rc"
    assert_contains "session_distro from <root>/docs: not a distro the tool resolved" "docs is not a distro the manifest tool has resolved" "$out"
    rc=0; out="$(run_tool "$sb" "$root/docs/sub" env 2>&1)" || rc=$?
    assert_eq "env from <root>/docs/sub: refused as on main" "1" "$rc"
    assert_contains "env from <root>/docs/sub: not a distro the tool resolved" "docs is not a distro the manifest tool has resolved" "$out"
    assert_eq "the other verbs: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # setup --distro fakefox2 from there: the distro it names, added.
    rc=0; out="$(run_tool "$sb" "$root/docs/sub" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "setup --distro fakefox2 from <root>/docs/sub: exit 0" "0" "$rc"
    assert_not_contains "setup --distro from <root>/docs: never 'distro docs's'" "distro docs's" "$out"
    assert_eq "setup --distro fakefox2 from <root>/docs/sub: add-distro fakefox2 in the root" \
        "TOOL_RAN_IN:$root ARGS:add-distro fakefox2 --yes EXIT:0" "$(cat "$sb/tool.log")"
    rm -f "$sb/tool.log"
    # And for a distro resolved already, its sync.
    rc=0; out="$(run_tool "$sb" "$root/docs" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "setup --distro fakefox from <root>/docs: its sync" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$rc $(cat "$sb/tool.log")"
    rm -f "$sb/tool.log"
    # A resolved distro's own directory still chooses it.
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" setup --distro fakefox 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox2 (resolved), --distro fakefox: refused" "2" "$rc"
    assert_contains "from inside <root>/fakefox2: names it" "which is distro fakefox2's" "$out"
}

test_tool_build_runs_the_tool() {
    echo "TEST: tool route: build runs the manifest tool's build in the root, the distro's environment sourced first, its status passed through"
    local sb root out rc=0 flags
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    flags="--symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
    out="$(export COLCON_PREFIX_PATH=/stale GIT_DIR=/elsewhere/.git; run_tool "$sb" "$root/fakefox/core" build 2>&1)" || rc=$?
    assert_eq "build: exit 0" "0" "$rc"
    assert_eq "build: the tool's build for the distro, in the root, after the underlay; the prefix paths and GIT_DIR not passed on" \
        "TOOL_RAN_IN:$root ARGS:build --distro fakefox -- $flags EXIT:0 SOURCED:base PREFIX:unset GIT_DIR:unset" "$(cat "$sb/tool.log")"
    assert_contains "build: the tool's output passed through" "build stub: ran" "$out"
    assert_eq "build: the adapter runs no colcon of its own" "false" "$([ -e "$sb/colcon.log" ] && echo true || echo false)"
    : > "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" build --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "build with extra arguments: exit 0" "0" "$rc"
    assert_eq "build: the caller's arguments after the adapter's colcon flags" \
        "TOOL_RAN_IN:$root ARGS:build --distro fakefox -- $flags --packages-select pkg_a EXIT:0 SOURCED:base PREFIX:unset GIT_DIR:unset" "$(cat "$sb/tool.log")"
    assert_not_contains "a selection that worked: no note" "NOTE:" "$out"
    # The note comes only on the tool's selection refusal (its two texts in
    # build.py), only for arguments the tool counts as selection.
    local up_to_refusal="ERROR: --packages-up-to names packages colcon must find in each layer it builds, and a layer without them fails; this run would build 3 layers (_unnamed, core, extra); nothing was run. Name the one layer that has those packages: \`repos-manifest build <layer> -- ...\`"
    local not_built_refusal="ERROR: a run with package selection builds only part of a layer, so it only rebuilds layers that are built, with the repos their record has; not built: extra (never built); nothing was run. Build it without package selection first: \`repos-manifest build extra\`"
    local target_refusal="ERROR: a run with \`--cmake-target\` builds only part of a layer, so it only rebuilds layers that are built, with the repos their record has; not built: core (never built); nothing was run. Build it without \`--cmake-target\` first: \`repos-manifest build core extra\`"
    local note_text="the adapter builds every layer, so build without selection first, or run the tool's step yourself with the distro's environment sourced, from a shell with no other workspace's prefix paths: unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX && source $sb/rosroot/fakefox/setup.bash && cd $root && $sb/.venv/bin/repos-manifest build --distro fakefox <layer> -- <colcon arguments>"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="$up_to_refusal" run_tool "$sb" "$root" build --packages-up-to pkg_a 2>&1)" || rc=$?
    assert_eq "a selection the tool refuses: its exit status 1" "1" "$rc"
    assert_contains "a selection the tool refuses: the tool's message passed through" "$up_to_refusal" "$out"
    assert_contains "a selection the tool refuses: its stdout passed through" "build stub: ran" "$out"
    assert_contains "a selection the tool refuses: the step with the environment sourced" "$note_text" "$out"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="$not_built_refusal" run_tool "$sb" "$root" build --packages-select=pkg_a 2>&1)" || rc=$?
    assert_eq "a selection on a layer not built: exit 1" "1" "$rc"
    assert_contains "a selection on a layer not built: the note" "$note_text" "$out"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="$target_refusal" run_tool "$sb" "$root" build --cmake-target install_x 2>&1)" || rc=$?
    assert_eq "--cmake-target on a layer not built: exit 1" "1" "$rc"
    assert_contains "--cmake-target on a layer not built: the note" "$note_text" "$out"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="ERROR: colcon failed in layer core; setup.bash ..." run_tool "$sb" "$root" build --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "selection, another failure: exit 1" "1" "$rc"
    assert_contains "selection, another failure: the tool's message passed through" "ERROR: colcon failed in layer core" "$out"
    assert_not_contains "selection, another failure: no note" "NOTE:" "$out"
    for arg in "--packages-skip pkg_a" "--packages-skip-regex pkg_.*" "--packages-ignore=pkg_a" "--packages-ignore-regex pkg_.*" "--packages-skip-build-finished"; do
        rc=0
        # shellcheck disable=SC2086
        out="$(TOOL_EXIT=1 TOOL_STDERR="$not_built_refusal" run_tool "$sb" "$root" build $arg 2>&1)" || rc=$?
        assert_eq "$arg, a failure: exit 1" "1" "$rc"
        assert_not_contains "$arg is not selection to the tool: no note" "NOTE:" "$out"
    done
    rc=0; out="$(TOOL_EXIT=1 run_tool "$sb" "$root" build 2>&1)" || rc=$?
    assert_eq "a failed build: exit 1" "1" "$rc"
    assert_not_contains "a failed build with no selection: no note" "NOTE:" "$out"
    rc=0; out="$(TOOL_EXIT=130 run_tool "$sb" "$root" build --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "selection, a signal's status 130 passed through" "130" "$rc"
    assert_not_contains "selection, a signal: no note" "NOTE:" "$out"
    # The status is the tool's whatever the caller's pipefail: the
    # dispatcher's set -o pipefail taken out in this sandbox's copy.
    sed -i 's/^set -euo pipefail$/set -eu/' "$sb/.agent/scripts/adapter"
    assert_eq "the sandbox's dispatcher runs without pipefail" "0" \
        "$(grep -c pipefail "$sb/.agent/scripts/adapter" || true)"
    rc=0; out="$(TOOL_EXIT=3 TOOL_STDERR="ERROR: colcon failed in layer core" run_tool "$sb" "$root" build --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "selection without pipefail: the tool's status 3 passed through" "3" "$rc"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="$not_built_refusal" run_tool "$sb" "$root" build --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "selection without pipefail, refused: exit 1" "1" "$rc"
    assert_contains "selection without pipefail, refused: the note" "$note_text" "$out"
    cp "$REAL_ROOT/.agent/scripts/adapter" "$sb/.agent/scripts/adapter"
    # With stderr closed the tool runs to the end, its status passed through.
    : > "$sb/tool.log"
    rc=0; out="$(TOOL_STDERR="a line on stderr" run_tool "$sb" "$root" build --packages-select pkg_a 2>&-)" || rc=$?
    assert_eq "selection, stderr closed: a successful build exits 0" "0" "$rc"
    assert_contains "selection, stderr closed: the tool ran to the end" \
        "ARGS:build --distro fakefox -- $flags --packages-select pkg_a EXIT:0" "$(cat "$sb/tool.log")"
    assert_contains "selection, stderr closed: its stdout passed through" "build stub: ran" "$out"
    rc=0; out="$(TOOL_EXIT=1 TOOL_STDERR="$not_built_refusal" run_tool "$sb" "$root" build --packages-select pkg_a 2>&-)" || rc=$?
    assert_eq "selection, stderr closed, refused: exit 1" "1" "$rc"
    # A stderr that cannot take the writes (a full device): the same.
    mkdir -p "$sb/tmp"
    rc=0; out="$(TMPDIR="$sb/tmp" TOOL_STDERR="a line on stderr" run_tool "$sb" "$root" build --packages-select pkg_a 2>/dev/full)" || rc=$?
    assert_eq "selection, stderr on /dev/full: a successful build exits 0" "0" "$rc"
    assert_eq "selection: no temporary file left behind" "" "$(ls -A "$sb/tmp")"
    # Interrupted: TERM to the dispatcher while the tool builds. The
    # temporary file goes and the run ends with TERM's status, 143.
    rc="$(tool_build_interrupted "$sb" "$root")"
    assert_contains "selection, TERM: the temporary file was there while the tool ran" "tmp." "$(cat "$sb/tool.started")"
    assert_eq "selection, TERM: exit 143" "143" "$rc"
    assert_eq "selection, TERM: no temporary file left behind" "" "$(ls -A "$sb/tmp")"
    # A caller with its own TERM handler (one put at the top of the
    # sandbox's dispatcher): the file goes, then that handler runs.
    sed -i "s|^set -euo pipefail\$|&\ntrap 'echo caller TERM handler ran >> \"$sb/caller.log\"; exit 7' TERM|" "$sb/.agent/scripts/adapter"
    assert_eq "the sandbox's dispatcher has its own TERM handler" "1" "$(grep -c 'caller TERM handler' "$sb/.agent/scripts/adapter")"
    rc="$(tool_build_interrupted "$sb" "$root")"
    assert_eq "selection, TERM, a caller's handler: its status, 7" "7" "$rc"
    assert_eq "selection, TERM, a caller's handler: it ran" "caller TERM handler ran" "$(cat "$sb/caller.log" 2>/dev/null)"
    assert_eq "selection, TERM, a caller's handler: no temporary file left behind" "" "$(ls -A "$sb/tmp")"
    cp "$REAL_ROOT/.agent/scripts/adapter" "$sb/.agent/scripts/adapter"
    rc=0; out="$(TOOL_EXIT=130 run_tool "$sb" "$root" build 2>&1)" || rc=$?
    assert_eq "a signal's status 130 passed through" "130" "$rc"
    # A nested key: the tool reads it, so build runs; env and test still refuse it.
    printf '  grp/pkg_n:\n    type: git\n    url: git@github.com:owner/pkg_n.git\n    version: main\n' \
        >> "$root/.repos-manifest/resolved/fakefox/core.repos"
    : > "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root" build 2>&1)" || rc=$?
    assert_eq "a nested key: build runs the tool, exit 0" "0" "$rc"
    assert_contains "a nested key: the tool ran" "ARGS:build --distro fakefox" "$(cat "$sb/tool.log")"
    for verb in env test; do
        rc=0; out="$(run_tool "$sb" "$root" "$verb" 2>&1)" || rc=$?
        assert_eq "a nested key: $verb still refuses" "1" "$rc"
        assert_contains "a nested key: $verb names it" "core: grp/pkg_n" "$out"
    done
    sed -i '/grp\/pkg_n/,$d' "$root/.repos-manifest/resolved/fakefox/core.repos"
    # No underlay, no tool: refused before anything runs.
    : > "$sb/tool.log"
    mv "$sb/rosroot/fakefox/setup.bash" "$sb/setup.bash.aside"
    rc=0; out="$(run_tool "$sb" "$root" build 2>&1)" || rc=$?
    assert_eq "no underlay: exit 1" "1" "$rc"
    assert_contains "no underlay: said" "ROS underlay not found: $sb/rosroot/fakefox/setup.bash" "$out"
    assert_eq "no underlay: the tool not run" "" "$(cat "$sb/tool.log")"
    mv "$sb/setup.bash.aside" "$sb/rosroot/fakefox/setup.bash"
    rm "$sb/.venv/bin/repos-manifest"
    rc=0; out="$(run_tool "$sb" "$root" build 2>&1)" || rc=$?
    assert_eq "tool not installed: exit 1" "1" "$rc"
    assert_contains "tool not installed: says how to install it" "make install-repos-manifest" "$out"
}

test_tool_test_over_the_resolved_layers() {
    echo "TEST: tool route: test runs colcon per resolved layer, in order, over the resolved repos on disk; env sources each built layer"
    local sb root out rc=0 layer
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # A built tree, as the tool's colcon leaves it.
    for layer in "" core extra; do
        mkdir -p "$root/fakefox${layer:+/$layer}/install"
        printf 'export SOURCED_LAYERS="${SOURCED_LAYERS:-}+%s"\n' "${layer:-fakefox}" \
            > "$root/fakefox${layer:+/$layer}/install/local_setup.bash"
    done
    rc=0; out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
    assert_eq "test: exit 0" "0" "$rc"
    assert_eq "test: every layer, in order, each over the layers built" \
        "COLCON_RAN_IN:$root/fakefox CMD:test SOURCED:base+fakefox
COLCON_RAN_IN:$root/fakefox/core CMD:test SOURCED:base+fakefox+core
COLCON_RAN_IN:$root/fakefox/extra CMD:test SOURCED:base+fakefox+core+extra" "$(cat "$sb/colcon.log")"
    assert_contains "test: the unnamed layer's resolved repo on disk as its base path" \
        "COLCON_ARGS:$root/fakefox test --base-paths src/pkg_u --event-handlers console_direct+ --return-code-on-test-failure" "$(cat "$sb/colcon.log.args")"
    assert_contains "test: each resolved repo on disk as a base path" \
        "COLCON_ARGS:$root/fakefox/core test --base-paths src/pkg_a src/pkg_b --event-handlers" "$(cat "$sb/colcon.log.args")"
    # The tool's build rule: a required repo (pkg_c) not on disk fails the
    # run before colcon runs, naming it and the tool's sync.
    assert_eq "precondition: optional.txt names pkg_b alone" "pkg_b" \
        "$(grep -v '^#' "$root/.repos-manifest/resolved/fakefox/optional.txt")"
    mv "$root/fakefox/extra/src/pkg_c" "$(dirname "$root")/pkg_c.aside"
    : > "$sb/colcon.log"
    rc=0; out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
    assert_eq "test, a required repo missing: exit 1" "1" "$rc"
    assert_contains "test, a required repo missing: named" \
        "ERROR: not on disk, and not optional: pkg_c (layer extra); nothing was run" "$out"
    assert_contains "test, a required repo missing: the tool's sync named" \
        "Run: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox (it clones what is missing)" "$out"
    assert_not_contains "test, a required repo missing: no layer skipped" "Skipping layer" "$out"
    assert_eq "test, a required repo missing: colcon not run" "" "$(cat "$sb/colcon.log")"
    mv "$(dirname "$root")/pkg_c.aside" "$root/fakefox/extra/src/pkg_c"
    # An optional repo (pkg_b) not on disk is left out; the tests run.
    mv "$root/fakefox/core/src/pkg_b" "$(dirname "$root")/pkg_b.aside"
    : > "$sb/colcon.log"
    : > "$sb/colcon.log.args"
    rc=0; out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
    assert_eq "test, an optional repo missing: exit 0" "0" "$rc"
    assert_contains "test, an optional repo missing: left out" \
        "COLCON_ARGS:$root/fakefox/core test --base-paths src/pkg_a --event-handlers" "$(cat "$sb/colcon.log.args")"
    assert_eq "test, an optional repo missing: every layer tested" "3" "$(wc -l < "$sb/colcon.log")"
    mv "$(dirname "$root")/pkg_b.aside" "$root/fakefox/core/src/pkg_b"
    # A repo dropped from the resolve but left on disk is not tested; a
    # layer whose repos are all optional (pkg_c made so here) and none on
    # disk is skipped with a line.
    sed -i '/^  pkg_b:/,/^    version:/d' "$root/.repos-manifest/resolved/fakefox/core.repos"
    cp "$root/.repos-manifest/resolved/fakefox/optional.txt" "$sb/optional.txt.aside"
    echo pkg_c >> "$root/.repos-manifest/resolved/fakefox/optional.txt"
    mv "$root/fakefox/extra/src/pkg_c" "$(dirname "$root")/pkg_c.aside"
    : > "$sb/colcon.log"
    : > "$sb/colcon.log.args"
    rc=0; out="$(run_tool "$sb" "$root" test --packages-select pkg_a 2>&1)" || rc=$?
    assert_eq "test, a repo dropped and an optional-only layer emptied: exit 0" "0" "$rc"
    assert_contains "test: the dropped repo left out, the caller's arguments last" \
        "COLCON_ARGS:$root/fakefox/core test --base-paths src/pkg_a --event-handlers console_direct+ --return-code-on-test-failure --packages-select pkg_a" "$(cat "$sb/colcon.log.args")"
    assert_contains "test: the optional-only layer skipped, said" \
        "Skipping layer extra (every repo extra.repos lists is optional, and none is on disk in $root/fakefox/extra/src)" "$out"
    assert_not_contains "test: no colcon run in the emptied layer" "$root/fakefox/extra " "$(cat "$sb/colcon.log.args")"
    mv "$(dirname "$root")/pkg_c.aside" "$root/fakefox/extra/src/pkg_c"
    mv "$sb/optional.txt.aside" "$root/.repos-manifest/resolved/fakefox/optional.txt"
    # A layer's resolved .repos file missing is not "none on disk": test
    # fails before colcon runs, naming the file and the tool's sync.
    mv "$root/.repos-manifest/resolved/fakefox/core.repos" "$sb/core.repos.aside"
    : > "$sb/colcon.log"
    rc=0; out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
    assert_eq "test, a layer's .repos file missing: exit 1" "1" "$rc"
    assert_contains "test, a layer's .repos file missing: the file named" \
        "ERROR: $root/.repos-manifest/resolved/fakefox/core.repos is missing, and the last resolve's layers.txt lists layer 'core'" "$out"
    assert_contains "test, a layer's .repos file missing: the tool's sync named" \
        "Run: cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
    assert_not_contains "test, a layer's .repos file missing: no layer skipped as if empty" "Skipping layer core" "$out"
    assert_not_contains "test, a layer's .repos file missing: no success said" "passed" "$out"
    assert_eq "test, a layer's .repos file missing: colcon not run" "" "$(cat "$sb/colcon.log")"
    mv "$sb/core.repos.aside" "$root/.repos-manifest/resolved/fakefox/core.repos"
    # A layer's resolved .repos file that cannot be read is not "none on
    # disk" either: test fails before colcon runs, naming the file.
    chmod 000 "$root/.repos-manifest/resolved/fakefox/core.repos"
    if [ -r "$root/.repos-manifest/resolved/fakefox/core.repos" ]; then
        echo "  SKIPPED: an unreadable file is readable here (running as root)"
    else
        : > "$sb/colcon.log"
        rc=0; out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
        assert_eq "test, a layer's .repos file unreadable: exit 1" "1" "$rc"
        assert_contains "test, a layer's .repos file unreadable: the file named" \
            "ERROR: $root/.repos-manifest/resolved/fakefox/core.repos could not be read, and the last resolve's layers.txt lists layer 'core'" "$out"
        assert_not_contains "test, a layer's .repos file unreadable: no layer skipped as if empty" "Skipping layer core" "$out"
        assert_not_contains "test, a layer's .repos file unreadable: no success said" "passed" "$out"
        assert_eq "test, a layer's .repos file unreadable: colcon not run" "" "$(cat "$sb/colcon.log")"
    fi
    chmod 644 "$root/.repos-manifest/resolved/fakefox/core.repos"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "env: the underlay, then each built layer in order" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
source $root/fakefox/install/local_setup.bash
source $root/fakefox/core/install/local_setup.bash
source $root/fakefox/extra/install/local_setup.bash" "$out"
}

# A canned status document for fakefox in <out>: the stub's own document
# for the root as it is, then <python> run on it (doc, d: the distro's
# entry, r: its repos by key).
tool_status_doc() {  # <sb> <root> <out> <python>
    (cd "$2" && "$MR_PY" -I "$1/status_stub.py" --distro fakefox) > "$3.base" || true
    "$MR_PY" -I -c '
import json, sys
doc = json.load(open(sys.argv[1]))
d = doc["distros"][0]
r = {x["key"]: x for x in d["repos"]}
exec(sys.argv[3])
with open(sys.argv[2], "w") as fh:
    json.dump(doc, fh)' "$3.base" "$3" "$4"
}

test_tool_validate_pytest_timeout() {
    echo "TEST: tool route: validate warns, once per distro and without failing, when pytest-timeout is missing (issue 643)"
    local sb root out rc=0 stub
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    stub="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$stub/absent" "$stub/present"
    echo 'raise ImportError("stub: pytest-timeout absent")' > "$stub/absent/pytest_timeout.py"
    : > "$stub/present/pytest_timeout.py"
    out="$(PYTHONPATH="$stub/absent" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "absent: exit 0" "0" "$rc"
    assert_contains "absent: the warning, with the layer limit" "pytest-timeout is not importable by python3" "$out"
    assert_contains "absent: the layer limit still applies" "each layer's colcon test is still bounded by test_layer_timeout=14400 s" "$out"
    assert_eq "absent: once for the one distro" "1" "$(grep -c '^WARNING: pytest-timeout' <<<"$out")"
    assert_contains "absent: the checkout still passes" "✅ ros2_colcon checkout read against the manifest for distro fakefox" "$out"
    rc=0; out="$(PYTHONPATH="$stub/present" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "present: exit 0" "0" "$rc"
    assert_not_contains "present: no warning" "WARNING: pytest-timeout" "$out"
    printf 'pytest_timeout=none\n' > "$sb/.agent/projects.d/toolsys"
    rc=0; out="$(PYTHONPATH="$stub/absent" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "none: exit 0" "0" "$rc"
    assert_not_contains "none: no warning" "WARNING: pytest-timeout" "$out"
}

test_tool_validate() {
    echo "TEST: tool route: validate reads repos-manifest status: its exit status decides, its document names what failed"
    local sb root out rc=0 doc step
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    doc="$sb/status.json"
    step="cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox"
    # pytest_timeout=none: no pytest-timeout warning (issue 643) on any
    # machine, so the output below is exact (test_tool_validate_pytest_timeout).
    printf 'pytest_timeout=none\n' > "$sb/.agent/projects.d/toolsys"
    out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "validate: exit 0" "0" "$rc"
    assert_eq "validate: the success line names the distro, what read it and the counts" \
        "✅ ros2_colcon checkout read against the manifest for distro fakefox (repos-manifest status: 4 repo(s), 4 as expected, 0 with a warning above, 0 optional and skipped; clones read as last fetched, nothing fetched)" "$out"
    assert_eq "validate: status ran in the root for the distro, as JSON" \
        "STATUS_RAN_IN:$root ARGS:status --distro fakefox --json" "$(cat "$sb/status.log")"
    assert_eq "validate: no sync, no build" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # Each state the tool reports, from canned documents.
    tool_status_doc "$sb" "$root" "$doc" '
r["pkg_a"]["state"] = "different"; r["pkg_a"]["detail"] = "is on branch other, not fakefox"
r["pkg_c"]["state"] = "left-alone"; r["pkg_c"]["detail"] = "has a rebase in progress"'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "different and left-alone: exit 0" "0" "$rc"
    assert_contains "different: a warning with the tool's detail" \
        "⚠️ distro fakefox: $root/fakefox/core/src/pkg_a different: is on branch other, not fakefox" "$out"
    assert_contains "left-alone: a warning with the tool's detail" \
        "⚠️ distro fakefox: $root/fakefox/extra/src/pkg_c left-alone: has a rebase in progress" "$out"
    assert_contains "different and left-alone: counted in the pass line" "2 as expected, 2 with a warning above" "$out"
    # Git output that is not UTF-8: the tool writes the byte as a lone
    # surrogate (JSON \udcXX). The reader prints it as \xXX, any other lone
    # surrogate as \uXXXX; no traceback, no line lost.
    tool_status_doc "$sb" "$root" "$doc" '
r["pkg_a"]["state"] = "different"; r["pkg_a"]["detail"] = "is on branch caf\udce9, not \ud800fakefox"'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a lone surrogate: exit 0" "0" "$rc"
    assert_not_contains "a lone surrogate: no traceback" "Traceback" "$out"
    assert_contains "a lone surrogate: the byte as \\xXX, another surrogate as \\uXXXX" \
        "⚠️ distro fakefox: $root/fakefox/core/src/pkg_a different: is on branch caf\\xe9, not \\ud800fakefox" "$out"
    assert_contains "a lone surrogate: every repo still counted" "4 repo(s), 3 as expected, 1 with a warning above" "$out"
    # The reader itself failing: the message gives its exit status, and status's.
    mv "$sb/.venv/bin/python3" "$sb/python3.aside"
    printf '#!/usr/bin/env bash\ncat >/dev/null\nexit 3\n' > "$sb/.venv/bin/python3"
    chmod +x "$sb/.venv/bin/python3"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "the reader failing: exit 1" "1" "$rc"
    assert_contains "the reader failing: its exit status and status's named" \
        "❌ distro fakefox: $sb/.venv/bin/python3 could not read the document repos-manifest status printed ($sb/.venv/bin/python3 exited 3; repos-manifest status exited 0)" "$out"
    rm "$sb/.venv/bin/python3"
    mv "$sb/python3.aside" "$sb/.venv/bin/python3"
    tool_status_doc "$sb" "$root" "$doc" 'r["pkg_u"]["changes"] = 3; r["pkg_u"]["unpushed"] = 1'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "local changes and unpushed commits: exit 0" "0" "$rc"
    assert_contains "local changes and unpushed commits: a note" \
        "NOTE: distro fakefox: $root/fakefox/src/pkg_u has local work (3 changed file(s), 1 commit(s) not on origin); it does not fail validate" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'd["not_in_manifest"] = [{"key": "pkg_old", "path": "fakefox/core/src/pkg_old"}]'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "not_in_manifest: exit 0" "0" "$rc"
    assert_contains "not_in_manifest: a warning naming the path" \
        "⚠️ distro fakefox: $root/fakefox/core/src/pkg_old is still on disk and no longer in the manifest" "$out"
    assert_contains "not_in_manifest: the pass line counts the manifest's repos, the path apart" \
        "(repos-manifest status: 4 repo(s), 4 as expected, 0 with a warning above, 0 optional and skipped; besides them, 1 path(s) on disk no longer in the manifest, warned above; clones read as last fetched, nothing fetched)" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'r["pkg_b"]["state"] = "unusable"; r["pkg_b"]["detail"] = "has no commit checked out"'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "an optional repo unusable: exit 0" "0" "$rc"
    assert_contains "an optional repo unusable: a warning" \
        "⚠️ distro fakefox: $root/fakefox/core/src/pkg_b unusable (optional, so it does not fail validate): has no commit checked out" "$out"
    tool_status_doc "$sb" "$root" "$doc" '
r["pkg_a"]["state"] = "blocked-place"; r["pkg_a"]["detail"] = "fakefox/core is a link"
doc["ok"] = d["ok"] = False'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=1 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "blocked-place: exit 1" "1" "$rc"
    assert_contains "blocked-place: named with the tool's detail" \
        "❌ distro fakefox: $root/fakefox/core/src/pkg_a blocked-place: fakefox/core is a link" "$out"
    assert_contains "blocked-place: the failing distro named" "Validation failed: 1 issue(s) (failing distro: fakefox)." "$out"
    assert_not_contains "blocked-place: no pass line" "✅" "$out"
    tool_status_doc "$sb" "$root" "$doc" '
del d["repos"], d["not_in_manifest"]
d["problem"] = "the manifest ../m.manifest.yaml cannot be read"
doc["ok"] = d["ok"] = False'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=1 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a distro's problem: exit 1" "1" "$rc"
    assert_contains "a distro's problem: said" \
        "❌ distro fakefox cannot be read or resolved: the manifest ../m.manifest.yaml cannot be read" "$out"
    : > "$doc"
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=1 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "no document: exit 1" "1" "$rc"
    assert_contains "no document: said, with the exit status" "❌ distro fakefox: repos-manifest status gave no document (exit 1)" "$out"
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=2 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "exit 2: exit 1" "1" "$rc"
    assert_contains "exit 2: named" "❌ distro fakefox: repos-manifest status exited 2" "$out"
    echo 'not json' > "$doc"
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "not JSON: exit 1" "1" "$rc"
    assert_contains "not JSON: said" "repos-manifest status printed something that is not one JSON document" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'doc["format"] = 2'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "format 2: exit 1" "1" "$rc"
    assert_contains "format 2: named" "printed a document of format 2; the adapter reads format 1" "$out"
    # No problem, but a list missing or null: malformed, not zero repos.
    tool_status_doc "$sb" "$root" "$doc" 'del d["repos"]'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "no problem, repos missing: exit 1" "1" "$rc"
    assert_contains "no problem, repos missing: malformed, said" \
        "❌ distro fakefox: repos-manifest status printed a malformed document: the entry for distro fakefox has no problem and no repos list" "$out"
    assert_not_contains "no problem, repos missing: not passed as zero repos" "✅" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'd["not_in_manifest"] = None'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "no problem, not_in_manifest null: exit 1" "1" "$rc"
    assert_contains "no problem, not_in_manifest null: malformed, said" \
        "has no problem and no not_in_manifest list" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'd["repos"] = None; d["problem"] = ""'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "an empty problem, repos null: exit 1" "1" "$rc"
    assert_contains "an empty problem, repos null: malformed, said" "has no problem and no repos list" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'r["pkg_c"]["state"] = "missing"'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=0 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "exit 0 with a failing repo: exit 1" "1" "$rc"
    assert_contains "exit 0 with a failing repo: the disagreement said" "document and its exit status disagree" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'pass'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" TOOL_EXIT=1 run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "exit 1 with nothing failing: exit 1" "1" "$rc"
    assert_contains "exit 1 with nothing failing: the disagreement said" "document and its exit status disagree (exit 1" "$out"
    tool_status_doc "$sb" "$root" "$doc" 'r["pkg_c"]["state"] = "sideways"'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a state the adapter does not know: exit 1" "1" "$rc"
    assert_contains "a state the adapter does not know: named" "is in a state the adapter does not know, 'sideways'" "$out"
    # The last resolve against status's repos: out of date is a warning.
    tool_status_doc "$sb" "$root" "$doc" '
d["repos"] = [x for x in d["repos"] if x["key"] != "pkg_c"]
d["repos"].append(dict(r["pkg_a"], key="pkg_new", path="fakefox/core/src/pkg_new"))'
    rc=0; out="$(TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a resolve out of date: exit 0" "0" "$rc"
    assert_contains "a resolve out of date: a warning naming both sides and the sync" \
        "is out of date with the manifest (in the manifest only: core/pkg_new; in the last resolve only: extra/pkg_c); the adapter's other verbs read the last resolve; run: $step" "$out"
    assert_contains "a resolve out of date: the pass line names the warning apart from the counts" \
        "(repos-manifest status: 4 repo(s), 4 as expected, 0 with a warning above, 0 optional and skipped; the last resolve out of date with the manifest, warned above; clones read as last fetched, nothing fetched)" "$out"
    # The same comparison under a UTF-8 locale whose collation puts
    # "_unnamed" after "core" (C order puts it first): the lists are sorted
    # in C order, so comm must compare in C order too. GNU comm (CI's) says
    # "not in sorted order" and gives a wrong difference otherwise; a comm
    # that compares bytes in every locale (uutils) hides it, so GNU comm is
    # put first on PATH when it is here under another name (gnucomm).
    local utf8 gnu=""
    utf8="$(locale -a 2>/dev/null | grep -ixE 'en_US\.utf-?8' | head -n1 || true)"
    if comm --version 2>/dev/null | head -n1 | grep -q GNU; then
        gnu="comm"
    elif command -v gnucomm >/dev/null 2>&1; then
        ln -s "$(command -v gnucomm)" "$sb/bin/comm"
        gnu=gnucomm
    fi
    if [ -z "$utf8" ] || [ -z "$gnu" ]; then
        echo "  SKIPPED (locale part): needs the en_US.UTF-8 locale and GNU comm (locale: ${utf8:-none}; GNU comm: ${gnu:-none})"
        LOCALE_SKIPPED=$((LOCALE_SKIPPED + 1))
    else
        tool_status_doc "$sb" "$root" "$doc" 'd["repos"] = [x for x in d["repos"] if x["layer"] != "_unnamed"]'
        rc=0; out="$(LC_ALL="$utf8" TOOL_STATUS_FILE="$doc" run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
        assert_eq "under $utf8 with $gnu: exit 0" "0" "$rc"
        assert_contains "under $utf8 with $gnu: the unnamed layer's repo alone, in the last resolve only" \
            "is out of date with the manifest (in the last resolve only: _unnamed/pkg_u); the adapter's other verbs" "$out"
        assert_not_contains "under $utf8 with $gnu: comm did not see unsorted input" "sorted order" "$out"
    fi
    # The gnucomm link goes whichever branch ran, so no later part sees it.
    rm -f "$sb/bin/comm"
    # The tool's interpreter missing, or a link to nothing: named as that,
    # not as the tool not installed, with the step that makes the venv again.
    local venv_step="make the venv again: remove the directory $sb/.venv and the two stamp files $sb/.make/setup-dev.done and $sb/.make/repos-manifest.done, then run make install-repos-manifest from $sb"
    mv "$sb/.venv/bin/python3" "$sb/python3.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "no python3 beside the tool: exit 1" "1" "$rc"
    assert_contains "no python3 beside the tool: named, with the venv step" \
        "❌ distro fakefox: the manifest tool is at $sb/.venv/bin/repos-manifest, but $sb/.venv/bin/python3, the venv's Python that runs it and reads status's document, is missing" "$out"
    assert_contains "no python3 beside the tool: the step" "$venv_step" "$out"
    assert_not_contains "no python3 beside the tool: the tool not called uninstalled" "is not installed" "$out"
    assert_not_contains "no python3 beside the tool: no rm command printed" "rm -rf" "$out"
    ln -s "$sb/nowhere/python3" "$sb/.venv/bin/python3"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "python3 a link to nothing: exit 1" "1" "$rc"
    assert_contains "python3 a link to nothing: named, with its target" \
        "$sb/.venv/bin/python3, the venv's Python that runs it and reads status's document, is a link to nothing ($sb/nowhere/python3)" "$out"
    assert_contains "python3 a link to nothing: the step" "$venv_step" "$out"
    # A tool whose shebang is that Python, as pip writes it: its
    # `--version` cannot run (exit 127); still the venv step, not the
    # install step and not "did not print its version" (issue 675).
    cp "$sb/.venv/bin/repos-manifest" "$sb/repos-manifest.bash"
    printf '#!%s\nprint("0.1.0")\n' "$sb/.venv/bin/python3" > "$sb/.venv/bin/repos-manifest"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    cp "$sb/repos-manifest.bash" "$sb/.venv/bin/repos-manifest"
    assert_eq "a python-shebang tool, python3 a link to nothing: exit 1" "1" "$rc"
    assert_contains "a python-shebang tool, python3 a link to nothing: named, with the venv step" \
        "❌ distro fakefox: the manifest tool is at $sb/.venv/bin/repos-manifest, but $sb/.venv/bin/python3, the venv's Python that runs it and reads status's document, is a link to nothing ($sb/nowhere/python3)" "$out"
    assert_contains "a python-shebang tool, python3 a link to nothing: the step" "$venv_step" "$out"
    assert_not_contains "a python-shebang tool, python3 a link to nothing: not read as a tool without a version" "did not print its version" "$out"
    rm "$sb/.venv/bin/python3"
    mv "$sb/python3.aside" "$sb/.venv/bin/python3"
    # The tool itself missing: not installed, the install step.
    mv "$sb/.venv/bin/repos-manifest" "$sb/repos-manifest.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "the tool missing: exit 1" "1" "$rc"
    assert_contains "the tool missing: not installed, the install step" \
        "status cannot be read: the manifest tool is not installed at $sb/.venv/bin/repos-manifest; run: make install-repos-manifest" "$out"
    mv "$sb/repos-manifest.aside" "$sb/.venv/bin/repos-manifest"
    # A leftover of another route is noted, without failing.
    mkdir -p "$root/configs/manifest"
    echo "file:///x/bootstrap.yaml" > "$root/configs/project_bootstrap.url"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "leftover configs/: still exit 0" "0" "$rc"
    assert_contains "leftover configs/: noted, both named" \
        "NOTE: $root/configs/manifest and $root/configs/project_bootstrap.url, left from another route, is not read on the tool route" "$out"
    rm -rf "$root/configs"
    mv "$root/fakefox/core/src/pkg_b" "$(dirname "$root")/pkg_b.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a missing optional repo: still exit 0" "0" "$rc"
    assert_contains "a missing optional repo: counted as skipped" "1 optional and skipped" "$out"
    mv "$root/fakefox/src/pkg_u" "$(dirname "$root")/pkg_u.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a missing repo of the unnamed layer: exit 1" "1" "$rc"
    assert_contains "it is named, with its place and the tool's sync" \
        "❌ distro fakefox: $root/fakefox/src/pkg_u missing: is not there; sync clones it (run: $step)" "$out"
    mv "$(dirname "$root")/pkg_u.aside" "$root/fakefox/src/pkg_u"
    # An emptied clone (issue 517, item 2): unusable, a failure.
    mv "$root/fakefox/extra/src/pkg_c" "$(dirname "$root")/pkg_c.aside"
    mkdir "$root/fakefox/extra/src/pkg_c"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "an emptied clone: exit 1" "1" "$rc"
    assert_contains "an emptied clone: unusable, named" \
        "❌ distro fakefox: $root/fakefox/extra/src/pkg_c unusable: is not a git repository of its own" "$out"
    rmdir "$root/fakefox/extra/src/pkg_c"
    mv "$(dirname "$root")/pkg_c.aside" "$root/fakefox/extra/src/pkg_c"
    rm "$root/.repos-manifest/resolved/fakefox/extra.repos"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "a layer's .repos file missing: exit 1" "1" "$rc"
    assert_contains "it is named" "layer 'extra': missing $root/.repos-manifest/resolved/fakefox/extra.repos" "$out"
}

test_tool_repos_pin_and_worktree_verbs() {
    echo "TEST: tool route: repos, repo_pin, worktree_repos and worktree_env read the tool's layout"
    local sb root out rc=0 wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    out="$(run_tool "$sb" "$sb" repos 2>&1)" || rc=$?
    assert_eq "repos: every clone, by layer" \
        "pkg_u:$root/fakefox/src/pkg_u
pkg_a:$root/fakefox/core/src/pkg_a
pkg_b:$root/fakefox/core/src/pkg_b
pkg_c:$root/fakefox/extra/src/pkg_c" "$out"
    out="$(run_tool "$sb" "$sb" repo_pin pkg_a 2>/dev/null)"
    assert_eq "repo_pin: the version in core.repos, a branch on origin" $'fakefox\tbranch' "$out"
    out="$(run_tool "$sb" "$sb" repo_pin pkg_u 2>/dev/null)"
    assert_eq "repo_pin: a repo of the unnamed layer" $'main\tbranch' "$out"
    rc=0; out="$(run_tool "$sb" "$sb" worktree_repos --issue owner/pkg_a#9 --layer core --package-repos pkg_a,pkg_b 2>&1)" || rc=$?
    assert_eq "worktree_repos: exit 0" "0" "$rc"
    assert_eq "worktree_repos: the clones in <root>/fakefox/core/src, the worktree's own layout" \
        "$root/fakefox/core/src/pkg_a	core_ws/src/pkg_a	feature/issue-9
$root/fakefox/core/src/pkg_b	core_ws/src/pkg_b	feature/pkg_a-issue-9" "$out"
    rc=0; out="$(run_tool "$sb" "$sb" worktree_repos --issue owner/pkg_c#9 --layer core --package-repos pkg_c 2>&1)" || rc=$?
    assert_contains "worktree_repos: a repo of another layer is named" "package repo 'pkg_c' is in layer 'extra', not 'core'" "$out"
    wt="$root/worktrees/issue-toolsys-owner-pkg_c-9"
    mkdir -p "$wt/extra_ws/src"
    rc=0; out="$(run_tool "$sb" "$sb" worktree_env --worktree "$wt" 2>/dev/null)" || rc=$?
    assert_eq "worktree_env: exit 0" "0" "$rc"
    assert_eq "worktree_env: underlay, each lower layer, the root's same layer, the worktree's" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $root/fakefox/install/local_setup.bash ]; then source $root/fakefox/install/local_setup.bash; fi
if [ -f $root/fakefox/core/install/local_setup.bash ]; then source $root/fakefox/core/install/local_setup.bash; fi
if [ -f $root/fakefox/extra/install/local_setup.bash ]; then source $root/fakefox/extra/install/local_setup.bash; fi
if [ -f $wt/extra_ws/install/local_setup.bash ]; then source $wt/extra_ws/install/local_setup.bash; fi" "$out"
    assert_eq "worktree_env: COLCON_IGNORE in <root>/worktrees" "true" "$([ -f "$root/worktrees/COLCON_IGNORE" ] && echo true || echo false)"
}

test_worktree_env_names_unbuilt_lower_layers() {
    echo "TEST: worktree_env names on stderr each lower layer with no install/, on every route; stdout unchanged"
    local sb proj root wt out err
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    proj="$(make_colcon_project "$sb")"
    wt="$sb/wt"
    mkdir -p "$wt/l3_ws/src"
    mkdir -p "$proj/layers/main/l1_ws/install"
    : > "$proj/layers/main/l1_ws/install/local_setup.bash"
    out="$(run_adapter "$sb" worktree_env --worktree "$wt" 2>"$sb/err")"
    err="$(cat "$sb/err")"
    assert_eq "bootstrap route: stdout as it was" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $proj/layers/main/l1_ws/install/local_setup.bash ]; then source $proj/layers/main/l1_ws/install/local_setup.bash; fi
if [ -f $proj/layers/main/l2_ws/install/local_setup.bash ]; then source $proj/layers/main/l2_ws/install/local_setup.bash; fi
if [ -f $proj/layers/main/l3_ws/install/local_setup.bash ]; then source $proj/layers/main/l3_ws/install/local_setup.bash; fi
if [ -f $wt/l3_ws/install/local_setup.bash ]; then source $wt/l3_ws/install/local_setup.bash; fi" "$out"
    assert_eq "bootstrap route: the one unbuilt lower layer named, the built one not" \
        "NOTE: layer l2 is not built ($proj/layers/main/l2_ws/install/local_setup.bash missing); this worktree's build will not find its packages until it is" "$err"
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    wt="$root/worktrees/issue-toolsys-owner-pkg_c-2"
    mkdir -p "$wt/extra_ws/src" "$root/fakefox/install" "$root/fakefox/core/install"
    : > "$root/fakefox/install/local_setup.bash"
    run_tool "$sb" "$sb" worktree_env --worktree "$wt" >/dev/null 2>"$sb/err"
    assert_eq "tool route: core named (an install/ without local_setup.bash, which env.sh sources), the built unnamed layer not" \
        "NOTE: layer core is not built ($root/fakefox/core/install/local_setup.bash missing); this worktree's build will not find its packages until it is" "$(cat "$sb/err")"
}

test_tool_package_worktree() {
    echo "TEST: tool route: a package worktree made from a session at the root (outside git), its base the resolved pin"
    local sb root out rc=0 wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    assert_eq "precondition: the root is in no git repository" "outside" "$(tool_outside_git "$root")"
    out="$(cd "$root" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/worktree_create.sh" --issue owner/pkg_a#503 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-503"
    assert_eq "exit 0" "0" "$rc"
    assert_contains "creation names the unnamed layer, not built yet" \
        "NOTE: layer _unnamed is not built ($root/fakefox/install/local_setup.bash missing)" "$out"
    assert_eq "the header records the resolved pin as base=" \
        "# project=toolsys issue=owner/pkg_a#503 layer=core base=fakefox distro=fakefox" "$(head -n1 "$wt/.worktree-repos" 2>/dev/null)"
    assert_eq "on feature/issue-503" "feature/issue-503" "$(git -C "$wt/core_ws/src/pkg_a" branch --show-current 2>/dev/null)"
    assert_eq "the branch starts at origin's fakefox" \
        "$(git -C "$root/fakefox/core/src/pkg_a" rev-parse refs/remotes/origin/fakefox)" \
        "$(git -C "$wt/core_ws/src/pkg_a" rev-parse HEAD 2>/dev/null)"
    assert_eq "env.sh: the underlay, the unnamed layer, the root's core, the worktree's" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $root/fakefox/install/local_setup.bash ]; then source $root/fakefox/install/local_setup.bash; fi
if [ -f $root/fakefox/core/install/local_setup.bash ]; then source $root/fakefox/core/install/local_setup.bash; fi
if [ -f $wt/core_ws/install/local_setup.bash ]; then source $wt/core_ws/install/local_setup.bash; fi" \
        "$(cat "$wt/env.sh" 2>/dev/null)"
    assert_eq "build.sh generated and executable" "true" "$([ -x "$wt/build.sh" ] && echo true || echo false)"
    assert_eq "COLCON_IGNORE in <root>/worktrees" "true" "$([ -f "$root/worktrees/COLCON_IGNORE" ] && echo true || echo false)"
    assert_eq "no worktree inside a distro's directory" "" "$(find "$root/fakefox" -name '*_ws' -print 2>/dev/null)"
}

test_tool_layers_read_once_per_call() {
    echo "TEST: tool route: layers.txt is read once per call; a sync's rename during the loop changes nothing, and an empty read is refused naming the tool's sync"
    local sb root out rc verb
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # The underlay, sourced after the read and before the loop, moves the
    # resolved directory aside, as the tool's first rename would. (build
    # runs the tool's build, which reads the resolved files itself.)
    printf 'export SOURCED_LAYERS=base\nmv %q %q 2>/dev/null || true\n' \
        "$root/.repos-manifest/resolved/fakefox" "$root/.repos-manifest/resolved/.aside" > "$sb/rosroot/fakefox/setup.bash"
    : > "$sb/colcon.log"
    rc=0
    out="$(run_tool "$sb" "$root" test 2>&1)" || rc=$?
    assert_eq "test, resolve moved aside mid-run: exit 0" "0" "$rc"
    assert_eq "test, resolve moved aside mid-run: every layer of the one read, in order" \
        "$root/fakefox $root/fakefox/core $root/fakefox/extra" \
        "$(sed -n 's/^COLCON_RAN_IN:\([^ ]*\) .*/\1/p' "$sb/colcon.log" | tr '\n' ' ' | sed 's/ $//')"
    mv "$root/.repos-manifest/resolved/.aside" "$root/.repos-manifest/resolved/fakefox"
    printf 'export SOURCED_LAYERS=base\n' > "$sb/rosroot/fakefox/setup.bash"
    # A layers.txt that lists no layer (the head comment alone).
    printf '# Generated by repos-manifest resolve\n' > "$root/.repos-manifest/resolved/fakefox/layers.txt"
    for verb in build test env validate repos; do
        rc=0
        out="$(run_tool "$sb" "$root" "$verb" 2>&1)" || rc=$?
        assert_eq "empty layers.txt: $verb exits 1" "1" "$rc"
        assert_contains "empty layers.txt: $verb says the resolve cannot be used" \
            "last resolve for distro fakefox cannot be used" "$out"
        assert_contains "empty layers.txt: $verb names the tool's sync for it" \
            "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
    done
}

# Must-fix 1 of the second round: from inside <root>/<x>/ the distro is x
# and only x; a resolve of x that cannot be used is refused, never
# answered from another distro.
test_tool_distro_rule_never_moves_on() {
    echo "TEST: tool route: from inside a distro whose resolve cannot be used, every verb refuses naming it and the tool's sync for it; none answers for another distro"
    local sb root out rc verb
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    mv "$root/.repos-manifest/resolved/fakefox" "$root/.repos-manifest/resolved/.fakefox.old-4242-abcd1234"
    for verb in validate repos "repo_pin pkg_a" env build; do
        rc=0
        # shellcheck disable=SC2086
        out="$(run_tool "$sb" "$root/fakefox/core" $verb 2>&1)" || rc=$?
        assert_eq "from <root>/fakefox/core, its resolve aside: $verb exits 1" "1" "$rc"
        assert_contains "$verb names fakefox" "last resolve for distro fakefox cannot be used" "$out"
        assert_contains "$verb names the tool's sync for fakefox" \
            "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
        assert_not_contains "$verb answers nothing for fakefox2" "fakefox2" "$out"
    done
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$root/fakefox/core" sync 2>&1)" || rc=$?
    assert_eq "sync from there: the tool's exit 0" "0" "$rc"
    assert_eq "sync from there: the tool's sync for fakefox, in the root, without the resolve" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
    # From the root: validate covers every directory under resolved/ and
    # fails, by name, on one with no usable layers.txt.
    mkdir -p "$root/.repos-manifest/resolved/fakefox"
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "from the root, resolved/fakefox/ with no layers.txt: validate exit 1" "1" "$rc"
    assert_contains "it is named, with the tool's sync for it" \
        "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
    assert_contains "the failing distro named" "(failing distro: fakefox)" "$out"
    assert_contains "fakefox2 still checked and passed" "for distro fakefox2 (" "$out"
    rm -r "$root/.repos-manifest/resolved/fakefox"
    mv "$root/.repos-manifest/resolved/.fakefox.old-4242-abcd1234" "$root/.repos-manifest/resolved/fakefox"
    # From <root>/worktrees/<anything>/ with one distro: that one.
    rm -r "$root/.repos-manifest/resolved/fakefox2"
    mkdir -p "$root/worktrees/anything"
    rc=0; out="$(run_tool "$sb" "$root/worktrees/anything" validate 2>&1)" || rc=$?
    assert_eq "from <root>/worktrees/anything, one distro: validate exit 0" "0" "$rc"
    assert_contains "from <root>/worktrees/anything: the one distro chosen" "for distro fakefox (" "$out"
}

# Round 3, suggestion 1: a resolve the tool has set aside while replacing
# it (.<d>.old-<pid>-<random> or .<d>.new-..., the names output.py's
# _TEMP_NAME gives) counts as distro d, with no usable resolve.
test_tool_set_aside_resolve_is_a_distro() {
    echo "TEST: tool route: a resolve set aside by the tool counts as its distro; nothing answers past it"
    local sb root out rc aside kind
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    for kind in old new; do
        aside="$root/.repos-manifest/resolved/.fakefox.$kind-4242-ab_c1234"
        mv "$root/.repos-manifest/resolved/fakefox" "$aside"
        rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
        assert_eq "$kind: from the root, fakefox aside: env refused" "1" "$rc"
        assert_contains "$kind: the refusal lists both distros" "several distros (fakefox, fakefox2)" "$out"
        assert_not_contains "$kind: nothing answered for fakefox2" "rosroot/fakefox2" "$out"
        rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
        assert_eq "$kind: from the root, fakefox aside: validate exit 1" "1" "$rc"
        assert_contains "$kind: validate names the failing distro" "(failing distro: fakefox)" "$out"
        assert_contains "$kind: with the tool's sync for it" \
            "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
        mv "$aside" "$root/.repos-manifest/resolved/fakefox"
    done
    # One distro, set aside, and no other: refused, naming it.
    rm -r "$root/.repos-manifest/resolved/fakefox2"
    mv "$root/.repos-manifest/resolved/fakefox" "$root/.repos-manifest/resolved/.fakefox.old-4242-abcd1234"
    rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
    assert_eq "one distro aside: from the root, env refused" "1" "$rc"
    assert_contains "one distro aside: named, unusable" "last resolve for distro fakefox cannot be used" "$out"
    assert_contains "one distro aside: the tool's sync for it" \
        "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$out"
    # A dot name that is not the tool's is still left out.
    mv "$root/.repos-manifest/resolved/.fakefox.old-4242-abcd1234" "$root/.repos-manifest/resolved/fakefox"
    mkdir -p "$root/.repos-manifest/resolved/.fakefox2.old-x"
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "a dot name not the tool's: left out, validate exit 0" "0" "$rc"
    assert_not_contains "a dot name not the tool's: fakefox2 not counted" "fakefox2" "$out"
}

# Integrated review, finding 4: a distro whose plain and set-aside
# directories both exist is listed once, by _rc_tool_distros itself and
# in the refusal that lists the distros. (Listed when only the set-aside
# one exists: test_tool_set_aside_resolve_is_a_distro and
# test_tool_distros_counts_each_name_globbed.)
test_tool_distro_listed_once_beside_its_set_aside() {
    echo "TEST: tool route: a distro with both its resolve and a set-aside one is listed once"
    local sb root out rc res kind
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    res="$root/.repos-manifest/resolved"
    for kind in old new; do
        cp -a "$res/fakefox" "$res/.fakefox.$kind-4242-abcd1234"
        out="$(tool_distros "$sb" "$root")"
        assert_eq "$kind beside fakefox, two distros: _rc_tool_distros lists each once" \
            "$(printf 'fakefox\nfakefox2')" "$out"
        rc=0; out="$(run_tool "$sb" "$root" env 2>&1)" || rc=$?
        assert_eq "$kind beside fakefox, two distros: from the root, env refused" "1" "$rc"
        assert_contains "$kind beside fakefox: the refusal lists each once" "several distros (fakefox, fakefox2)" "$out"
        rm -r "$res/.fakefox.$kind-4242-abcd1234"
    done
    rm -r "$res/fakefox2"
    cp -a "$res/fakefox" "$res/.fakefox.new-4242-abcd1234"
    out="$(tool_distros "$sb" "$root")"
    assert_eq "fakefox and its set-aside copy, no other: _rc_tool_distros lists fakefox once" "fakefox" "$out"
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "fakefox and its set-aside copy, no other: from the root, validate exit 0" "0" "$rc"
    assert_contains "fakefox and its set-aside copy, no other: fakefox chosen" "for distro fakefox (" "$out"
}

# _rc_tool_distros run on its own: <root> as the project root, its
# distros one per line.
tool_distros() {  # <sb> <root>
    ACTIVE_PROJECT_ROOT="$2" bash -c 'set -euo pipefail; source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_tool_distros' _ "$1"
}

# Round 2 on the pull request, suggestion 1: every name a glob of
# _rc_tool_distros returned counts, even if it is gone when examined (the
# tool's second rename moves a set-aside name away during the call); an
# unmatched pattern gives no name. The disappearance is staged by
# removing a set-aside directory the moment the function tests it with
# [ (a name gone between the glob and its use cannot be timed in a test).
test_tool_distro_list_read_to_the_end() {
    echo "TEST: tool route: a long list of resolved distros is read to its end, so a match early in it is never lost to a closed pipe under pipefail (issue 629)"
    local sb root out rc=0 target pad i
    local -a dirs=()
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    # About 1000 names of 250 characters (some 250 KB, well past a pipe's
    # buffer), the target sorting first: grep -q would stop reading at the
    # first line and leave sort writing into a closed pipe.
    pad="$(printf '%0245d' 0)"
    target="a$pad""0000"
    for i in $(seq 1 1000); do
        dirs+=("$root/.repos-manifest/resolved/b$(printf '%04d' "$i")$pad")
    done
    mkdir "${dirs[@]}" "$root/.repos-manifest/resolved/$target"
    : > "$root/.repos-manifest/resolved/$target/layers.txt"
    # setup --distro <target>: resolved, so its sync, never add-distro.
    rc=0; out="$(run_tool "$sb" "$sb" setup --distro "$target" 2>&1)" || rc=$?
    assert_eq "setup --distro <first of 1000>: the tool's sync, not add-distro" \
        "0 TOOL_RAN_IN:$root ARGS:sync --distro $target EXIT:0" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    # Its layers.txt is empty: "cannot be used", never "not resolved".
    mkdir -p "$root/$target"
    rc=0; out="$(run_tool "$sb" "$root/$target" env 2>&1)" || rc=$?
    assert_eq "env from <root>/<first of 1000>, empty layers.txt: refused" "1" "$rc"
    assert_contains "empty layers.txt: cannot be used" "the manifest tool's last resolve for distro $target cannot be used" "$out"
    assert_not_contains "empty layers.txt: never 'not a distro the tool resolved'" "is not a distro the manifest tool has resolved" "$out"
}

test_tool_distros_counts_each_name_globbed() {
    echo "TEST: tool route: _rc_tool_distros counts each name its globs returned; an unmatched pattern is no distro"
    local sb root res out
    sb="$(make_sandbox)"
    root="$(mktemp -d -p "$SANDBOX")/toolsys"
    res="$root/.repos-manifest/resolved"
    mkdir -p "$res/.fakefox.old-4242-abcd1234"
    out="$(tool_distros "$sb" "$root")"
    assert_eq "only a set-aside directory: its distro listed" "fakefox" "$out"
    out="$(ACTIVE_PROJECT_ROOT="$root" bash -c 'set -euo pipefail
        [() { if [[ "$1" == -d && "$2" == */.fakefox.old-* ]]; then rm -rf "$2"; fi; builtin [ "$@"; }
        source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_tool_distros' _ "$sb")"
    assert_eq "a set-aside directory gone once globbed: its distro still listed" "fakefox" "$out"
    rm -rf "$res"/.fakefox.*
    out="$(tool_distros "$sb" "$root")"
    assert_eq "nothing under resolved/: no distro and no literal pattern" "" "$out"
    rmdir "$res"
    out="$(tool_distros "$sb" "$root")"
    assert_eq "no resolved/: no distro and no literal pattern" "" "$out"
}

# _rc_tool_layout across a sync's swap of a flat resolve (issue 652): the
# swap lands between the first look at resolved/layers.txt (resolved/ set
# aside) and the test of resolved/ (the new one in place). The test's `[`
# makes the swap happen right after the first look, so no timing is
# involved: flat, never dirs. Without the swap, a set-aside resolve alone
# is flat-aside, and nothing at all is dirs.
test_tool_layout_second_look_across_a_swap() {
    echo "TEST: tool route: _rc_tool_layout reads flat when a sync's swap lands between its first look and its test of resolved/ (issue 652)"
    local sb root sys out
    sb="$(make_sandbox)"
    root="$(mktemp -d -p "$SANDBOX")/toolsys"
    sys="$root/.repos-manifest"
    mkdir -p "$sys/.resolved.old-4242-abcd1234" "$sys/.resolved.new-4242-abcd1234"
    printf '# distro: fakefox\ncore\n' > "$sys/.resolved.old-4242-abcd1234/layers.txt"
    printf '# distro: fakefox\ncore\n' > "$sys/.resolved.new-4242-abcd1234/layers.txt"
    out="$(ACTIVE_PROJECT_ROOT="$root" bash -c 'set -euo pipefail
        swapped=""
        [() {
            if [[ -z "$swapped" && "$1" == -f && "$2" == */.repos-manifest/resolved/layers.txt ]]; then
                swapped=1
                local rc=0
                builtin [ "$@" || rc=$?
                mv "${2%/resolved/layers.txt}/.resolved.new-4242-abcd1234" "${2%/layers.txt}"
                return "$rc"
            fi
            builtin [ "$@"
        }
        source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_tool_layout' _ "$sb")"
    assert_eq "a swap after the first look: flat" "flat" "$out"
    assert_eq "the swap happened: resolved/layers.txt in place" "true" \
        "$([ -f "$sys/resolved/layers.txt" ] && echo true || echo false)"
    rm -rf "$sys/resolved"
    out="$(ACTIVE_PROJECT_ROOT="$root" bash -c 'set -euo pipefail; source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_tool_layout' _ "$sb")"
    assert_eq "no swap, a resolve set aside: flat-aside" "flat-aside" "$out"
    rm -rf "$sys"/.resolved.*
    out="$(ACTIVE_PROJECT_ROOT="$root" bash -c 'set -euo pipefail; source "$1/.agent/project_types/ros2_colcon/adapter.sh"; _rc_tool_layout' _ "$sb")"
    assert_eq "nothing resolved: dirs" "dirs" "$out"
}

# Round 3, suggestion 2: from a top-level directory the tool has no
# resolve for, the message says so; a link to a distro's directory is
# that distro (the calling directory is physical).
test_tool_not_a_distro_directory() {
    echo "TEST: tool route: from a top-level directory that is not a resolved distro, a true message; a link to a distro is that distro"
    local sb root out rc
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    mkdir -p "$root/notes"
    rc=0; out="$(run_tool "$sb" "$root/notes" env 2>&1)" || rc=$?
    assert_eq "from <root>/notes: refused" "1" "$rc"
    assert_contains "from <root>/notes: not a resolved distro" \
        "notes is not a distro the manifest tool has resolved in $root" "$out"
    assert_contains "from <root>/notes: where to run from" \
        "Run the command from $root or from inside a distro's directory ($root/fakefox, $root/fakefox2)" "$out"
    assert_contains "from <root>/notes: the sync for a distro being added" \
        "if notes is a distro being added, run: cd $root && $sb/.venv/bin/repos-manifest sync --distro notes" "$out"
    assert_not_contains "from <root>/notes: no sync cut short" "cut short" "$out"
    rc=0; out="$(run_tool "$sb" "$root/notes" validate 2>&1)" || rc=$?
    assert_eq "from <root>/notes: validate refused" "1" "$rc"
    assert_contains "from <root>/notes: validate, the same message" "notes is not a distro" "$out"
    # A link that sorts before the distro it points to.
    ln -s fakefox2 "$root/current"
    rc=0; out="$(run_tool "$sb" "$root/current" validate 2>&1)" || rc=$?
    assert_eq "from <root>/current -> fakefox2: validate exit 0" "0" "$rc"
    assert_contains "from <root>/current: fakefox2 chosen" "for distro fakefox2 (" "$out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2/core" env 2>&1)" || rc=$?
    assert_eq "from <root>/fakefox2/core beside the link: env exit 0" "0" "$rc"
    assert_contains "from <root>/fakefox2/core: fakefox2's underlay" "rosroot/fakefox2/setup.bash" "$out"
}

# Round 4: step 1 takes only real directories directly under the physical
# root; a link there is never a candidate, so a call through a link is for
# the directory it points to, whatever is under resolved/.
test_tool_links_are_not_candidates() {
    echo "TEST: tool route: a link under the root is never the distro; a call through it is for its target"
    local sb root out rc res d
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    res="$root/.repos-manifest/resolved"
    ln -s fakefox2 "$root/current"
    for d in current fakefox2; do
        rc=0; out="$(run_tool "$sb" "$root/$d" env 2>&1)" || rc=$?
        assert_eq "resolved, from <root>/$d: env exit 0" "0" "$rc"
        assert_contains "resolved, from <root>/$d: fakefox2's underlay" "rosroot/fakefox2/setup.bash" "$out"
    done
    cp -a "$res/fakefox2" "$sb/fakefox2.resolved"
    mv "$res/fakefox2" "$res/.fakefox2.old-4242-abcd1234"
    for d in current fakefox2; do
        rc=0; out="$(run_tool "$sb" "$root/$d" env 2>&1)" || rc=$?
        assert_eq "set aside, from <root>/$d: env refused" "1" "$rc"
        assert_contains "set aside, from <root>/$d: fakefox2 named" "last resolve for distro fakefox2 cannot be used" "$out"
        assert_not_contains "set aside, from <root>/$d: never the link's name" "current" "$out"
    done
    rm -r "$res/.fakefox2.old-4242-abcd1234"
    for d in current fakefox2; do
        rc=0; out="$(run_tool "$sb" "$root/$d" env 2>&1)" || rc=$?
        assert_eq "gone, from <root>/$d: env refused" "1" "$rc"
        assert_contains "gone, from <root>/$d: fakefox2 named" "fakefox2 is not a distro the manifest tool has resolved" "$out"
        assert_not_contains "gone, from <root>/$d: never the link's name" "current" "$out"
    done
    mv "$sb/fakefox2.resolved" "$res/fakefox2"
    # A link whose own name has a directory under resolved/.
    rm "$root/current"
    ln -s fakefox2 "$root/abc_x"
    cp -a "$res/fakefox" "$res/abc_x"
    for d in fakefox2 abc_x; do
        rc=0; out="$(run_tool "$sb" "$root/$d" env 2>&1)" || rc=$?
        assert_eq "abc_x -> fakefox2 resolved too, from <root>/$d: env exit 0" "0" "$rc"
        assert_contains "abc_x -> fakefox2, from <root>/$d: fakefox2's underlay" "rosroot/fakefox2/setup.bash" "$out"
        assert_not_contains "abc_x -> fakefox2, from <root>/$d: not for abc_x" "rosroot/abc_x" "$out"
    done
}

# Must-fix 2 of the second round: every next step on the tool route that
# is the tool's sync is a command that works when run literally, from
# anywhere, in the situation the message arises in.
test_tool_sync_steps_run_literally() {
    echo "TEST: tool route: each printed sync step, run literally from elsewhere, runs the tool's sync in the root for the right distro"
    local sb root out rc step
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    # validate from the workspace, a clone missing in fakefox2.
    mv "$root/fakefox2/extra/src/pkg_c" "$(dirname "$root")/pkg_c.aside"
    rc=0; out="$(run_tool "$sb" "$sb" validate 2>&1)" || rc=$?
    assert_eq "not checked out: validate exit 1" "1" "$rc"
    assert_not_contains "not checked out: no adapter verb named" "--project toolsys sync" "$out"
    step="$(tool_step_of "$(grep " missing: " <<< "$out")")"
    rm -f "$sb/tool.log"
    (cd / && bash -c "$step") >/dev/null 2>&1
    assert_eq "not checked out: the step runs the tool's sync for fakefox2 in the root" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
    mv "$(dirname "$root")/pkg_c.aside" "$root/fakefox2/extra/src/pkg_c"
    # validate from the root, a layer's .repos file missing in fakefox.
    mv "$root/.repos-manifest/resolved/fakefox/extra.repos" "$(dirname "$root")/extra.repos.aside"
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    step="$(tool_step_of "$(grep "missing" <<< "$out")")"
    rm -f "$sb/tool.log"
    (cd / && bash -c "$step") >/dev/null 2>&1
    assert_eq "missing .repos: the step runs the tool's sync for fakefox in the root" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
    mv "$(dirname "$root")/extra.repos.aside" "$root/.repos-manifest/resolved/fakefox/extra.repos"
    # A key the reader does not read, from inside fakefox2.
    printf '  grp/pkg_n:\n    type: git\n    url: git@github.com:owner/pkg_n.git\n    version: main\n' \
        >> "$root/.repos-manifest/resolved/fakefox2/core.repos"
    rc=0; out="$(run_tool "$sb" "$root/fakefox2" repos 2>&1)" || rc=$?
    assert_eq "unread key: refused" "1" "$rc"
    assert_not_contains "unread key: no adapter verb named" "--project toolsys sync" "$out"
    step="$(tool_step_of "$out")"
    rm -f "$sb/tool.log"
    (cd / && bash -c "$step") >/dev/null 2>&1
    assert_eq "unread key: the step runs the tool's sync for fakefox2 in the root" \
        "TOOL_RAN_IN:$root ARGS:sync --distro fakefox2 EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
}

# Suggestion 1 of the second round: keys the tool writes in single quotes.
test_tool_quoted_keys_from_the_tool() {
    echo "TEST: tool route: keys the tool itself writes in single quotes ('123', 'on', '1.5') are read, unquoted"
    local sb root outer out out2 rc key
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    outer="$(dirname "$root")"
    cat >> "$outer/m.manifest.yaml" <<'EOF'
  '123':
    type: git
    url: git@github.com:owner/pkg_c.git
    version: main
    layer: extra
  'on':
    type: git
    url: git@github.com:owner/pkg_c.git
    version: main
    layer: extra
  '1.5':
    type: git
    url: git@github.com:owner/pkg_c.git
    version: main
    layer: extra
EOF
    rm -r "$root/.repos-manifest/resolved/fakefox"
    (cd "$outer" && "$MR_PY" -m repos_manifest.cli resolve \
        --manifest m.manifest.yaml --distro fakefox --out "$root/.repos-manifest/resolved/fakefox" >/dev/null)
    assert_contains "precondition: the tool wrote the keys quoted" "  '123':" "$(cat "$root/.repos-manifest/resolved/fakefox/extra.repos")"
    for key in 123 on 1.5; do
        git clone --quiet --branch main "$outer/fake_remotes/github.com/owner/pkg_c.git" "$root/fakefox/extra/src/$key"
        git -C "$root/fakefox/extra/src/$key" remote set-url origin "git@github.com:owner/pkg_c.git"
        git -C "$root/fakefox/extra/src/$key" fetch --quiet origin
    done
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "validate: exit 0" "0" "$rc"
    rc=0; out="$(run_tool "$sb" "$root" repos 2>&1)" || rc=$?
    assert_eq "repos: exit 0" "0" "$rc"
    for key in 123 on 1.5; do
        assert_contains "repos lists $key unquoted" "$key:$root/fakefox/extra/src/$key" "$out"
        out2="$(run_tool "$sb" "$root" repo_pin "$key" 2>/dev/null)" || true
        assert_eq "repo_pin $key: its version" $'main\tbranch' "$out2"
    done
    rm -r "$root/fakefox/extra/src/on"
    rc=0; out="$(run_tool "$sb" "$root" validate 2>&1)" || rc=$?
    assert_eq "a quoted key's clone missing: validate exit 1" "1" "$rc"
    assert_contains "it is named unquoted" "$root/fakefox/extra/src/on missing:" "$out"
}

# A package worktree on a root with two distros: from inside <root>/<d>/
# every adapter call reads d; from the root it is refused before anything
# is made, listing the distros.
test_tool_package_worktree_two_distros() {
    echo "TEST: tool route, two distros: a package worktree from inside <root>/<d>/ reads d throughout; from the root it is refused"
    local sb root out rc=0 wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-504"
    out="$(cd "$root" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/worktree_create.sh" --issue owner/pkg_a#504 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "from the root: exit 1" "1" "$rc"
    assert_contains "from the root: the distros listed" "several distros (fakefox, fakefox2)" "$out"
    assert_eq "from the root: nothing made" "false" "$([ -e "$wt" ] && echo true || echo false)"
    assert_eq "from the root: no branch made" "" \
        "$(git -C "$root/fakefox/core/src/pkg_a" branch --list feature/issue-504; git -C "$root/fakefox2/core/src/pkg_a" branch --list feature/issue-504)"
    rc=0
    out="$(cd "$root/fakefox" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/worktree_create.sh" --issue owner/pkg_a#504 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "from inside <root>/fakefox: exit 0" "0" "$rc"
    assert_eq "base= is fakefox's pin" \
        "# project=toolsys issue=owner/pkg_a#504 layer=core base=fakefox distro=fakefox" "$(head -n1 "$wt/.worktree-repos" 2>/dev/null)"
    assert_eq "the branch starts at origin's fakefox" \
        "$(git -C "$root/fakefox/core/src/pkg_a" rev-parse refs/remotes/origin/fakefox)" \
        "$(git -C "$wt/core_ws/src/pkg_a" rev-parse HEAD 2>/dev/null)"
    assert_eq "env.sh: fakefox's underlay, then layers under <root>/fakefox/ only, then the worktree's" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
if [ -f $root/fakefox/install/local_setup.bash ]; then source $root/fakefox/install/local_setup.bash; fi
if [ -f $root/fakefox/core/install/local_setup.bash ]; then source $root/fakefox/core/install/local_setup.bash; fi
if [ -f $wt/core_ws/install/local_setup.bash ]; then source $wt/core_ws/install/local_setup.bash; fi" \
        "$(cat "$wt/env.sh" 2>/dev/null)"
    assert_not_contains "env.sh names nothing of fakefox2" "fakefox2" "$(cat "$wt/env.sh" 2>/dev/null)"
}

# Issue 503 part 3: session_distro, the distro= header field, and rule 1a
# (the adapter reads it from inside a package worktree); rule 1 skips the
# registered worktrees directory whatever its name.
test_tool_session_distro() {
    echo "TEST: tool route: session_distro prints the distro the calling directory chooses, or refuses as every verb does (issue 503 part 3)"
    local sb root out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    out="$(run_tool "$sb" "$root/fakefox2" session_distro 2>&1)" || rc=$?
    assert_eq "from <root>/fakefox2: fakefox2, exit 0" "0 fakefox2" "$rc $out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox/core/src/pkg_a" session_distro 2>&1)" || rc=$?
    assert_eq "from below <root>/fakefox: fakefox" "0 fakefox" "$rc $out"
    rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
    assert_eq "from the root, two distros: exit 1" "1" "$rc"
    assert_contains "from the root: the distros listed" "several distros (fakefox, fakefox2)" "$out"
    mkdir -p "$root/notyet"
    rc=0; out="$(run_tool "$sb" "$root/notyet" session_distro 2>&1)" || rc=$?
    assert_eq "from <root>/notyet, nothing resolved for it: exit 1" "1" "$rc"
    assert_contains "from <root>/notyet: names the tool's sync for it" "sync --distro notyet" "$out"
    rmdir "$root/notyet"
    rm -rf "$root/.repos-manifest/resolved/fakefox2"
    rc=0; out="$(run_tool "$sb" "$root" session_distro 2>&1)" || rc=$?
    assert_eq "from the root, one distro: that one" "0 fakefox" "$rc $out"
    # The bootstrap route: the registry or bootstrap.yaml sets the distro,
    # not the session: nothing printed.
    local sb2
    sb2="$(make_sandbox)"
    make_toolchain_stubs "$sb2"
    make_fresh_project "$sb2" >/dev/null
    rc=0; out="$(run_adapter "$sb2" session_distro 2>&1)" || rc=$?
    assert_eq "bootstrap route: nothing printed, exit 0" "0 " "$rc $out"
}

test_tool_worktree_header_distro() {
    echo "TEST: tool route: a package worktree records distro=, and calls from inside it choose that distro (issue 503 part 3)"
    local sb root out rc=0 wt hdr
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-7"
    mkdir -p "$wt/core_ws/src"
    hdr="# project=toolsys issue=owner/pkg_a#7 layer=core base=main"
    printf '%s distro=fakefox2\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "inside a worktree recording distro=fakefox2: fakefox2" "0 fakefox2" "$rc $out"
    rc=0; out="$(run_tool "$sb" "$wt/core_ws/src" env 2>&1)" || rc=$?
    assert_eq "from a subdirectory of it: env exit 0" "0" "$rc"
    assert_contains "from a subdirectory of it: fakefox2's underlay" "rosroot/fakefox2/setup.bash" "$out"
    rc=0; out="$(run_tool "$sb" "$wt" validate 2>&1)" || rc=$?
    assert_contains "validate from it covers fakefox2" "for distro fakefox2 (" "$out"
    assert_not_contains "validate from it: fakefox not checked" "for distro fakefox (" "$out"
    rc=0; out="$(run_tool "$sb" "$wt" repo_pin pkg_a 2>/dev/null)" || rc=$?
    assert_eq "repo_pin from it reads fakefox2's pin" "main" "${out%%$'\t'*}"
    # base= written after distro= (wt_set_manifest_base appends) is read the same.
    printf '# project=toolsys issue=owner/pkg_a#7 layer=core distro=fakefox base=main\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "distro= before base=: read the same" "0 fakefox" "$rc $out"
    # A header with no distro= (made before the field) falls through: refused with two distros, saying why.
    printf '%s\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_eq "no distro= in the header, two distros: refused" "1" "$rc"
    assert_contains "no distro=: the distros listed" "several distros (fakefox, fakefox2)" "$out"
    assert_contains "no distro=: the worktree named as made before the field" "The package worktree $wt records no distro=" "$out"
    # Another project's header: not read, falls through.
    printf '# project=other issue=owner/pkg_a#7 layer=core distro=fakefox2\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_eq "a header of another project: not read, refused with two distros" "1" "$rc"
    assert_not_contains "a header of another project: not named" "records no distro=" "$out"
    # A bad name: refused, never passed over.
    printf '%s distro=Bad-Name\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_eq "distro= not a distro name: refused" "1" "$rc"
    assert_contains "distro= not a distro name: named" "invalid ROS distro name 'Bad-Name' (the distro= field of $wt/.worktree-repos)" "$out"
    # An empty distro= (at the end, or before base=): refused by every
    # verb, never read as a worktree made before the field (issue 629).
    local verb hdrline
    for hdrline in "$hdr distro=" "# project=toolsys issue=owner/pkg_a#7 layer=core distro= base=main"; do
        printf '%s\n' "$hdrline" > "$wt/.worktree-repos"
        for verb in env validate session_distro; do
            rc=0; out="$(run_tool "$sb" "$wt" "$verb" 2>&1)" || rc=$?
            assert_eq "empty distro= ('${hdrline##*layer=core }'), $verb: refused" "1" "$rc"
            assert_contains "empty distro=, $verb: the file and the empty field named" \
                "the distro= field of $wt/.worktree-repos is empty; recreate the worktree from inside $root/<distro>/" "$out"
            assert_not_contains "empty distro=, $verb: not read as made before the field" "records no distro=" "$out"
        done
    done
    rm -f "$sb/tool.log"
    rc=0; out="$(run_tool "$sb" "$wt" setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "empty distro=, setup --distro fakefox2: refused" "1" "$rc"
    assert_contains "empty distro=, setup --distro: named" "the distro= field of $wt/.worktree-repos is empty" "$out"
    assert_eq "empty distro=, setup --distro: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # A .worktree-repos that cannot be read: refused by every verb (skipped
    # as root, who can read it whatever its mode).
    printf '%s distro=fakefox2\n' "$hdr" > "$wt/.worktree-repos"
    chmod 000 "$wt/.worktree-repos"
    if [ -r "$wt/.worktree-repos" ]; then
        echo "  SKIPPED: an unreadable .worktree-repos (running as root, who reads it anyway)"
    else
        for verb in env validate session_distro "setup --distro fakefox2"; do
            rc=0
            # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
            out="$(run_tool "$sb" "$wt" $verb 2>&1)" || rc=$?
            assert_eq "unreadable .worktree-repos, $verb: refused" "1" "$rc"
            assert_contains "unreadable .worktree-repos, $verb: named" "cannot read $wt/.worktree-repos" "$out"
        done
        assert_eq "unreadable .worktree-repos: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    fi
    chmod 644 "$wt/.worktree-repos"
    # An unresolved recorded distro: refused, naming the tool's sync for it, never another distro.
    printf '%s distro=gone\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" env 2>&1)" || rc=$?
    assert_eq "distro= not resolved: refused" "1" "$rc"
    assert_contains "distro= not resolved: names the tool's sync for it" "sync --distro gone" "$out"
    assert_not_contains "distro= not resolved: no other distro's underlay" "setup.bash" "$out"
    # A .worktree-repos inside a checked-out package never shadows the worktree's own header.
    printf '%s distro=fakefox2\n' "$hdr" > "$wt/.worktree-repos"
    mkdir -p "$wt/core_ws/src/pkg_x"
    printf '%s distro=fakefox\n' "$hdr" > "$wt/core_ws/src/pkg_x/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt/core_ws/src/pkg_x" session_distro 2>&1)" || rc=$?
    assert_eq "a shadowing .worktree-repos in a package: the worktree's own header (fakefox2)" "0 fakefox2" "$rc $out"
    # A shadowing file alone (the worktree's top has none) chooses nothing: refused with two distros.
    rm -f "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt/core_ws/src/pkg_x" session_distro 2>&1)" || rc=$?
    assert_eq "only a package's .worktree-repos: not read, refused with two distros" "1" "$rc"
    # Outside the registered worktrees directory, a .worktree-repos is never read.
    mkdir -p "$sb/elsewhere"
    printf '%s distro=fakefox2\n' "$hdr" > "$sb/elsewhere/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$sb/elsewhere" session_distro 2>&1)" || rc=$?
    assert_eq "a .worktree-repos outside the worktrees directory: not read, refused" "1" "$rc"
    rm -rf "$sb/elsewhere" "$wt/core_ws/src/pkg_x"
    # One distro: a header without distro= still takes the one (rule 2), as before.
    rm -rf "$root/.repos-manifest/resolved/fakefox2"
    printf '%s\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "one distro, no distro= in the header: the one" "0 fakefox" "$rc $out"
    # One distro and an empty distro=: refused, never the one taken.
    printf '%s distro=\n' "$hdr" > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "one distro, empty distro=: refused, not the one" "1" "$rc"
    assert_contains "one distro, empty distro=: named" "the distro= field of $wt/.worktree-repos is empty" "$out"
    # Another project's header with an empty distro=: not read, as before.
    printf '# project=other issue=owner/pkg_a#7 layer=core distro=\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "another project's header, empty distro=: not read, the one" "0 fakefox" "$rc $out"
    # A zero-byte .worktree-repos: no header, falls through as before.
    : > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "a zero-byte .worktree-repos: falls through, the one" "0 fakefox" "$rc $out"
    if [ "$(id -u)" -ne 0 ]; then
        printf '%s\n' "$hdr" > "$wt/.worktree-repos"
        chmod 000 "$wt/.worktree-repos"
        rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
        assert_eq "one distro, unreadable .worktree-repos: refused, not the one" "1" "$rc"
        chmod 644 "$wt/.worktree-repos"
    fi
    # An existing .worktree-repos that is not a regular file (a link to
    # nothing, a directory, a named pipe) is refused by name, unread
    # (issue 652): never taken as no record, and a pipe never blocks.
    rm -f "$wt/.worktree-repos"
    ln -s "$wt/no-such-file" "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "a .worktree-repos linking to nothing: refused" "1" "$rc"
    assert_contains "a .worktree-repos linking to nothing: named" "$wt/.worktree-repos is not a regular file" "$out"
    rm -f "$wt/.worktree-repos"
    mkdir "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "a .worktree-repos that is a directory: refused" "1" "$rc"
    assert_contains "a .worktree-repos that is a directory: named" "$wt/.worktree-repos is not a regular file" "$out"
    rmdir "$wt/.worktree-repos"
    if command -v mkfifo >/dev/null 2>&1 && command -v timeout >/dev/null 2>&1; then
        mkfifo "$wt/.worktree-repos"
        rc=0; out="$(timeout 20 bash -c "$(declare -f run_tool); run_tool \"\$@\"" _ "$sb" "$wt" session_distro 2>&1)" || rc=$?
        assert_eq "a .worktree-repos that is a named pipe: refused, not blocked (124 is the timeout)" "1" "$rc"
        assert_contains "a .worktree-repos that is a named pipe: named" "$wt/.worktree-repos is not a regular file" "$out"
        rm -f "$wt/.worktree-repos"
    else
        echo "  SKIP: the named-pipe .worktree-repos case (no mkfifo or no timeout command)"
    fi
    # A link to a regular file is read as the file (as before).
    printf '%s distro=fakefox\n' "$hdr" > "$sb/wtrepos.target"
    ln -s "$sb/wtrepos.target" "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt" session_distro 2>&1)" || rc=$?
    assert_eq "a .worktree-repos linking to a regular file: read" "0 fakefox" "$rc $out"
    rm -f "$wt/.worktree-repos"
}

test_tool_rule1_skips_registered_worktrees_dir() {
    echo "TEST: tool route: rule 1 never takes the registered worktrees directory (a worktrees= override under the root) for a distro (issue 503 part 3)"
    local sb root out rc=0 wt
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    sed -i "s|^toolsys ros2_colcon $root\$|toolsys ros2_colcon $root worktrees=$root/wt|" "$sb/.agent/projects.local"
    wt="$root/wt/issue-toolsys-owner-pkg_a-8"
    mkdir -p "$wt/core_ws/src"
    printf '# project=toolsys issue=owner/pkg_a#8 layer=core base=main distro=fakefox2\n' > "$wt/.worktree-repos"
    rc=0; out="$(run_tool "$sb" "$wt/core_ws" session_distro 2>&1)" || rc=$?
    assert_eq "inside a worktree in <root>/wt recording fakefox2: fakefox2, not wt" "0 fakefox2" "$rc $out"
    rc=0; out="$(run_tool "$sb" "$root/wt" session_distro 2>&1)" || rc=$?
    assert_eq "from <root>/wt itself: refused, in none of the distros" "1" "$rc"
    assert_contains "from <root>/wt itself: the distros listed" "several distros (fakefox, fakefox2)" "$out"
    assert_not_contains "from <root>/wt itself: wt never taken as a distro" "'wt'" "$out"
    rc=0; out="$(run_tool "$sb" "$root/fakefox" session_distro 2>&1)" || rc=$?
    assert_eq "a distro's directory still chooses it" "0 fakefox" "$rc $out"
}

# worktree_create.sh asks session_distro first, from the directory it is
# called from, and records the answer; dispatch_phase.sh base, before any
# worktree exists, reads the same directory (its adapter calls take the cwd).
test_tool_worktree_create_records_distro() {
    echo "TEST: tool route: worktree_create.sh records the calling directory's distro, and from inside the worktree every call reads it; dispatch_phase.sh base from the root and from <root>/<d> (issue 503 part 3)"
    local sb root out rc=0 wt
    sb="$(make_worktree_sandbox)"
    make_toolchain_stubs "$sb"
    cp "$REAL_ROOT/.agent/scripts/dispatch_phase.sh" "$REAL_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" "$sb/.agent/scripts/"
    root="$(make_tool_root "$sb" fakefox fakefox2)"
    # dispatch_phase.sh base, no worktree yet: from the root, refused; from <root>/fakefox2, fakefox2's pin.
    rc=0; out="$(cd "$root" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/dispatch_phase.sh" base --issue owner/pkg_a#505 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "base from the root, two distros: exit 2" "2" "$rc"
    assert_contains "base from the root: the adapter's refusal shown" "several distros (fakefox, fakefox2)" "$out"
    rc=0; out="$(cd "$root/fakefox2" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/dispatch_phase.sh" base --issue owner/pkg_a#505 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "base from <root>/fakefox2: fakefox2's pin of pkg_a" "0 base=main" "$rc $out"
    rc=0; out="$(cd "$root/fakefox" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/dispatch_phase.sh" base --issue owner/pkg_a#505 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "base from <root>/fakefox: fakefox's pin of pkg_a" "0 base=fakefox" "$rc $out"
    # The worktree, made from <root>/fakefox2: every adapter call of it read fakefox2.
    wt="$root/worktrees/issue-toolsys-owner-pkg_a-505"
    rc=0; out="$(cd "$root/fakefox2" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/worktree_create.sh" --issue owner/pkg_a#505 --type project --project toolsys \
        --layer core --package-repos pkg_a 2>&1)" || rc=$?
    assert_eq "from <root>/fakefox2: exit 0" "0" "$rc"
    assert_eq "the header: fakefox2's pin as base=, distro=fakefox2" \
        "# project=toolsys issue=owner/pkg_a#505 layer=core base=main distro=fakefox2" "$(head -n1 "$wt/.worktree-repos" 2>/dev/null)"
    assert_eq "worktree_repos read fakefox2: the entry's origin is fakefox2's clone" \
        "$root/fakefox2/core/src/pkg_a" "$(sed -n '2p' "$wt/.worktree-repos" | cut -f1)"
    assert_contains "worktree_env read fakefox2" "source $sb/rosroot/fakefox2/setup.bash" "$(cat "$wt/env.sh" 2>/dev/null)"
    assert_not_contains "env.sh names nothing of fakefox's directory" "$root/fakefox/" "$(cat "$wt/env.sh" 2>/dev/null)"
    rc=0; out="$(run_tool "$sb" "$wt/core_ws/src/pkg_a" session_distro 2>&1)" || rc=$?
    assert_eq "from inside the new worktree: fakefox2" "0 fakefox2" "$rc $out"
    # worktree_enter.sh compares the recorded distro with the session's (ADR-0024).
    enter_from() {  # <dir>
        (cd "$1" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
            "$sb/.agent/scripts/worktree_enter.sh" --issue owner/pkg_a#505 --type project --project toolsys --print-path)
    }
    local errout
    rc=0; out="$(enter_from "$root/fakefox2" 2>"$sb/enter.err")" || rc=$?
    assert_eq "enter from <root>/fakefox2 (the recorded distro): the path" "0 $wt" "$rc $out"
    assert_eq "...with nothing on stderr" "" "$(cat "$sb/enter.err")"
    rc=0; out="$(enter_from "$root/fakefox2/core" 2>/dev/null)" || rc=$?
    assert_eq "enter from below <root>/fakefox2: the path" "0 $wt" "$rc $out"
    rc=0; out="$(enter_from "$wt/core_ws" 2>/dev/null)" || rc=$?
    assert_eq "enter from inside the worktree: the path" "0 $wt" "$rc $out"
    # The root chooses no distro (several): entered, but stderr says the distro was not compared, with the adapter's words.
    rc=0; out="$(enter_from "$root" 2>"$sb/enter.err")" || rc=$?
    errout="$(cat "$sb/enter.err")"
    assert_eq "enter from the root (in no distro): the path" "0 $wt" "$rc $out"
    assert_contains "from the root: says the session's distro could not be read" "this session's distro could not be read from $root (adapter session_distro exited 1)" "$errout"
    assert_contains "from the root: says the recorded distro was not compared" "the worktree's recorded distro 'fakefox2' was not compared" "$errout"
    assert_contains "from the root: the adapter's message shown" "several distros (fakefox, fakefox2)" "$errout"
    # A distro directory whose distro is not resolved: the adapter refuses there; entered with the same note.
    mkdir -p "$root/fakefox3"
    rc=0; out="$(enter_from "$root/fakefox3" 2>"$sb/enter.err")" || rc=$?
    errout="$(cat "$sb/enter.err")"
    assert_eq "enter from an unresolved distro's directory: the path" "0 $wt" "$rc $out"
    assert_contains "unresolved distro: the note" "could not be read from $root/fakefox3" "$errout"
    assert_contains "unresolved distro: the adapter's message names it" "fakefox3" "$(sed -n '2,$p' "$sb/enter.err")"
    rmdir "$root/fakefox3"
    # The adapter fails with nothing on stderr: the note says no message came, never an empty line.
    mv "$sb/.agent/scripts/adapter" "$sb/.agent/scripts/adapter.real"
    printf '#!/bin/sh\nexit 1\n' > "$sb/.agent/scripts/adapter"
    chmod +x "$sb/.agent/scripts/adapter"
    rc=0; out="$(enter_from "$root/fakefox2" 2>"$sb/enter.err")" || rc=$?
    mv "$sb/.agent/scripts/adapter.real" "$sb/.agent/scripts/adapter"
    assert_eq "silent adapter failure: entered" "0 $wt" "$rc $out"
    assert_contains "silent adapter failure: the note" "could not be read from $root/fakefox2 (adapter session_distro exited 1)" "$(cat "$sb/enter.err")"
    assert_eq "silent adapter failure: the fallback line ends the note" "  (no message on a second run)" "$(tail -n1 "$sb/enter.err")"
    # Another distro: refused, exit 3, in each form.
    rc=0; out="$(enter_from "$root/fakefox" 2>"$sb/enter.err")" || rc=$?
    errout="$(cat "$sb/enter.err")"
    assert_eq "enter from <root>/fakefox (another distro): refused, exit 3, nothing on stdout" "3 " "$rc $out"
    assert_contains "the refusal names the recorded distro and the worktree" "the worktree $wt was made for distro 'fakefox2'" "$errout"
    assert_contains "the refusal names the session's distro and directory" "this session's directory ($root/fakefox) chooses distro 'fakefox'" "$errout"
    assert_contains "the refusal points at the recorded distro's directory" "Enter it from a session in the 'fakefox2' distro's directory, or remove it" "$errout"
    assert_not_contains "the refusal never advises the root" "at the root" "$errout"
    # An unusable TMPDIR changes nothing: the mismatch is still refused with exit 3.
    rc=0; out="$(export TMPDIR="$sb/no-such-tmpdir"; enter_from "$root/fakefox" 2>"$sb/enter.err")" || rc=$?
    assert_eq "TMPDIR unusable, another distro: still refused, exit 3" "3 " "$rc $out"
    assert_contains "TMPDIR unusable: the refusal, not the could-not-be-read note" "was made for distro 'fakefox2'" "$(cat "$sb/enter.err")"
    assert_not_contains "TMPDIR unusable: no could-not-be-read note" "could not be read" "$(cat "$sb/enter.err")"
    rc=0; out="$(cd "$root/fakefox" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/worktree_enter.sh" --issue owner/pkg_a#505 --type project --project toolsys --shell-snippet 2>"$sb/enter.err")" || rc=$?
    assert_eq "--shell-snippet from another distro: exit 3, no snippet" "3 " "$rc $out"
    assert_contains "--shell-snippet: the refusal on stderr" "was made for distro 'fakefox2'" "$(cat "$sb/enter.err")"
    source_enter() {  # <dir>: source worktree_enter.sh there (run in a $(...) subshell)
        local src_rc=0
        cd "$1" || return 9
        unset WORKTREE_ROOT
        export ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH"
        # shellcheck source=/dev/null
        source "$sb/.agent/scripts/worktree_enter.sh" --issue owner/pkg_a#505 --type project --project toolsys || src_rc=$?
        echo "rc=$src_rc pwd=$(pwd -P) wt_root=${WORKTREE_ROOT:-}"
    }
    rc=0; out="$(source_enter "$root/fakefox" 2>"$sb/enter.err")" || rc=$?
    assert_eq "sourced from another distro: return 3, the shell stays where it was, nothing exported" \
        "0 rc=3 pwd=$root/fakefox wt_root=" "$rc $out"
    assert_contains "sourced: the refusal on stderr" "was made for distro 'fakefox2'" "$(cat "$sb/enter.err")"
    # dispatch_phase.sh base on the existing worktree takes the recorded base and calls no adapter, from anywhere.
    rc=0; out="$(cd "$root" && PATH="$sb/stubbin:$PATH" \
        "$sb/.agent/scripts/dispatch_phase.sh" base --issue owner/pkg_a#505 --type project --project toolsys 2>&1)" || rc=$?
    assert_eq "base, the worktree exists, from the root: the recorded base" "0 base=main" "$rc $out"
    # Issue 585: worktree_enter.sh run as the copy inside a linked worktree of
    # the workspace compares the distro through the main checkout's adapter.
    # The copy's own adapter would read the copy's registry, which is empty
    # (.agent/projects.local is untracked, so only the main checkout has it):
    # the comparison would be skipped with a "could not be read" note and a
    # mismatch entered with exit 0.
    echo "TEST: worktree_enter.sh as a linked worktree's copy refuses another distro (exit 3) and enters from the recorded one, through the main checkout's adapter (issue 585)"
    local wtc
    git -C "$sb" add .agent/scripts .agent/project_types
    git -C "$sb" -c user.name=t -c user.email=t@t commit --quiet -m "workspace scripts"
    wtc="$sb/worktrees/workspace/issue-workspace-3"
    mkdir -p "$sb/worktrees/workspace"
    git -C "$sb" worktree add --quiet -b feature/issue-3 "$wtc" main
    if [ ! -x "$wtc/.agent/scripts/worktree_enter.sh" ] || [ ! -x "$wtc/.agent/scripts/adapter" ] \
       || [ -e "$wtc/.agent/projects.local" ]; then
        assert_eq "fixture: the worktree carries the scripts and its own adapter, without the registry" "true" "false"
        return
    fi
    copy_enter_from() {  # <dir>
        (cd "$1" && export ROS_ROOT_DIR="$sb/rosroot" && PATH="$sb/stubbin:$PATH" \
            "$wtc/.agent/scripts/worktree_enter.sh" --issue owner/pkg_a#505 --type project --project toolsys --print-path)
    }
    rc=0; out="$(copy_enter_from "$root/fakefox" 2>"$sb/enter.err")" || rc=$?
    errout="$(cat "$sb/enter.err")"
    assert_eq "copy: enter from <root>/fakefox (another distro): refused, exit 3, nothing on stdout" "3 " "$rc $out"
    assert_contains "copy: the refusal names the recorded distro" "the worktree $wt was made for distro 'fakefox2'" "$errout"
    assert_not_contains "copy: no could-not-be-read note" "could not be read" "$errout"
    rc=0; out="$(copy_enter_from "$root/fakefox2" 2>"$sb/enter.err")" || rc=$?
    assert_eq "copy: enter from <root>/fakefox2 (the recorded distro): the path" "0 $wt" "$rc $out"
    assert_eq "copy: ...with nothing on stderr" "" "$(cat "$sb/enter.err")"
}

# The manifest tool's version floor (issue 675): the adapter runs
# `repos-manifest --version` before it runs the tool and refuses an older,
# unparseable or missing tool, naming the version it needs and
# `make install-repos-manifest`; the floor itself and anything newer pass
# (compared as versions, so 0.10.0 is newer than 0.2.0, 0.1 is 0.1.0, and
# a pre-release of the floor is older than it).
test_tool_version_floor() {
    echo "TEST: the adapter refuses a manifest tool older than its floor, naming the version needed and the install step (issue 675)"
    local sb out rc root v
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_manifest_stub "$sb"
    # python3 beside the tool, as in a venv: a failing --version is then
    # the tool's own failure, not the venv's Python gone.
    ln -sf "$(command -v python3)" "$sb/.venv/bin/python3"
    mkdir -p "$sb/m" "$sb/roots"
    printf 'format: 1\n' > "$sb/m/m.yaml"
    root="$sb/roots/fresh"
    echo "fresh ros2_colcon $root" >> "$sb/.agent/projects.local"
    run_fresh() { (cd "$sb" && PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --project fresh "$@"); }
    rc=0; out="$(STUB_VERSION=0.0.9 run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "0.0.9: exit 1" "1" "$rc"
    assert_contains "0.0.9: names the installed and the needed version and the install step" \
        "the manifest tool at $sb/.venv/bin/repos-manifest is version 0.0.9; this adapter needs version 0.1.0 or newer; run: make install-repos-manifest" "$out"
    assert_eq "0.0.9: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    rc=0; out="$(STUB_VERSION="repos-manifest, a tool" run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "no version printed: exit 1" "1" "$rc"
    assert_contains "no version printed: said so, with the version needed and the install step" \
        "did not print its version (\`--version\` exited 0, printed 'repos-manifest, a tool'); this adapter needs version 0.1.0 or newer; run: make install-repos-manifest" "$out"
    assert_eq "no version printed: the tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    rc=0; out="$(STUB_VERSION="" STUB_VERSION_EXIT=2 run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "--version fails (an old tool without it): exit 1" "1" "$rc"
    assert_contains "--version fails: said so" "did not print its version (\`--version\` exited 2); this adapter needs version 0.1.0 or newer" "$out"
    # A tool that fails with a traceback (an import error in a
    # REPOS_MANIFEST_SRC checkout, say): its last stderr line is named.
    rc=0; out="$(STUB_VERSION="" STUB_VERSION_EXIT=1 STUB_VERSION_ERR='Traceback (most recent call last):\n  File "cli.py", line 3, in <module>\nModuleNotFoundError: No module named '"'"'yaml'"'"'\n' run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "--version fails with a traceback: exit 1" "1" "$rc"
    assert_contains "--version fails with a traceback: its last stderr line named" \
        "did not print its version (\`--version\` exited 1; its last line on stderr: 'ModuleNotFoundError: No module named 'yaml''); this adapter needs version 0.1.0 or newer" "$out"
    mv "$sb/.venv/bin/repos-manifest" "$sb/repos-manifest.aside"
    rc=0; out="$(run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
    mv "$sb/repos-manifest.aside" "$sb/.venv/bin/repos-manifest"
    assert_eq "missing: exit 1" "1" "$rc"
    assert_contains "missing: names the install step" "the manifest tool is not installed at $sb/.venv/bin/repos-manifest; run: make install-repos-manifest" "$out"
    # The floor, and newer: the version check passes and init runs (it
    # refuses here, STUB_INIT=early, so nothing is made between cases).
    # A pre-release or a .dev of the floor's own release is older than the
    # floor; output that only starts with a version is no version.
    for v in 0.1.0rc1 0.1.0a2 0.1.0.dev3 0.1rc1; do
        rc=0; out="$(STUB_VERSION="$v" run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
        assert_eq "$v: exit 1" "1" "$rc"
        assert_contains "$v: older than the floor, said" \
            "the manifest tool at $sb/.venv/bin/repos-manifest is version $v; this adapter needs version 0.1.0 or newer" "$out"
    done
    for v in 1abc "0.1.0 extra" "0.1.0-1"; do
        rc=0; out="$(STUB_VERSION="$v" run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
        assert_eq "'$v': exit 1" "1" "$rc"
        assert_contains "'$v': no version, said" "did not print its version (\`--version\` exited 0, printed '$v')" "$out"
    done
    # 0.1 is 0.1.0; a .post, a local label or a .dev of a .post of the
    # floor is not older than it; a pre-release of a newer release passes.
    for v in 0.1.0 0.1 0.1.0.0 0.1.0.post1 0.1.0+local.1 0.1.0.post1.dev2 0.2.0 0.2.0rc1 0.10.0 "1.0.0.dev1"; do
        rm -f "$sb/tool.log"
        rc=0; out="$(STUB_VERSION="$v" STUB_INIT=early run_fresh setup --manifest m/m.yaml --distro fakefox 2>&1)" || rc=$?
        assert_not_contains "$v: not refused for its version" "this adapter needs version" "$out"
        assert_eq "$v: init runs" "TOOL_RAN_IN:$root ARGS:init $sb/m/m.yaml --distro fakefox --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
    done
}

# Every other entry point that runs the tool checks its version first:
# sync, setup --distro (a distro set up, and one not yet), validate (the
# tool's status) and build each refuse a tool older than the floor, naming
# the version needed and the install step, and run neither the tool's
# verb nor its status.
test_tool_version_floor_every_entry_point() {
    echo "TEST: tool route: sync, setup --distro, validate and build refuse a manifest tool older than the floor, the tool not run (issue 675)"
    local sb root out rc case verb dir args want
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    want="the manifest tool at $sb/.venv/bin/repos-manifest is version 0.0.9; this adapter needs version 0.1.0 or newer; run: make install-repos-manifest"
    for case in "sync|$root|sync" "setup --distro, set up|$sb|setup --distro fakefox" \
                "setup --distro, a new distro|$sb|setup --distro fakefox2" "validate|$sb|validate" \
                "build|$root/fakefox/core|build"; do
        IFS='|' read -r verb dir args <<< "$case"
        rm -f "$sb/tool.log" "$sb/status.log"
        rc=0
        # shellcheck disable=SC2086  # the verb and its arguments, split on purpose
        out="$(TOOL_VERSION=0.0.9 run_tool "$sb" "$dir" $args 2>&1)" || rc=$?
        assert_eq "$verb, 0.0.9: fails" "true" "$([ "$rc" -ne 0 ] && echo true || echo false)"
        assert_contains "$verb, 0.0.9: names the version, the floor and the install step" "$want" "$out"
        assert_eq "$verb, 0.0.9: neither the tool's verb nor its status run" "false false" \
            "$([ -e "$sb/tool.log" ] && echo true || echo false) $([ -e "$sb/status.log" ] && echo true || echo false)"
    done
}

# `setup --manifest ...` (issue 503 part 2): a root that is not set up yet,
# registered as "fresh", and a stub tool at <sb>/.venv/bin/repos-manifest
# that records where it ran and its arguments, then by STUB_INIT refuses
# with nothing made (early), makes .repos-manifest/ and fails (made-fail),
# or makes .repos-manifest/ and exits 0 (the default).
make_manifest_stub() {  # <sb>
    local sb="$1"
    mkdir -p "$sb/.venv/bin"
    cat > "$sb/.venv/bin/repos-manifest" <<EOF
#!/usr/bin/env bash
# --version: STUB_VERSION, default the adapter's floor (its version check);
# STUB_VERSION_EXIT, its exit status (default 0); STUB_VERSION_ERR, printed
# on stderr first (printf %b). Not logged.
if [ "\${1:-}" = --version ]; then
    [ -z "\${STUB_VERSION_ERR:-}" ] || printf '%b\n' "\$STUB_VERSION_ERR" >&2
    printf '%s\n' "\${STUB_VERSION-0.1.0}"
    exit "\${STUB_VERSION_EXIT:-0}"
fi
echo "TOOL_RAN_IN:\$(pwd -P) ARGS:\$*" >> "$sb/tool.log"
case "\${STUB_INIT:-made}" in
    early) exit 1 ;;
    made-fail) mkdir .repos-manifest; exit 1 ;;
    *) mkdir .repos-manifest; exit 0 ;;
esac
EOF
    chmod +x "$sb/.venv/bin/repos-manifest"
}

test_setup_from_manifest() {
    echo "TEST: setup --manifest runs the manifest tool's init in the root, made when missing, and removes what it made when init makes nothing (issue 503 part 2)"
    local sb out rc root
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_manifest_stub "$sb"
    printf '#!/usr/bin/env bash\necho "CURL_RAN:$*" >> "%s"\nexit 1\n' "$sb/curl.log" > "$sb/bin/curl"; chmod +x "$sb/bin/curl"
    mkdir -p "$sb/m"
    printf 'format: 1\n' > "$sb/m/m.yaml"
    mkdir -p "$sb/roots"
    root="$sb/roots/deep/fresh"
    echo "fresh ros2_colcon $root" >> "$sb/.agent/projects.local"
    run_fresh() { (cd "$sb" && PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --project fresh "$@"); }
    # The reserved name worktrees: refused (exit 2) before anything is made.
    rc=0; out="$(run_fresh setup --manifest m/m.yaml --distro worktrees 2>&1)" || rc=$?
    assert_eq "--distro worktrees: exit 2" "2" "$rc"
    assert_contains "--distro worktrees: reserved, said why" "setup --distro: 'worktrees' is reserved: $root/worktrees is the default worktrees directory" "$out"
    assert_eq "--distro worktrees: init not run, the root not made" "false false" \
        "$([ -e "$sb/tool.log" ] && echo true || echo false) $([ -e "$sb/roots/deep" ] && echo true || echo false)"
    # init refuses: the root and the directory above it, both made here, are removed.
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest m/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ 2>&1)" || rc=$?
    assert_eq "init refused: exit 1, passed through" "1" "$rc"
    assert_eq "init ran in the root, the manifest made absolute, no --distro-dirs, each option, --yes" \
        "TOOL_RAN_IN:$root ARGS:init $sb/m/m.yaml --distro fakefox --role dev --with g1 --with g2 --fetch-from git@example.invalid:field/ --yes" \
        "$(cat "$sb/tool.log" 2>/dev/null)"
    assert_eq "the root and the directory made above it are removed; the one that was there stays" \
        "gone gone kept" "$([ -e "$root" ] && echo kept || echo gone) $([ -e "$sb/roots/deep" ] && echo kept || echo gone) $([ -d "$sb/roots" ] && echo kept || echo gone)"
    rm -f "$sb/tool.log"
    # A relative name that is no file here but a path by the tool's rule
    # (no ':' before the first '/') is passed made absolute from the
    # calling directory, as init runs in the root (issue 652); a location
    # (a ':' before any '/') is passed as given.
    local rel
    for rel in "m/none.yaml|$sb/m/none.yaml" "./x:y.yaml|$sb/./x:y.yaml" "none.yaml|$sb/none.yaml" "a:b|a:b"; do
        rc=0; out="$(STUB_INIT=early run_fresh setup --manifest "${rel%%|*}" --distro fakefox 2>&1)" || rc=$?
        assert_eq "--manifest ${rel%%|*} (no such file): init is given ${rel#*|}" \
            "TOOL_RAN_IN:$root ARGS:init ${rel#*|} --distro fakefox --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
        rm -f "$sb/tool.log"
    done
    # A root that existed, empty: init refusing leaves it.
    mkdir -p "$root"
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
    assert_eq "an existing empty root, init refused: exit 1" "1" "$rc"
    assert_eq "an existing root is never removed" "true" "$([ -d "$root" ] && echo true || echo false)"
    rm -f "$sb/tool.log"
    rmdir "$root"
    # init made the system, then failed: nothing removed.
    rc=0; out="$(STUB_INIT=made-fail run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
    assert_eq "init made the system and failed: exit 1" "1" "$rc"
    assert_eq "the root it made the system in is kept" "true" "$([ -d "$root/.repos-manifest" ] && echo true || echo false)"
    rm -f "$sb/tool.log"
    # The root set up already: refused, naming the tool's sync, init not run.
    rc=0; out="$(run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
    assert_eq "a root set up already: exit 1" "1" "$rc"
    assert_contains "a root set up already: says so, naming the tool's sync" \
        "is set up already (it holds .repos-manifest/)" "$out"
    assert_contains "a root set up already: names setup --distro, from the root by full paths" \
        "To add a distro it does not have yet: cd " "$out"
    assert_contains "a root set up already: the workspace's adapter, <distro> a placeholder" \
        "/.agent/scripts/adapter --project fresh setup --distro <distro>" "$out"
    assert_not_contains "a root set up already: no sentence on setup with no arguments" "Setup with no arguments" "$out"
    assert_not_contains "a root set up already: no bare relative adapter path" " .agent/scripts/adapter" "$out"
    assert_not_contains "a root set up already: no sync command for the --distro given" "sync --distro fakefox" "$out"
    assert_eq "a root set up already: init not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    # The same root with a stopped move (the tool's moving.yaml): both
    # entry points to the "set up already" refusal give the stopped-move
    # refusal instead, naming the distro being added (issue 652).
    printf 'adding: fakefox2\n' > "$root/.repos-manifest/moving.yaml"
    local margs
    for margs in "--manifest $sb/m/m.yaml --distro fakefox" "--distro fakefox --role dev"; do
        rc=0
        # shellcheck disable=SC2086  # each case is a word list
        out="$(run_fresh setup $margs 2>&1)" || rc=$?
        assert_eq "moving.yaml, setup $margs: exit 1" "1" "$rc"
        assert_contains "moving.yaml, setup $margs: the stopped move named" "moving.yaml: the manifest tool's move of this root into a directory per distro was stopped" "$out"
        assert_contains "moving.yaml, setup $margs: add-distro fakefox2" "/repos-manifest add-distro fakefox2" "$out"
        assert_not_contains "moving.yaml, setup $margs: not 'set up already'" "is set up already" "$out"
        assert_not_contains "moving.yaml, setup $margs: no <distro> placeholder" "<distro>" "$out"
        assert_eq "moving.yaml, setup $margs: tool not run" "false" "$([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
    rm -f "$root/.repos-manifest/moving.yaml"
    rc=0; out="$(run_fresh setup --distro fakefox --role dev 2>&1)" || rc=$?
    assert_contains "no moving.yaml, setup --distro fakefox --role dev: 'set up already' as before" "is set up already (it holds .repos-manifest/)" "$out"
    rm -rf "$root"
    # A second record beside the tool's: refused before anything is made.
    for rec in "bootstrap_url=file:///nonexistent/b.yaml" "source=$sb/m/m.yaml"; do
        printf '%s\n' "$rec" > "$sb/.agent/projects.d/fresh"
        rc=0; out="$(BOOTSTRAP_URL=file:///nonexistent/b.yaml run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
        assert_eq "${rec%%=*} in the settings file: exit 1" "1" "$rc"
        assert_contains "${rec%%=*} in the settings file: named as a second record" "sets ${rec%%=*}; on a root the manifest tool sets up" "$out"
        assert_eq "${rec%%=*} in the settings file: nothing made, init and curl not run" "false false false" \
            "$([ -e "$root" ] && echo true || echo false) $([ -e "$sb/tool.log" ] && echo true || echo false) $([ -e "$sb/curl.log" ] && echo true || echo false)"
    done
    rm -f "$sb/.agent/projects.d/fresh"
    sed -i "s|^fresh ros2_colcon $root\$|fresh ros2_colcon $root distro=fakefox|" "$sb/.agent/projects.local"
    rc=0; out="$(run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
    assert_eq "distro= on the registry line: exit 1" "1" "$rc"
    assert_contains "distro= on the registry line: named as a second record" "its line in .agent/projects.local carries distro=fakefox" "$out"
    sed -i "s|^fresh ros2_colcon $root distro=fakefox\$|fresh ros2_colcon $root|" "$sb/.agent/projects.local"
    # Usage.
    for args in "--manifest $sb/m/m.yaml" "--distro fakefox" "--manifest" "extra" "--manifest $sb/m/m.yaml --distro a --distro b"; do
        rc=0
        # shellcheck disable=SC2086  # each case is a word list
        out="$(run_fresh setup $args 2>&1)" || rc=$?
        assert_eq "setup $args: a usage error, exit 2" "2" "$rc"
    done
    assert_eq "usage errors: nothing made, init not run" "false false" \
        "$([ -e "$root" ] && echo true || echo false) $([ -e "$sb/tool.log" ] && echo true || echo false)"
    # The default: init makes the system, exit 0.
    rc=0; out="$(run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox 2>&1)" || rc=$?
    assert_eq "init succeeds: exit 0, the root set up" "0 true" "$rc $([ -d "$root/.repos-manifest" ] && echo true || echo false)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    # --distro-dirs (issue 625): passed to init only when given.
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox --distro-dirs --role dev 2>&1)" || rc=$?
    assert_eq "--distro-dirs: init given it, before --distro" \
        "1 TOOL_RAN_IN:$root ARGS:init $sb/m/m.yaml --distro-dirs --distro fakefox --role dev --yes" "$rc $(cat "$sb/tool.log" 2>/dev/null)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    rc=0; out="$(run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox --distro-dirs --distro-dirs 2>&1)" || rc=$?
    assert_eq "--distro-dirs twice: exit 2, init not run" "2 false" "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    rc=0; out="$(run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox --distro fakefox2 2>&1)" || rc=$?
    assert_eq "two --distro: exit 2" "2" "$rc"
    assert_contains "two --distro: names --distro-dirs and setup --distro" \
        "one --distro only; for several distros, set up with --distro-dirs and add the rest by setup --distro <distro> alone once the root is set up" "$out"
    assert_eq "nothing fetched by the adapter: curl not run" "false" "$([ -e "$sb/curl.log" ] && echo true || echo false)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    # A relative manifest whose name starts with '-', and one read with
    # CDPATH exported: passed by the file's own absolute path.
    cp "$sb/m/m.yaml" "$sb/m/-m.yaml"
    mkdir -p "$sb/m/sub" "$sb/cdpath/sub"
    cp "$sb/m/m.yaml" "$sb/m/sub/m.yaml"
    local c rel cdp
    for c in "./-m.yaml|" "-m.yaml|" "sub/m.yaml|$sb/cdpath"; do
        rel="${c%%|*}"; cdp="${c#*|}"
        rc=0; out="$(cd "$sb/m" && CDPATH="$cdp" STUB_INIT=early PATH="$sb/bin:$PATH" "$sb/.agent/scripts/adapter" --from "$sb" --project fresh setup --manifest "$rel" --distro fakefox 2>&1)" || rc=$?
        assert_eq "'$rel'${cdp:+ with CDPATH exported}: init given the manifest by its own absolute path" \
            "TOOL_RAN_IN:$root ARGS:init $sb/m/${rel#./} --distro fakefox --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
        rm -rf "$root"; rm -f "$sb/tool.log"
    done
    # A --fetch-from prefix with a user name and password: masked in the
    # Running: line, given to the tool as it was.
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest "$sb/m/m.yaml" --distro fakefox --fetch-from https://user:secret@example.invalid/field/ 2>&1)" || rc=$?
    assert_contains "--fetch-from with a password: the Running: line shows it masked" \
        "--fetch-from https://***@example.invalid/field/ --yes (in $root)" "$out"
    assert_eq "--fetch-from with a password: the password is nowhere in the output" "false" "$([[ "$out" == *secret* ]] && echo true || echo false)"
    assert_contains "--fetch-from with a password: the tool is given it unmasked" \
        "--fetch-from https://user:secret@example.invalid/field/ --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -f "$sb/tool.log"
    # A manifest URL with a user name and password: masked in the Running:
    # line, given to the tool as it was.
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest https://user:secret@example.invalid/field/m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_contains "--manifest URL with a password: the Running: line shows it masked" \
        "init https://***@example.invalid/field/m.yaml --distro fakefox" "$out"
    assert_eq "--manifest URL with a password: the password is nowhere in the output" "false" "$([[ "$out" == *secret* ]] && echo true || echo false)"
    assert_contains "--manifest URL with a password: the tool is given it unmasked" \
        "ARGS:init https://user:secret@example.invalid/field/m.yaml --distro fakefox" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    # A manifest file in a git repo (issue 615): --manifest-path and
    # --manifest-ref go to init straight after the repo, the repo masked in
    # the Running: line and given to the tool as it was.
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest https://user:secret@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev 2>&1)" || rc=$?
    assert_eq "git form: init's exit passed through" "1" "$rc"
    assert_contains "git form: the Running: line shows the repo masked, then the path and the ref" \
        "init https://***@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev --yes (in $root)" "$out"
    assert_eq "git form: the password is nowhere in the output" "false" "$([[ "$out" == *secret* ]] && echo true || echo false)"
    assert_eq "git form: init ran in the root with the repo as given" \
        "TOOL_RAN_IN:$root ARGS:init https://user:secret@example.invalid/sys.git --manifest-path sys/m.yaml --manifest-ref field --distro fakefox --role dev --yes" \
        "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    rc=0; out="$(STUB_INIT=early run_fresh setup --manifest gh:org/sys.git --manifest-path m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "git form without --manifest-ref: init given the path only" \
        "TOOL_RAN_IN:$root ARGS:init gh:org/sys.git --manifest-path m.yaml --distro fakefox --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
    rm -rf "$root"; rm -f "$sb/tool.log"
    # With --manifest-path, a repo location that is also a file's name in
    # the calling directory is a repo location: given to init as it was,
    # never made absolute.
    local loc
    mkdir -p "$sb/gh:org"
    : > "$sb/host:sys.git"; : > "$sb/gh:org/sys.git"
    for loc in host:sys.git gh:org/sys.git; do
        rc=0; out="$(STUB_INIT=early run_fresh setup --manifest "$loc" --manifest-path m.yaml --distro fakefox 2>&1)" || rc=$?
        assert_contains "git form, '$loc' also a file here: the Running: line shows it as given" \
            "init $loc --manifest-path m.yaml --distro fakefox" "$out"
        assert_eq "git form, '$loc' also a file here: init given it as given" \
            "TOOL_RAN_IN:$root ARGS:init $loc --manifest-path m.yaml --distro fakefox --yes" "$(cat "$sb/tool.log" 2>/dev/null)"
        rm -rf "$root"; rm -f "$sb/tool.log"
    done
    # A repo location that starts with '-' is refused with --manifest-path
    # even when a file of that name exists (it would reach init as an option).
    : > "$sb/-oX:r.git"
    rc=0; out="$(run_fresh setup --manifest -oX:r.git --manifest-path m.yaml --distro fakefox 2>&1)" || rc=$?
    assert_eq "git form, a '-' location that is also a file here: a usage error, exit 2, init not run" "2 false" \
        "$rc $([ -e "$sb/tool.log" ] && echo true || echo false)"
    rm -rf "$sb/gh:org" "$sb/host:sys.git" "$sb/-oX:r.git"
    # Usage: a value missing, a repeat, a value that starts with '-', the
    # ref without the path, and either without --manifest.
    local a
    for a in "--manifest r:s.git --manifest-path --distro fakefox" \
             "--manifest r:s.git --manifest-path a --manifest-path b --distro fakefox" \
             "--manifest r:s.git --manifest-path m.yaml --manifest-ref a --manifest-ref b --distro fakefox" \
             "--manifest r:s.git --manifest-path -x --distro fakefox" \
             "--manifest r:s.git --manifest-path m.yaml --manifest-ref --yes --distro fakefox" \
             "--manifest r:s.git --manifest-ref main --distro fakefox" \
             "--manifest -oX:r.git --manifest-path m.yaml --distro fakefox" \
             "--manifest-path m.yaml --distro fakefox" "--manifest-ref main --distro fakefox"; do
        rc=0
        # shellcheck disable=SC2086  # each case is a word list
        out="$(run_fresh setup $a 2>&1)" || rc=$?
        assert_eq "setup $a: a usage error, exit 2" "2" "$rc"
    done
    assert_eq "git form usage errors: nothing made, init not run" "false false" \
        "$([ -e "$root" ] && echo true || echo false) $([ -e "$sb/tool.log" ] && echo true || echo false)"
    rc=0; out="$(run_fresh setup --manifest r:s.git --manifest-ref main --distro fakefox 2>&1)" || rc=$?
    assert_contains "the ref without the path: named" "--manifest-ref needs --manifest-path" "$out"
    rc=0; out="$(run_fresh setup --manifest r:s.git --manifest-path m.yaml --manifest-ref --yes --distro fakefox 2>&1)" || rc=$?
    assert_contains "a ref that starts with '-': named" "--manifest-ref needs a value that does not start with '-'" "$out"
}

# Issue 599, finding 1: setup and sync decide the route once. _rc_route is
# replaced (in the sandbox's copy of the adapter) by one that answers
# ROUTE_FIRST on its first call and bootstrap on every later one, counting
# its calls in a file. Before the fix, setup and sync read it twice: the
# refusal of a root that sets source saw "tool" and passed, and the branch
# then saw "bootstrap" and fetched with curl.
test_route_read_once_in_setup_and_sync() {
    echo "TEST: setup and sync read the route once: the refusal of source and the branch they take agree (issue 599)"
    local sb root out rc verb
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    root="$(make_tool_root "$sb" fakefox)"
    printf 'source=%s\n' "$root/m.yaml" > "$sb/.agent/projects.d/toolsys"
    cat >> "$sb/.agent/project_types/ros2_colcon/adapter.sh" <<'EOF'
_rc_route() {
    local n
    n="$(cat "$ROUTE_COUNT" 2>/dev/null || echo 0)"
    n=$((n + 1))
    echo "$n" > "$ROUTE_COUNT"
    if [ "$n" -eq 1 ]; then echo "${ROUTE_FIRST:-tool}"; else echo bootstrap; fi
}
EOF
    for verb in setup sync; do
        rm -f "$sb/tool.log" "$sb/curl.log" "$sb/route.count"
        rc=0; out="$(ROUTE_COUNT="$sb/route.count" ROUTE_FIRST=tool BOOTSTRAP_URL=file:///nonexistent/b.yaml run_tool "$sb" "$sb" "$verb" 2>&1)" || rc=$?
        assert_eq "$verb, the route first read as tool: the tool's sync ran" \
            "TOOL_RAN_IN:$root ARGS:sync --distro fakefox EXIT:0" "$(cat "$sb/tool.log" 2>/dev/null)"
        assert_eq "$verb, the route first read as tool: exit 0, nothing fetched (curl not run)" \
            "0 false" "$rc $([ -e "$sb/curl.log" ] && echo true || echo false)"
        rm -f "$sb/tool.log" "$sb/curl.log" "$sb/route.count"
        rc=0; out="$(ROUTE_COUNT="$sb/route.count" ROUTE_FIRST=bootstrap BOOTSTRAP_URL=file:///nonexistent/b.yaml run_tool "$sb" "$sb" "$verb" 2>&1)" || rc=$?
        assert_eq "$verb, the route first read as bootstrap: refused, exit 1" "1" "$rc"
        assert_contains "$verb, the route first read as bootstrap: the source refusal" "source no longer selects a route" "$out"
        assert_eq "$verb, the route first read as bootstrap: nothing fetched, the tool not run" "false false" \
            "$([ -e "$sb/curl.log" ] && echo true || echo false) $([ -e "$sb/tool.log" ] && echo true || echo false)"
    done
}

test_bootstrap_no_url_names_the_tool() {
    echo "TEST: bootstrap route: the no-URL error also names setting the root up with the manifest tool (issue 503)"
    local sb out rc=0
    sb="$(make_sandbox)"
    make_toolchain_stubs "$sb"
    make_fresh_project "$sb" >/dev/null
    out="$(run_adapter "$sb" setup 2>&1)" || rc=$?
    assert_eq "exit 1" "1" "$rc"
    assert_contains "names init" "init <manifest> --distro <distro> [--role <role>] (with --distro-dirs for a directory per distro)" "$out"
    assert_not_contains "does not advise source=" "source=" "$out"
}

# The real tool (this checkout's source) and vcs: init a system from local
# repositories, then setup, sync, validate and repo_pin through the
# adapter. Skipped, saying so, when either is missing. A missing vcs is a
# failure, not a skip, when ROS2_COLCON_TESTS_REQUIRE_VCS is set and
# non-empty: the "Run ros2_colcon adapter tests" step of CI's Validate
# Adapter Contract job sets it, as that job installs vcs.
test_tool_real_init_and_sync() {
    echo "TEST: tool route with the real tool and vcs: init by hand, then the adapter's sync, validate and repo_pin"
    local vcs_bin sb outer root out rc=0 name
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
EOF
    mkdir -p "$sb/.venv/bin" "$root"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" init ../m.manifest.yaml --distro-dirs --distro fakefox --yes 2>&1)" || rc=$?
    assert_eq "init: exit 0" "0" "$rc"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$sb/.agent/scripts/adapter" --project toolsys sync 2>&1)" || rc=$?
    assert_eq "adapter sync: the tool's exit 0" "0" "$rc"
    assert_contains "adapter sync: the tool's own report" "up to date (2)" "$out"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$sb/.agent/scripts/adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "adapter validate: exit 0" "0" "$rc"
    assert_contains "adapter validate: read by the real status for fakefox" "read against the manifest for distro fakefox (repos-manifest status: 2 repo(s), 2 as expected" "$out"
    out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$sb/.agent/scripts/adapter" --project toolsys repo_pin pkg_a 2>/dev/null)"
    assert_eq "adapter repo_pin: the resolved version, a branch" $'fakefox\tbranch' "$out"
    rm -rf "$root/fakefox/core/src/pkg_a"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$sb/.agent/scripts/adapter" --project toolsys setup 2>&1)" || rc=$?
    assert_eq "adapter setup: exit 0" "0" "$rc"
    assert_contains "adapter setup: the tool cloned the missing repo" "cloned (1): fakefox/core/src/pkg_a" "$out"
    assert_eq "the clone is back, on its pin" "fakefox" "$(git -C "$root/fakefox/core/src/pkg_a" branch --show-current 2>/dev/null)"
}

# Onboarding with several distros (issue 652): the adapter's setup
# --manifest with --distro-dirs for the first distro, then setup --distro
# for the next, each through the real tool, on a root this test makes in
# its own sandbox. The same vcs rule as test_tool_real_init_and_sync.
test_tool_real_distro_dirs_then_setup_distro() {
    echo "TEST: tool route with the real tool and vcs: setup --manifest --distro-dirs for one distro, then setup --distro for the next (several distros at onboarding)"
    local vcs_bin sb outer root out rc=0 name adapter
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
        git -C "$outer/remotes/$name" branch fakefox2
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox, fakefox2]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
    distros:
      fakefox2:
        version: fakefox2
EOF
    mkdir -p "$sb/.venv/bin"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    make_underlay "$sb" fakefox2
    adapter="$sb/.agent/scripts/adapter"
    rc=0; out="$(cd "$sb" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys setup --manifest "$outer/m.manifest.yaml" --distro-dirs --distro fakefox 2>&1)" || rc=$?
    assert_eq "setup --manifest --distro-dirs --distro fakefox: exit 0" "0" "$rc"
    assert_eq "the first distro's directory, the second's not yet" "true false" \
        "$([ -d "$root/fakefox/core/src/pkg_a" ] && echo true || echo false) $([ -e "$root/fakefox2" ] && echo true || echo false)"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "then setup --distro fakefox2: exit 0" "0" "$rc"
    assert_contains "setup --distro fakefox2: the tool's add-distro ran" "add-distro fakefox2 --yes" "$out"
    assert_eq "the second distro's clone, on its own pin" "fakefox2" "$(git -C "$root/fakefox2/core/src/pkg_a" branch --show-current 2>/dev/null)"
    assert_eq "the first distro's clone kept, on its pin" "fakefox" "$(git -C "$root/fakefox/core/src/pkg_a" branch --show-current 2>/dev/null)"
    assert_eq "both distros resolved" "true true" \
        "$([ -f "$root/.repos-manifest/resolved/fakefox/layers.txt" ] && echo true || echo false) $([ -f "$root/.repos-manifest/resolved/fakefox2/layers.txt" ] && echo true || echo false)"
    rc=0; out="$(cd "$root/fakefox2" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "validate from inside fakefox2/: exit 0" "0" "$rc"
}

# The real tool's flat layout through the adapter (issue 625): init with
# no --distro-dirs, then sync, validate, repo_pin, repos, build and setup
# --distro, read from the real tool's resolved files. The same vcs rule as
# test_tool_real_init_and_sync.
test_tool_real_flat_root() {
    echo "TEST: tool route with the real tool and vcs: a flat root (init without --distro-dirs) through the adapter"
    local vcs_bin sb outer root out rc=0 name adapter
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    adapter="$sb/.agent/scripts/adapter"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox, fakefox2]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
EOF
    mkdir -p "$sb/.venv/bin" "$sb/stubbin" "$root"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    cat > "$sb/stubbin/colcon" <<EOF
#!/usr/bin/env bash
echo "\$(pwd -P) \$*" >> "$sb/colcon.log"
mkdir -p install
echo '# stub' > install/setup.bash
echo '# stub' > install/local_setup.bash
exit 0
EOF
    chmod +x "$sb/stubbin/colcon"
    out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" init ../m.manifest.yaml --distro fakefox --yes 2>&1)" || rc=$?
    assert_eq "flat init: exit 0" "0" "$rc"
    assert_eq "flat init: resolved/layers.txt names the distro in its head comment" "true" \
        "$(grep -qx '# distro: fakefox' "$root/.repos-manifest/resolved/layers.txt" 2>/dev/null && echo true || echo false)"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys sync 2>&1)" || rc=$?
    assert_eq "flat: adapter sync: exit 0" "0" "$rc"
    assert_contains "flat: adapter sync ran the tool's sync for the distro" "sync --distro fakefox" "$out"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "flat: validate: exit 0" "0" "$rc"
    assert_contains "flat: validate read by the real status" \
        "for distro fakefox (repos-manifest status: 2 repo(s), 2 as expected, 0 with a warning above" "$out"
    out="$(cd "$root/core" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys repo_pin pkg_a 2>/dev/null)"
    assert_eq "flat: repo_pin from inside <root>/core: the resolved version, a branch" $'fakefox\tbranch' "$out"
    out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys repos 2>/dev/null)"
    assert_eq "flat: repos: the clones at <root>/src and <root>/core/src" \
        "pkg_u:$root/src/pkg_u|pkg_a:$root/core/src/pkg_a" "$(tr '\n' '|' <<< "$out" | sed 's/|$//')"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build 2>&1)" || rc=$?
    assert_eq "flat: build: exit 0" "0" "$rc"
    assert_eq "flat: build: colcon in the unnamed layer at the root, then in <root>/core" \
        "$root|$root/core" "$(cut -d' ' -f1 "$sb/colcon.log" 2>/dev/null | tr '\n' '|' | sed 's/|$//')"
    assert_eq "flat: build: the tool wrote <root>/setup.bash" "true" "$([ -f "$root/setup.bash" ] && echo true || echo false)"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "flat: setup --distro fakefox2: refused, exit 1" "1" "$rc"
    assert_eq "flat: setup --distro fakefox2: nothing made for it" "false" "$([ -e "$root/fakefox2" ] && echo true || echo false)"
}

# A flat root gains a second distro by the real tool's add-distro, run in
# the root by the test (the adapter never runs the move): the root's distro
# is moved into <root>/<distro>/ without cloning again (an untracked file
# in a clone survives), its build output removed, and then the adapter's
# sync, repos and build work in each distro. The same vcs rule as
# test_tool_real_flat_root; a stub colcon first on PATH.
test_tool_real_flat_root_add_distro() {
    echo "TEST: tool route with the real tool and vcs: a flat root moved into a directory per distro by the tool's add-distro"
    local vcs_bin sb outer root out rc=0 name adapter d
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    adapter="$sb/.agent/scripts/adapter"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox, fakefox2]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
EOF
    mkdir -p "$sb/.venv/bin" "$sb/stubbin" "$root"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    cat > "$sb/stubbin/colcon" <<EOF
#!/usr/bin/env bash
echo "\$(pwd -P) \$*" >> "$sb/colcon.log"
mkdir -p install build log
echo '# stub' > install/setup.bash
echo '# stub' > install/local_setup.bash
exit 0
EOF
    chmod +x "$sb/stubbin/colcon"
    out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" init ../m.manifest.yaml --distro fakefox --yes 2>&1)" || rc=$?
    assert_eq "flat init: exit 0" "0" "$rc"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    make_underlay "$sb" fakefox2
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build 2>&1)" || rc=$?
    assert_eq "flat: build: exit 0" "0" "$rc"
    assert_eq "flat: build: output in <root>/core" "true" "$([ -d "$root/core/install" ] && echo true || echo false)"
    echo "left by a person" > "$root/core/src/pkg_a/marker.txt"
    rc=0; out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" add-distro fakefox2 --yes 2>&1)" || rc=$?
    assert_eq "add-distro fakefox2 on the flat root: exit 0" "0" "$rc"
    assert_contains "add-distro: the move named" "Moved distro fakefox into $root/fakefox/." "$out"
    assert_eq "add-distro: the root holds a directory per distro" ".repos-manifest fakefox fakefox2" \
        "$(cd "$root" && LC_ALL=C ls -A | tr '\n' ' ' | sed 's/ $//')"
    assert_eq "add-distro: fakefox's clone is the one moved (the untracked file survives)" "left by a person" \
        "$(cat "$root/fakefox/core/src/pkg_a/marker.txt" 2>/dev/null)"
    assert_eq "add-distro: fakefox's build output removed" "false false" \
        "$([ -e "$root/fakefox/core/install" ] && echo true || echo false) $([ -e "$root/fakefox/install" ] && echo true || echo false)"
    : > "$sb/colcon.log"
    for d in fakefox fakefox2; do
        rc=0; out="$(cd "$root/$d" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys sync 2>&1)" || rc=$?
        assert_eq "$d: adapter sync: exit 0" "0" "$rc"
        assert_contains "$d: adapter sync ran the tool's sync for the distro" "sync --distro $d" "$out"
        out="$(cd "$root/$d" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys repos 2>/dev/null)"
        assert_eq "$d: repos: the clones at <root>/$d/src and <root>/$d/core/src" \
            "pkg_u:$root/$d/src/pkg_u|pkg_a:$root/$d/core/src/pkg_a" "$(tr '\n' '|' <<< "$out" | sed 's/|$//')"
        rc=0; out="$(cd "$root/$d" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build 2>&1)" || rc=$?
        assert_eq "$d: build: exit 0" "0" "$rc"
        assert_eq "$d: build: the tool wrote <root>/$d/setup.bash, sourcing a layer" "true" \
            "$(grep -q '^source ' "$root/$d/setup.bash" 2>/dev/null && echo true || echo false)"
    done
    assert_eq "both: colcon ran in each distro's layers" \
        "$root/fakefox|$root/fakefox/core|$root/fakefox2|$root/fakefox2/core" \
        "$(cut -d' ' -f1 "$sb/colcon.log" 2>/dev/null | tr '\n' '|' | sed 's/|$//')"
    assert_eq "fakefox: the moved clone still holds the untracked file" "left by a person" \
        "$(cat "$root/fakefox/core/src/pkg_a/marker.txt" 2>/dev/null)"
}

# A flat root whose resolved files are gone, with the real tool (issue
# 652): the resolved files alone read as a directory per distro there, and
# the tool's add-distro --yes would move the root with no question (with
# state.yaml gone too, half of it). The adapter's setup --distro <other>
# asks the real status for the layout, refuses, and leaves the tree and its
# build output as they were, in both states; the sync step it prints
# writes the resolved files again, after which the flat refusal with the
# add-distro command applies. The same vcs rule as
# test_tool_real_flat_root; a stub colcon first on PATH.
test_tool_real_flat_root_lost_resolve() {
    echo "TEST: tool route with the real tool and vcs: a flat root with no resolved files is never moved by setup --distro (issue 652)"
    local vcs_bin sb outer root out rc=0 name adapter before step
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    adapter="$sb/.agent/scripts/adapter"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox, fakefox2]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
EOF
    mkdir -p "$sb/.venv/bin" "$sb/stubbin" "$root"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    cat > "$sb/stubbin/colcon" <<EOF
#!/usr/bin/env bash
mkdir -p install build log
echo '# stub' > install/setup.bash
echo '# stub' > install/local_setup.bash
exit 0
EOF
    chmod +x "$sb/stubbin/colcon"
    out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" init ../m.manifest.yaml --distro fakefox --yes 2>&1)" || rc=$?
    assert_eq "flat init: exit 0" "0" "$rc"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    make_underlay "$sb" fakefox2
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build 2>&1)" || rc=$?
    assert_eq "flat: build: exit 0" "0" "$rc"
    assert_eq "flat: build output in <root>/core" "true true true" \
        "$([ -d "$root/core/build" ] && echo true) $([ -d "$root/core/install" ] && echo true) $([ -d "$root/core/log" ] && echo true)"
    # (a) resolved/ removed, state.yaml kept; (b) state.yaml removed too.
    rm -rf "$root/.repos-manifest/resolved"
    for state in "resolved/ removed" "resolved/ and state.yaml removed"; do
        [ "$state" = "resolved/ removed" ] || rm -f "$root/.repos-manifest/state.yaml"
        before="$(cd "$root" && find . -path ./.repos-manifest -prune -o -path '*/.git' -prune -o -print | LC_ALL=C sort)"
        rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys setup --distro fakefox2 2>&1)" || rc=$?
        assert_eq "$state: setup --distro fakefox2: refused, exit 1" "1" "$rc"
        assert_contains "$state: the real status read as flat, the recorded distro named" \
            "has no directory per distro by the manifest tool's own config.yaml (it was set up without --distro-dirs; it records distro fakefox)" "$out"
        assert_not_contains "$state: add-distro not run" "Running: " "$out"
        assert_eq "$state: the tree as it was" "$before" \
            "$(cd "$root" && find . -path ./.repos-manifest -prune -o -path '*/.git' -prune -o -print | LC_ALL=C sort)"
        assert_eq "$state: no distro directory made" "false false" \
            "$([ -e "$root/fakefox" ] && echo true || echo false) $([ -e "$root/fakefox2" ] && echo true || echo false)"
        assert_eq "$state: config.yaml still flat" "true" \
            "$(grep -qx 'layout: flat' "$root/.repos-manifest/config.yaml" && echo true || echo false)"
        assert_eq "$state: the build output kept" "true true true" \
            "$([ -d "$root/core/build" ] && echo true) $([ -d "$root/core/install" ] && echo true) $([ -d "$root/core/log" ] && echo true)"
    done
    # The printed step, run as printed, writes the resolved files again;
    # then the flat refusal, with the add-distro command, applies.
    step="$(tool_step_of "$out")"
    assert_eq "the printed step: the recorded distro's sync" \
        "cd $root && $sb/.venv/bin/repos-manifest sync --distro fakefox" "$step"
    rc=0; bash -c "$step" >/dev/null 2>&1 || rc=$?
    assert_eq "the printed step: exit 0" "0" "$rc"
    assert_eq "the printed step: resolved/layers.txt written again" "true" \
        "$([ -f "$root/.repos-manifest/resolved/layers.txt" ] && echo true || echo false)"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys setup --distro fakefox2 2>&1)" || rc=$?
    assert_eq "after the sync: setup --distro fakefox2 refused, exit 1" "1" "$rc"
    assert_contains "after the sync: the flat refusal's add-distro command" \
        "To move it and add distro fakefox2, run: cd $root && $sb/.venv/bin/repos-manifest add-distro fakefox2" "$out"
    assert_eq "after the sync: the build output kept" "true" "$([ -d "$root/core/install" ] && echo true || echo false)"
}

# The real tool's status and build through the adapter: init and sync a
# system from local repositories, then validate (read by the real status)
# and build (the real build, with a stub colcon first on PATH: CI's
# adapter-contract job has no colcon). The same vcs rule as
# test_tool_real_init_and_sync: skipped, counted, without vcs; a failure
# when ROS2_COLCON_TESTS_REQUIRE_VCS is set.
test_tool_real_status_and_build() {
    echo "TEST: tool route with the real tool and vcs: validate reads the real status, build runs the real build"
    local vcs_bin sb outer root out rc=0 name adapter
    vcs_bin="$(command -v vcs 2>/dev/null || true)"
    if [ -z "$vcs_bin" ] && [ -n "${ROS2_COLCON_TESTS_REQUIRE_VCS:-}" ]; then
        echo "  FAIL: vcs is not on PATH, though ROS2_COLCON_TESTS_REQUIRE_VCS says it is meant to be present"
        FAIL=$((FAIL + 1))
        return 0
    fi
    if [ -z "$vcs_bin" ]; then
        echo "  SKIPPED: vcs is not on PATH; the real tool's sync needs it"
        TOOL_SKIPPED=$((TOOL_SKIPPED + 1))
        return 0
    fi
    sb="$(make_sandbox)"
    outer="$(mktemp -d -p "$SANDBOX")"
    root="$outer/toolsys"
    adapter="$sb/.agent/scripts/adapter"
    for name in pkg_u pkg_a; do
        mkdir -p "$outer/remotes/$name"
        git -C "$outer/remotes/$name" init --quiet -b main
        echo "$name" > "$outer/remotes/$name/README"
        git -C "$outer/remotes/$name" add README
        git -C "$outer/remotes/$name" -c user.name=t -c user.email=t@t commit --quiet -m first
        git -C "$outer/remotes/$name" branch fakefox
    done
    cat > "$outer/m.manifest.yaml" <<EOF
format: 1
distros: [fakefox]
layers: [core]
repositories:
  pkg_u:
    type: git
    url: file://$outer/remotes/pkg_u
    version: main
  pkg_a:
    type: git
    url: file://$outer/remotes/pkg_a
    version: fakefox
    layer: core
EOF
    mkdir -p "$sb/.venv/bin" "$sb/stubbin" "$root"
    printf '#!/usr/bin/env bash\nexec %q -m repos_manifest.cli "$@"\n' "$MR_PY" > "$sb/.venv/bin/repos-manifest"
    chmod +x "$sb/.venv/bin/repos-manifest"
    ln -s "$MR_PY" "$sb/.venv/bin/python3"
    # A stub colcon: records where it ran and its arguments, and writes the
    # setup files a build leaves.
    cat > "$sb/stubbin/colcon" <<EOF
#!/usr/bin/env bash
echo "\$(pwd -P) \$*" >> "$sb/colcon.log"
mkdir -p install
echo '# stub' > install/setup.bash
echo '# stub' > install/local_setup.bash
exit 0
EOF
    chmod +x "$sb/stubbin/colcon"
    out="$(cd "$root" && "$sb/.venv/bin/repos-manifest" init ../m.manifest.yaml --distro-dirs --distro fakefox --yes 2>&1)" || rc=$?
    assert_eq "init: exit 0" "0" "$rc"
    echo "toolsys ros2_colcon $root" >> "$sb/.agent/projects.local"
    make_underlay "$sb" fakefox
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "validate: exit 0" "0" "$rc"
    assert_contains "validate: the pass line, from the real status" \
        "for distro fakefox (repos-manifest status: 2 repo(s), 2 as expected, 0 with a warning above, 0 optional and skipped; clones read" "$out"
    assert_not_contains "validate: no warning from the real status on a fresh init" "⚠️" "$out"
    assert_not_contains "validate: no note from the real status on a fresh init" "NOTE:" "$out"
    # An emptied clone (issue 517, item 2): unusable, named.
    find "$root/fakefox/src/pkg_u" -mindepth 1 -delete
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "an emptied clone: validate exit 1" "1" "$rc"
    assert_contains "an emptied clone: unusable, named" "❌ distro fakefox: $root/fakefox/src/pkg_u unusable:" "$out"
    # Removed, then cloned again by the adapter's sync: validate passes.
    rm -rf "$root/fakefox/src/pkg_u"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "a clone removed: validate exit 1" "1" "$rc"
    assert_contains "a clone removed: missing, with the tool's sync" \
        "❌ distro fakefox: $root/fakefox/src/pkg_u missing:" "$out"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys sync 2>&1)" || rc=$?
    assert_eq "sync: exit 0" "0" "$rc"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "after sync: validate exit 0" "0" "$rc"
    assert_not_contains "after sync: no warning from the real status" "⚠️" "$out"
    # On another branch, and with a local change: warned and noted, exit 0.
    git -C "$root/fakefox/core/src/pkg_a" checkout --quiet -b other
    echo changed >> "$root/fakefox/src/pkg_u/README"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys validate 2>&1)" || rc=$?
    assert_eq "another branch, a local change: validate exit 0" "0" "$rc"
    assert_contains "another branch: a warning" "⚠️ distro fakefox: $root/fakefox/core/src/pkg_a different:" "$out"
    assert_contains "a local change: a note" "NOTE: distro fakefox: $root/fakefox/src/pkg_u has local work (1 changed file(s), 0 commit(s) not on origin)" "$out"
    git -C "$root/fakefox/core/src/pkg_a" checkout --quiet fakefox
    git -C "$root/fakefox/src/pkg_u" checkout --quiet -- README
    # The real tool's two selection refusals, before anything is built:
    # each brings the adapter's note; nothing runs colcon.
    for arg in "--packages-select pkg_a" "--packages-up-to pkg_a"; do
        rc=0
        # shellcheck disable=SC2086
        out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build $arg 2>&1)" || rc=$?
        assert_eq "build $arg, nothing built: the tool's refusal, exit 1" "1" "$rc"
        assert_contains "build $arg, nothing built: the tool's own message" "nothing was run" "$out"
        assert_contains "build $arg, nothing built: the adapter's note" \
            "NOTE: with package selection the manifest tool builds only layers built before" "$out"
    done
    assert_eq "the refused selections ran no colcon" "false" "$([ -e "$sb/colcon.log" ] && echo true || echo false)"
    # build: the real tool's build, the stub colcon in each layer.
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" PATH="$sb/stubbin:$PATH" "$adapter" --project toolsys build 2>&1)" || rc=$?
    assert_eq "build: exit 0" "0" "$rc"
    assert_eq "build: colcon in the unnamed layer, then core, with the adapter's flags and the tool's base paths" \
        "$root/fakefox build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON --base-paths src/pkg_u
$root/fakefox/core build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON --base-paths src/pkg_a" \
        "$(cat "$sb/colcon.log" 2>/dev/null)"
    assert_contains "build: the distro's setup.bash sources the last layer built" \
        "$root/fakefox/core/install/setup.bash" "$(cat "$root/fakefox/setup.bash" 2>/dev/null)"
    rc=0; out="$(cd "$root" && ROS_ROOT_DIR="$sb/rosroot" "$adapter" --project toolsys env 2>&1)" || rc=$?
    assert_eq "env after the tool's build: each layer's local_setup.bash" \
        "unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX
source $sb/rosroot/fakefox/setup.bash
source $root/fakefox/install/local_setup.bash
source $root/fakefox/core/install/local_setup.bash" "$out"
}

# ---- Run all tests ----
echo "=== ros2_colcon adapter tests ==="
echo ""

test_validator_accepts_ros2_colcon
test_worktree_create_package_success
test_worktree_create_package_from_worktree_copy
test_worktree_create_package_base_from_pin_or_refused
test_worktree_create_package_existing_branch_needs_named_base
test_worktree_create_package_parent_issue_starts_from_parent
test_worktree_create_package_refuses_branch_and_empty_base
test_worktree_create_package_hook_preflight_checks_package_repos
test_worktree_create_rolls_back_on_second_repo_failure
test_worktree_create_lookup_unknown_first_repo
test_worktree_create_lookup_unknown_second_repo
test_worktree_create_lookup_found_branch_fails_checkout
test_worktree_create_rollback_on_worktree_env_failure
test_worktree_remove_multi_package_dirty_refuses_all
test_worktree_list_json_reports_package_worktree
test_worktree_enter_disambiguates_by_qualified_issue
test_worktree_create_issue_lookup_uses_qualified_repo
test_distro_from_bootstrap_yaml
test_distro_from_project_config
test_distro_from_registry
test_distro_unresolvable_fails
test_missing_underlay_fails
test_missing_manifest_fails
test_empty_layers_fails
test_traversal_layer_name_fails
test_broken_config_fails
test_env_chain_order
test_setup_imports_each_layer
test_setup_optional_layer_failure_tolerated
test_setup_required_layer_failure_aborts
test_setup_requires_vcs
test_real_tool_case_without_vcs
test_setup_bootstraps_manifest_pattern_b
test_setup_bootstraps_pattern_a_from_url_file
test_setup_bootstrap_env_url_wins
test_setup_bootstrap_shared_url_is_reported
test_setup_fresh_dir_without_url_fails
test_setup_bootstrap_rejects_unsafe_fields
test_setup_bootstrap_missing_fields_fails
test_setup_bootstrap_config_path_dotdot_component_only
test_setup_bootstrap_reuse_requires_matching_origin
test_setup_bootstrap_reuse_warns_on_branch_mismatch
test_setup_existing_manifest_skips_bootstrap
test_build_layer_order_and_cascade
test_build_skips_layer_without_src
test_build_stops_on_failure
test_test_continues_past_failures
test_repos_lists_packages_across_layers
test_repos_unconfigured_fails
test_records_home_root_bootstrap_route
test_records_home_root_plain_folder_not_counted
test_records_home_root_adapter_failure_named
test_records_home_root_symlink_outside_root_refused
test_records_home_root_linked_worktree_refused
test_scope_for_pr_nested_package
test_worktree_repos_requires_qualified_issue
test_worktree_repos_requires_layer_and_packages
test_worktree_repos_owning_and_sibling_branches
test_worktree_repos_unknown_package_fails
test_worktree_repos_wrong_layer_fails
test_worktree_env_for_package_worktree
test_worktree_env_last_line_never_fails_under_set_e
test_worktree_env_runtime_guard_picks_up_install_built_after_generation
test_worktree_env_no_layer_ws_fails
test_sync_pull_skip_fetch
test_validate_passes_matching_checkout
test_validate_flags_missing_repo
test_validate_flags_unsetup_layer
test_install_noop_by_default
test_cwd_discovery_resolves_colcon_project
test_repo_pin_kinds_online
test_repo_pin_branch_before_tag
test_repo_pin_strips_quotes
test_repo_pin_reads_version_as_yaml
test_repos_entries_parser_table
test_repo_pin_refuses_yaml_typed_plain_pins
test_sync_reads_quoted_and_commented_pins
test_repo_pin_deleted_upstream_branch_is_not_a_branch
test_repo_pin_offline_uses_local_refs
test_repo_pin_hanging_origin_is_bounded
test_repo_pin_not_cloned
test_repo_pin_not_found
test_repo_pin_entry_without_version
test_repo_pin_two_layers
test_worktree_create_package_root_outside_git
test_worktree_create_package_root_outside_git_repo_not_git_refused
mr_test test_tool_route_order
test_source_without_tool_root_refused
mr_test test_tool_unusable_root_is_an_error_never_a_fetch
mr_test test_tool_nested_key_refused_by_name
mr_test test_tool_flat_root
mr_test test_tool_distro_rule
mr_test test_tool_setup_and_sync_run_the_tool
mr_test test_tool_setup_distro_adds_a_distro
mr_test test_tool_setup_distro_asks_the_tool_for_the_layout
mr_test test_tool_setup_distro_from_a_plain_directory
mr_test test_tool_build_runs_the_tool
mr_test test_tool_test_over_the_resolved_layers
mr_test test_tool_validate
mr_test test_tool_validate_pytest_timeout
mr_test test_tool_repos_pin_and_worktree_verbs
mr_test test_tool_records_home_root
mr_test test_tool_records_home_root_two_distros
mr_test test_worktree_env_names_unbuilt_lower_layers
mr_test test_tool_package_worktree
mr_test test_tool_layers_read_once_per_call
mr_test test_tool_distro_rule_never_moves_on
mr_test test_tool_set_aside_resolve_is_a_distro
mr_test test_tool_distro_listed_once_beside_its_set_aside
mr_test test_tool_distros_counts_each_name_globbed
mr_test test_tool_layout_second_look_across_a_swap
mr_test test_tool_distro_list_read_to_the_end
mr_test test_tool_not_a_distro_directory
mr_test test_tool_links_are_not_candidates
mr_test test_tool_sync_steps_run_literally
mr_test test_tool_quoted_keys_from_the_tool
mr_test test_tool_package_worktree_two_distros
mr_test test_tool_session_distro
mr_test test_tool_worktree_header_distro
mr_test test_tool_rule1_skips_registered_worktrees_dir
mr_test test_tool_worktree_create_records_distro
test_bootstrap_no_url_names_the_tool
test_setup_from_manifest
test_tool_version_floor
mr_test test_tool_version_floor_every_entry_point
mr_test test_route_read_once_in_setup_and_sync
mr_test test_tool_real_init_and_sync
mr_test test_tool_real_distro_dirs_then_setup_distro
mr_test test_tool_real_status_and_build
mr_test test_tool_real_flat_root
mr_test test_tool_real_flat_root_add_distro
mr_test test_tool_real_flat_root_lost_resolve
if [ "$TOOL_SKIPPED" -gt 0 ]; then
    echo "=== SKIPPED: the real-tool test (vcs is not on PATH) ==="
fi

echo ""
if [ "$MR_SKIPPED" -gt 0 ]; then
    echo "=== SKIPPED: $MR_SKIPPED tool-route test(s): no python imports both yaml and repos_manifest ==="
fi
if [ "$LOCALE_SKIPPED" -gt 0 ]; then
    echo "=== SKIPPED: the locale part of test_tool_validate (no en_US.UTF-8 locale or no GNU comm) ==="
fi
echo "=== Results: ${PASS} passed, ${FAIL} failed, $((MR_SKIPPED + TOOL_SKIPPED + LOCALE_SKIPPED)) skipped ==="
[[ $FAIL -eq 0 ]]
