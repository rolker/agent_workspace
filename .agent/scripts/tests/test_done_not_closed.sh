#!/usr/bin/env bash
# Tests for the done-and-never-closed check (issue #644, part (b)) end to
# end: the real runner (.agent/scripts/background_checks.sh) runs the real
# shim (.agent/background_checks/done_not_closed), which prepares its work
# directory with the tracked helpers (sitrep_root.sh, sitrep_carried.sh,
# _resolve_default_branch.sh, _roadmap_issue_rows.sh, _issue_helpers.sh) and
# runs the Python library against a fake model server.
#
# Covered: a run that shows a finding in results.json (so it passed the
# runner's output_problem), a second run with nothing changed making no
# model request, mark-wrong through the runner, skip reasons (no model set,
# no issue list), a ros2_colcon project whose root is a repository of its
# own (`_root` added, the package repos searched, issues read only from
# repos the account can push to), and one inside an enclosing repository
# (no `_root`).
#
# Every fixture is synthetic, under a mktemp sandbox: a sandbox workspace
# (a git repository with copies of the real scripts, project types and
# background checks), synthetic projects (alpha, beta, tiered), a stub `gh`
# first on PATH and the fake chat server
# (fixtures/background_checks/fake_chat_server.py) on a free local port. No
# test needs a GPU, a model server, the network or systemd.
#
# Run: bash .agent/scripts/tests/test_done_not_closed.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): what
# this suite runs through other scripts, farther from it than
# suites_for_files.sh follows on its own.
# covers: .agent/background_checks/done_not_closed_lib/model.py
# covers: .agent/project_types/ros2_colcon/adapter.sh
# covers: .agent/project_types/ros2_colcon/unused_settings
# covers: .agent/project_types/single_project/adapter.sh
# covers: .agent/project_types/single_project/unused_settings
# covers: .agent/scripts/session_root.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"
FAKE_SERVER="$SCRIPT_DIR/fixtures/background_checks/fake_chat_server.py"

unset AGENT_SETTINGS_FILE BG_CHECKS_DIR BG_KILL_GRACE BG_START_FLOOR BG_TEST_SIGNAL_AFTER_WAIT
export PYTHONDONTWRITEBYTECODE=1

PASS=0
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
        echo "    unexpected: ${needle}"
        FAIL=$((FAIL + 1))
    fi
}

SANDBOX="$(mktemp -d)"
SERVER_PID=""
stop_server() {
    if [ -n "$SERVER_PID" ]; then
        kill "$SERVER_PID" 2>/dev/null || true
        wait "$SERVER_PID" 2>/dev/null || true
        SERVER_PID=""
    fi
}
cleanup() {
    stop_server
    rm -rf "$SANDBOX"
}
trap cleanup EXIT

# Commits get fixed dates so "changes since the item was written" is the
# same on every run.
gitq() {
    GIT_AUTHOR_DATE="${GDATE:-2026-01-01T00:00:00Z}" GIT_COMMITTER_DATE="${GDATE:-2026-01-01T00:00:00Z}" \
        git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"
}

