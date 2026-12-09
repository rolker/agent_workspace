#!/usr/bin/env bash
# .agent/scripts/tests/test_user_tier_guard.sh
# Enforces the user-tier rule (#317, #265 PR 3, ADR-0016): every entry in
# .agent/user_tier_scripts.txt is inert outside the workspace checkout and
# outside every registered project root.
#
# Two layers:
#   1. Static — each manifest entry either calls registry_require_root, or
#      carries a `# user-tier: inert` marker, or a
#      `# user-tier: guarded-by:<script>` marker naming an entry that does.
#      An ungoverned entry fails here, so adding a row to the manifest
#      without governing the script cannot pass silently.
#   2. Behavioural — each non-inert entry is run from a sandbox git repo
#      that is registered nowhere, with HOME redirected. Scripts must
#      refuse; the promoted hook must write no log line. The guard fires
#      before any gh/git/network call, so this needs no `gh` auth and no
#      network.
#   3. The optional status line (issue 649), which is not in the manifest:
#      its allow-rules and `statusLine` come from the installer's opt-in.
#      With the opt-in file present in the sandbox home, the SessionStart
#      hook, agent_status.sh, status_line_lines.sh and
#      status_line_command.sh, run from the unregistered repo, print
#      nothing on stdout and write nothing; agent_status.sh, with no
#      session folder recorded, exits 1 and says on stderr to cd back. The SessionStart hook's one branch (it
#      prints the status line text in the workspace checkout and under
#      registered roots on an opted-in machine) keeps the same rule.
#
# Hermetic: HOME, the workspace copy, and the registry all live under one
# `mktemp -d` sandbox, which honours TMPDIR.
# The real ~/.claude is never read or written.
#
# Run: bash .agent/scripts/tests/test_user_tier_guard.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
MANIFEST="$WS_ROOT/.agent/user_tier_scripts.txt"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if ! command -v jq >/dev/null 2>&1; then
    echo "FATAL: jq is required (the promoted hooks need it too)" >&2
    exit 1
fi
if [[ ! -f "$MANIFEST" ]]; then
    echo "FATAL: manifest not found at $MANIFEST" >&2
    exit 1
fi

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

# ------------------------------------------------------------- manifest ---
ENTRIES=()
while IFS= read -r line; do
    line="${line%%#*}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" ]] && continue
    ENTRIES+=("$line")
done < "$MANIFEST"

[[ "${#ENTRIES[@]}" -gt 0 ]] && pass "manifest lists ${#ENTRIES[@]} entries" \
    || fail "manifest is empty"

# --------------------------------------------------------- static layer ---
# marker_of <abs path> -- prints "guard", "inert", "guarded-by:<name>", or "none"
# Markers are checked before the guard call so that an inert file whose
# marker text merely NAMES registry_require_root isn't misread as guarded.
# The guard pattern deliberately requires a real call (a non-comment line),
# not a mention in prose.
marker_of() {
    local f="$1" gb
    if grep -q '^# user-tier: inert' "$f"; then echo "inert"; return; fi
    gb=$(grep -o '^# user-tier: guarded-by:[A-Za-z0-9._-]*' "$f" | head -n1)
    if [[ -n "$gb" ]]; then echo "guarded-by:${gb##*:}"; return; fi
    if grep -qE '^[[:space:]]*registry_require_root[[:space:]]' "$f"; then echo "guard"; return; fi
    echo "none"
}

NONINERT=()
for rel in "${ENTRIES[@]}"; do
    abs="$WS_ROOT/$rel"
    if [[ ! -f "$abs" ]]; then
        fail "manifest entry does not exist: $rel"
        continue
    fi
    m=$(marker_of "$abs")
    case "$m" in
        guard)
            pass "governed (registry_require_root): $rel"
            NONINERT+=("$rel")
            ;;
        inert)
            pass "governed (inert marker): $rel"
            ;;
        guarded-by:*)
            target="${m#guarded-by:}"
            if [[ -f "$WS_ROOT/.agent/scripts/$target" ]] \
               && grep -qE '^[[:space:]]*registry_require_root[[:space:]]' "$WS_ROOT/.agent/scripts/$target"; then
                pass "governed (delegates to guarded $target): $rel"
            else
                fail "$rel delegates to $target, which has no registry_require_root call"
            fi
            ;;
        *)
            fail "UNGOVERNED user-tier entry: $rel has neither a registry_require_root call nor a '# user-tier:' marker"
            ;;
    esac
