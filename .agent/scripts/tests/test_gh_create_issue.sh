#!/usr/bin/env bash
# Tests for .agent/scripts/gh_create_issue.sh's AI signature contract
# (issue #323), which mirrors gh_create_pr.sh's.
#
# Run: bash .agent/scripts/tests/test_gh_create_issue.sh
#
# Strategy: shim `gh` in a temporary PATH so the wrapper runs end-to-end
# without network calls (modelled on test_gh_create_pr.sh). The shimmed
# `gh issue create` writes its argv and any --body-file contents to known
# files; `gh repo view` prints the workspace's own slug so the parent-ref
# path stays offline. `git` is the real binary against the real worktree.
# Every temp file the wrapper makes honours TMPDIR: each run gets a private
# TMPDIR that must be empty afterwards (the runner's per-run TMPDIR leak
# check is the backstop).

set -uo pipefail

if ! command -v jq >/dev/null 2>&1; then
    echo "FATAL: jq is required to run these tests" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="${SCRIPT_DIR}/../gh_create_issue.sh"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"

if [[ ! -x "$SCRIPT" ]]; then
    echo "FATAL: wrapper not found or not executable at $SCRIPT"
    exit 1
fi

# One sandbox for the whole run, created at top level so the trap fires.
SANDBOX="$(mktemp -d)"
trap 'rm -rf "${SANDBOX:?}"' EXIT

# --- shims ------------------------------------------------------------------
SHIM_DIR="$SANDBOX/shim"
ARGV_LOG="$SHIM_DIR/argv.log"
BODY_CAPTURE="$SHIM_DIR/body.md"
mkdir -p "$SHIM_DIR"
WS_SLUG=$(git -C "$WS_ROOT" remote get-url origin 2>/dev/null \
    | sed -E 's#.*github\.com[:/]##' | sed 's/\.git$//')

cat > "$SHIM_DIR/gh" <<EOF
#!/bin/bash
if [[ "\$1" = "issue" && "\$2" = "create" ]]; then
    : > "$ARGV_LOG"
    shift 2
    for arg in "\$@"; do
        printf '%s\n' "\$arg" >> "$ARGV_LOG"
    done
    prev=""
    for arg in "\$@"; do
        if [[ "\$prev" = "--body-file" && -f "\$arg" ]]; then
            cp "\$arg" "$BODY_CAPTURE"
        fi
        prev="\$arg"
    done
    exit 0
fi
if [[ "\$1" = "repo" && "\$2" = "view" ]]; then
    echo "$WS_SLUG"
    exit 0
fi
echo "gh shim: unexpected call: \$*" >&2
exit 99
EOF
chmod +x "$SHIM_DIR/gh"
export PATH="$SHIM_DIR:$PATH"

unset WORKTREE_ISSUE GITBUG_CREATE

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

OUT=""
RC=0
RUN_N=0
run() {
    # Each run gets a fresh private TMPDIR, which must be empty afterwards.
    local wrap_tmp
    RUN_N=$((RUN_N + 1))
    wrap_tmp="$SANDBOX/wrap-tmp.$RUN_N"
    mkdir -p "$wrap_tmp"
    rm -f "$ARGV_LOG" "$BODY_CAPTURE"
    OUT=$(cd "$WS_ROOT" && TMPDIR="$wrap_tmp" "$SCRIPT" "$@" 2>&1)
    RC=$?
    if [[ -n "$(ls -A "$wrap_tmp")" ]]; then
        fail "temp file left behind by: $* ($(ls -A "$wrap_tmp" | tr '\n' ' '))"
    fi
}
gh_called() { [[ -f "$ARGV_LOG" ]]; }
argv_has() { grep -Fxq -- "$1" "$ARGV_LOG" 2>/dev/null; }
sig_in() {  # <file>: the footer for the test identity is present
    grep -Fq '**Authored-By**: `Test Agent`' "$1" && grep -Fq '**Model**: `test-model`' "$1"
}
sig_count() { grep -cF '**Authored-By**:' "$1" 2>/dev/null || true; }

export AGENT_NAME="Test Agent"
export AGENT_MODEL="test-model"

echo
echo "=== Inline body is signed (--body, --body=, -b) ==="
for form in "--body" "-b"; do
    run --title T "$form" "Body text"
    if [[ "$RC" -eq 0 ]] && gh_called && grep -Fq 'Body text' "$ARGV_LOG" && sig_in "$ARGV_LOG"; then
        pass "$form VALUE signed"
    else
        fail "$form VALUE not signed (rc=$RC): $OUT"
    fi
done
run --title T "--body=Eq body"
if [[ "$RC" -eq 0 ]] && argv_has "--body" && grep -q '^Eq body' "$ARGV_LOG" && sig_in "$ARGV_LOG"; then
    pass "--body=VALUE normalised and signed"
else
    fail "--body=VALUE not signed (rc=$RC): $OUT"
fi
run --title T --body ""
if [[ "$RC" -eq 0 ]] && gh_called && sig_in "$ARGV_LOG"; then
    pass "--body \"\" is non-interactive and signed"
else
    fail "--body \"\" not signed (rc=$RC)"
fi

echo
echo "=== Body file is signed through a copy (--body-file, --body-file=, -F, -) ==="
BODYF="$SANDBOX/body.md"
for form in "--body-file" "-F" "eq"; do
    printf 'File body\n' > "$BODYF"
    if [[ "$form" = eq ]]; then
        run --title T "--body-file=$BODYF"; label="--body-file=PATH"
    else
        run --title T "$form" "$BODYF"; label="$form PATH"
    fi
    if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'File body' "$BODY_CAPTURE" \
       && sig_in "$BODY_CAPTURE"; then
        pass "$label signed"
    else
        fail "$label not signed (rc=$RC): $OUT"
    fi
    if [[ "$(cat "$BODYF")" = "File body" ]] && gh_called && ! argv_has "$BODYF"; then
        pass "$label: caller's file untouched, gh got a copy"
    else
        fail "$label: caller's file modified or passed to gh directly"
    fi