# A sandbox: <dir>/ws (the workspace, with copies of the real scripts,
# project types and background checks), <dir>/bin (the stub gh and the
# card stub), <dir>/store. Prints <dir>.
make_sandbox() {
    local d ws
    d="$(mktemp -d -p "$SANDBOX")"
    ws="$d/ws"
    mkdir -p "$ws/.agent/project_types" "$ws/.agent/projects.d" "$d/bin" "$d/gh"
    cp -r "$REAL_ROOT/.agent/scripts" "$ws/.agent/scripts"
    rm -rf "$ws/.agent/scripts/tests"
    cp -r "$REAL_ROOT/.agent/background_checks" "$ws/.agent/background_checks"
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$REAL_ROOT/.agent/project_types/ros2_colcon" \
        "$ws/.agent/project_types/"
    # Bytecode the developer's own tree holds (ignored there) is not
    # copied: the no-bytecode assertion below sees only what a run writes.
    find "$ws/.agent" -name __pycache__ -type d -prune -exec rm -rf {} +
    printf '.agent/projects.local\n.agent/projects.d/\n.agent/settings.local\n__pycache__/\n' > "$ws/.gitignore"
    gitq -C "$ws" init --quiet
    gitq -C "$ws" add -A
    gitq -C "$ws" commit --quiet -m sandbox
    printf '#!/bin/sh\necho 5\n' > "$d/bin/idle"
    chmod +x "$d/bin/idle"
    # The stub gh: `repo view github.com/<slug>` (a bare slug fails: the
    # host is always named) answers the permission in
    # <dir>/gh/perm-<owner>_<repo> (absent: fails); `issue list -R
    # github.com/<slug> --state open` prints <dir>/gh/issues-<owner>_<repo>
    # (absent: []); sitrep_carried.sh's lists get []. Each call is logged.
    cat > "$d/bin/gh" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$d/gh/log"
slugfile() { echo "\${1//\//_}"; }
case "\$1 \$2" in
    "repo view")
        [ "\${3#github.com/}" != "\$3" ] || { echo "stub gh: no host named" >&2; exit 1; }
        f="$d/gh/perm-\$(slugfile "\${3#github.com/}")"
        [ -f "\$f" ] || { echo "no such repository" >&2; exit 1; }
        cat "\$f" ;;
    "issue list")
        slug="\${4#github.com/}"
        if [ "\$6" = open ] && [ -f "$d/gh/issues-\$(slugfile "\$slug")" ]; then
            cat "$d/gh/issues-\$(slugfile "\$slug")"
        else
            echo '[]'
        fi ;;
    "pr list") echo '[]' ;;
    *) echo "stub gh: \$*" >&2; exit 1 ;;
esac
EOF
    chmod +x "$d/bin/gh"
    echo "$d"
}

settings() {
    local d="$1"; shift
    local f="$d/ws/.agent/settings.local" kv
    printf 'background_results=%s\nbackground_card_command=%s\n' "$d/store" "$d/bin/idle" > "$f"
    for kv in "$@"; do echo "$kv" >> "$f"; done
}

ROADMAP='# Roadmap

| Item | Issue | Status |
|---|---|---|
| Widget cache | | planned |
| Shipped thing | | done |
'

# A single_project project <name> with origin github.com/synth/<name>; its
# default branch main holds the roadmap and, when <frob> is 1, a later
# change adding the frobnicator export; a branch `work` is checked out.
make_single_project() {
    local d="$1" name="$2" frob="$3" p
    p="$d/projects/$name"
    mkdir -p "$p/docs"
    echo "readme" > "$p/README"
    printf '%s' "$ROADMAP" > "$p/docs/roadmap.md"
    gitq -C "$p" init --quiet
    gitq -C "$p" add -A
    gitq -C "$p" commit --quiet -m init
    gitq -C "$p" remote add origin "https://github.com/synth/$name.git"
    if [ "$frob" = 1 ]; then
        echo "frobnicator export" > "$p/frob.txt"
        gitq -C "$p" add -A
        GDATE=2026-02-01T00:00:00Z gitq -C "$p" commit --quiet -m "Add the frobnicator export (#5)"
    fi
    gitq -C "$p" checkout --quiet -b work
    echo "$name single_project $p" >> "$d/ws/.agent/projects.local"
    echo "background_checks=done_not_closed" > "$d/ws/.agent/projects.d/$name"
    echo "$p"
}

# Start the fake chat server with the script <file>; sets SERVER_URL.
SERVER_URL=""
start_server() {
    local d="$1" script="$2"
    local port="$d/port"
    stop_server
    rm -f "$port" "$d/requests.jsonl"
    : > "$d/requests.jsonl"
    python3 "$FAKE_SERVER" "$script" m1 "$port" "$d/requests.jsonl" >/dev/null 2>&1 &
    SERVER_PID=$!
    for _ in $(seq 1 100); do [ -s "$port" ] && break; sleep 0.1; done
    SERVER_URL="http://127.0.0.1:$(cat "$port")"
}