done

# The guard must precede the first gh/git invocation, or the refusal path
# has already touched something.
for rel in "${NONINERT[@]}"; do
    abs="$WS_ROOT/$rel"
    guard_line=$(grep -nE '^[[:space:]]*registry_require_root[[:space:]]' "$abs" | head -n1 | cut -d: -f1)
    # An allowlist of calls that actually touch a repo or the network,
    # rather than a denylist of everything named gh/git -- the latter trips
    # on prose ("must run from within a git repository") and on the
    # read-only `git rev-parse` / `git worktree list` location queries that
    # several of these scripts must run to compute the very root the guard
    # is then called with.
    #
    # Matched anywhere on the line (start, inside $( ), after a pipe, as an
    # assignment's right-hand side), so cross_model_review.sh's
    # `$(gh pr view ...)` -- the call that actually escaped an earlier
    # version of this check -- is caught.
    first_call=$(grep -nE '(^|[^[:alnum:]_.-])(gh[[:space:]]+(pr|issue|api|repo|run|release|label|auth)|git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(push|commit|merge|rebase|fetch|pull|checkout|switch|branch|tag|clone|worktree[[:space:]]+(add|remove)))[[:space:]]' "$abs" \
        | grep -vE ':[[:space:]]*#' | head -n1 | cut -d: -f1)
    if [[ -z "$first_call" || "$guard_line" -lt "$first_call" ]]; then
        pass "guard precedes the first gh/git call: $rel"
    else
        fail "$rel calls gh/git at line $first_call, before its guard at line $guard_line"
    fi
done

# ---------------------------------------------------- behavioural layer ---
# A workspace copy whose registry is empty, plus an unrelated git repo that
# is registered nowhere. Anything run from the unrelated repo must be inert.
WSC="$SANDBOX/ws"
mkdir -p "$WSC"
cp -r "$WS_ROOT/.agent" "$WSC/.agent"
cp -r "$WS_ROOT/.claude" "$WSC/.claude"
git -C "$WSC" init -q -b main
: > "$WSC/.agent/projects.local"

OUTSIDE="$SANDBOX/unrelated"
mkdir -p "$OUTSIDE"
git -C "$OUTSIDE" init -q -b main
git -C "$OUTSIDE" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude"

# --- scripts refuse ---
# Each script is driven with an invocation that WOULD do real work, not
# --help: the rule is that the guard fires before any repo-affecting
# action, and a usage dump is not one. A missing guard would let these
# reach git/gh, so a regression is loud rather than silent.
probe_args() {  # <manifest path> -- prints the argv for a real invocation
    case "$1" in
        *worktree_create.sh)    echo "--issue 1 --type workspace" ;;
        *worktree_enter.sh)     echo "--issue 1 --type workspace --print-path" ;;
        *worktree_remove.sh)    echo "--issue 1 --type workspace --force" ;;
        *worktree_list.sh)      echo "" ;;
        *merge_pr.sh)           echo "--pr 1" ;;
        *gh_create_pr.sh)       echo "--title t --body b" ;;
        *gh_create_issue.sh)    echo "--title t --body b" ;;
        *fetch_pr_reviews.sh)   echo "--pr 1" ;;
        *cross_model_review.sh) echo "--pr 1 --no-progress" ;;
        *build.sh|*test.sh)     echo "" ;;
        */adapter)              echo "build" ;;
        *project_setting.sh)    echo "set demo build=make" ;;
        *private_folder.sh)     echo "add topic example-topic" ;;
        *) return 1 ;;
    esac
}

