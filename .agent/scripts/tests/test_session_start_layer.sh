#!/usr/bin/env bash
# .agent/scripts/tests/test_session_start_layer.sh
# Tests for .claude/hooks/session_start_project_layer.sh (#317, #265 PR 3).
#
# Two concerns:
#
# 1. Heading drift. The hook renders the workspace layer from a PINNED list
#    of AGENTS.md headings. A rename or deletion upstream would otherwise
#    produce a silently empty layer -- the session would look normal and
#    simply carry no rules. For every pinned heading this asserts that it
#    exists verbatim in AGENTS.md, that the extracted section is non-empty,
#    and that extraction STOPS at the next same-level heading rather than
#    swallowing the rest of the file.
#
# 2. The silent / inject branches. This is the hermetic proxy for the live
#    acceptance test (plan review finding 13): the hook is driven directly
#    with a synthetic registry and a {"cwd": ...} payload, so both branches
#    are covered without a live `claude` session. What only a live session
#    can prove -- that Claude Code actually splices this stdout into context
#    -- stays in the acceptance test.
#
# Hermetic: one `mktemp -d` sandbox, which honours TMPDIR; HOME redirected, no
# network, no gh.
#
# Run: bash .agent/scripts/tests/test_session_start_layer.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
HOOK="$WS_ROOT/.claude/hooks/session_start_project_layer.sh"
AGENTS_MD="$WS_ROOT/AGENTS.md"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

for req in "$HOOK" "$AGENTS_MD"; do
    [[ -f "$req" ]] || { echo "FATAL: missing $req" >&2; exit 1; }
done
command -v jq >/dev/null 2>&1 || { echo "FATAL: jq is required" >&2; exit 1; }

# The hook prints resolved paths, so resolve the sandbox path too (TMPDIR can
# go through a symlink). mktemp is checked on its own line: `cd ""` succeeds
# and stays put, so in one nested command a failed mktemp would leave SANDBOX
# set to the current directory, which the trap deletes.
SANDBOX="$(mktemp -d)" || { echo "FATAL: mktemp failed" >&2; exit 1; }
SANDBOX="$(cd "$SANDBOX" && pwd -P)" || exit 1
trap 'rm -rf "$SANDBOX"' EXIT

# ------------------------------------------------------- heading drift ---
# The pinned list is read back out of the hook itself, so the test cannot
# drift from the renderer: adding a heading there adds a case here.
mapfile -t HEADINGS < <(
    awk '/^WORKSPACE_SECTIONS=\(/ {inside=1; next}
         inside && /^\)/ {exit}
         inside {gsub(/^[[:space:]]*"/, ""); gsub(/"[[:space:]]*$/, ""); print}
    ' "$HOOK"
)

if [[ "${#HEADINGS[@]}" -gt 0 ]]; then
    pass "read ${#HEADINGS[@]} pinned headings out of the hook"
else
    fail "could not read WORKSPACE_SECTIONS out of the hook -- the array's shape changed"
fi

# Same extractor the hook uses, kept in lockstep deliberately: if the hook's
# extraction changes, this test's expectations must be revisited with it.
extract_section() {  # <file> <heading>
    awk -v want="## $2" '
        $0 == want { inside = 1; print; next }
        inside && /^## / { exit }
        inside { print }
    ' "$1"
}

for h in "${HEADINGS[@]}"; do
    # (a) the heading exists verbatim
    if grep -qxF "## $h" "$AGENTS_MD"; then
        pass "heading exists verbatim in AGENTS.md: ## $h"
    else
        fail "PINNED HEADING MISSING from AGENTS.md: ## $h -- renaming a section without updating the hook empties the workspace layer"
        continue
    fi

    body="$(extract_section "$AGENTS_MD" "$h")"

    # (b) the extracted section has content beyond its own heading line
    lines=$(wc -l <<< "$body")
    content=$(grep -vcE '^[[:space:]]*$' <<< "$body")
    if [[ "$lines" -gt 1 && "$content" -gt 1 ]]; then
        pass "section is non-empty: ## $h ($((content - 1)) content lines)"
    else
        fail "section '## $h' extracted empty -- the heading exists but has no body"
    fi

    # (c) extraction stops at the next same-level heading
    other_h2=$(grep -cE '^## ' <<< "$body")
    if [[ "$other_h2" -eq 1 ]]; then
        pass "extraction stops at the next '## ' heading: ## $h"
    else
        fail "section '## $h' swallowed $((other_h2 - 1)) further '## ' heading(s) -- the extractor is not bounded"
    fi