done
run --title T --body-file - <<<"Stdin body"
if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'Stdin body' "$BODY_CAPTURE" \
   && sig_in "$BODY_CAPTURE"; then
    pass "--body-file - (stdin) signed"
else
    fail "--body-file - not signed (rc=$RC): $OUT"
fi

echo
echo "=== Already-signed body is not signed twice ==="
SIGNEDF="$SANDBOX/signed.md"
cat > "$SIGNEDF" <<'EOM'
Already signed

---
**Authored-By**: `Existing`
**Model**: `existing-model`
EOM
run --title T --body-file "$SIGNEDF"
if [[ "$RC" -eq 0 ]] && [[ "$(sig_count "$BODY_CAPTURE")" -eq 1 ]]; then
    pass "signed body file keeps one footer"
else
    fail "signed body file got $(sig_count "$BODY_CAPTURE") footers (rc=$RC)"
fi
run --title T --body "$(cat "$SIGNEDF")"
if [[ "$RC" -eq 0 ]] && [[ "$(sig_count "$ARGV_LOG")" -eq 1 ]]; then
    pass "signed inline body keeps one footer"
else
    fail "signed inline body got $(sig_count "$ARGV_LOG") footers (rc=$RC)"
fi

echo
echo "=== --no-signature ==="
run --title T --body B --no-signature
if [[ "$RC" -eq 0 ]] && argv_has "B" && ! argv_has "--no-signature" \
   && ! grep -Fq '**Authored-By**:' "$ARGV_LOG"; then
    pass "--no-signature: body unsigned, flag never reaches gh"
else
    fail "--no-signature handling broken (rc=$RC)"
fi

echo
echo "=== Identity unset: a body hard-fails before gh ==="
unset AGENT_NAME AGENT_MODEL
PLAINF="$SANDBOX/plain.md"
printf 'Plain\n' > "$PLAINF"
for args in "--body|B" "--body=B" "-b|B" "--body-file|$PLAINF" "--body-file=$PLAINF" "-F|$PLAINF"; do
    IFS='|' read -r -a argv <<<"$args"
    run --title T "${argv[@]}"
    if [[ "$RC" -eq 2 ]] && ! gh_called \
        && [[ "$OUT" == *'set_git_identity_env.sh --agent <framework> "<model-id>"'* && "$OUT" != *'"email"'* ]]; then
        pass "identity unset + ${argv[*]}: exit 2 naming set_git_identity_env.sh --agent <framework>, gh not called"
    else
        fail "identity unset + ${argv[*]}: rc=$RC gh_called=$(gh_called && echo yes || echo no)"
    fi
done
WORKTREE_ISSUE=4242 run --title T --body B
if [[ "$RC" -eq 2 ]] && ! gh_called && [[ "$OUT" != *"Auto-added parent"* ]]; then
    pass "identity unset + WORKTREE_ISSUE: exit 2 before the parent-ref lookup"
else
    fail "identity unset + WORKTREE_ISSUE: rc=$RC"
fi
run --title T --body B --no-signature
if [[ "$RC" -eq 0 ]] && gh_called; then
    pass "identity unset + --no-signature still creates"
else
    fail "identity unset + --no-signature refused (rc=$RC)"
fi
run --title T --body-file "$SIGNEDF"
if [[ "$RC" -eq 0 ]] && gh_called; then
    pass "identity unset + already-signed body still creates"
else
    fail "identity unset + already-signed body refused (rc=$RC)"
fi
run --title T
if [[ "$RC" -eq 0 ]] && gh_called; then
    pass "identity unset + no body flag (interactive) passes through"
else
    fail "identity unset + no body flag refused (rc=$RC)"
fi
export AGENT_NAME="Test Agent"
export AGENT_MODEL="test-model"

echo
echo "=== No body flag passes through unsigned ==="
run --title T
if [[ "$RC" -eq 0 ]] && gh_called && ! grep -Fq '**Authored-By**:' "$ARGV_LOG"; then
    pass "no body flag: gh called, nothing signed"
else
    fail "no body flag handling broken (rc=$RC)"
fi

echo
echo "=== Usage errors ==="
for flag in "--body" "-b" "--body-file" "-F" "--label"; do
    run --title T "$flag"
    if [[ "$RC" -eq 2 ]] && ! gh_called; then
        pass "$flag with no value: exit 2"
    else
        fail "$flag with no value: rc=$RC"
    fi
done
run --title T --body B --body-file "$PLAINF"
if [[ "$RC" -eq 2 ]] && ! gh_called; then
    pass "--body + --body-file: exit 2"
else
    fail "--body + --body-file: rc=$RC"
fi
run --title T -b B -F "$PLAINF"
if [[ "$RC" -eq 2 ]] && ! gh_called; then
    pass "-b + -F: exit 2"
else
    fail "-b + -F: rc=$RC"
fi

echo
echo "=== Parent reference injection keeps the footer last ==="
printf 'Sub-issue body\n' > "$BODYF"
WORKTREE_ISSUE=4242 run --title T --body-file "$BODYF"
if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'Part of #4242' "$BODY_CAPTURE" \
   && sig_in "$BODY_CAPTURE" \
   && [[ "$(tail -n1 "$BODY_CAPTURE")" == '**Model**: `test-model`' ]]; then
    pass "body file: parent reference, then footer last"
else
    fail "body file: parent reference / footer order wrong (rc=$RC)"
    sed 's/^/    /' "$BODY_CAPTURE" 2>/dev/null
fi
if [[ "$(cat "$BODYF")" = "Sub-issue body" ]]; then
    pass "body file: caller's file untouched by both injections"
else
    fail "body file: caller's file modified"
fi
WORKTREE_ISSUE=4242 run --title T --body "Inline sub"
if [[ "$RC" -eq 0 ]] && grep -Fq 'Part of #4242' "$ARGV_LOG" \
   && [[ "$(tail -n1 "$ARGV_LOG")" == '**Model**: `test-model`' ]]; then
    pass "inline body: parent reference, then footer last"