bg() {
    local d="$1"; shift
    (cd "$d/ws" && PATH="$d/bin:$PATH" ROS_ROOT_DIR="$d/rosroot" \
        "$d/ws/.agent/scripts/background_checks.sh" "$@")
}

res() { jq -r "$3" "$1/store/$2/results.json" 2>&1; }
st() { res "$1" "$2" '.checks.done_not_closed | "\(.status): \(.reason)"'; }
requests() { grep -c . "$1/requests.jsonl" || true; }

# The model's answers as JSON lines (written to <file>): for the roadmap
# row, an answer and a not-done verdict; for issue #5, a search, an answer
# and a done verdict citing <sha>.
script_for_alpha() {
    local file="$1" sha="$2"
    python3 - "$file" "$sha" <<'PY'
import json, sys
path, sha = sys.argv[1], sys.argv[2]
def say(text): return {"message": {"role": "assistant", "content": text}}
def verdict(v, cited):
    return say(json.dumps({"verdict": v, "evidence": "seen in the change", "cited": cited}))
script = [
    say("enough"),
    verdict("not done", []),
    {"message": {"role": "assistant", "content": "", "tool_calls": [
        {"function": {"name": "search_changes", "arguments": {"pattern": "frobnicator"}}}]}},
    say("enough"),
    verdict("done", [{"repo": "alpha", "kind": "commit", "ref": sha[:10], "note": "adds the export"}]),
]
json.dump(script, open(path, "w"))
PY
}

test_finding_then_no_request_then_mark_wrong() {
    echo "TEST: a run shows a finding; an unchanged second run asks the model nothing; mark-wrong hides it"
    local d p sha out
    d="$(make_sandbox)"
    p="$(make_single_project "$d" alpha 1)"
    sha="$(git -C "$p" rev-parse main)"
    echo WRITE > "$d/gh/perm-synth_alpha"
    printf '[{"number":5,"title":"Frobnicator export","body":"Export the frobnicator.","url":"https://example.invalid/5","createdAt":"2025-12-01T00:00:00Z","comments":[]}]\n' \
        > "$d/gh/issues-synth_alpha"
    script_for_alpha "$d/script.json" "$sha"
    start_server "$d" "$d/script.json"
    settings "$d" background_model=m1 "background_model_url=$SERVER_URL"
    bg "$d" run >/dev/null 2>&1
    assert_eq "ran" "ran: " "$(st "$d" alpha)"
    assert_eq "one finding, the issue" "synth/alpha#5" "$(res "$d" alpha '.checks.done_not_closed.findings | map(.id) | join(",")')"
    assert_eq "its evidence is the verified short sha" "alpha ${sha:0:12} adds the export" \
        "$(res "$d" alpha '.checks.done_not_closed.findings[0].evidence[0] | "\(.repo) \(.ref) \(.note)"')"
    assert_eq "first_seen today" "$(date +%F)" "$(res "$d" alpha '.checks.done_not_closed.findings[0].first_seen')"
    assert_eq "measure" '{"closed_after":0,"marked_wrong":0,"shown":1}' "$(res "$d" alpha '.checks.done_not_closed.measure | tojson')"
    assert_eq "two items read (the issue and the roadmap row)" "2" "$(res "$d" alpha '.checks.done_not_closed.counts.items_read')"
    assert_eq "five model requests" "5" "$(requests "$d")"
    out="$(head -n 1 "$d/requests.jsonl")"
    assert_contains "the roadmap row went to the model" "Roadmap row: Widget cache" "$out"
    assert_not_contains "a finished row did not" "Shipped thing" "$(cat "$d/requests.jsonl")"
    assert_not_contains "no _root: the repo list already holds the root" "- _root:" "$out"
    assert_eq "the checkout is untouched (work branch, clean)" "work " \
        "$(git -C "$p" rev-parse --abbrev-ref HEAD) $(git -C "$p" status --porcelain)"

    bg "$d" run >/dev/null 2>&1
    assert_eq "second run: ran" "ran: " "$(st "$d" alpha)"
    assert_eq "second run: no model request" "5" "$(requests "$d")"
    assert_eq "second run: the finding stays" "synth/alpha#5" "$(res "$d" alpha '.checks.done_not_closed.findings[0].id')"
    assert_eq "second run: reused" "2" "$(res "$d" alpha '.checks.done_not_closed.counts.reused')"

    local rc=0
    bg "$d" mark-wrong alpha done_not_closed "synth/alpha#9" >/dev/null 2>&1 || rc=$?
    assert_eq "mark-wrong of an id that is not shown: refused" "1" "$rc"
    # Given the fingerprint read: another one is refused, the one
    # published is taken (through the runner and the shim).
    rc=0
    bg "$d" mark-wrong alpha done_not_closed "synth/alpha#5" "$(printf '0%.0s' $(seq 64))" \
        >/dev/null 2>&1 || rc=$?
    assert_eq "mark-wrong with a fingerprint not the published one: refused" "1" "$rc"
    rc=0
    bg "$d" mark-wrong alpha done_not_closed "synth/alpha#5" \
        "$(res "$d" alpha '.checks.done_not_closed.findings[0].fingerprint')" >/dev/null 2>&1 || rc=$?
    assert_eq "mark-wrong of the finding: exit 0" "0" "$rc"
    bg "$d" run >/dev/null 2>&1
    assert_eq "after mark-wrong: no finding" "0" "$(res "$d" alpha '.checks.done_not_closed.findings | length')"
    assert_eq "after mark-wrong: counted" "1" "$(res "$d" alpha '.checks.done_not_closed.measure.marked_wrong')"
    assert_eq "no bytecode written into the workspace copy" "" \
        "$(find "$d/ws/.agent/background_checks" -name __pycache__)"
}