done

# A negative control: the extractor must return nothing for a heading that
# is not in the file, so case (b) above can actually fail when it should.
if [[ -z "$(extract_section "$AGENTS_MD" "No Such Heading Anywhere")" ]]; then
    pass "extractor returns nothing for an absent heading (negative control)"
else
    fail "extractor returned content for an absent heading -- case (b) cannot fail"
fi

# --------------------------------------------- silent / inject branches ---
# A sandbox workspace copy with its own registry, a registered project root,
# and an unrelated repo. The hook is invoked by absolute path with a
# {"cwd": ...} payload, exactly as Claude Code would.
WSC="$SANDBOX/ws"
mkdir -p "$WSC/.claude/hooks" "$WSC/.agent/scripts"
cp "$HOOK" "$WSC/.claude/hooks/"
cp "$WS_ROOT/.agent/scripts/_project_registry.sh" "$WS_ROOT/.agent/scripts/skill_prefix.sh" \
    "$WS_ROOT/.agent/scripts/_status_line_scope.sh" "$WS_ROOT/.agent/scripts/agent_status.sh" "$WSC/.agent/scripts/"
cp "$WS_ROOT/.agent/status_line_instructions.md" "$WSC/.agent/"
cp -r "$WS_ROOT/.agent/project_types" "$WSC/.agent/"
cp "$AGENTS_MD" "$WSC/AGENTS.md"

PROOT="$SANDBOX/demo"
mkdir -p "$PROOT/.agent"
echo "demo single_project $PROOT" > "$WSC/.agent/projects.local"

OUTSIDE="$SANDBOX/unrelated"
mkdir -p "$OUTSIDE"

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude"

run_hook() {  # <cwd>
    HOME="$FAKE_HOME" bash "$WSC/.claude/hooks/session_start_project_layer.sh" \
        <<< "$(jq -n --arg cwd "$1" '{hook_event_name: "SessionStart", cwd: $cwd}')" 2>&1
}

out=$(run_hook "$OUTSIDE"); rc=$?
if [[ "$rc" -eq 0 && -z "$out" ]]; then
    pass "unrelated repo: silent (no output, exit 0)"
else
    fail "unrelated repo produced output (rc=$rc out=${out:0:200})"
fi

out=$(run_hook "$WSC"); rc=$?
if [[ "$rc" -eq 0 && -z "$out" ]]; then
    pass "workspace checkout itself: silent (its own layer already loads)"
else
    fail "workspace checkout produced output (rc=$rc out=${out:0:200})"
fi

out=$(run_hook "$PROOT"); rc=$?
if [[ "$rc" -ne 0 ]]; then
    fail "registered root: hook exited $rc"
else
    ok=1
    # shellcheck disable=SC2088  # these are literal strings to find in the
    # hook's output, not paths this script expands
    for want in \
        "agent_workspace session layer" \
        "Project: demo" \
        "Project root: $PROOT" \
        "--- Workspace root ---" \
        "~/.claude/agent-workspace-root" \
        "relative to" \
        "Workspace rules (rendered from AGENTS.md)" \
        "## Boundaries" \
        "## Quality Standard" \
        "--- Project layer: demo ---" \
        "adapter\" --project demo build" \
        "end agent_workspace session layer"
    do
        [[ "$out" == *"$want"* ]] || { fail "registered root: layer is missing '$want'"; ok=0; }
    done
    [[ "$ok" -eq 1 ]] && pass "registered root: both layers printed, with the workspace-root idiom"
fi

# A cwd deeper inside the root injects the same way (ancestor match).
mkdir -p "$PROOT/src/deep"
out=$(run_hook "$PROOT/src/deep")
[[ "$out" == *"Project: demo"* ]] \
    && pass "a cwd deep inside a registered root injects the layer" \
    || fail "deep cwd did not inject"