else
    fail "inline body: parent reference / footer order wrong (rc=$RC)"
fi

echo
echo "=== Short forms with glued values (-b=X, -bX, -F=X, -FX, -wb X) ==="
for form in "-b=Glued body" "-bGlued body"; do
    run --title T "$form"
    if [[ "$RC" -eq 0 ]] && argv_has "--body" && grep -q '^Glued body' "$ARGV_LOG" \
       && sig_in "$ARGV_LOG" && ! argv_has "$form"; then
        pass "$form: read as --body, signed"
    else
        fail "$form: not signed (rc=$RC)"
        sed 's/^/    /' "$ARGV_LOG" 2>/dev/null
    fi
done
run --title T "-b="
if [[ "$RC" -eq 0 ]] && grep -qx '=' "$ARGV_LOG" && sig_in "$ARGV_LOG"; then
    pass "-b= is the body \"=\" (as pflag reads it), signed"
else
    fail "-b= handling broken (rc=$RC)"
fi
for form in "-F=" "-F"; do
    printf 'Glued file\n' > "$BODYF"
    run --title T "$form$BODYF"
    if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'Glued file' "$BODY_CAPTURE" \
       && sig_in "$BODY_CAPTURE" && ! argv_has "$form$BODYF"; then
        pass "${form}PATH: read as --body-file, signed through a copy"
    else
        fail "${form}PATH: not signed (rc=$RC): $OUT"
    fi
done
run --title T -wb "Cluster body"
if [[ "$RC" -eq 0 ]] && argv_has "-w" && grep -q '^Cluster body' "$ARGV_LOG" && sig_in "$ARGV_LOG"; then
    pass "-wb VALUE: boolean shorthand kept, body signed"
else
    fail "-wb VALUE: not signed (rc=$RC)"
fi

echo
echo "=== Values that look like flags are values ==="
run --title -b --body B
if [[ "$RC" -eq 0 ]] && [[ "$(sed -n 2p "$ARGV_LOG")" = "-b" ]] && grep -qx 'B' "$ARGV_LOG" \
   && sig_in "$ARGV_LOG"; then
    pass "--title -b: the title is \"-b\", the body is signed"
else
    fail "--title -b misread (rc=$RC)"
    sed 's/^/    /' "$ARGV_LOG" 2>/dev/null
fi
run --title -b
if [[ "$RC" -eq 0 ]] && gh_called && ! grep -Fq '**Authored-By**:' "$ARGV_LOG"; then
    pass "--title -b alone: no body, nothing signed, no missing-value error"
else
    fail "--title -b alone: rc=$RC"
fi
run --title T --body '--repo=x'
if [[ "$RC" -eq 0 ]] && grep -qx -- '--repo=x' "$ARGV_LOG" && ! argv_has "--repo" \
   && ! argv_has "x" && sig_in "$ARGV_LOG"; then
    pass "--body '--repo=x': kept as the body, not split into a repo flag"
else
    fail "--body '--repo=x' rewritten (rc=$RC)"
    sed 's/^/    /' "$ARGV_LOG" 2>/dev/null
fi
run --title --no-signature --body B
if [[ "$RC" -eq 0 ]] && argv_has "--no-signature" && sig_in "$ARGV_LOG"; then
    pass "a value --no-signature: kept as the title, body still signed"
else
    fail "a value --no-signature was stripped or suppressed signing (rc=$RC)"
fi
run --title T --body --no-signature
if [[ "$RC" -eq 0 ]] && grep -qx -- '--no-signature' "$ARGV_LOG" && sig_in "$ARGV_LOG"; then
    pass "--body --no-signature: the body is \"--no-signature\", signed"
else
    fail "--body --no-signature misread (rc=$RC)"
fi
run --title T --label --body
# No metadata file in this checkout's tracked tree, so labels go to gh.
if [[ "$RC" -eq 0 || "$RC" -eq 1 ]] && [[ "$OUT" != *"requires a value"* ]] \
   && { ! gh_called || { [[ "$(sed -n 3p "$ARGV_LOG")" = "--label" ]] \
        && [[ "$(sed -n 4p "$ARGV_LOG")" = "--body" ]] \
        && ! grep -Fq '**Authored-By**:' "$ARGV_LOG"; }; }; then
    pass "--label --body: \"--body\" is the label's value, not a body flag"
else
    fail "--label --body: rc=$RC out=${OUT:0:200}"
fi

echo
echo "=== A body file that is a pipe is signed ==="
run --title T --body-file <(printf 'Process substitution body\n')
if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'Process substitution body' "$BODY_CAPTURE" \
   && sig_in "$BODY_CAPTURE"; then
    pass "--body-file <(...) (a pipe) signed through a copy"
else
    fail "--body-file <(...) not signed (rc=$RC): $OUT"
fi
FIFO="$SANDBOX/body.fifo"
mkfifo "$FIFO"
printf 'Fifo body\n' > "$FIFO" &
run --title T -F "$FIFO"
wait
if [[ "$RC" -eq 0 ]] && [[ -f "$BODY_CAPTURE" ]] && grep -Fq 'Fifo body' "$BODY_CAPTURE" \
   && sig_in "$BODY_CAPTURE"; then
    pass "-F FIFO signed through a copy"
else
    fail "-F FIFO not signed (rc=$RC): $OUT"
fi
rm -f "$FIFO"
WORKTREE_ISSUE=4242 run --title T --body-file <(printf 'Piped sub-issue\n')
if [[ "$RC" -eq 0 ]] && grep -Fq 'Piped sub-issue' "$BODY_CAPTURE" \
   && grep -Fq 'Part of #4242' "$BODY_CAPTURE" \
   && [[ "$(tail -n1 "$BODY_CAPTURE")" == '**Model**: `test-model`' ]]; then
    pass "pipe body + WORKTREE_ISSUE: read once, parent reference and footer both added"
else
    fail "pipe body + WORKTREE_ISSUE broken (rc=$RC)"