test_skip_reasons() {
    echo "TEST: skip reasons: no model set (the runner), no issue list (the check)"
    local d
    d="$(make_sandbox)"
    make_single_project "$d" alpha 0 >/dev/null
    settings "$d"
    bg "$d" run >/dev/null 2>&1
    assert_eq "no model set" "skipped: no model set" "$(st "$d" alpha)"
    # beta: no GitHub origin, no roadmap: nothing to read.
    local p="$d/projects/beta"
    mkdir -p "$p"
    echo x > "$p/README"
    gitq -C "$p" init --quiet
    gitq -C "$p" add -A
    gitq -C "$p" commit --quiet -m init
    echo "beta single_project $p" >> "$d/ws/.agent/projects.local"
    echo "background_checks=done_not_closed" > "$d/ws/.agent/projects.d/beta"
    echo '[]' > "$d/script.json"
    start_server "$d" "$d/script.json"
    settings "$d" background_model=m1 "background_model_url=$SERVER_URL"
    bg "$d" run --root beta >/dev/null 2>&1
    assert_eq "no issue list" "skipped: no issue list" "$(st "$d" beta)"
    assert_eq "no model request" "0" "$(requests "$d")"
}

# A ros2_colcon project <name> (the test_ros2_colcon.sh fixture shape):
# package repos pkg_a (origin synth/upstream) and pkg_c (origin synth/pkgc)
# in layers l1 and l2. <root> own: the project root is a repository of its
# own (origin synth/<name>); enclosed: it sits inside an enclosing
# repository instead.
make_colcon_project() {
    local d="$1" name="$2" root="$3" proj mdir dir layer pkg pkgname slug
    proj="$d/projects/$name"
    mdir="$proj/configs/manifest"
    mkdir -p "$mdir/repos" "$d/rosroot/fakefox"
    echo 'export SOURCED_LAYERS="base"' > "$d/rosroot/fakefox/setup.bash"
    printf 'l1\nl2\n' > "$mdir/layers.txt"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' > "$mdir/bootstrap.yaml"
    printf 'repositories:\n  pkg_a:\n    type: git\n    url: file:///nonexistent/pkg_a.git\n    version: fakefox\n' > "$mdir/repos/l1.repos"
    printf 'repositories:\n  pkg_c:\n    type: git\n    url: file:///nonexistent/pkg_c.git\n    version: fakefox\n' > "$mdir/repos/l2.repos"
    for pkg in l1:pkg_a:synth/upstream l2:pkg_c:synth/pkgc; do
        IFS=: read -r layer pkgname slug <<< "$pkg"
        dir="$proj/layers/main/${layer}_ws/src/$pkgname"
        mkdir -p "$dir"
        echo "$pkgname widget" > "$dir/file"
        gitq -C "$dir" init --quiet
        gitq -C "$dir" add -A
        gitq -C "$dir" commit --quiet -m "init $pkgname"
        gitq -C "$dir" remote add origin "https://github.com/$slug.git"
    done
    if [ "$root" = own ]; then
        printf 'layers/\n' > "$proj/.gitignore"
        echo "root readme" > "$proj/README"
        gitq -C "$proj" init --quiet
        gitq -C "$proj" add -A
        gitq -C "$proj" commit --quiet -m "root init"
        gitq -C "$proj" remote add origin "https://github.com/synth/$name.git"
    else
        # The root sits inside an enclosing repository, not its own.
        printf '*/layers/\n' > "$d/projects/.gitignore"
        gitq -C "$d/projects" init --quiet
        gitq -C "$d/projects" add -A
        gitq -C "$d/projects" commit --quiet -m "enclosing"
    fi
    echo "$name ros2_colcon $proj" >> "$d/ws/.agent/projects.local"
    echo "background_checks=done_not_closed" > "$d/ws/.agent/projects.d/$name"
}