# The idiom line must come BEFORE the workspace rules it qualifies --
# otherwise a reader meets bare `.agent/scripts/` paths first.
idiom_at=$(grep -n -- "--- Workspace root ---" <<< "$out" | head -n1 | cut -d: -f1)
rules_at=$(grep -n "Workspace rules (rendered from AGENTS.md)" <<< "$out" | head -n1 | cut -d: -f1)
if [[ -n "$idiom_at" && -n "$rules_at" && "$idiom_at" -lt "$rules_at" ]]; then
    pass "the workspace-root idiom precedes the rendered workspace rules"
else
    fail "the workspace-root idiom does not precede the workspace rules (idiom=$idiom_at rules=$rules_at)"
fi

# The rules name knowledge files as well as scripts by workspace-relative path,
# and a project can have its own `.agent/` folder (the demo project does), so
# the idiom must cover all of `.agent/` and say whose folder is meant.
flat=$(tr '\n' ' ' <<< "$out")
# shellcheck disable=SC2016  # literal backticks to find in the hook's output
if [[ "$flat" == *'In the workspace rules below, every path written as `.agent/...`'*"relative to the WORKSPACE ROOT ($WSC)"*'even if the project has an `.agent/` folder of its own'* ]]; then
    pass "the idiom covers every .agent/ path in the rules and names the workspace's folder"
else
    fail "the idiom does not cover every .agent/ path in the rules, or does not say whose .agent/ folder is meant"
fi

# The project's own agent guide is included verbatim when it exists.
printf '# demo conventions\nAlways run the demo linter.\n' > "$PROOT/.agent/CLAUDE.md"
out=$(run_hook "$PROOT")
if [[ "$out" == *"Always run the demo linter."* && "$out" == *"demo's own agent guide"* ]]; then
    pass "the project's own .agent/CLAUDE.md is included verbatim"
else
    fail "the project's own .agent/CLAUDE.md was not included"
fi

# No KEY=value line a script could be tempted to parse (ADR-0016: hook
# stdout is context text, never environment).
if grep -qE '^(WORKTREE_TYPE|PROJECT|AGENT_WORKSPACE_ROOT)=' <<< "$out"; then
    fail "the layer prints a script-parseable KEY=value line -- hook stdout is not environment"
else
    pass "the layer prints no script-parseable KEY=value lines"
fi

# A malformed payload must not break a session.
out=$(HOME="$FAKE_HOME" bash "$WSC/.claude/hooks/session_start_project_layer.sh" <<< 'not json' 2>&1); rc=$?
[[ "$rc" -eq 0 ]] && pass "a malformed payload still exits 0 (never blocks a session start)" \
    || fail "a malformed payload exited $rc"

# ------------------------------------------------- project guide cap ---
# Round 1 suggestion: the project's own guide was cat'ed unbounded into every
# session under this root, on top of the rendered AGENTS.md sections.
python3 - "$PROOT/.agent/CLAUDE.md" <<'PYEOF'
import sys
open(sys.argv[1], "w").write("# big\n" + ("x" * 40 + "\n") * 800)
PYEOF
out=$(run_hook "$PROOT")
layer_bytes=$(wc -c <<< "$out")
if [[ "$out" == *"truncated"* && "$layer_bytes" -lt 40000 ]]; then
    pass "an oversized project guide is truncated with a note ($layer_bytes bytes of layer)"
else
    fail "oversized project guide not capped ($layer_bytes bytes, truncation note: $([[ "$out" == *truncated* ]] && echo yes || echo no))"
fi
[[ "$out" == *"end agent_workspace session layer"* ]] \
    && pass "the layer still closes cleanly after truncation" \
    || fail "the layer did not close after truncation"

# A small guide is still included whole, uncut.
printf '# demo conventions\nAlways run the demo linter.\n' > "$PROOT/.agent/CLAUDE.md"
out=$(run_hook "$PROOT")
[[ "$out" == *"Always run the demo linter."* && "$out" != *"truncated"* ]] \
    && pass "a small project guide is included whole, with no truncation note" \
    || fail "a small project guide was truncated"

# The workspace-root section must not claim the cwd is "not the workspace
# checkout" -- false for a project registered at projects/<name> INSIDE the
# workspace tree. It should contrast the two paths instead.
[[ "$out" != *"cwd is NOT the workspace checkout"* ]] \
    && pass "the layer makes no false claim about the cwd not being the workspace" \
    || fail "the layer still claims the cwd is not the workspace checkout"
[[ "$out" == *"2>/dev/null || echo ."* ]] \
    && pass "the layer's idiom carries the || echo . fallback" \
    || fail "the layer's idiom omits the fallback"