fi
for missing in "$SANDBOX/no-such-body.md" "$SANDBOX"; do
    run --title T --body-file "$missing"
    if [[ "$RC" -eq 2 ]] && ! gh_called && [[ "$OUT" == *"cannot read --body-file"* ]]; then
        pass "unreadable --body-file ($(basename "$missing")): exit 2, gh not called"
    else
        fail "unreadable --body-file ($(basename "$missing")): rc=$RC gh_called=$(gh_called && echo yes || echo no)"
    fi
done

echo
echo "=== A long body is checked whole (no pipe to cut short) ==="
FILLER=$(head -c 100000 /dev/zero | tr '\0' 'x')
run --title T --body "$(printf '**Authored-By**: `Early`\n%s' "$FILLER")"
if [[ "$RC" -eq 0 ]] && [[ "$(sig_count "$ARGV_LOG")" -eq 1 ]]; then
    pass "100 KB inline body signed at the top keeps one footer"
else
    fail "100 KB signed inline body got $(sig_count "$ARGV_LOG") footers (rc=$RC)"
fi
WORKTREE_ISSUE=4242 run --title T --body "$(printf 'Part of #4242\n%s' "$FILLER")"
if [[ "$RC" -eq 0 ]] && [[ "$(grep -c 'Part of #4242' "$ARGV_LOG")" -eq 1 ]]; then
    pass "100 KB inline body that names the parent gets no second reference"
else
    fail "100 KB inline body: parent reference added twice (rc=$RC)"
fi

echo
echo "=== gh-written bodies (--template, --recover) need a body or --no-signature ==="
for args in "--template|tpl" "-T|tpl" "--recover|r.json"; do
    IFS='|' read -r -a argv <<<"$args"
    run --title T "${argv[@]}"
    if [[ "$RC" -eq 2 ]] && ! gh_called && [[ "$OUT" == *"--no-signature"* ]]; then
        pass "${argv[*]} with no body: exit 2 naming --no-signature, gh not called"
    else
        fail "${argv[*]} with no body: rc=$RC gh_called=$(gh_called && echo yes || echo no)"
    fi
done
run --title T --template tpl --no-signature
if [[ "$RC" -eq 0 ]] && argv_has "--template"; then
    pass "--template --no-signature: the explicit opt-out creates unsigned"
else
    fail "--template --no-signature refused (rc=$RC)"
fi
run --title T --template tpl --body B
if [[ "$RC" -eq 0 ]] && sig_in "$ARGV_LOG"; then
    pass "--template with a body: the body is signed"
else
    fail "--template with a body: rc=$RC"
fi
for args in "--recover|r.json|--body|B" "--recover|r.json|--body-file|$PLAINF"; do
    IFS='|' read -r -a argv <<<"$args"
    run --title T "${argv[@]}"
    if [[ "$RC" -eq 2 ]] && ! gh_called && [[ "$OUT" == *"--recover makes gh load"*"--no-signature"* ]]; then
        pass "${argv[0]} with ${argv[2]}: exit 2 (gh would load it over the signed body)"
    else
        fail "${argv[0]} with ${argv[2]}: rc=$RC gh_called=$(gh_called && echo yes || echo no)"
    fi
done
# The recovered file must exist and be JSON: its text is checked for
# private sources (issue 729) before gh runs.
RECOVER_JSON="$SANDBOX/recover.json"
printf '{"Title":"T","Body":"B"}\n' > "$RECOVER_JSON"
run --title T --recover "$RECOVER_JSON" --no-signature
if [[ "$RC" -eq 0 ]] && argv_has "--recover"; then
    pass "--recover --no-signature: the explicit opt-out"
else
    fail "--recover --no-signature refused (rc=$RC)"
fi

echo
echo "=== Relative paths in a copied body file are warned about ==="
mkdir -p "$SANDBOX/docs"
printf 'See ![shot](./img.png) and [notes](../notes.md)\n' > "$SANDBOX/docs/rel.md"
run --title T --body-file "$SANDBOX/docs/rel.md" --attach "$SANDBOX/docs/img.png"
if [[ "$RC" -eq 0 ]] && sig_in "$BODY_CAPTURE" \
   && [[ "$OUT" == *"--body-file '$SANDBOX/docs/rel.md' has relative paths"*"not the file's directory ($SANDBOX/docs)"* ]]; then
    pass "relative ](./ and ](../ paths: signed, with a warning naming both directories"
else
    fail "relative paths: rc=$RC out=${OUT:0:300}"
fi
printf 'No relative links, just [a site](https://example.com)\n' > "$SANDBOX/docs/plain.md"
run --title T --body-file "$SANDBOX/docs/plain.md"
if [[ "$RC" -eq 0 ]] && [[ "$OUT" != *"has relative paths"* ]]; then
    pass "a body file with no relative paths: no warning"
else
    fail "no relative paths: rc=$RC out=${OUT:0:300}"
fi

echo
echo "=== The user-tier root guard refuses before signing ==="
# Same probe as test_user_tier_guard.sh (--title t --body b, AGENT_MODEL
# unset), from a repo registered nowhere: the guard's refusal must come
# first, not the signature's exit 2.
WSC="$SANDBOX/ws"
mkdir -p "$WSC/.agent/scripts"
cp "$SCRIPT_DIR/../gh_create_issue.sh" "$SCRIPT_DIR/../_project_registry.sh" "$WSC/.agent/scripts/"
: > "$WSC/.agent/projects.local"
git -C "$WSC" init -q -b main
OUTSIDE="$SANDBOX/unrelated"
mkdir -p "$OUTSIDE"
git -C "$OUTSIDE" init -q -b main
rm -f "$ARGV_LOG"
out=$(cd "$OUTSIDE" && env -u AGENT_MODEL AGENT_NAME=t bash "$WSC/.agent/scripts/gh_create_issue.sh" --title t --body b 2>&1); rc=$?
if [[ "$rc" -eq 1 && "$out" == *"refusing to run"* ]] && ! gh_called; then
    pass "unregistered repo: the guard refuses (exit 1) before the signature check"