# The model's one answer, not done, as a script file.
script_not_done() {
    python3 - "$1" <<'PY'
import json, sys
say = lambda t: {"message": {"role": "assistant", "content": t}}
json.dump([say("enough"), say(json.dumps({"verdict": "not done", "evidence": "none", "cited": []}))],
          open(sys.argv[1], "w"))
PY
}

test_colcon_root_repo() {
    echo "TEST: a ros2_colcon project whose root is a repository: _root added, package repos searched, issues only where the account can push"
    local d
    d="$(make_sandbox)"
    make_colcon_project "$d" tiered own
    echo WRITE > "$d/gh/perm-synth_tiered"
    echo READ > "$d/gh/perm-synth_upstream"
    echo ADMIN > "$d/gh/perm-synth_pkgc"
    printf '[{"number":1,"title":"Root item","body":"b","url":"u1","createdAt":"2025-12-01T00:00:00Z","comments":[]}]\n' > "$d/gh/issues-synth_tiered"
    printf '[{"number":2,"title":"Upstream item","body":"b","url":"u2","createdAt":"2025-12-01T00:00:00Z","comments":[]}]\n' > "$d/gh/issues-synth_upstream"
    printf '[]\n' > "$d/gh/issues-synth_pkgc"
    script_not_done "$d/script.json"
    start_server "$d" "$d/script.json"
    settings "$d" background_model=m1 "background_model_url=$SERVER_URL"
    bg "$d" run --root tiered >/dev/null 2>&1
    assert_eq "ran" "ran: " "$(st "$d" tiered)"
    local first log
    first="$(head -n 1 "$d/requests.jsonl")"
    log="$(cat "$d/gh/log")"
    assert_contains "the root repository is searched as _root" "- _root:" "$first"
    assert_contains "a package repo is searched" "- pkg_a:" "$first"
    assert_contains "the other package repo too" "- pkg_c:" "$first"
    assert_contains "the root's issue was judged" "Root item" "$first"
    assert_contains "issues read where the account can push (root)" "issue list -R github.com/synth/tiered --state open" "$log"
    assert_contains "issues read where the account can push (package)" "issue list -R github.com/synth/pkgc --state open" "$log"
    assert_not_contains "no issues read from a repo it cannot push to" "issue list -R github.com/synth/upstream --state open" "$log"
    assert_eq "one item, one model judgement" "1 1" \
        "$(res "$d" tiered '.checks.done_not_closed.counts | "\(.items_read) \(.judged)"')"
}

