#!/usr/bin/env bash
# Pins the workspace's CI workflow, .github/workflows/validate.yml, to what
# the owner approved (issue 550, part 3): CI runs on a push to main, daily on
# a schedule, and when started by hand; no pull-request trigger, no
# feature-branch or fix-branch push trigger, no path filters; a newer run on
# the same ref cancels the older one; the jobs, their names, the Lint
# job's SKIP list and the Python version (3.10) are unchanged, so the
# sit-rep's per-workflow reading stays continuous. Issue 675 removed the
# repos-manifest job (the tool's own repository runs its tests) and made
# the Lint and adapter-contract jobs each install the tool at the pinned
# version (.agent/repos-manifest.version) and check that version: the
# Lint job's `make lint` runs every suite, and with CI set the suites'
# tool-route tests fail without the tool.
#
# No CI runs on a workspace pull request, so a broken trigger block would
# show only on main after a merge; this suite is the check before it.
#
# Text checks only, no YAML library (CI's Lint job cannot assume one): the
# blocks are cut out by indentation and compared with the expected text;
# whole-line comments are passed over, never taken as a block's end; single
# lines (the SKIP list, the install lines) must equal the expected text as a whole
# line, so a commented-out copy or an appended item does not count.
# A negative case runs the same checks on sandbox copies with a forbidden
# trigger added or the cancelling turned off, and expects the failure.
#
# Hermetic: reads the real tracked workflow file; writes only its own
# mktemp sandbox.
# Run: bash .agent/scripts/tests/test_validate_workflow.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
WORKFLOW_REL=".github/workflows/validate.yml"
WORKFLOW="$REAL_ROOT/$WORKFLOW_REL"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

EXPECTED_ON='"on":
  push:
    branches: [main]
  schedule:
    - cron: '"'17 6 * * *'"'
  workflow_dispatch:'

EXPECTED_CONCURRENCY='concurrency:
  group: validate-${{ github.ref }}
  cancel-in-progress: true'

# job id <TAB> its name: line's value, in file order.
EXPECTED_JOBS='validate-scripts	Lint (pre-commit)
validate-adapter-contract	Validate Adapter Contract
validate-documentation	Validate Documentation'

EXPECTED_SKIP='SKIP: check-commit-identity,no-commit-to-branch,check-branch-updates,verify-issue-branch'
EXPECTED_INSTALL='pip install "git+https://github.com/rolker/repos-manifest@v$(cat .agent/repos-manifest.version)"'
EXPECTED_VERSION_CHECK='test "$(repos-manifest --version)" = "$(cat .agent/repos-manifest.version)"'

# top_block <file> <key-line regex>: the top-level block whose first line
# matches, up to (not including) the next non-blank, non-comment line at
# column 0; whole-line comments (any indentation) are left out, so a
# column-0 comment inside the block neither ends it nor hides what follows;
# trailing blank lines dropped.
top_block() {
    awk -v re="$2" '
        /^[[:space:]]*#/ { next }
        flag && /^[^[:space:]]/ { exit }
        !flag && $0 ~ re { flag = 1 }
        flag { print }
    ' "$1" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}'
}

# A job is any line of the jobs: block at exactly two spaces' indent (top_block
# has already left out comment lines). job_id gives its id: the text between
# the quotes of a quoted id, else everything before the first colon, so an
# id line with an inline comment or a value after the colon is still a job.
JOB_ID_AWK='
    function job_id(line,   s, q, i) {
        s = substr(line, 3)
        q = substr(s, 1, 1)
        if (q == "\"" || q == "\047") {
            i = index(substr(s, 2), q)
            if (i) return substr(s, 2, i - 1)
        }
        sub(/[[:space:]]*:.*$/, "", s)
        return s
    }
'

# jobs_list <file>: "<id>\t<name>" for each job, in file order, the name the
# job's first four-space `name:` line; a job with no such line is listed as
# "<id>\t(no name)", never dropped.
jobs_list() {
    top_block "$1" '^jobs:' | awk "$JOB_ID_AWK"'
        /^  [^[:space:]]/ {
            if (want) print id "\t(no name)"
            id = job_id($0); want = 1; next
        }
        want && /^    name:/ {
            n = $0; sub(/^    name:[[:space:]]*/, "", n)
            print id "\t" n; want = 0
        }
        END { if (want) print id "\t(no name)" }
    '
}