else
    fail "unregistered repo: rc=$rc out=${out:0:200}"
fi

pass295() { pass "$1"; }
fail295() { fail "$1"; }
echo
echo "=== Registered project repositories are accepted (issue #295) ==="
# A sandbox main checkout (its own copy of the scripts, its own registry)
# run the way a project session runs it: cwd in a registered project's own
# checkout, no project/ symlink. Remotes are github.com URLs that are
# never contacted (`gh` is shimmed; only `gh issue create` is reached).
R295="$SANDBOX/r295"
WS295="$R295/ws"
mkdir -p "$WS295/.agent/scripts"
cp "$SCRIPT_DIR/../gh_create_issue.sh" "$SCRIPT_DIR/../_project_registry.sh" \
    "$SCRIPT_DIR/../_gh_create_args.sh" "$SCRIPT_DIR/../check_private_sources.sh" \
    "$SCRIPT_DIR/../private_folder.sh" "$SCRIPT_DIR/../session_root.sh" \
    "$SCRIPT_DIR/../_settings.sh" "$WS295/.agent/scripts/"
git -C "$WS295" init -q -b main
git -C "$WS295" remote add origin https://github.com/ws-owner/ws.git
DEMO295="$R295/demo"
git init -q -b main "$DEMO295"
git -C "$DEMO295" remote add origin git@github.com:demo-owner/demo.git
# A scratch clone nested inside the registered root: the guard accepts its
# cwd (under a registered root) but its slug is no registered root's.
git init -q -b main "$DEMO295/scratch"
git -C "$DEMO295/scratch" remote add origin https://github.com/stray-owner/stray.git
UNREL295="$R295/unrelated"
git init -q -b main "$UNREL295"
git -C "$UNREL295" remote add origin https://github.com/demo-owner/demo.git
run295() {  # <cwd>: run the sandbox copy there; sets OUT295 and RC295
    rm -f "$ARGV_LOG"
    OUT295=$(cd "$1" && env -u WORKTREE_ISSUE TMPDIR="$R295" \
        bash "$WS295/.agent/scripts/gh_create_issue.sh" --title t --body b --no-signature 2>&1)
    RC295=$?
}

# Nothing registered: the demo checkout is refused by the guard.
run295 "$DEMO295"
if [[ "$RC295" -eq 1 && "$OUT295" == *"refusing to run"* && ! -f "$ARGV_LOG" ]]; then
    pass295 "nothing registered: the demo checkout is refused by the guard"
else
    fail295 "nothing registered: rc=$RC295 out=${OUT295:0:300}"
fi

echo "demo single_project $DEMO295" > "$WS295/.agent/projects.local"
run295 "$DEMO295"
if [[ "$RC295" -eq 0 && -f "$ARGV_LOG" ]]; then
    pass295 "registered root: its repository is accepted (gh issue create reached)"
else
    fail295 "registered root: rc=$RC295 out=${OUT295:0:300}"
fi

run295 "$DEMO295/scratch"
if [[ "$RC295" -eq 2 && ! -f "$ARGV_LOG" && "$OUT295" == *"gh would target 'stray-owner/stray'"* \
      && "$OUT295" == *"Project repo:   demo-owner/demo"* ]]; then
    pass295 "registered root, other slug: refused by the safety check, accepted slugs listed"
else
    fail295 "registered root, other slug: rc=$RC295 out=${OUT295:0:300}"
fi

run295 "$UNREL295"
if [[ "$RC295" -eq 1 && "$OUT295" == *"refusing to run"* && ! -f "$ARGV_LOG" ]]; then
    pass295 "unrelated checkout (same slug, not registered): refused by the guard"
else
    fail295 "unrelated checkout: rc=$RC295 out=${OUT295:0:300}"
fi

# A registry with a parse error: registry_repo_slugs prints nothing and
# returns 0 under set -e, so a run from the workspace checkout itself
# (the guard does not read the registry there) gets past the slug lookup.
# The private-source check after it then fails closed (issue 729: the
# private lists of the broken lines cannot be found), so gh is not run.
echo "bad name with spaces=" > "$WS295/.agent/projects.local"
run295 "$WS295"
if [[ "$RC295" -eq 2 && ! -f "$ARGV_LOG" && "$OUT295" == *"has errors"* && "$OUT295" == *"not creating the issue"* ]]; then
    pass295 "registry parse error: past the slug lookup, stopped by the private-source check"
else
    fail295 "registry parse error: rc=$RC295 out=${OUT295:0:300}"
fi

# An unregistered project/ checkout's own slug is not accepted (issue #265
# part 4: the registry slugs are the whole project set; project/ is not read).
echo "demo single_project $DEMO295" > "$WS295/.agent/projects.local"
git init -q -b main "$WS295/project"
git -C "$WS295/project" remote add origin https://github.com/legacy-owner/legacy.git
run295 "$WS295/project"
if [[ "$RC295" -eq 2 && ! -f "$ARGV_LOG" && "$OUT295" == *"gh would target 'legacy-owner/legacy'"* ]]; then
    pass295 "an unregistered project/ checkout's slug is refused by the safety check"
else
    fail295 "unregistered project/ slug: rc=$RC295 out=${OUT295:0:300}"
fi

echo
echo "=== Outside a git repository: -R required, labels from the workspace checkout (issue 503) ==="
# A sandbox workspace checkout with its own label list, and a registered
# project root that is a plain directory holding clones, in no git
# repository (a sibling of the workspace, under $SANDBOX, which is none).
R503="$SANDBOX/r503"
WS503="$R503/ws"
mkdir -p "$WS503/.agent/scripts"
cp "$SCRIPT_DIR/../gh_create_issue.sh" "$SCRIPT_DIR/../_project_registry.sh" \
    "$SCRIPT_DIR/../_gh_create_args.sh" "$SCRIPT_DIR/../check_private_sources.sh" \
    "$SCRIPT_DIR/../private_folder.sh" "$SCRIPT_DIR/../session_root.sh" \
    "$SCRIPT_DIR/../_settings.sh" "$WS503/.agent/scripts/"