# ------------------------------------ how workspace skills are named ---
# ADR-0018 (#345, #446): the header tells the model which name to invoke.
# The plugin is enabled once, at user scope, so a root outside the
# workspace checkout, and a git repository nested in one, get the plugin's
# namespaced names; a root inside the workspace checkout's own git tree
# (a root registered inside the workspace tree) loads the bare skills by walk-up and also lists the
# plugin's copy (accepted by the owner, 2026-11-12), and is told so.
out=$(run_hook "$PROOT")
[[ "$out" == *"namespaced /agent-workspace:<skill>"* && "$out" == *"invoke"*"the agent-workspace: form"* ]] \
    && pass "a project root outside the workspace is told workspace skills are /agent-workspace:<skill>" \
    || fail "the namespaced-skills note is missing for a project root outside the workspace"
[[ "$out" == *"user-tier plugin is not installed (run the workspace's"*"user_tier_install.sh), or this project sets it to false"* ]] \
    && pass "...and what an empty list means: the user-tier plugin not installed, or the project's own opt-out" \
    || fail "the namespaced note does not say what a missing plugin means (out=$(grep -A8 '^Workspace skills' <<< "$out"))"
[[ "$out" != *"not enabled for this root"* ]] \
    && pass "...and no longer speaks of a per-root enable" \
    || fail "the header still speaks of a per-root enable"
# The rule is applied to the session's cwd, not the registered root: a git
# repository nested in the root (a package repo) is its own project root,
# and the user-scope plugin reaches it.
mkdir -p "$PROOT/src/pkg"
git -C "$PROOT/src/pkg" init -q
nested_out=$(run_hook "$PROOT/src/pkg")
[[ "$nested_out" == *"namespaced /agent-workspace:<skill>"* && "$nested_out" != *"no rule says"* ]] \
    && pass "a session in a git repo nested in a root is told the skills are /agent-workspace:<skill>" \
    || fail "nested repo got the wrong skill-naming note (out=$(grep -A1 '^Workspace skills' <<< "$nested_out"))"
# A worktree in a root's worktrees= directory outside its hosting dir (here
# under the workspace) is that root's: the hook gives it the project layer,
# not silence.
WTD="$WSC/worktrees/project/demo"
mkdir -p "$WTD/issue-demo-1"
cp "$WSC/.agent/projects.local" "$SANDBOX/projects.local.saved"
echo "demo single_project $PROOT worktrees=$WTD" > "$WSC/.agent/projects.local"
wt_out=$(run_hook "$WTD/issue-demo-1")
[[ "$wt_out" == *"Project: demo (type: single_project)"* && "$wt_out" == *"Project root: $PROOT"* ]] \
    && pass "a session in a root's worktrees= directory outside its hosting dir gets that root's layer" \
    || fail "worktrees= session got no project layer (out=${wt_out:0:300})"
mv "$SANDBOX/projects.local.saved" "$WSC/.agent/projects.local"
rm -rf "${WSC:?}/worktrees"

# The failure path (skill_prefix.sh exits 1 only for a cwd that is not a
# directory) runs skill_prefix.sh once, taking the reason from that same
# run (it used to run the script a second time for its stderr). A stand-in
# that fails with a reason exercises it.
SPS="$WSC/.agent/scripts/skill_prefix.sh"
mv "$SPS" "$WSC/.agent/scripts/skill_prefix.real.sh"
printf '#!/usr/bin/env bash\necho x >> "%s"\necho "skill_prefix: a stand-in reason" >&2\nexit 1\n' "$SANDBOX/sp-calls" > "$SPS"
: > "$SANDBOX/sp-calls"
nested_out=$(run_hook "$PROOT/src/pkg")
[[ "$(wc -l < "$SANDBOX/sp-calls")" -eq 1 && "$nested_out" == *"Workspace skills: no rule says how they are named in this session."*"a stand-in reason"* ]] \
    && pass "the hook runs skill_prefix.sh once on its failure path and still prints the reason" \
    || fail "skill_prefix.sh ran $(wc -l < "$SANDBOX/sp-calls") times on the failure path (out=$(grep -A1 '^Workspace skills' <<< "$nested_out"))"