# job_block <file> <job id>: that job's lines, from its id line up to the
# next job's, comment lines left out.
job_block() {
    top_block "$1" '^jobs:' | awk -v want="$2" "$JOB_ID_AWK"'
        /^  [^[:space:]]/ { flag = (job_id($0) == want) }
        flag { print }
    '
}

# count_line <text>: how many lines of stdin equal <text> once their leading
# and trailing whitespace is removed (a fixed-string, whole-line match).
count_line() {
    sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -cxF -- "$1"
}

# check_workflow <file>: one "ok|<label>" or "bad|<label>" line per check.
check_workflow() {
    local f="$1" got n
    got="$(top_block "$f" '^"?on"?:')"
    if [[ "$got" == "$EXPECTED_ON" ]]; then
        echo "ok|the on: block is exactly push to main, a daily schedule and workflow_dispatch"
    else
        echo "bad|the on: block differs from the approved triggers; got: $(tr '\n' '~' <<<"$got")"
    fi
    n="$(grep -cE '^"?on"?:' "$f")"
    if [[ "$n" == 1 ]]; then
        echo "ok|exactly one top-level on: key"
    else
        echo "bad|$n top-level on: keys (expected 1)"
    fi
    if grep -qE 'pull_request' "$f"; then
        echo "bad|the file names pull_request"
    else
        echo "ok|no pull_request trigger"
    fi
    if grep -qE "feature/\*\*|fix/\*\*" "$f"; then
        echo "bad|the file names a feature/** or fix/** branch"
    else
        echo "ok|no feature/** or fix/** branch"
    fi
    if grep -qE '^[[:space:]]*paths(-ignore)?:' "$f"; then
        echo "bad|the file has a path filter"
    else
        echo "ok|no path filter"
    fi
    got="$(top_block "$f" '^concurrency:')"
    if [[ "$got" == "$EXPECTED_CONCURRENCY" ]]; then
        echo "ok|concurrency: group validate-\${{ github.ref }}, cancel-in-progress true"
    else
        echo "bad|the concurrency block differs; got: $(tr '\n' '~' <<<"$got")"
    fi
    got="$(jobs_list "$f")"
    if [[ "$got" == "$EXPECTED_JOBS" ]]; then
        echo "ok|the three job ids and their names are unchanged"
    else
        echo "bad|the jobs differ; got: $(tr '\n\t' '~:' <<<"$got")"
    fi
    # Each pinned line is counted inside the job that owns it and over the
    # whole file, so a line moved to another job or copied there fails.
    local in_job in_job2 total py310="python-version: '3.10'"
    in_job="$(job_block "$f" validate-scripts | count_line "$EXPECTED_SKIP")"
    total="$(count_line "$EXPECTED_SKIP" <"$f")"
    if [[ "$in_job" == 1 && "$total" == 1 ]]; then
        echo "ok|the Lint job's SKIP list is unchanged"
    else
        echo "bad|the SKIP line appears $in_job times in the Lint job and $total in the file (expected 1 and 1)"
    fi
    local line what
    for what in install version; do
        if [[ "$what" == install ]]; then line="$EXPECTED_INSTALL"; else line="$EXPECTED_VERSION_CHECK"; fi
        in_job="$(job_block "$f" validate-scripts | count_line "$line")"
        in_job2="$(job_block "$f" validate-adapter-contract | count_line "$line")"
        total="$(count_line "$line" <"$f")"
        if [[ "$in_job" == 1 && "$in_job2" == 1 && "$total" == 2 ]]; then
            echo "ok|the Lint and adapter-contract jobs each have the pinned repos-manifest $what line"
        else
            echo "bad|the pinned repos-manifest $what line appears $in_job times in the Lint job, $in_job2 in the adapter-contract job and $total in the file (expected 1, 1 and 2)"
        fi
    done
    if grep -qE '^[^#]*tools/repos-manifest' "$f"; then
        echo "bad|the file names tools/repos-manifest, removed by issue 675"
    else
        echo "ok|no tools/repos-manifest path"
    fi
    in_job="$(job_block "$f" validate-scripts | count_line "$py310")"
    in_job2="$(job_block "$f" validate-adapter-contract | count_line "$py310")"
    total="$(count_line "$py310" <"$f")"
    if [[ "$in_job" == 1 && "$in_job2" == 1 && "$total" == 2 ]]; then
        echo "ok|the Lint and adapter-contract jobs set up Python 3.10"
    else
        echo "bad|python-version '3.10' appears $in_job times in the Lint job, $in_job2 in the adapter-contract job and $total in the file (expected 1, 1 and 2)"
    fi
}