printf '{"labels": ["bug", "enhancement"]}\n' > "$WS503/.agent/github_metadata.json"
git -C "$WS503" init -q -b main
git -C "$WS503" remote add origin https://github.com/ws-owner/ws.git
ROOT503="$R503/root"
mkdir -p "$ROOT503/clone"
git init -q -b main "$ROOT503/clone"
git -C "$ROOT503/clone" remote add origin https://github.com/pkg-owner/pkg.git
echo "plainroot single_project $ROOT503" > "$WS503/.agent/projects.local"
if git -C "$ROOT503" rev-parse --git-dir >/dev/null 2>&1; then
    fail "outside git: precondition failed, $ROOT503 is in a git repository"
fi
run503() {  # <cwd> <args...>: run the sandbox copy there; sets OUT503 and RC503
    local cwd="$1"
    shift
    rm -f "$ARGV_LOG"
    OUT503=$(cd "$cwd" && env -u WORKTREE_ISSUE TMPDIR="$R503" \
        bash "$WS503/.agent/scripts/gh_create_issue.sh" "$@" 2>&1)
    RC503=$?
}

run503 "$ROOT503" -R pkg-owner/pkg --title T --body B --label bug
if [[ "$RC503" -eq 0 ]] && gh_called && argv_has "pkg-owner/pkg" && argv_has "--label" && argv_has "bug" \
   && sig_in "$ARGV_LOG"; then
    pass "outside git, -R: gh issue create reached with -R, the label and the signature"
else
    fail "outside git, -R: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)] out=${OUT503:0:300}"
fi
if [[ "$(grep -n -- 'pkg-owner/pkg' "$ARGV_LOG" 2>/dev/null | cut -d: -f1)" -gt 1 ]] \
   && grep -qxE -- '-R|--repo' "$ARGV_LOG"; then
    pass "outside git, -R: the repository is passed to gh as -R/--repo"
else
    fail "outside git, -R: no -R/--repo in argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)]"
fi

# A label list describes one repository: outside git, the workspace's list
# is read only when -R names the workspace's own repository.
run503 "$ROOT503" -R pkg-owner/pkg --title T --body B --label nope
if [[ "$RC503" -eq 0 ]] && gh_called && argv_has "nope" \
   && [[ "$OUT503" == *"Labels will be validated by GitHub."* && "$OUT503" != *"Invalid label"* ]]; then
    pass "outside git, -R another repository: a label not in the workspace's list reaches gh, GitHub validates it"
else
    fail "outside git, -R pkg, label not in the workspace's list: rc=$RC503 out=${OUT503:0:300}"
fi
run503 "$ROOT503" -R ws-owner/ws --title T --body B --label nope
if [[ "$RC503" -eq 1 && ! -f "$ARGV_LOG" && "$OUT503" == *"Invalid label(s) detected: nope"* \
      && "$OUT503" == *"Valid labels (from $WS503/.agent/github_metadata.json)"* ]]; then
    pass "outside git, -R the workspace's repository: labels are checked against the workspace checkout's list"
else
    fail "outside git, -R workspace, invalid label: rc=$RC503 out=${OUT503:0:300}"
fi

run503 "$ROOT503" --title T --body B --label bug
if [[ "$RC503" -eq 2 && ! -f "$ARGV_LOG" \
      && "$OUT503" == *"Not in a git repository: pass -R <owner/repo> to name the repository the issue is for"* ]]; then
    pass "outside git, no -R: refused (exit 2), naming -R, before gh"
else
    fail "outside git, no -R: rc=$RC503 out=${OUT503:0:300}"
fi

# Inside a git repository, as before: no -R needed in the workspace
# checkout; a clone under the root whose slug is no registered root's is
# refused by the repo-safety check (-R is the way there, as today); with -R
# its own (absent) label list is read, so validation is skipped.
run503 "$WS503" --title T --body B --label bug --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && ! grep -qxE -- '-R|--repo' "$ARGV_LOG"; then
    pass "inside git, the workspace checkout: unchanged, no -R needed"
else
    fail "inside git, workspace: rc=$RC503 out=${OUT503:0:300}"
fi
run503 "$ROOT503/clone" --title T --body B --label bug --no-signature
if [[ "$RC503" -eq 2 && ! -f "$ARGV_LOG" && "$OUT503" == *"gh would target 'pkg-owner/pkg'"* ]]; then
    pass "inside git, a clone under the root, no -R: the repo-safety check refuses, as before"
else
    fail "inside git, clone, no -R: rc=$RC503 out=${OUT503:0:300}"
fi
run503 "$ROOT503/clone" -R pkg-owner/pkg --title T --body B --label bug --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called \
   && [[ "$OUT503" == *"Warning: $ROOT503/clone/.agent/github_metadata.json not found"* ]]; then
    pass "inside git, a clone with -R: its own label list is read, as before"
else
    fail "inside git, clone, -R: rc=$RC503 out=${OUT503:0:300}"
fi

echo
echo "=== Parent reference outside a git repository: only from owner/repo#N (issue 503) ==="
# Inside a git repository the parent reference is as before (the tests
# above); outside one it is added only for a WORKTREE_ISSUE of the form
# owner/repo#N, and nothing is taken from a remote.
run503w() {  # <WORKTREE_ISSUE> <cwd> <args...>: as run503, with WORKTREE_ISSUE set
    local wi="$1" cwd="$2"
    shift 2
    rm -f "$ARGV_LOG" "$BODY_CAPTURE"
    OUT503=$(cd "$cwd" && WORKTREE_ISSUE="$wi" TMPDIR="$R503" \
        bash "$WS503/.agent/scripts/gh_create_issue.sh" "$@" 2>&1)
    RC503=$?
}
run503w ws-owner/ws#7 "$ROOT503" -R pkg-owner/pkg --title T --body B --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && grep -qx 'Part of ws-owner/ws#7' "$ARGV_LOG"; then
    pass "parent ref, outside git, qualified WORKTREE_ISSUE: Part of ws-owner/ws#7"