test_colcon_root_not_own_repo() {
    echo "TEST: a ros2_colcon project inside an enclosing repository: no _root, the package repos searched"
    local d first
    d="$(make_sandbox)"
    make_colcon_project "$d" nested enclosed
    echo ADMIN > "$d/gh/perm-synth_pkgc"
    printf '[{"number":3,"title":"Package item","body":"b","url":"u3","createdAt":"2025-12-01T00:00:00Z","comments":[]}]\n' > "$d/gh/issues-synth_pkgc"
    script_not_done "$d/script.json"
    start_server "$d" "$d/script.json"
    settings "$d" background_model=m1 "background_model_url=$SERVER_URL"
    bg "$d" run --root nested >/dev/null 2>&1
    assert_eq "ran" "ran: " "$(st "$d" nested)"
    first="$(head -n 1 "$d/requests.jsonl")"
    assert_not_contains "no _root: the root is not the top of its own repository" "- _root:" "$first"
    assert_contains "the package repos are searched" "- pkg_c:" "$first"
    assert_contains "the package repo's issue was judged" "Package item" "$first"
}

test_roadmap_repo_pinned_to_the_shims_sha() {
    echo "TEST: the shim resolves the roadmap repo's default ref once; the library reads that repo at that sha though the ref moves on"
    local d p sha real
    d="$(make_sandbox)"
    p="$(make_single_project "$d" alpha 1)"
    sha="$(git -C "$p" rev-parse main)"
    echo WRITE > "$d/gh/perm-synth_alpha"
    printf '[{"number":5,"title":"Frobnicator export","body":"Export the frobnicator.","url":"https://example.invalid/5","createdAt":"2025-12-01T00:00:00Z","comments":[]}]\n' \
        > "$d/gh/issues-synth_alpha"
    script_for_alpha "$d/script.json" "$sha"
    start_server "$d" "$d/script.json"
    settings "$d" background_model=m1 "background_model_url=$SERVER_URL"
    # A python3 on PATH that, just before the library's run starts (after
    # the shim's prepare), keeps a copy of the work files and moves the
    # project's main on by a commit whose message the model's search
    # would match.
    real="$(command -v python3)"
    cat > "$d/bin/python3" <<EOF
#!/usr/bin/env bash
if [ "\${4:-}" = run ] && [[ "\${3:-}" == */main.py ]]; then
    cp -r "\$BG_OUT/work" "$d/work-copy"
    new="\$(git -C "$p" -c user.name=t -c user.email=t@example.invalid commit-tree \
        "\$(git -C "$p" rev-parse 'main^{tree}')" -p main -m "frobnicator moved on")"
    git -C "$p" update-ref refs/heads/main "\$new"
fi
exec "$real" "\$@"
EOF
    chmod +x "$d/bin/python3"
    bg "$d" run >/dev/null 2>&1
    assert_eq "ran" "ran: " "$(st "$d" alpha)"
    assert_eq "roadmap_repo.tsv names the sha the shim read at and the repo's path" \
        "alpha	docs/roadmap.md	$sha	$(cd "$p" && pwd -P)" \
        "$(cat "$d/work-copy/roadmap_repo.tsv" 2>&1)"
    assert_eq "the ref did move" "frobnicator moved on" "$(git -C "$p" log -1 --format=%s main)"
    assert_contains "the search result reached the model" "Add the frobnicator export" \
        "$(cat "$d/requests.jsonl")"
    assert_not_contains "the library searched at the shim's sha, not the moved ref" \
        "frobnicator moved on" "$(cat "$d/requests.jsonl")"
    assert_eq "the finding still shows" "synth/alpha#5" \
        "$(res "$d" alpha '.checks.done_not_closed.findings | map(.id) | join(",")')"
}