mv "$WSC/.agent/scripts/skill_prefix.real.sh" "$SPS"
rm -f "$SANDBOX/sp-calls"
rm -rf "${PROOT:?}/src"
note_at=$(grep -n "^Workspace skills:" <<< "$out" | head -n1 | cut -d: -f1)
rules_at=$(grep -n "Workspace rules (rendered from AGENTS.md)" <<< "$out" | head -n1 | cut -d: -f1)
[[ -n "$note_at" && -n "$rules_at" && "$note_at" -lt "$rules_at" ]] \
    && pass "the skill-naming note is in the header, before the rendered rules" \
    || fail "the skill-naming note is not in the header (note=$note_at rules=$rules_at)"

git -C "$WSC" init -q
mkdir -p "$WSC/projects/inner"
printf 'demo single_project %s\ninner single_project %s\n' "$PROOT" "$WSC/projects/inner" > "$WSC/.agent/projects.local"
out=$(run_hook "$WSC/projects/inner")
[[ "$out" == *"Project: inner"* && "$out" == *"load under their bare names"* \
   && "$out" == *"also lists each of them as"*"/agent-workspace:<skill> (the user-scope plugin); both names run the same"*"skill. Use the bare name."* \
   && "$out" != *"namespaced /agent-workspace:<skill>"* ]] \
    && pass "a root inside the workspace checkout's own git tree is told the skills are bare, and that both names are listed" \
    || fail "a workspace-toplevel root got the wrong skill-naming note (out=$(grep -A4 '^Workspace skills' <<< "$out"))"
# A registered root that IS the toplevel of the workspace's repository (a
# worktree of it) lists each skill once: no doubling line.
g() { git -c user.name=t -c user.email=t@t "$@"; }
g -C "$WSC" commit -q --allow-empty -m init
g -C "$WSC" worktree add -q "$SANDBOX/ws-wt" 2>/dev/null
printf 'demo single_project %s\nwswt single_project %s\n' "$PROOT" "$SANDBOX/ws-wt" > "$WSC/.agent/projects.local"
out=$(run_hook "$SANDBOX/ws-wt")
[[ "$out" == *"Project: wswt"* && "$out" == *"load under their bare names"* && "$out" != *"also lists each of them"* ]] \
    && pass "a root at the toplevel of a worktree of the workspace is told bare, with no doubling line" \
    || fail "the worktree-toplevel root got the wrong note (out=$(grep -A4 '^Workspace skills' <<< "$out"))"
printf 'demo single_project %s\ninner single_project %s\n' "$PROOT" "$WSC/projects/inner" > "$WSC/.agent/projects.local"

# Through a symlinked path the toplevel comparison still holds (pwd -P).
ln -s "$WSC" "$SANDBOX/ws-link"
printf 'inner single_project %s\n' "$SANDBOX/ws-link/projects/inner" > "$WSC/.agent/projects.local"
out=$(run_hook "$SANDBOX/ws-link/projects/inner")
[[ "$out" == *"load under their bare names"* ]] \
    && pass "a workspace-toplevel root registered through a symlinked path is still recognised" \
    || fail "the symlinked workspace-toplevel root got the namespaced note"

# ------------------------------------- the optional status line (#649) ---
# The fake home has had no opt-in file so far, so every case above is the
# machine without it (the workspace-checkout case keeps its meaning: silent).
# With the opt-in file and text=on, the status line block follows the
# layer under a registered root, is all that is printed in the workspace
# checkout, and is never printed elsewhere; with text=off or held every place
# prints exactly what it printed without the file.
OPT_IN="$FAKE_HOME/.claude/agent-workspace-status-line"
AS_PATH="$WSC/.agent/scripts/agent_status.sh"
WTD="$WSC/worktrees/project/demo"
mkdir -p "$WTD/issue-demo-1" "$WSC/worktrees/workspace/issue-workspace-1"
echo "demo single_project $PROOT worktrees=$WTD" > "$WSC/.agent/projects.local"
places=("$WSC" "$WSC/worktrees/workspace/issue-workspace-1" "$PROOT" "$WTD/issue-demo-1" "$OUTSIDE")
declare -A before=()
for p in "${places[@]}"; do before["$p"]="$(run_hook "$p")"; done
# The record the installer writes for the user's own statusLine: no
# statusline_command= key, so the hook makes no file test.
write_opt_in() {  # <text on|off|held> [agent_status path] [statusline ours|yours|other]
    printf 'checkout=%s\nagent_status=%s\ntext=%s\nstatusline=%s\nallow=Bash(%s:*)\nallow=Bash(%s)\n' \
        "$WSC" "${2:-$AS_PATH}" "$1" "${3:-yours}" "${2:-$AS_PATH}" "${2:-$AS_PATH}" > "$OPT_IN"
}