for rel in "${NONINERT[@]}"; do
    [[ "$rel" == .claude/hooks/* ]] && continue
    abs="$WSC/$rel"
    if ! args=$(probe_args "$rel"); then
        fail "no probe invocation defined for the new manifest entry $rel -- add one to probe_args()"
        continue
    fi
    # shellcheck disable=SC2086  # $args is a deliberate word-split argv
    out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" AGENT_NAME=t AGENT_EMAIL=t@t \
        timeout 30 bash "$abs" $args 2>&1); rc=$?
    if [[ "$rc" -ne 0 && "$out" == *"refusing to run"* ]]; then
        pass "refuses from an unregistered repo: $rel"
    else
        fail "$rel did not refuse from an unregistered repo (rc=$rc out=${out:0:200})"
    fi
done

# --- hooks stay silent ---
hook_payload() {  # <cwd> <command>
    jq -n --arg cwd "$1" --arg cmd "$2" '{
        session_id: "t", tool_name: "Bash",
        tool_input: {command: $cmd, description: "t"},
        cwd: $cwd, permission_mode: "default"
    }'
}

LOG_HOOK="$WSC/.claude/hooks/log-tool-use.sh"

rm -f "$FAKE_HOME/.claude/tool-use-log.jsonl"
out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" bash "$LOG_HOOK" \
    <<< "$(hook_payload "$OUTSIDE" "ls")" 2>&1); rc=$?
if [[ "$rc" -eq 0 && ! -s "$FAKE_HOME/.claude/tool-use-log.jsonl" ]]; then
    pass "log-tool-use.sh: no log line from an unregistered repo"
else
    fail "log hook wrote a line outside a registered root (rc=$rc)"
fi

# --- and it still fires inside the workspace checkout ---
rm -f "$FAKE_HOME/.claude/tool-use-log.jsonl"
(cd "$WSC" && HOME="$FAKE_HOME" bash "$LOG_HOOK" \
    <<< "$(hook_payload "$WSC" "ls")" >/dev/null 2>&1)
[[ -s "$FAKE_HOME/.claude/tool-use-log.jsonl" ]] \
    && pass "log hook still logs inside the workspace checkout" \
    || fail "log hook wrote nothing inside the workspace checkout"

# --- and inside a registered project root ---
PROOT="$SANDBOX/registered"
mkdir -p "$PROOT"
git -C "$PROOT" init -q -b main
echo "demo single_project $PROOT" > "$WSC/.agent/projects.local"

rm -f "$FAKE_HOME/.claude/tool-use-log.jsonl"
(cd "$PROOT" && HOME="$FAKE_HOME" bash "$LOG_HOOK" \
    <<< "$(hook_payload "$PROOT" "ls")" >/dev/null 2>&1)
[[ -s "$FAKE_HOME/.claude/tool-use-log.jsonl" ]] \
    && pass "log hook logs inside a registered project root" \
    || fail "log hook did not log inside a registered project root"

# ------------------------------------------------- hooks fail CLOSED ---
# Round 1 suggestion: if the workspace root or the registry helper cannot be
# resolved (moved clone, deleted checkout), the guard block used to be
# skipped entirely and the hook acted anyway -- logging or blocking in a repo
# it could not prove it governs. It must now do nothing instead.
BROKEN="$SANDBOX/broken"
mkdir -p "$BROKEN/.claude/hooks"
cp "$WSC/.claude/hooks/log-tool-use.sh" "$BROKEN/.claude/hooks/"
# deliberately NO .agent/scripts/_project_registry.sh beside it

rm -f "$FAKE_HOME/.claude/tool-use-log.jsonl"
(cd "$WSC" && HOME="$FAKE_HOME" bash "$BROKEN/.claude/hooks/log-tool-use.sh" \
    <<< "$(hook_payload "$WSC" "ls")" >/dev/null 2>&1)
[[ ! -s "$FAKE_HOME/.claude/tool-use-log.jsonl" ]] \
    && pass "log hook fails closed (no log line) when the registry cannot be resolved" \
    || fail "log hook wrote a line with an unresolvable registry"

# ------------------------------------------- read-only location scripts ---
# session_root.sh and skill_prefix.sh carry the inert marker although they
# are executed, not sourced: they only read and print. Hold them to that --
# no repo-changing call in the source, and from an unregistered repo they
# leave the repo and HOME untouched: session_root.sh exits 1 with its own
# message, skill_prefix.sh answers the plugin's names (the plugin is
# enabled at user scope, so it reaches an unregistered repo too; #446).
for rel in .agent/scripts/session_root.sh .agent/scripts/skill_prefix.sh; do
    in_manifest=false
    for e in "${ENTRIES[@]}"; do [[ "$e" == "$rel" ]] && in_manifest=true; done
    [[ "$in_manifest" == true ]] && pass "manifest lists the read-only $rel" \
        || fail "the read-only $rel is not in the manifest"
    if grep -nE '(^|[^[:alnum:]_.-])(gh[[:space:]]+(pr|issue|api|repo|run|release|label|auth)|git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(push|commit|merge|rebase|fetch|pull|checkout|switch|branch|tag|clone|init|add|rm|mv|reset|worktree[[:space:]]+(add|remove)))[[:space:]]' "$WS_ROOT/$rel" \
        | grep -vE ':[[:space:]]*#' | grep -q .; then
        fail "$rel makes a gh or repo-changing git call, so it is not read-only"
    else
        pass "$rel makes no gh or repo-changing git call"
    fi
    home_before="$(find "$FAKE_HOME" | sort)"
    out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" timeout 30 bash "$WSC/$rel" 2>&1); rc=$?
    if [[ "$rel" == *skill_prefix.sh ]]; then
        want_ok=false
        [[ "$rc" -eq 0 && "$out" == "skill_prefix=agent-workspace:" ]] && want_ok=true
        what="answers agent-workspace:"
    else
        want_ok=false
        [[ "$rc" -eq 1 && "$out" == *"neither in the workspace checkout"* ]] && want_ok=true
        what="says it is outside every root"
    fi
    if [[ "$want_ok" == true \
          && -z "$(git -C "$OUTSIDE" status --porcelain --ignored)" && "$(find "$FAKE_HOME" | sort)" == "$home_before" ]]; then
        pass "$rel $what, changing nothing, from an unregistered repo"
    else
        fail "$rel from an unregistered repo (rc=$rc out=${out:0:200})"
    fi
done

# ------------------------------------- read-only onboarding scripts (#332) ---
# project_integration_audit.sh and registration_verify.sh carry the inert
# marker: they only read and print. Hold them to that -- no repo-changing
# git call and no gh call but the three that only read (gh repo view, gh
# issue list, gh pr list: project_integration_audit.sh --facts, #332 PR 4)
# in the source, and from an unregistered repo they exit 2 with their own
# message, leaving the repo and HOME untouched.
#
# gh_calls_not_read_only <file>: every gh call in <file> that is not one of
# those three, as "line: text". Each gh word is checked on its own, so one
# allowed call does not exempt the rest of its line. A gh word is a call
# when it stands in command position: first on the line, after ; & | ( `
# ! {, after a keyword that runs a command (then, do, if, command, exec,
# xargs, env, ...), or after a NAME=value prefix; a gh word inside a
# quoted message is not. It must be followed by exactly the subcommand,
# so a flag before it (gh -R o/r issue close) is refused, and so is a gh
# named by a variable ($GH, ${GH_BIN}), which cannot be checked. command
# -v gh only looks gh up and is not a call. Comment lines are skipped.
gh_calls_not_read_only() {
    awk '
        /^[[:space:]]*#/ { next }
        {
            s = $0
            gsub(/[;&|(`!]/, "& ", s)
            sub(/^[[:space:]]+/, "", s)
            n = split(s, w, /[[:space:]]+/)
            for (i = 1; i <= n; i++) {
                t = w[i]
                gsub(/^["\047]+|["\047]+$/, "", t)
                if (t != "gh" && t !~ /^\$\{?[A-Za-z_]*[Gg][Hh][A-Za-z0-9_]*\}?$/) continue
                p = (i > 1) ? w[i - 1] : ""
                if (!(i == 1 || p ~ /[;&|(`!{]$/ \
                      || p ~ /^(then|do|else|elif|if|while|until|command|exec|time|xargs|nohup|env|sudo|builtin)$/ \
                      || p ~ /^[A-Za-z_][A-Za-z0-9_]*=/)) continue
                a = w[i + 1]; b = w[i + 2]
                gsub(/^["\047]+|[)"\047;]+$/, "", a); gsub(/^["\047]+|[)"\047;]+$/, "", b)
                sub_cmd = a " " b
                if (t == "gh" && (sub_cmd == "repo view" || sub_cmd == "issue list" || sub_cmd == "pr list")) continue
                print NR ": " $0
                break
            }
        }' "$1"
}

# The matcher itself, on lines it must refuse and lines it must let pass.
GH_FIXTURE="$SANDBOX/gh_guard_fixture.sh"
cat > "$GH_FIXTURE" <<'FIXEOF'
gh issue close 1
gh -R o/r issue close 1
command gh issue close 1
"$GH" issue list
${GH_BIN} pr list
x="$(gh repo view o/r)"; gh issue close 1
gh issue list && gh pr merge 1
FOO=1 gh pr close 2
if gh api repos/o/r; then :; fi
out="$(gh issue list -R o/r --state all)" || rc=$?
gh repo view github.com/o/r --json name
! command -v gh >/dev/null 2>&1
fact issues unknown "gh is not installed"
echo "so gh can neither read nor open"
# gh issue close 1 in a comment
FIXEOF
gh_hits="$(gh_calls_not_read_only "$GH_FIXTURE" | cut -d: -f1 | paste -sd' ' -)"
if [[ "$gh_hits" == "1 2 3 4 5 6 7 8 9" ]]; then
    pass "the gh matcher refuses lines 1-9 of its fixture (flag before the subcommand, command gh, \$GH, a second call on an allowed line) and passes the rest"
else
    fail "the gh matcher refused fixture lines '$gh_hits', wanted '1 2 3 4 5 6 7 8 9'"
fi

for rel in .agent/scripts/project_integration_audit.sh .agent/scripts/registration_verify.sh; do
    in_manifest=false
    for e in "${ENTRIES[@]}"; do [[ "$e" == "$rel" ]] && in_manifest=true; done
    [[ "$in_manifest" == true ]] && pass "manifest lists the read-only $rel" \
        || fail "the read-only $rel is not in the manifest"
    [[ "$(marker_of "$WS_ROOT/$rel")" == "inert" ]] && pass "$rel carries the inert marker" \
        || fail "$rel does not carry the '# user-tier: inert' marker"
    git_bad="$(grep -nE '(^|[^[:alnum:]_.-])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(push|commit|merge|rebase|fetch|pull|checkout|switch|branch|tag|clone|init|add|rm|mv|reset|worktree[[:space:]]+(add|remove))[[:space:]]' "$WS_ROOT/$rel" \
        | grep -vE ':[[:space:]]*#')"
    gh_bad="$(gh_calls_not_read_only "$WS_ROOT/$rel")"
    if [[ -n "$git_bad$gh_bad" ]]; then
        fail "$rel makes a repo-changing git call or a gh call that is not read-only: $(head -n1 <<< "${git_bad:-$gh_bad}")"
    else
        pass "$rel makes no repo-changing git call and no gh call but repo view, issue list and pr list"
    fi
    case "$rel" in
        *registration_verify.sh) args="nosuch"; want="is not registered" ;;
        *) args=""; want="is under no registered project root" ;;
    esac
    home_before="$(find "$FAKE_HOME" | sort)"
    # shellcheck disable=SC2086  # deliberate word-split argv
    out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" timeout 30 bash "$WSC/$rel" $args 2>&1); rc=$?
    if [[ "$rc" -eq 2 && "$out" == *"$want"* \
          && -z "$(git -C "$OUTSIDE" status --porcelain --ignored)" && "$(find "$FAKE_HOME" | sort)" == "$home_before" ]]; then
        pass "$rel exits 2 from an unregistered repo, changing nothing"
    else
        fail "$rel from an unregistered repo (rc=$rc out=${out:0:200})"
    fi
done

# ------------------------------------------- guarded-by: shims exercised ---
# Round 1 suggestion: both loops above iterate NONINERT, which excludes the
# shims, so build.sh / test.sh and their probe_args cases were dead code.
SHIMS=()
for rel in "${ENTRIES[@]}"; do
    abs="$WS_ROOT/$rel"
    [[ -f "$abs" ]] || continue
    [[ "$(marker_of "$abs")" == guarded-by:* ]] && SHIMS+=("$rel")
done

if [[ "${#SHIMS[@]}" -gt 0 ]]; then
    pass "manifest carries ${#SHIMS[@]} guarded-by: shim(s) to exercise"
else
    fail "no guarded-by: shims found -- probe_args' build.sh/test.sh cases are unreachable"
fi

for rel in "${SHIMS[@]}"; do
    abs="$WSC/$rel"
    if ! args=$(probe_args "$rel"); then
        fail "no probe invocation defined for the shim $rel"
        continue
    fi
    # shellcheck disable=SC2086  # deliberate word-split argv
    out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" AGENT_NAME=t AGENT_EMAIL=t@t \
        timeout 30 bash "$abs" $args 2>&1); rc=$?
    if [[ "$rc" -ne 0 && "$out" == *"refusing to run"* ]]; then
        pass "shim refuses from an unregistered repo via its guarded target: $rel"
    else
        fail "$rel did not refuse from an unregistered repo (rc=$rc out=${out:0:200})"
    fi
done

# ------------------------------------- the optional status line (#649) ---
# The opt-in file present, and a session file for the session id used, so
# a script that ignored the scope would have something to draw or write.
SL_OPT_IN="$FAKE_HOME/.claude/agent-workspace-status-line"
SL_AS="$WSC/.agent/scripts/agent_status.sh"
printf 'checkout=%s\nagent_status=%s\ntext=on\nstatusline=yours\nallow=Bash(%s:*)\nallow=Bash(%s)\n' \
    "$WSC" "$SL_AS" "$SL_AS" "$SL_AS" > "$SL_OPT_IN"
mkdir -p "$FAKE_HOME/.claude/agent-status"
printf 'the work\nWORKING: x\n' > "$FAKE_HOME/.claude/agent-status/guard-session"
sl_payload="$(jq -cn --arg c "$OUTSIDE" '{session_id: "guard-session", cwd: $c, workspace: {current_dir: $c, project_dir: $c}, model: {display_name: "m"}}')"
sl_home_state() { find "$FAKE_HOME" -printf '%p %s %T@\n' | sort; }

home_before="$(sl_home_state)"
out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" bash "$WSC/.claude/hooks/session_start_project_layer.sh" \
    <<< "$(jq -n --arg cwd "$OUTSIDE" '{hook_event_name: "SessionStart", cwd: $cwd}')" 2>&1); rc=$?
[[ "$rc" -eq 0 && -z "$out" && "$(sl_home_state)" == "$home_before" \
   && -z "$(git -C "$OUTSIDE" status --porcelain --ignored)" ]] \
    && pass "opted in: the SessionStart hook is silent in an unregistered repo, writing nothing" \
    || fail "opted in: the SessionStart hook in an unregistered repo (rc=$rc out=${out:0:200})"

for s in status_line_lines.sh status_line_command.sh; do
    home_before="$(sl_home_state)"
    out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" bash "$WSC/.agent/scripts/$s" <<< "$sl_payload" 2>&1); rc=$?
    [[ "$rc" -eq 0 && -z "$out" && "$(sl_home_state)" == "$home_before" \
       && -z "$(git -C "$OUTSIDE" status --porcelain --ignored)" ]] \
        && pass "opted in: $s draws nothing for an unregistered repo, writing nothing" \
        || fail "opted in: $s for an unregistered repo (rc=$rc out=${out:0:200})"
done

home_before="$(sl_home_state)"
out=$(cd "$OUTSIDE" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID=guard-session \
    bash "$SL_AS" "other work" "DONE: d" 2>"$SANDBOX/sl-err"); rc=$?
err="$(cat "$SANDBOX/sl-err")"
[[ "$rc" -eq 1 && -z "$out" && "$(sl_home_state)" == "$home_before" \
   && "$err" == *"outside the workspace checkout and registered roots"*"cd to the folder the session started in"* \
   && -z "$(git -C "$OUTSIDE" status --porcelain --ignored)" ]] \
    && pass "opted in: agent_status.sh in an unregistered repo writes nothing, stdout empty, exit 1, says why on stderr" \
    || fail "opted in: agent_status.sh in an unregistered repo (rc=$rc out=$out err=$err)"

# ...and the same scripts do act inside a registered root (so the cases
# above can fail for the right reason).
out=$(cd "$PROOT" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID=guard-session \
    bash "$SL_AS" "root work" "DONE: d" 2>&1); rc=$?
[[ "$rc" -eq 0 && "$(sed -n 1p "$FAKE_HOME/.claude/agent-status/guard-session")" == "root work" ]] \
    && pass "opted in: agent_status.sh writes inside a registered root" \
    || fail "opted in: agent_status.sh inside a registered root (rc=$rc out=$out)"
rm -rf "$SL_OPT_IN" "$FAKE_HOME/.claude/agent-status"

echo ""
echo "test_user_tier_guard: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