else
    fail "parent ref, outside git, qualified: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)] out=${OUT503:0:300}"
fi
run503w pkg-owner/pkg#7 "$ROOT503" -R pkg-owner/pkg --title T --body B --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && grep -qx 'Part of #7' "$ARGV_LOG"; then
    pass "parent ref, outside git, qualified WORKTREE_ISSUE in the target repository: bare Part of #7"
else
    fail "parent ref, outside git, qualified same: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)] out=${OUT503:0:300}"
fi
run503w 7 "$ROOT503" -R pkg-owner/pkg --title T --body B --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && ! grep -q 'Part of' "$ARGV_LOG" \
   && [[ "$OUT503" == *'Parent issue #7: no parent reference added, as its repository is not known outside a git repository; write "Part of owner/repo#7" in the body to add one'* ]] \
   && [[ "$OUT503" != *"WORKTREE_ISSUE="* ]] && [[ "$(grep -c 'Parent issue' <<< "$OUT503")" -eq 1 ]]; then
    pass "parent ref, outside git, bare WORKTREE_ISSUE: none added, one-line warning naming the body"
else
    fail "parent ref, outside git, bare: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)] out=${OUT503:0:300}"
fi
run503 "$ROOT503" -R pkg-owner/pkg --title T --body B --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && ! grep -q 'Part of' "$ARGV_LOG" && [[ "$OUT503" != *"Parent issue"* ]]; then
    pass "parent ref, outside git, WORKTREE_ISSUE unset: none added, no warning"
else
    fail "parent ref, outside git, unset: rc=$RC503 out=${OUT503:0:300}"
fi
run503w ws-owner/ws#7 "$ROOT503" -R pkg-owner/pkg --title T --body "See ws-owner/ws#7." --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && ! grep -q 'Part of' "$ARGV_LOG"; then
    pass "parent ref, outside git, body already names owner/repo#N: not added again"
else
    fail "parent ref, outside git, already named: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)]"
fi
run503w ws-owner/ws#7 "$ROOT503" -R pkg-owner/pkg --title T --body "Fixes #7 here." --no-signature
if [[ "$RC503" -eq 0 ]] && gh_called && grep -qx 'Part of ws-owner/ws#7' "$ARGV_LOG"; then
    pass "parent ref, outside git, body names the target's own #N: the qualified reference is still added"
else
    fail "parent ref, outside git, target's #N in body: rc=$RC503 argv=[$(tr '\n' ' ' < "$ARGV_LOG" 2>/dev/null)]"
fi
BODYF503="$R503/body503.md"
printf 'From a file\n' > "$BODYF503"
run503w ws-owner/ws#7 "$ROOT503" -R pkg-owner/pkg --title T --body-file "$BODYF503" --no-signature
if [[ "$RC503" -eq 0 ]] && grep -qx 'Part of ws-owner/ws#7' "$BODY_CAPTURE" 2>/dev/null \
   && [[ "$(cat "$BODYF503")" == "From a file" ]]; then
    pass "parent ref, outside git, --body-file: appended to the copy, the caller's file untouched"
else
    fail "parent ref, outside git, body file: rc=$RC503 out=${OUT503:0:300}"
fi
rm -f "$BODYF503"

# PARENT_REF in the environment with WORKTREE_ISSUE unset is ignored, as on
# main (the round-2 rewrite read it outside its block and crashed under set -u).
rm -f "$ARGV_LOG"
OUT503=$(cd "$WS503" && env -u WORKTREE_ISSUE PARENT_REF='#9' TMPDIR="$R503" \
    bash "$WS503/.agent/scripts/gh_create_issue.sh" --title T --body B --no-signature 2>&1)
RC503=$?
if [[ "$RC503" -eq 0 ]] && gh_called && ! grep -q 'Part of' "$ARGV_LOG"; then
    pass "PARENT_REF exported without WORKTREE_ISSUE: ignored, gh reached"
else
    fail "PARENT_REF exported without WORKTREE_ISSUE: rc=$RC503 out=${OUT503:0:300}"
fi

# Labels outside git: the workspace's list is used only for an owner/repo
# slug of its GitHub origin. A non-GitHub origin (an SSH host alias) gives
# none, so even a -R spelled like that origin is validated by GitHub.
WS503A="$R503/wsalias"
mkdir -p "$WS503A/.agent/scripts"
cp "$WS503/.agent/scripts/"*.sh "$WS503A/.agent/scripts/"
cp "$WS503/.agent/github_metadata.json" "$WS503/.agent/projects.local" "$WS503A/.agent/"
git -C "$WS503A" init -q -b main
git -C "$WS503A" remote add origin git@gh-work:ws-owner/ws.git
rm -f "$ARGV_LOG"
OUT503=$(cd "$ROOT503" && env -u WORKTREE_ISSUE TMPDIR="$R503" bash "$WS503A/.agent/scripts/gh_create_issue.sh" \
    -R git@gh-work:ws-owner/ws --title T --body B --label nope --no-signature 2>&1)
RC503=$?
if [[ "$RC503" -eq 0 ]] && gh_called && [[ "$OUT503" == *"Labels will be validated by GitHub."* ]]; then
    pass "outside git, workspace origin not on GitHub: no local label list, GitHub validates"
else
    fail "outside git, workspace origin an SSH alias: rc=$RC503 out=${OUT503:0:300}"
fi