# text=held (the installer's record when statusLine names a checkout no
# longer on disk, so nothing draws the line) prints no text either.
for t in off held; do
    write_opt_in "$t"
    same=1
    for p in "${places[@]}"; do
        [[ "$(run_hook "$p")" == "${before["$p"]}" ]] || { same=0; fail "text=$t changed the output at ${p#"$SANDBOX"/}"; }
    done
    [[ "$same" -eq 1 ]] && pass "text=$t: every place prints exactly what it printed without the opt-in"
done

write_opt_in on
out=$(run_hook "$WSC"); rc=$?
[[ "$rc" -eq 0 && "$out" == "=== agent_workspace status line (opt-in on this machine) ==="* \
   && "$out" == *"=== end status line ===" && "$out" != *"session layer"* && "$out" != *"Workspace rules"* ]] \
    && pass "opted in, workspace checkout: the status line block only, no session layer" \
    || fail "opted in, workspace checkout (rc=$rc out=${out:0:300})"
block="$out"
out=$(run_hook "$WSC/worktrees/workspace/issue-workspace-1")
[[ "$out" == "$block" ]] && pass "opted in, a workspace worktree under the checkout: the same block only" \
    || fail "opted in, workspace worktree (out=${out:0:300})"
[[ "$block" == *"    $AS_PATH \"<the work, in plain words>\" \"<the state>\""* && "$block" == *"\`$AS_PATH --show\`"* && "$block" != *"{{"* ]] \
    && pass "the recorded agent_status.sh path is put into the text, everywhere it is named" \
    || fail "the path was not substituted (block=${block:0:400})"
n_lines=$(wc -l <<< "$block")
[[ "$n_lines" -le 30 ]] && pass "the block is $n_lines lines, within the 30-line cap" || fail "the block is $n_lines lines, over the 30-line cap"
grep -qE '^[A-Za-z_][A-Za-z0-9_]*=' <<< "$block" \
    && fail "the block prints a KEY=value line (ADR-0016 decision 8)" \
    || pass "the block prints no KEY=value line (ADR-0016 decision 8)"
[[ "$(sed "s|$AS_PATH|{{AGENT_STATUS}}|g" <<< "$block")" == "$(cat "$WSC/.agent/status_line_instructions.md")" ]] \
    && pass "the block is the shipped text file, with only the path put in" \
    || fail "the block differs from the shipped text beyond the path"

for p in "$PROOT" "$WTD/issue-demo-1"; do
    out=$(run_hook "$p")
    end_at=$(grep -n "=== end agent_workspace session layer ===" <<< "$out" | cut -d: -f1)
    sl_at=$(grep -n "=== agent_workspace status line" <<< "$out" | cut -d: -f1)
    [[ "$out" == "${before["$p"]}"$'\n'"$block" && "$(grep -c "=== agent_workspace status line" <<< "$out")" -eq 1 \
       && -n "$end_at" && -n "$sl_at" && "$sl_at" -gt "$end_at" ]] \
        && pass "opted in, ${p#"$SANDBOX"/}: the layer as before, then the block once, after the layer's end line" \
        || fail "opted in, ${p#"$SANDBOX"/} (end=$end_at block=$sl_at)"
done
out=$(run_hook "$OUTSIDE"); rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "opted in, unrelated folder: still silent" || fail "opted in, unrelated folder printed (${out:0:200})"

# The text follows whether the statusLine draws right now: when the record
# names the status_line_command.sh the statusLine runs, the block is
# printed only while that is an executable file (one file test).
SLC="$SANDBOX/sl-cmd/status_line_command.sh"
mkdir -p "$(dirname "$SLC")"
printf '#!/bin/sh\n' > "$SLC"; chmod +x "$SLC"
write_opt_in on "$AS_PATH" ours
printf 'statusline_command=%s\n' "$SLC" >> "$OPT_IN"
[[ "$(run_hook "$WSC")" == "$block" ]] && pass "the recorded statusLine command is an executable file: the block is printed" \
    || fail "recorded statusLine command executable: block not printed"