echo "Test 1: the real $WORKFLOW_REL"
if [[ ! -f "$WORKFLOW" ]]; then
    fail "$WORKFLOW_REL not found"
else
    git -C "$REAL_ROOT" ls-files --error-unmatch -- "$WORKFLOW_REL" >/dev/null 2>&1 \
        && pass "$WORKFLOW_REL is tracked" || fail "$WORKFLOW_REL is not tracked"
    while IFS='|' read -r verdict label; do
        if [[ "$verdict" == ok ]]; then pass "$label"; else fail "$label"; fi
    done < <(check_workflow "$WORKFLOW")
fi

# expect_bad <label> <file> <needle>: the checks on <file> report a bad line
# containing <needle>.
expect_bad() {
    local label="$1" f="$2" needle="$3" out
    out="$(check_workflow "$f")"
    if grep -F -- "bad|" <<<"$out" | grep -qF -- "$needle"; then
        pass "$label"
    else
        fail "$label (no bad line naming '$needle'; got: $(tr '\n' '~' <<<"$out"))"
    fi
}

echo "Test 2: negative cases on sandbox copies"
if [[ -f "$WORKFLOW" ]]; then
    copy="$SANDBOX/pr.yml"
    awk '{ print } /^  workflow_dispatch:/ { print "  pull_request:"; print "    branches: [main]" }' \
        "$WORKFLOW" > "$copy"
    expect_bad "a pull_request trigger added fails the on: block" "$copy" "the on: block differs"
    expect_bad "a pull_request trigger added is named" "$copy" "names pull_request"

    copy="$SANDBOX/branch.yml"
    sed "s|branches: \[main\]|branches: [main, 'feature/**', 'fix/**']|" "$WORKFLOW" > "$copy"
    expect_bad "a feature/** push trigger added is named" "$copy" "feature/** or fix/**"

    copy="$SANDBOX/paths.yml"
    awk '{ print } /^    branches: \[main\]/ { print "    paths: [\"docs/**\"]" }' "$WORKFLOW" > "$copy"
    expect_bad "a path filter added is named" "$copy" "path filter"

    copy="$SANDBOX/nocancel.yml"
    sed 's/cancel-in-progress: true/cancel-in-progress: false/' "$WORKFLOW" > "$copy"
    expect_bad "cancel-in-progress turned off fails" "$copy" "concurrency block differs"

    copy="$SANDBOX/renamed.yml"
    sed 's/^  validate-documentation:/  validate-docs:/' "$WORKFLOW" > "$copy"
    expect_bad "a renamed job fails" "$copy" "the jobs differ"

    copy="$SANDBOX/nameless.yml"
    { cat "$WORKFLOW"; printf '  extra-job:\n    runs-on: ubuntu-latest\n    steps:\n      - run: "true"\n'; } \
        > "$copy"
    expect_bad "a job added with no name: line fails" "$copy" "the jobs differ"

    copy="$SANDBOX/skipappend.yml"
    sed 's/^\([[:space:]]*SKIP: .*\)$/\1,another-hook/' "$WORKFLOW" > "$copy"
    expect_bad "a hook appended to the SKIP list fails" "$copy" "the SKIP line appears 0 times"

    copy="$SANDBOX/skipcomment.yml"
    sed 's/^\([[:space:]]*\)\(SKIP: \)/\1# \2/' "$WORKFLOW" > "$copy"
    expect_bad "a commented-out SKIP line does not count" "$copy" "the SKIP line appears 0 times"

    copy="$SANDBOX/installcomment.yml"
    awk '/^[[:space:]]*pip install "git\+https:\/\/github.com\/rolker\/repos-manifest/ {
            ind = $0; sub(/[^[:space:]].*$/, "", ind)
            print ind "# " substr($0, length(ind) + 1); next
        } { print }' "$WORKFLOW" > "$copy"
    expect_bad "a commented-out pinned install line does not count" "$copy" "the pinned repos-manifest install line appears 0 times in the Lint job, 0 in the adapter-contract job"

    copy="$SANDBOX/lintnoinstall.yml"
    awk '/^  [^[:space:]#]/ { lint = ($1 == "validate-scripts:") }
         lint && /^[[:space:]]*pip install "git\+https:\/\/github.com\/rolker\/repos-manifest/ { next } { print }' \
        "$WORKFLOW" > "$copy"
    expect_bad "the pinned install dropped from the Lint job alone fails" "$copy" "the pinned repos-manifest install line appears 0 times in the Lint job, 1 in the adapter-contract job and 1 in the file"

    copy="$SANDBOX/editable.yml"
    sed 's|^\([[:space:]]*\)pip install "git+https://github.com/rolker/repos-manifest.*$|\1pip install -e tools/repos-manifest|' "$WORKFLOW" > "$copy"
    expect_bad "the old editable install of tools/repos-manifest fails" "$copy" "the file names tools/repos-manifest"

    copy="$SANDBOX/noversioncheck.yml"
    grep -vF -- "$EXPECTED_VERSION_CHECK" "$WORKFLOW" > "$copy"
    expect_bad "the version check removed fails" "$copy" "the pinned repos-manifest version line appears 0 times in the Lint job, 0 in the adapter-contract job"

    copy="$SANDBOX/aftercomment.yml"
    awk '{ print } /^  workflow_dispatch:/ { print "# a column-0 comment inside on:"; print "  release:"; print "    types: [published]" }' \
        "$WORKFLOW" > "$copy"
    expect_bad "a trigger added after a column-0 comment inside on: is seen" "$copy" "the on: block differs"

    copy="$SANDBOX/jobcomment.yml"
    { cat "$WORKFLOW"; printf '  extra-job: # added\n    name: Extra\n    runs-on: ubuntu-latest\n'; } \
        > "$copy"
    expect_bad "a job added with an inline comment on its id line fails" "$copy" "the jobs differ"

    copy="$SANDBOX/jobquoted.yml"
    { cat "$WORKFLOW"; printf '  "extra-job":\n    name: Extra\n    runs-on: ubuntu-latest\n'; } \
        > "$copy"
    expect_bad "a job added with a quoted id fails" "$copy" "the jobs differ"

    # move_line <pattern> <job id> <indented line(s)>: drop the lines matching
    # <pattern>, and print <lines> right after <job id>'s runs-on: line.
    move_line() {
        awk -v pat="$1" -v job="$2" -v add="$3" '
            /^  [^[:space:]#]/ { cur = $1; sub(/:.*$/, "", cur) }
            $0 ~ pat { next }
            { print }
            cur == job && /^    runs-on:/ { print add }
        ' "$WORKFLOW"
    }

    copy="$SANDBOX/skipmoved.yml"
    move_line '^[[:space:]]*SKIP: ' validate-documentation \
        "    env:
      $EXPECTED_SKIP" > "$copy"
    expect_bad "the SKIP line moved to another job fails" "$copy" "the SKIP line appears 0 times in the Lint job and 1 in the file"

    copy="$SANDBOX/installmoved.yml"
    move_line '^[[:space:]]*pip install "git[+]https://github.com/rolker/repos-manifest' validate-documentation \
        "    steps:
      - run: |
          $EXPECTED_INSTALL" > "$copy"
    expect_bad "the pinned install line moved to another job fails" "$copy" "the pinned repos-manifest install line appears 0 times in the Lint job, 0 in the adapter-contract job and 1 in the file"

    copy="$SANDBOX/py310moved.yml"
    awk '/^  validate-scripts:/ { lint = 1 } /^  validate-adapter-contract:/ { lint = 0 }
         lint && /python-version: \x273\.10\x27/ { sub(/3\.10/, "3.11") } { print }' "$WORKFLOW" \
        | awk '{ print } /^  validate-documentation:/ { d = 1 }
               d && /^    runs-on:/ { print "    env:"; print "      python-version: \x273.10\x27"; d = 0 }' \
        > "$copy"
    expect_bad "Python 3.10 moved out of the Lint job fails" "$copy" "appears 0 times in the Lint job, 1 in the adapter-contract job and 2 in the file"
fi

echo ""
echo "test_validate_workflow: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