echo
echo "=== A private source is refused in the title, body, arguments or --recover file (issue 729) ==="
# A private list on this (sandbox) machine: the workspace's default folder
# under a sandbox HOME. Neutral name only. Run from the 503 root, outside
# git, with -R: the check needs no repository.
H729="$R503/home729"
mkdir -p "$H729/.local/share/agent_workspace/private/workspace"
printf 'source example-source\n' > "$H729/.local/share/agent_workspace/private/workspace/private_list"
run729() {  # <args...>: sets OUT729, RC729
    rm -f "$ARGV_LOG"
    OUT729=$(cd "$ROOT503" && env -u WORKTREE_ISSUE TMPDIR="$R503" HOME="$H729" \
        bash "$WS503/.agent/scripts/gh_create_issue.sh" -R pkg-owner/pkg "$@" 2>&1)
    RC729=$?
}
check729() {  # <label>: refused before gh, the name never printed
    if [[ "$RC729" -eq 2 ]] && ! gh_called && [[ "$OUT729" == *"not creating the issue"* && "$OUT729" != *xample-*ource* ]]; then
        pass "$1: refused before gh, the name not printed"
    else
        fail "$1: rc=$RC729 out=${OUT729:0:300}"
    fi
}
run729 --title "compare example-source" --body b
check729 "a private source in the title"
printf 'Summary\n\nBased on Example-Source notes\n' > "$R503/body729.md"
run729 --title t --body-file "$R503/body729.md"
check729 "a private source in a --body-file"
run729 --title t --body b --label example-source
check729 "a private source in another argument"
printf '{"Title":"t","Body":"Summary\\nexample-source notes"}\n' > "$R503/recover729.json"
run729 --recover "$R503/recover729.json" --no-signature
check729 "a private source in a --recover file (after an escaped newline)"
GITBUG_CREATE=1 run729 --title "about example-source" --body b
check729 "the git-bug path is checked too (the check comes before it)"
# The text checked is the text that goes out: the signature and the parent
# reference are added first, so a name they carry is refused too.
OUT729=$(cd "$ROOT503" && rm -f "$ARGV_LOG" && env TMPDIR="$R503" HOME="$H729" \
    AGENT_NAME="example-source agent" AGENT_MODEL=m \
    bash "$WS503/.agent/scripts/gh_create_issue.sh" -R pkg-owner/pkg --title t --body b 2>&1)
RC729=$?
check729 "a private source in the added signature"
OUT729=$(cd "$ROOT503" && rm -f "$ARGV_LOG" && env TMPDIR="$R503" HOME="$H729" \
    WORKTREE_ISSUE="example-source/pkg#5" \
    bash "$WS503/.agent/scripts/gh_create_issue.sh" -R pkg-owner/pkg --title t --body b --no-signature 2>&1)
RC729=$?
# The wrapper's "Auto-added parent reference" note quotes the reference,
# so it is printed only after the check passes: a refusal prints neither.
if [[ "$RC729" -eq 2 ]] && ! gh_called && [[ "$OUT729" == *"not creating the issue"* && "$OUT729" == *"line "* \
    && "$OUT729" != *"Auto-added parent"* && "$OUT729" != *xample-*ource* ]]; then
    pass "a private source in the added parent reference: refused before gh, the note not printed"
else
    fail "a private source in the added parent reference: rc=$RC729 out=${OUT729:0:300}"
fi
run729 --title "clean title" --body "clean body"
if [[ "$RC729" -eq 0 ]] && gh_called; then
    pass "clean text with a private list present: gh reached"
else
    fail "clean: rc=$RC729 out=${OUT729:0:300}"
fi

# With jq missing, a --recover file cannot be decoded: the refusal names
# jq, not the file. The wrappers need jq before they get here, so the
# shared check is called directly, on a PATH without jq.
NOJQ729="$R503/nojq729"
mkdir -p "$NOJQ729"
for t in bash mktemp cat rm dirname; do ln -s "$(command -v "$t")" "$NOJQ729/$t"; done
OUT729=$(cd "$R503" && TMPDIR="$R503" HOME="$H729" PATH="$NOJQ729" \
    "$NOJQ729/bash" -c 'source "$1"; gh_create_parse issue --title t --recover "$2"; gh_private_check "the issue"' \
    _ "$WS503/.agent/scripts/_gh_create_args.sh" "$R503/recover729.json" 2>&1)
RC729=$?
if [[ "$RC729" -eq 2 && "$OUT729" == *"jq is not installed"* && "$OUT729" != *"as JSON"* ]]; then
    pass "jq missing: the --recover refusal names jq"
else
    fail "jq missing: rc=$RC729 out=${OUT729:0:300}"
fi

# A short write to the scanned text (a full TMPDIR) fails closed: a mktemp
# shim gives the check a file whose every write fails (a link to
# /dev/full), so nothing reaches the scan and nothing may pass.
FULL729="$R503/full729"
mkdir -p "$FULL729"
REAL_MKTEMP="$(command -v mktemp)"
cat > "$FULL729/mktemp" <<SHIM
#!/usr/bin/env bash
case "\$*" in
    *gh_private*) ln -sf /dev/full "$R503/gh_private.full" && echo "$R503/gh_private.full" ;;
    *) exec "$REAL_MKTEMP" "\$@" ;;
esac
SHIM
chmod +x "$FULL729/mktemp"
if [[ -w /dev/full ]]; then
    OUT729=$(cd "$R503" && TMPDIR="$R503" HOME="$H729" PATH="$FULL729:$PATH" \
        bash -c 'source "$1"; gh_create_parse issue --title t --body b; gh_private_check "the issue"' \
        _ "$WS503/.agent/scripts/_gh_create_args.sh" 2>&1)
    RC729=$?
    if [[ "$RC729" -eq 2 && "$OUT729" == *"could not write the text to check"* && ! -e "$R503/gh_private.full" ]]; then
        pass "a write to the scanned text that fails (a full TMPDIR): refused, never a pass"
    else
        fail "full TMPDIR: rc=$RC729 out=${OUT729:0:300}"
    fi
else
    echo "  SKIP: no writable /dev/full here, so the full-TMPDIR check did not run"
fi
rm -f "$R503/gh_private.full"

echo
echo "=== Summary ==="
echo "  PASS: $PASS"
echo "  FAIL: $FAIL"
[[ "$FAIL" -gt 0 ]] && exit 1
exit 0