chmod -x "$SLC"
out=$(run_hook "$WSC"); rc=$?
same=1
for p in "${places[@]}"; do
    [[ "$(run_hook "$p")" == "${before["$p"]}" ]] || same=0
done
[[ "$rc" -eq 0 && -z "$out" && "$same" -eq 1 ]] && pass "the recorded statusLine command is not executable now: no block anywhere" \
    || fail "recorded statusLine command not executable (out=${out:0:200})"
rm -f "$SLC"
out=$(run_hook "$WSC")
[[ -z "$out" ]] && pass "the recorded statusLine command is gone now: no block" || fail "recorded statusLine command gone (out=${out:0:200})"
# A record with no statusline_command= is the user's own statusLine only
# when it says statusline=yours; an ours or other record without the key
# (written by an earlier build of this branch) names nothing to test, so
# nothing is known to draw the line and no block is printed.
for k in ours other; do
    write_opt_in on "$AS_PATH" "$k"
    same=1
    for p in "${places[@]}"; do
        [[ "$(run_hook "$p")" == "${before["$p"]}" ]] || same=0
    done
    [[ "$same" -eq 1 ]] && pass "statusline=$k with no statusline_command=: no block anywhere" \
        || fail "statusline=$k with no statusline_command= printed the block"
done
write_opt_in on

# Off a registered root, the block follows the one scope function
# (status_line_in_scope), as the draw scripts and agent_status.sh do: a
# plain subfolder of the checkout prints it, a folder that does not exist
# or is outside prints nothing, and a registry that does not parse leaves
# the checkout in scope (it needs no registry) and the root out of it.
out=$(run_hook "$WSC/.agent")
[[ "$out" == "$block" ]] && pass "opted in, a plain subfolder of the checkout: the block only" \
    || fail "opted in, a subfolder of the checkout (out=${out:0:200})"
out=$(run_hook "$SANDBOX/no-such-dir"); rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "opted in, a cwd that does not exist: silent, exit 0" \
    || fail "opted in, a missing cwd (rc=$rc out=${out:0:200})"
cp "$WSC/.agent/projects.local" "$SANDBOX/reg.saved"
echo 'bad!name single_project /x' > "$WSC/.agent/projects.local"
out=$(run_hook "$WSC"); rc=$?
out2=$(run_hook "$PROOT"); rc2=$?
[[ "$rc" -eq 0 && "$out" == "$block" && "$rc2" -eq 0 && -z "$out2" ]] \
    && pass "opted in, a registry that does not parse: the checkout still gets the block, the root nothing" \
    || fail "opted in, a broken registry (rc=$rc out=${out:0:120} rc2=$rc2 out2=${out2:0:120})"
mv "$SANDBOX/reg.saved" "$WSC/.agent/projects.local"

# A recorded path that is not an executable file, or not a literal path:
# no block.
chmod -x "$AS_PATH"
[[ -z "$(run_hook "$WSC")" && "$(run_hook "$PROOT")" == "${before["$PROOT"]}" ]] \
    && pass "a recorded agent_status.sh that is not executable: no block" || fail "block printed for a non-executable path"
chmod +x "$AS_PATH"
mkdir -p "$SANDBOX/odd path"; cp "$AS_PATH" "$SANDBOX/odd path/agent_status.sh"
write_opt_in on "$SANDBOX/odd path/agent_status.sh"
[[ -z "$(run_hook "$WSC")" ]] && pass "a recorded path with a space: no block" || fail "block printed for a path with a space"
write_opt_in on

# The opt-in file unreadable: no block, exit 0, the layer unchanged.
chmod 000 "$OPT_IN"
out=$(run_hook "$WSC"); rc=$?
out2=$(run_hook "$PROOT"); rc2=$?
[[ "$rc" -eq 0 && "$rc2" -eq 0 && -z "$out" && "$out2" == "${before["$PROOT"]}" ]] \
    && pass "an unreadable opt-in file: exit 0, no block, the layer as before" \
    || fail "unreadable opt-in file (rc=$rc rc2=$rc2 out=${out:0:200})"
chmod 600 "$OPT_IN"
rm -f "$OPT_IN"

echo ""
echo "test_session_start_layer: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