test_prepare_bounded_by_the_deadline() {
    echo "TEST: the shim's permission lookups and carried-work helper are bounded by the time left before BG_DEADLINE, and skipped with a count when none is left"
    local d p out t0 took
    d="$(make_sandbox)"
    p="$(make_single_project "$d" alpha 1)"
    echo "alpha:$p" > "$d/repos"
    # shim <deadline>: the shim's run, outside the runner, with no model (so
    # the library stops at "no model set", after the shim's prepare).
    shim() {
        rm -rf "$d/out"; mkdir -p "$d/out" "$d/state"; : > "$d/gh/log"
        (cd "$d/out" && PATH="$d/bin:$PATH" BG_ROOT_NAME=alpha BG_ROOT_PATH="$p" \
            BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/ws" \
            BG_MODEL="" BG_MODEL_URL="" BG_DEADLINE="$1" \
            "$d/ws/.agent/background_checks/done_not_closed" run) </dev/null >/dev/null 2>&1 || true
    }
    # No time left (the deadline is within the time kept for the library):
    # no gh call; the lookup and the helper are skipped, and say so.
    shim "$(( $(date +%s) + 5 ))"
    assert_eq "no time: the lookup is skipped" "synth/alpha	no_time" "$(cat "$d/out/work/slugs.tsv" 2>&1)"
    assert_contains "no time: the helper is skipped" "carried=no_time" "$(cat "$d/out/work/carried.txt" 2>&1)"
    assert_eq "no time: no gh call" "" "$(cat "$d/gh/log")"
    # Some time left, and a gh that hangs: each call is cut at the time
    # left, well before GH_TIMEOUT, and the run goes on.
    # Each call logs the deadline the carried-work helper was given (empty
    # for the permission lookup, which the shim runs itself).
    cat > "$d/bin/gh" <<EOF
#!/usr/bin/env bash
echo "\$1 \$2 deadline=\${SITREP_CARRIED_DEADLINE:-}" >> "$d/gh/log"
sleep 60
EOF
    chmod +x "$d/bin/gh"
    t0="$(date +%s)"
    shim "$(( $(date +%s) + 60 + 4 ))"
    took=$(( $(date +%s) - t0 ))
    assert_eq "cut in time (took ${took}s)" "yes" "$([ "$took" -lt 25 ] && echo yes || echo no)"
    out="$(cat "$d/out/work/slugs.tsv" 2>&1)"
    assert_contains "the hanging lookup is not ok" "synth/alpha	" "$out"
    assert_not_contains "the hanging lookup is not ok" "	ok" "$out"
    assert_contains "the cut helper says so" "carried=no_time" "$(cat "$d/out/work/carried.txt" 2>&1)"
    # The helper's own deadline is under the time it is given (about 4 s
    # here), not its default 60 s, so it stops itself before the cut.
    assert_eq "the helper's deadline is under the time left" "yes" \
        "$(grep -qE '^issue list deadline=[12]$' "$d/gh/log" && echo yes || echo no)"
    # A helper that stops at its own 60 s cap with time left (stubbed: it
    # answers at once) is not rewritten as no_time: it stays unknown.
    printf '#!/bin/sh\necho "carried=unknown (gh could not list x/y'"'"'s issues: the check'"'"'s limit of 60 seconds ran out)"\n' \
        > "$d/ws/.agent/scripts/sitrep_carried.sh"
    printf '#!/bin/sh\nexit 1\n' > "$d/bin/gh"
    shim "$(( $(date +%s) + 60 + 400 ))"
    assert_contains "its own cap stays unknown" "carried=unknown (gh could not list" \
        "$(cat "$d/out/work/carried.txt" 2>&1)"
}

ALL_TESTS=(
    test_finding_then_no_request_then_mark_wrong
    test_prepare_bounded_by_the_deadline
    test_roadmap_repo_pinned_to_the_shims_sha
    test_skip_reasons
    test_colcon_root_repo
    test_colcon_root_not_own_repo
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
