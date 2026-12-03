#!/usr/bin/env bash
# .agent/scripts/tests/test_skill_paths.sh
# Keeps project-capable skills free of workspace-relative paths (#317), and
# guards the skill set itself: the declared session_scope list, the
# replacement of the old what-next skill by the sit-rep (#389), and the
# orchestrator skill, the host's standing rules, the run-issue
# checkpoint text they rely on, and the workspace roadmap's six Paths
# paragraphs (#321, #477, #560, #657) with Path 3's marker phrase, the
# onboard-project and audit-project rules the owner gave (#332), and the
# sit-rep's line for a red main (#550).
#
# A skill whose SKILL.md declares `session_scope: project` or `both` can run
# in a session started in a project checkout. There, a bare
# `.agent/scripts/...` does not resolve -- it names a workspace path from a
# cwd that is not the workspace. Such a skill must write the path as
# `$WS_ROOT/.agent/scripts/...` and resolve $WS_ROOT from
# ~/.claude/agent-workspace-root (ADR-0016).
#
# This test fails on any such reference introduced after this PR.
#
# Path scan scope: SKILL.md files ONLY. The tracked .claude/settings.json keeps its two
# existing relative hook commands as-is -- it is Ask-First and this PR does
# not edit it; the user tier gets its own generated copy with absolute paths
# (user_tier_install.sh). Workspace-scoped skills (no session_scope field --
# `workspace` is the documented default) keep relative paths, which are
# correct for them: they only ever run in the workspace checkout.
#
# The what-next guards at the end (#389) read more than SKILL.md files:
#  (a) the sitrep frontmatter `description` line names the trigger phrases
#      ("what's next?", "what should I work on?", "where are we?"), and
#      (#418) the sitrep takes the session root from sitrep_root.sh, no
#      longer says it reads the workspace root only, and its step 7 offers
#      a project session nothing;
#  (b) the .claude/skills directory of the old skill does not exist;
#  (c) no live pointer to the old skill -- its slash command or its skills
#      path -- in tracked files under .agent/, .claude/, AGENTS.md or
#      Makefile. Prose that only names the skill passes. History records are
#      exempt by rule: work plans (.agent/work-plans/) and inspiration
#      digests (.agent/knowledge/inspiration_*).
#      NOT guarded: docs/, README.md, CODEX.md, CLAUDE.md and
#      .github/copilot-instructions.md. CI runs `make lint`, i.e.
#      `pre-commit run --all-files`, which runs this same hook over the same
#      pathspec, so CI does not read them either; and widening the pathspec
#      would need the hook-scope declaration (test_script_tests_hook_scope.sh)
#      to name docs/, which the validate-script-tests hook's `files:` regex
#      does not cover, so that test would fail. Those files were checked by
#      hand in #389.
#
# Selection declaration for run_script_tests.sh --files (issue #410):
# guard (c) git-greps these whole prefixes, so a pointer added to any file
# under them must select this suite.
# scans: .agent/ .claude/ AGENTS.md Makefile
#
# Hermetic: reads tracked files only (git grep for guard (c)). No HOME
# access, no network, no gh.
#
# Run: bash .agent/scripts/tests/test_skill_paths.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
SKILLS="$WS_ROOT/.claude/skills"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

[[ -d "$SKILLS" ]] || { echo "FATAL: no skills directory at $SKILLS" >&2; exit 1; }

scope_of() {  # <SKILL.md> -- prints the declared session_scope, or "workspace"
    local scope
    scope="$(awk '
        NR == 1 && $0 == "---" { fm = 1; next }
        fm && $0 == "---" { exit }
        fm && /^session_scope:/ { sub(/^session_scope:[[:space:]]*/, ""); gsub(/["'"'"']/, ""); print; exit }
    ' "$1")"
    echo "${scope:-workspace}"
}

# A workspace-relative reference: `.agent/scripts/` or `.claude/hooks/` NOT
# already prefixed by $WS_ROOT (or by another path component, which would
# make it part of a longer path rather than a bare relative one).
# Extended past .agent/scripts: a project-capable skill citing any workspace
# directory relatively has the same problem (round 1 review -- audit-project,
# document-project and test-engineering cited .agent/templates/ and
# .agent/knowledge/ and were missed by the narrower pattern).
BAD_RE='(^|[^/A-Za-z0-9_.$-])\.(agent/(scripts|templates|knowledge|project_types|work-plans)|claude/(hooks|skills))/'

scoped=0
for d in "$SKILLS"/*/; do
    f="$d/SKILL.md"
    [[ -f "$f" ]] || continue
    name="$(basename "$d")"
    scope="$(scope_of "$f")"
    case "$scope" in
        project|both) ;;
        workspace) continue ;;
        *)
            fail "$name declares an unknown session_scope: '$scope' (expected project, both, or no field)"
            continue
            ;;
    esac
    scoped=$((scoped + 1))

    # Two exclusions from the scan:
    #  - the YAML frontmatter, whose `description` names files in prose (it
    #    is what the skill picker reads, never a command to run);
    #  - the "Workspace root" section, which states the idiom and so has to
    #    quote the bare paths it is explaining.
    #  - a table explicitly marked `<!-- skill-paths: patterns-not-commands -->`,
    #    whose cells are path PATTERNS matched against a diff, not commands to
    #    run (the marker covers the table rows that follow it).
    body="$(awk '
        NR == 1 && $0 == "---" { fm = 1; next }
        fm { if ($0 == "---") fm = 0; next }
        /^## Workspace root[[:space:]]*$/ { skip = 1; next }
        skip && /^## / { skip = 0 }
        /skill-paths: patterns-not-commands/ { tbl = 1; next }
        tbl && /^[[:space:]]*\|/ { next }
        tbl && /^[[:space:]]*$/ { next }
        tbl { tbl = 0 }
        !skip { print }
    ' "$f")"

    hits="$(grep -nE "$BAD_RE" <<< "$body" || true)"
    if [[ -z "$hits" ]]; then
        pass "$name ($scope): no workspace-relative paths outside the idiom section"
    else
        n=$(grep -c . <<< "$hits")
        fail "$name ($scope): $n workspace-relative reference(s) -- write them as \$WS_ROOT/.agent/scripts/... :"
        head -n3 <<< "$hits" | sed 's/^/        /'
    fi

    # A skill that uses $WS_ROOT must also say where it comes from...
    if grep -q '\$WS_ROOT' "$f"; then
        if grep -q 'agent-workspace-root' "$f"; then
            pass "$name ($scope): \$WS_ROOT is resolved from ~/.claude/agent-workspace-root"
        else
            fail "$name ($scope): uses \$WS_ROOT but never says it comes from ~/.claude/agent-workspace-root"
        fi

        # ...and EVERY resolution must carry the `|| echo .` fallback. The
        # user tier is optional (ADR-0016, and --check says so), so without
        # the fallback $WS_ROOT is empty on a machine that never installed
        # it and every command becomes `/.agent/scripts/...` -- a regression
        # on the relative path this idiom replaced.
        bare=$(grep -nF 'cat ~/.claude/agent-workspace-root' "$f" \
               | grep -v '2>/dev/null || echo \.' || true)
        if [[ -z "$bare" ]]; then
            pass "$name ($scope): every \$WS_ROOT resolution carries the || echo . fallback"
        else
            n=$(grep -c . <<< "$bare")
            fail "$name ($scope): $n bare \`cat\` of agent-workspace-root (no || echo . fallback):"
            head -n3 <<< "$bare" | sed 's/^/        /'
        fi
    fi
done

if [[ "$scoped" -gt 0 ]]; then
    pass "scanned $scoped project-capable skill(s)"
else
    fail "no skill declares session_scope project or both -- the scoped set is empty, so this test proves nothing"
fi

# The frontmatter set itself: the scoped skills are a deliberate list, and a
# typo in the field name would silently drop a skill from the user tier.
for name in start-task plan-task review-plan review-code triage-reviews \
            test-engineering sitrep run-issue review-issue address-findings \
            orchestrator research brainstorm; do
    f="$SKILLS/$name/SKILL.md"
    [[ -f "$f" ]] || { fail "expected skill is missing: $name"; continue; }
    [[ "$(scope_of "$f")" == "both" ]] \
        && pass "$name declares session_scope: both" \
        || fail "$name should declare session_scope: both (got '$(scope_of "$f")')"
done
for name in document-project audit-project onboard-project; do
    f="$SKILLS/$name/SKILL.md"
    [[ -f "$f" ]] || { fail "expected skill is missing: $name"; continue; }
    [[ "$(scope_of "$f")" == "project" ]] \
        && pass "$name declares session_scope: project" \
        || fail "$name should declare session_scope: project (got '$(scope_of "$f")')"
done

# --- The old what-next skill is gone; the sit-rep answers "what's next?" (#389)
# The old name is built from pieces so this file never matches guard (c).
OLD="what""-next"

# (a) Trigger phrases, read from the frontmatter description line only.
desc="$(awk '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { exit }
    fm && /^description:/ { print; exit }
' "$SKILLS/sitrep/SKILL.md" 2>/dev/null)"
if [[ -z "$desc" ]]; then
    fail "sitrep: no frontmatter description line"
else
    for phrase in "what's next?" "what should I work on?" "where are we?"; do
        if grep -qiF -- "$phrase" <<< "$desc"; then
            pass "sitrep description names the trigger \"$phrase\""
        else
            fail "sitrep description does not name the trigger \"$phrase\""
        fi
    done
fi

# --- The sit-rep reports the session's own root (#418) ------------------
# Its blocks take the root from sitrep_root.sh, the "workspace root only"
# wording is gone, and step 7 starts or offers a due check only in a
# workspace session (a project session states the facts; no skill checks
# them for a project). Step 7 is prose, so these are text checks.
SITREP="$SKILLS/sitrep/SKILL.md"
if grep -qF '$WS_ROOT/.agent/scripts/sitrep_root.sh' "$SITREP" 2>/dev/null; then
    pass "sitrep takes the session root from sitrep_root.sh"
else
    fail "sitrep does not call \$WS_ROOT/.agent/scripts/sitrep_root.sh"
fi
if grep -qiE 'workspace root only|reads the workspace root only' "$SITREP" 2>/dev/null; then
    fail "sitrep still says it reads the workspace root only"
else
    pass "sitrep no longer says it reads the workspace root only"
fi
step7="$(awk '/^### 7\. / { s = 1; next } s && /^### / { exit } s' "$SITREP" 2>/dev/null | tr '\n' ' ' | tr -s ' ')"
if grep -qF '**In a project session, nothing is started or offered** for a due design-decision review or a due research digest' <<< "$step7" \
        && grep -qF '**Offer it** in a workspace session with no Agent tool, as in Codex or agy' <<< "$step7" \
        && ! grep -qF '**Offer it** otherwise (a project session' <<< "$step7"; then
    pass "sitrep step 7: a project session is offered nothing; the offer stays for a workspace session with no Agent tool"
else
    fail "sitrep step 7: the project-session rule or the workspace offer is missing, or a project session is still offered a check"
fi

# The project-session onboarding offer is for a missing roadmap or
# Direction section only: an unreadable roadmap gives its reason, and a
# section with no tables or rows still reports the acceptance case and
# Paths (#418).
sk1="$(awk '/^### 1\. / { s = 1; next } s && /^### / { exit } s' "$SITREP" 2>/dev/null | tr '\n' ' ' | tr -s ' ')"
if grep -qF 'the `section` rows `(roadmap not found: ...)` and `(no Direction section)`, and only those two, are reported as "no Direction section in this project; onboarding (`onboard-project`) offers one"' <<< "$sk1" \
        && grep -qF '`(roadmap not readable: ...)`: the report gives the reason as printed (the Direction lines could not be read) and offers nothing' <<< "$sk1" \
        && grep -qF 'so there is no next step; the acceptance case and the Paths still come from the section'"'"'s prose (steps 3 and 5 read them) and are reported' <<< "$sk1" \
        && ! grep -qF 'a `section` row (no roadmap, or a roadmap with no Direction section) is reported as' <<< "$sk1"; then
    pass "sitrep step 1: the onboarding offer is limited to a missing roadmap or Direction section"
else
    fail "sitrep step 1: the section-row rule is blanket again, or the unreadable / no-rows cases are missing"
fi

# (b) The skill directory is gone.
if [[ -e "$SKILLS/$OLD" ]]; then
    fail ".claude/skills/$OLD still exists -- the sit-rep replaced it (#389)"
else
    pass "the old $OLD skill directory does not exist"
fi

# (c) No live pointer in hook-covered tracked files (see the header for what
# is not guarded, and why). git grep exits 0 on a match, 1 on none, >1 on error.
hits="$(git -C "$WS_ROOT" grep -nF -e "/$OLD" -e "skills/$OLD" -- \
    .agent/ .claude/ AGENTS.md Makefile \
    ':(exclude).agent/work-plans/' \
    ':(exclude,glob).agent/knowledge/inspiration_*' 2>&1)"
rc=$?
if [[ $rc -eq 1 ]]; then
    pass "no live pointer to the old $OLD skill under .agent/, .claude/, AGENTS.md, Makefile"
elif [[ $rc -eq 0 ]]; then
    n=$(grep -c . <<< "$hits")
    fail "$n live pointer(s) to the old $OLD skill (name it without the slash or path):"
    head -n5 <<< "$hits" | sed 's/^/        /'
else
    fail "could not run git grep for live pointers (exit $rc): $hits"
fi

# --- The orchestrator skill (#321): thin, pointing at run-issue and the
# rules file; the tokens only the owner answers; the issue 398 log.
ORCH="$SKILLS/orchestrator/SKILL.md"
has() {  # <file> <label> <fixed text>...: every text appears in the file,
          # line breaks and runs of spaces read as one space (prose wraps)
    local f="$1" label="$2" t flat; shift 2
    flat="$(tr '\n' ' ' < "$f" 2>/dev/null | tr -s ' ')"
    for t in "$@"; do
        grep -qF -- "$t" <<< "$flat" || { fail "$label: does not say '$t'"; return; }
    done
    pass "$label"
}

# --- The sit-rep shows a red main (#550 part 1): step 6 reads main's CI
# through sitrep_ci_main.sh for the root's own repository, its Main's CI
# rule never claims a start date the runs do not show, gives a line to each
# workflow it could not read and prints nothing for a root with no GitHub
# repository, and step 8's Problems list has the lines' format.
has "$SITREP" "sitrep step 6: main's CI is read through sitrep_ci_main.sh for the root's own repository" \
    'ci="$("$WS_ROOT/.agent/scripts/sitrep_ci_main.sh" --repo "$(rv pr_source)" 2>/dev/null)"' \
    'else echo "ci_main=unknown (the check did not run)"; fi'
has "$SITREP" "sitrep step 6: the Main's CI rule (the branch read named, red per workflow, no start date the runs do not show, a re-run or newer run noted, each workflow not read a line, unknown one line, skipped silent)" \
    '- **Main'"'"'s CI**: `ci_main=` is GitHub'"'"'s last finished verdict on the default branch, workflow by workflow' \
    '`ci_main_branch=` names the branch read' \
    'never a start date the runs do not show' \
    'the earliest start among the consecutive failed results read, back from the newest (a re-run'"'"'s failure is the last one counted, since its earlier attempt was not read)' \
    'It is "failing since <date>" (the first failed run after the last passing one) only when the runs read reach a passing result; otherwise "failing since at least <date>", with the script'"'"'s one reason in words' \
    '"It is being re-run" or "a newer run has not finished yet"' \
    'each `ci_main_unknown=` line, beside red or under `unknown`, is one Problems line, "CI on <branch>: could not tell <workflow>'"'"'s result (<why>)"' \
    '`unknown` with no such line, `ci_main=unknown (the check did not run)` (the script is missing or printed no `ci_main=` line) and a state not named here are each one line: "CI on <branch>: could not be read (<why>)"' \
    '`skipped` prints nothing either: hosting is optional, so a root with no GitHub repository is an ordinary case'
has "$SITREP" "sitrep step 8: the Problems list has the CI lines' format" \
    '- CI on <branch>: <workflow> failing since <date>, the first failed run after the last passing one' \
    '| failing since at least <date> (<the reason, in words>). Last failed <date>' \
    'Last failed <date>[, <timed out | could not start | waiting for approval | went stale>, when the result is not `failure`], commit <sha>' \
    'Cannot tell whether <branch>'"'"'s head has moved.' \
    '- CI on <branch>: could not tell <workflow>'"'"'s result (<why>).' \
    '- CI on <branch>: could not be read (<why>). (only when unknown names no workflow, the check did not run, or the state is one step 6 does not name)'

if [[ -f "$ORCH" ]]; then
    has "$ORCH" "orchestrator points at /run-issue and reads the standing rules" \
        '/run-issue' '$WS_ROOT/.agent/knowledge/host_standing_rules.md'
    has "$ORCH" "orchestrator: takeover at phase-failed and merge at findings are the owner's only" \
        '| `phase-failed` | `retry` | `takeover` |' '| `findings` | `address` | `merge` (deferring open findings); every answer to a `findings` dialog shown again because the full pass failed after his merge answer (`run-issue` step 9) |' \
        '| `merge` | `address`, only for a full pass that failed before the merge dialog was shown (`run-issue` step 9) | every other answer |' '| `merge-refused` | — | every answer |' \
        'never lets the host do a phase'"'"'s work itself'
    has "$ORCH" "orchestrator: a repeated host answer is capped at two in a row (retry, revise at plan, address at rounds)" \
        'two host `retry` answers in a row for the same phase' \
        'two host `revise` answers at `plan` in a row' \
        'two host `address` answers at `rounds` in a row' \
        "that checkpoint's next answer is the owner's"
    has "$ORCH" "orchestrator: a second failed full pass in a row is the owner's (issue 465)" \
        'or a full pass that fails when the previous full-pass result was a failure too (`run-issue` step 7; a failure followed by a `## Checkpoint` with `**Decision**: publish` is not the previous result, except for the pass before the merge question, whose previous result is read from this pull request'"'"'s `merge`, `findings` and `merge-refused` entries alone; a `merge` answer resets it only once that merge landed; a host `address` answer to a failed full pass does not count toward the two at `rounds`), that checkpoint'"'"'s next answer is the owner'"'"'s.'
    has "$ORCH" "orchestrator: the issue 398 log, signed, with its four headings" \
        'gh issue comment 398 -R "$WS_REPO" --body-file' \
        '## What reached the owner, and why' '## Decisions made, and any vetoes' \
        '## Where the decision-rights table was wrong or silent' \
        '## What the sit-rep or hand-back got wrong' '**Authored-By**' '**Model**'
    has "$ORCH" "orchestrator: the issue 398 log is posted only from the workspace checkout's own remote" \
        'if [ -f "$WS_ROOT/.agent/scripts/dispatch_phase.sh" ]; then' \
        'if [ -z "$WS_REPO" ]; then echo "not posted:' 'it is never retried against another repository'
    has "$ORCH" "orchestrator: a failed issue 398 post reaches the not-posted line and keeps its text in the workspace scratchpad" \
        'BODY="$(mktemp "$WS_ROOT/.agent/scratchpad/orchestrator-log.XXXXXX.md")"' \
        'if gh issue comment 398 -R "$WS_REPO" --body-file "$BODY"; then rm -f "$BODY" else echo "not posted: gh issue comment failed'
    if grep -qE 'mktemp -t|; rm -f "\$BODY"' "$ORCH"; then
        fail "orchestrator: the issue 398 log writes its text to the system temp dir (-t) or removes it whatever the post's exit"
    else
        pass "orchestrator: the issue 398 log neither writes to /tmp nor removes its text on a failed post"
    fi
    # Recipe (a)'s review-issue dispatch carries the drive's own root flags:
    # dispatch_phase.sh defaults to --type workspace, so a project drive
    # following a flagless command would review the workspace issue.
    has "$ORCH" "orchestrator: the restart recipe dispatches review-issue with the drive's --type, --project and --skill-prefix" \
        '$WS_ROOT/.agent/scripts/dispatch_phase.sh --issue <N> --skill review-issue [--type <type>] [--project <project>] [--skill-prefix agent-workspace:]'
    if tr '\n' ' ' < "$ORCH" | tr -s ' ' | grep -qF -- '--skill review-issue`'; then
        fail "orchestrator: a review-issue dispatch command ends without the drive's --type, --project and --skill-prefix"
    else
        pass "orchestrator: no review-issue dispatch command drops the drive's root flags"
    fi
    # Recipe (a) puts his restated goal where review-issue reads: a signed
    # comment on the issue (posted once, checked by its first line), and his
    # words quoted in the review-issue handoff too.
    has "$ORCH" "orchestrator: the restart recipe posts his words on the issue, once, before review-issue, and quotes them in its handoff" \
        'Post his words on the issue as a signed comment' \
        'MARK="Goal restated by the owner mid-drive (restart checkpoint, <its **When**>):"' \
        'elif grep -qF -- "$MARK" <<< "$COMMENTS"; then' \
        'BODY="$(mktemp "$WS_ROOT/.agent/scratchpad/restart-goal.XXXXXX.md")"' \
        'if gh issue comment <N> --body-file "$BODY"; then' \
        'On a "not posted" line, dispatch nothing' \
        'Paste his words, quoted, into its handoff as well' \
        'and into the `plan-task` handoff that follows it' \
        'the host does steps 2 and 3 then, from the `restart` entry'"'"'s words'
    # The restart comment carries his words, which a stranger could read as
    # his word, so the host shows him the exact comment and waits for his
    # yes every time, on the recovery path too (owner at issue 321's merge
    # checkpoint, 2026-10-28: "B ask first"); a no posts nothing and asks
    # him how the goal should reach the issue.
    has "$ORCH" "orchestrator: the restart comment is posted only on his yes to its exact text, every time, the recovery path included" \
        'Only on "not on the issue yet", ask, every time: show him the exact comment the post block below would post' \
        'and wait for his yes' \
        'On his no, nothing is posted: ask him how the restated goal should reach the issue instead' \
        'he may post it himself, or give words he is willing to have posted' \
        'The comment is not covered by that decision: step 2 checks the issue for it first, and only when it is not there shows him its exact text and waits for his yes before posting' \
        'signed comments on the issue being driven except one that carries his words' \
        'run from the issue'"'"'s worktree only after the owner has seen the exact comment it posts and said yes' \
        '`restart` checkpoint (recipe (a); its comment is checked for first and, when not there, still waits for his yes)'
    if tr '\n' ' ' < "$ORCH" | tr -s ' ' | grep -qE 'without asking \(the owner already decided it\)|signed comment on the issue being driven is inside the outward boundary'; then
        fail "orchestrator: the restart comment is still posted without asking him"
    else
        pass "orchestrator: no text lets the restart comment go out without his yes"
    fi
    # Check before ask: on a resumed drive the restart comment may already
    # be public, so the host looks for $MARK first and asks him only when
    # it is not there; a failed check asks nothing and posts nothing. The
    # post block keeps its own re-check as the idempotency guard.
    has "$ORCH" "orchestrator: the restart recipe checks the issue for the comment before asking him, on the recovery path too" \
        'Check first, then ask. Run the check block in "The restart comment" below' \
        'On "already on the issue", the comment went out on an earlier pass: ask him nothing and go on to step 3' \
        'the check itself failed: ask nothing, post nothing, and the line goes into the hand-back' \
        'checks, asks and posts it then' \
        'echo "not on the issue yet: show him the comment and ask"' \
        'It checks for `$MARK` again'
    orch_flat="$(tr '\n' ' ' < "$ORCH" | tr -s ' ')"
    check_at="$(grep -bo -F -- 'Check first, then ask' <<< "$orch_flat" | head -n1 | cut -d: -f1)"
    ask_at="$(grep -bo -F -- 'show him the exact comment' <<< "$orch_flat" | head -n1 | cut -d: -f1)"
    chk_blk="$(grep -bo -F -- 'echo "not on the issue yet' <<< "$orch_flat" | head -n1 | cut -d: -f1)"
    post_blk="$(grep -bo -F -- 'if gh issue comment <N>' <<< "$orch_flat" | head -n1 | cut -d: -f1)"
    if [[ -n "$check_at" && -n "$ask_at" && -n "$chk_blk" && -n "$post_blk" \
          && $check_at -lt $ask_at && $chk_blk -lt $post_blk ]]; then
        pass "orchestrator: the check comes before the question, and the check block before the post block"
    else
        fail "orchestrator: the restart recipe asks him before checking the issue for the comment"
    fi
    # A session that ends after the Issue Review resumes at plan-task, which
    # reads a git-bug copy that may lack the restart comment, and so do
    # review-plan and a plan-task revision after a plan checkpoint answered
    # revise: the host keeps quoting the restart words until the plan
    # checkpoint is answered proceed.
    has "$ORCH" "orchestrator: the restart words go into every review-issue, plan-task and review-plan handoff until a plan checkpoint answered proceed, on a resumed drive too" \
        'Until a `## Checkpoint` with `**After**: plan` and `**Decision**: proceed` follows the newest `restart` entry, the host quotes that entry'"'"'s words into every `review-issue`, `plan-task` and `review-plan` handoff, on a resumed drive too' \
        'a plan checkpoint answered `revise` routes back to `plan-task`'
    # The restart comment's first line is printed from $MARK, so the
    # duplicate check and the posted text cannot drift apart.
    has "$ORCH" "orchestrator: the restart comment's first line is \$MARK itself" \
        "printf '%s\\n\\n' \"\$MARK\""
    # Every bash block runs as written: raw lines, indentation kept, only
    # the <placeholders> replaced. A block indented inside a list item has
    # its heredoc's closing EOF indented too, so the heredoc never closes:
    # bash -n then reports a syntax error or warns, and either fails here.
    n_blocks=0; bad_blocks=""
    while IFS= read -r -d '' block; do
        n_blocks=$((n_blocks + 1))
        out="$(sed -E 's/<[A-Za-z][^<>]*>/PLACEHOLDER/g' <<< "$block" | bash -n 2>&1)"; rc=$?
        if [[ $rc -ne 0 || -n "$out" ]]; then
            bad_blocks+="block $n_blocks (exit $rc): $(head -n1 <<< "$out")"$'\n'
        fi
    done < <(awk '
        /^[[:space:]]*```bash[[:space:]]*$/ { inb = 1; buf = ""; next }
        inb && /^[[:space:]]*```[[:space:]]*$/ { inb = 0; printf "%s%c", buf, 0; next }
        inb { buf = buf $0 "\n" }' "$ORCH")
    if [[ $n_blocks -eq 0 ]]; then
        fail "orchestrator: no bash blocks found to parse"
    elif [[ -n "$bad_blocks" ]]; then
        fail "orchestrator: a bash block does not parse as written (bash -n):"
        printf '%s' "$bad_blocks" | sed 's/^/        /'
    else
        pass "orchestrator: all $n_blocks bash blocks parse as written (bash -n, indentation kept)"
    fi
    has "$ORCH" "orchestrator: parked items go to the inbox with capture.sh" \
        '$WS_ROOT/.agent/scripts/capture.sh'
else
    fail "orchestrator skill is missing: .claude/skills/orchestrator/SKILL.md"
fi

# bash_blocks_parse <file> <label>: every ```bash block in the file parses
# as written (bash -n), placeholders such as <name> read as a word and
# indentation kept.
bash_blocks_parse() {
    local f="$1" label="$2" n_blocks=0 bad_blocks="" block out rc
    while IFS= read -r -d '' block; do
        n_blocks=$((n_blocks + 1))
        out="$(sed -E 's/<[A-Za-z][^<>]*>/PLACEHOLDER/g' <<< "$block" | bash -n 2>&1)"; rc=$?
        if [[ $rc -ne 0 || -n "$out" ]]; then
            bad_blocks+="block $n_blocks (exit $rc): $(head -n1 <<< "$out")"$'\n'
        fi
    done < <(awk '
        /^[[:space:]]*```bash[[:space:]]*$/ { inb = 1; buf = ""; next }
        inb && /^[[:space:]]*```[[:space:]]*$/ { inb = 0; printf "%s%c", buf, 0; next }
        inb { buf = buf $0 "\n" }' "$f")
    if [[ $n_blocks -eq 0 ]]; then
        fail "$label: no bash blocks found to parse"
    elif [[ -n "$bad_blocks" ]]; then
        fail "$label: a bash block does not parse as written (bash -n):"
        printf '%s' "$bad_blocks" | sed 's/^/        /'
    else
        pass "$label: all $n_blocks bash blocks parse as written (bash -n, indentation kept)"
    fi
}
# no_unquoted_heredoc <file> <label>: a heredoc delimiter not in single
# quotes (<< EOF, <<EOF, <<-EOF) would run or expand finding text.
no_unquoted_heredoc() {
    if grep -qE '<<-?[[:space:]]*[A-Za-z_]' "$1"; then
        fail "$2: a heredoc is unquoted, so finding text in it would be run or expanded"
    else
        pass "$2: every heredoc is quoted (<<'EOF')"
    fi
}

# --- onboard-project (#332 PR 3): the project side of onboarding, run at
# the project root; its owner-given rules are worded here so a rewrite
# cannot drop one silently.
ONB="$SKILLS/onboard-project/SKILL.md"
if [[ -f "$ONB" ]]; then
    has "$ONB" "onboard-project: no repository argument; --dry-run and --reask" \
        '/agent-workspace:onboard-project [--dry-run] [--reask <key>]' \
        'No repository argument'
    if grep -qF 'project/<repo-name>' "$ONB"; then
        fail "onboard-project still locates the repository as project/<repo-name>"
    else
        pass "onboard-project no longer locates the repository under project/"
    fi
    has "$ONB" "onboard-project: resolves the project with session_root.sh and sends an unregistered one to register_project.sh" \
        '"$WS_ROOT/.agent/scripts/session_root.sh"' 'register_project.sh <path>' \
        'Onboarding runs in a session started at the project'"'"'s root'
    # #466 (ADR-0021): an unregistered folder is offered registration from
    # here, the dry run captured with its stderr notes, the commands passed
    # as --set without the dry run's notes and checked by a second dry run,
    # no --set for a type that reads neither key (it would be refused),
    # a kept settings file read (a permission prompt; a refused read
    # stops) and shown in full, one yes asked in text on that
    # second dry run before the real call (its permission prompt is not
    # guaranteed, so it is a second gate, never the yes), and the no-git
    # gap named.
    has "$ONB" "onboard-project: an unregistered folder is offered registration through register_session_root.sh" \
        '"$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run 2>&1' \
        '"$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run --set '"'"'build=<command>'"'"' --set '"'"'test=<command>'"'"' 2>&1' \
        '"$WS_ROOT/.agent/scripts/register_session_root.sh" --set '"'"'build=<command>'"'"' --set '"'"'test=<command>'"'"' 2>&1' \
        'The note is never part of the value' \
        'no yes is asked on a refused list' \
        'Then ask one yes in text, for this write alone, on that second dry run' \
        'the file'"'"'s full contents as read, saying that every key in it takes effect' \
        'so the question is the only place they are shown' \
        'a `--set` for either key, even `none`, is refused. Never add one there.' \
        'the read asks for permission; when that read is refused or fails, stop' \
        'that prompt is not guaranteed' \
        'is a second gate after the yes in text' \
        'Pass the detected ones too' \
        'registration needs a git repository today, a known gap'
    # #615: an empty folder is set up from a manifest kept in a git repo:
    # the questions, nothing read or fetched before the yes, the dry run
    # with the git form, one yes in text, the tool's record of the URL
    # named, the new session at the root (or a distro's directory when the
    # root holds no .claude and no .mcp.json, ADR-0023), and .claude/ left
    # alone without a yes.
    has "$ONB" "onboard-project: an empty folder is set up from a manifest in a git repo" \
        'Setting an empty folder up from a manifest' \
        '"$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run --manifest '"'"'<repo url>'"'"' --manifest-path '"'"'<file>'"'"' --manifest-ref '"'"'<branch or tag>'"'"' --distro '"'"'<distro>'"'"' --role '"'"'<role>'"'"' 2>&1' \
        'Do not read the manifest or fetch anything before the yes below' \
        'keeps the location as given in `<folder>/.repos-manifest/config.yaml`' \
        'Ask one yes in text, for this alone' \
        'start a new session in the folder that was set up, the root' \
        'A session started at the root always works' \
        'works only while the root holds no `.claude` and no `.mcp.json` (ADR-0023)' \
        'writes `<root>/.claude/settings.local.json`' \
        'The skill removes nothing in it without a yes'
    # Several distros (issue 652): the first set up with --distro-dirs, each
    # other added by the adapter's setup --distro, each with its own yes.
    has "$ONB" "onboard-project: several distros: --distro-dirs for the first, each other by setup --distro with its own yes" \
        'when the user names more than one, set up the first with `--distro-dirs`' \
        'setup --distro '"'"'<next distro>'"'"' 2>&1' \
        'each has its own yes' \
        'The yes for the first setup does not cover it' \
        'With one distro the root stays flat'
    if grep -qF 'This skill does not offer it yet' "$ONB"; then
        fail "onboard-project still says it does not offer the manifest route"
    else
        pass "onboard-project offers the manifest route"
    fi
    if grep -qF 'Do not also ask for a yes in text' "$ONB"; then
        fail "onboard-project still takes the registration's permission prompt as its only yes"
    else
        pass "onboard-project does not take the registration's permission prompt as its only yes"
    fi
    has "$ONB" "onboard-project: registration is in the write list" \
        'in a folder that is not registered, its registration: its line in the workspace'"'"'s registry and its settings file'
    has "$ONB" "onboard-project: shows the recorded choices and runs the integration audit" \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" list <settings-name>' \
        '"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text'
    has "$ONB" "onboard-project: asks only unanswered footprint questions, with the provisional default" \
        'Ask only for a key with no recorded value, or the one `--reask` names' \
        'project_records_default "$WS_ROOT" <settings-name> accepts-footprint' \
        '**provisional**' \
        'until the records lookup (#393) lands, only (project, project) is stored' \
        'records still land on each issue'"'"'s feature branch'
    has "$ONB" "onboard-project: at a parent root, settings belong to the instance the user picks" \
        'registry_instances "$WS_ROOT" <name>' 'registry_default_instance "$WS_ROOT" <name>' \
        '[--instance <settings-name>]'
    has "$ONB" "onboard-project: a parent root is told by its registered type; with no instance it stops" \
        'registry_lookup "$WS_ROOT" <name> | cut -f1' \
        '**Type `project`, no instance listed**' \
        'register_project.sh <path> --parent <name>'
    has "$ONB" "onboard-project: the worktree names its project; a project with no issues gets a skill worktree" \
        '"$WS_ROOT/.agent/scripts/worktree_create.sh" --issue <N> --type project --project <settings-name>' \
        '"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill onboard-project --type project --project <settings-name>'
    no_unquoted_heredoc "$ONB" onboard-project
    has "$ONB" "onboard-project: the branch is pushed before gh pr create, to the remote the github fact names" \
        'git push -u <remote> "$(git branch --show-current)" || exit 1' \
        'gh pr create -R github.com/<owner>/<repo>' 'gh issue create -R github.com/<owner>/<repo>' \
        "are the ones step 2's \`github\` fact" "names (\`gh repo view resolves the repository to github.com/<owner>/<repo>;"
    has "$ONB" "onboard-project: github=unknown asks for the repository and remote before any issue, push or pull request" \
        'With `github=unknown`, ask which repository on github.com and which remote it is before any issue, push or pull request'
    has "$ONB" "onboard-project: the signature comes from the identity sourced in the same shell" \
        'source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" || exit 1' \
        "printf '\\n---\\n**Authored-By**: \`%s\`\\n**Model**: \`%s\`\\n' \"\$AGENT_NAME\" \"\$AGENT_MODEL\""
    has "$ONB" "onboard-project: offers only when instructions=tracked; audit-project always" \
        '### 5. Offers — only when `instructions=tracked`' \
        'When it is `none`, make no offer of a tracked file' \
        'Whatever `instructions` says, offer to run `/agent-workspace:audit-project`'
    has "$ONB" "onboard-project: every write waits for a yes" \
        '**Every write waits for a yes.**' 'changes nothing without a yes'
    has "$ONB" "onboard-project: the four answers and the owner's D6 words, verbatim" \
        '**Fix now**' '**Open issue**' '**Queue in the roadmap**' '**Skip**' \
        '"all that work should be cued up in the roadmap, if the user approves, so that it can get tackled maybe as other issues are resolved"' \
        '## Onboarding' \
        'until the records lookup (#393) lands, queue in the roadmap is not offered to it'
    has "$ONB" "onboard-project: process conflicts are flagged with both sides, never picked" \
        'never pick one' 'Governance Layering'
    if grep -qE '^## Hygiene checklist|gh label create|git bug bridge new' "$ONB"; then
        fail "onboard-project still carries the hygiene checklist, which audit-project holds (#332 PR 4)"
    else
        pass "onboard-project no longer carries the hygiene checklist"
    fi
    has "$ONB" "onboard-project: a push URL that differs is shown and asked about before pushing, other remotes asked about" \
        'evidence says `; its push URL differs from its fetch URL`' \
        'would send the branch somewhere other than the repository the fact' \
        '(the audit never' 'push only on a yes to that' \
        'remotes (`; other remotes: <names>`), ask which remote to push to.' \
        'For a remote the user names, here or in a `github=unknown` answer, compare its push URLs with its fetch URL without printing either' \
        '[ "$(git remote get-url --push --all <remote> | sort -u)" = "$(git remote get-url <remote>)" ] && echo same || echo differs' \
        'On `differs`, handle it as the push note above'
    has "$ONB" "onboard-project: ends by offering audit-project, which holds the checklist (D4)" \
        '### 10. Offer audit-project' \
        'End by offering `/agent-workspace:audit-project` (#332 D4), whatever `instructions` says'
    has "$ONB" "onboard-project: reads the facts for issues and GitHub, asks when unknown" \
        '"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --facts --format text [--instance <settings-name>]' \
        'When the project uses issues (`issues=yes` in step 2'"'"'s facts), each row gets its issue' \
        'when the fact is `unknown`, ask' \
        'project with no remote on github.com (`github=no`)'
    has "$ONB" "onboard-project: a project with no GitHub keeps its edits on a branch" \
        'leave the edits on the branch, push nothing'
    # issue 551 part 2: the goals, design and roadmap question, read through
    # the one lookup and stored as settings on a yes, with the three answers;
    # the setting's refusals told as the readers' limits, never the
    # project's; the roadmap offers follow the lookup.
    has "$ONB" "onboard-project: asks where the project keeps its goals, design and roadmap, through the lookup" \
        '`<key>` is `instructions`, `records`, `goals`, `design` or `roadmap`' \
        '**c. Documents** (`goals`, `design`, `roadmap`)' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> goals' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> roadmap' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" set <settings-name> '"'"'<key>=<value>'"'"'' \
        'Quote `<key>=<value>` as one argument in single quotes' \
        'A `'"'"'` in the value is written `'"'"'\'"'"''"'"'`.' \
        '**A file in the project**' '**`none`**' '**Decide later**: nothing stored'
    has "$ONB" "onboard-project: the setting's refusals are the readers' limits, said as printed" \
        'ASCII letters, digits, `.`, `_`, `-` and `/`' \
        'These are limits of the workspace'"'"'s readers, not of the project' \
        'never suggest moving or renaming the project'"'"'s files to fit' \
        'After a value is stored, run `doc` for that key again'
    has "$ONB" "onboard-project: the Direction offer and the queue use the project's roadmap from the lookup" \
        '**The project'"'"'s roadmap**, in steps 5 and 6, is the file `doc <settings-name> roadmap` names' \
        'roadmap (step 3c; with `roadmap=none`' \
        'there is no roadmap to queue in: say so, and offer open issue or skip instead'
    if grep -qF 'an existing `docs/roadmap.md` or `ROADMAP.md`' "$ONB"; then
        fail "onboard-project still guesses the roadmap as docs/roadmap.md or ROADMAP.md"
    else
        pass "onboard-project no longer guesses the roadmap's path"
    fi
    bash_blocks_parse "$ONB" onboard-project
else
    fail "onboard-project skill is missing: .claude/skills/onboard-project/SKILL.md"
fi

# --- audit-project (#332 PR 4): takes the hygiene checklist from
# onboard-project, with the facts that make items moot; report-only by
# default, the four answers as an optional final step.
AUD="$SKILLS/audit-project/SKILL.md"
if [[ -f "$AUD" ]]; then
    has "$AUD" "audit-project: no repository argument; the session's own project" \
        '/agent-workspace:audit-project' 'No repository argument'
    if grep -qF 'project/<repo-name>' "$AUD"; then
        fail "audit-project still locates the repository as project/<repo-name>"
    else
        pass "audit-project no longer locates the repository under project/"
    fi
    if grep -qF 'project_knowledge' "$AUD"; then
        fail "audit-project still checks the project_knowledge symlink (the stale step 7)"
    else
        pass "audit-project no longer checks the project_knowledge symlink"
    fi
    has "$AUD" "audit-project: resolves the project with session_root.sh, an instance at a parent root" \
        '"$WS_ROOT/.agent/scripts/session_root.sh"' 'register_project.sh <path>' \
        'registry_default_instance "$WS_ROOT" <name>' \
        'this run reads, reports and fixes the chosen instance'"'"'s repository alone'
    has "$AUD" "audit-project: reads the facts with --facts" \
        '"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --facts --format text [--instance <settings-name>]' \
        '| `github` |' '| `issues` |' '| `prs` |' '| `windows` |' '| `multi_component` |'
    has "$AUD" "audit-project: the seven checklist items with their fix approaches" \
        '**Pre-commit config**' '**CI workflow**' '**Branch protection**' '**Independent review**' \
        '**Component labels**' '**git-bug bridge**' '**License headers**' \
        'gh label create "component:<name>"' 'git bug bridge new' \
        'with no dependency on workspace scripts or paths'
    # issue 452: the independent-review item needs no automatic Copilot rule,
    # never turns it back on, and gives the hand request.
    has "$AUD" "audit-project: independent review is met without the automatic Copilot rule, which is never re-enabled" \
        'a review by someone other than the author'"'"'s own session' \
        'its absence is no finding' 'Never turn the automatic Copilot rule back on' \
        'gh pr edit <N> --add-reviewer "@copilot"' \
        '**Informational**: no check here can fail' \
        'in place (informational): pull requests merge through the review loop'"'"'s cold read' \
        'component labels and independent review as `not checked: github=unknown'
    if grep -qF 'Copilot auto-review' "$AUD"; then
        fail "audit-project still has the Copilot auto-review item (issue 452)"
    else
        pass "audit-project no longer has the Copilot auto-review item"
    fi
    has "$AUD" "audit-project: the facts table names what each fact makes moot, reported as skipped" \
        'skipped: no remote on github.com (github=no)' \
        'as gh decides: `gh repo view --json nameWithOwner`, run in the repository with `GH_HOST=github.com`' \
        'No remote URL is parsed or printed' 'or `unprintable` when the path holds a character outside `[A-Za-z0-9._/@+~-]`' \
        'the evidence goes on `; its push URL differs from its fetch URL`, and the push step asks before pushing' \
        'and the push step then asks which remote to push to' \
        'skipped: the project uses no GitHub issues (issues=no)' \
        'skipped: the project uses no pull requests (prs=no)' \
        'skipped: one component (multi_component=no)' \
        'skipped: Windows (windows=yes)' \
        'An item is never dropped from the report' \
        '`unknown` makes nothing moot' 'Which facts go `unknown`, and for what' \
        'A problem with those reads leaves `github`' \
        '`gh could not' 'resolve the repository, exit <N>`' \
        '`multi_component` is also `unknown` when the manifest scan fails' \
        'evidence is `gh failed, exit <N>: <the call>`' 'none of gh'"'"'s own text is' \
        'its line ends `(windows=yes: language-native hooks only)`'
    has "$AUD" "audit-project: the gh calls name github.com, and step 10 gives the audit's own pull request body" \
        '`gh api --hostname github.com`' 'gh label list -R github.com/<owner>/<repo>' \
        'Fixes from the project audit:' 'Found by the `audit-project` skill.'
    # Classic protection's 404 means "not protected" only with admin
    # access; without it the same 404 hides a protected branch. Any
    # answer to the access call but `true` (`false`, or `null`) is no
    # admin access.
    has "$AUD" "audit-project: branch protection asks for admin access before reading classic protection's 404" \
        "gh api --hostname github.com repos/<owner>/<repo> --jq '.permissions.admin'" \
        '| `true` | 404 with the message `Branch not protected`' \
        '| anything but `true` (`false`, or `null` from a token whose answer has no permissions object) | not made | `not checked: classic branch protection needs admin access` |' \
        'Only `true` counts as admin access' \
        'A 404 is never read as missing without admin access' \
        'puts branch protection **in place**, whatever'
    has "$AUD" "audit-project: the integration script replaces the stale workspace check, report-only" \
        '"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text [--instance <settings-name>]' \
        '**Report-only by default.**' 'never pick one' 'Governance Layering'
    has "$AUD" "audit-project: the optional final step, the four answers and the owner's D6 words" \
        '### 10. Optional: answer the findings' \
        '**Fix now**' '**Open issue**' '**Queue in the roadmap**' '**Skip**' \
        '"all that work should be cued up in the roadmap, if the user approves, so that it can get tackled maybe as other issues are resolved"' \
        '## Onboarding' 'Each queued row is its own yes' \
        'When the project uses issues (`issues=yes`), each row gets its issue' \
        'until the records lookup (#393) lands'
    has "$AUD" "audit-project: every write waits for a yes" \
        '**every write waits for a yes**' 'a permission problem never fails the run'
    # The fix-now batch follows onboard-project's steps 7 and 8 by heading,
    # so those headings must still be there.
    has "$AUD" "audit-project: cites onboard-project's steps 7 and 8 by heading" \
        '"7. Make the fix-now batch — one pull request" and "8. Open the issues"'
    has "$ONB" "onboard-project: the step headings audit-project cites exist" \
        '### 7. Make the fix-now batch — one pull request' '### 8. Open the issues'
    has "$AUD" "audit-project: github=unknown asks before any GitHub write and leaves the GitHub checks not checked" \
        '`github=unknown` (gh not installed or not logged in, gh failing, or an' \
        'ask which repository on github.com and which remote it is before any issue, push or pull request' \
        '`not checked: github=unknown (<the fact'"'"'s evidence>)`' \
        'and the branch is pushed to `<remote>`, both as the `github` fact names them'
    # issue 551 part 2: goals, design and roadmap read through the lookup;
    # a missing, untracked or refused setting and one naming a part's file
    # are findings; ARCHITECTURE.md stays an accepted design name.
    has "$AUD" "audit-project: goals, design and roadmap come from the lookup, with the findings it reports" \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> design' \
        '| Design (`design` setting, else `docs/design.md`; `ARCHITECTURE.md`) |' \
        'an untracked file is a finding' \
        'the file the setting names is missing' \
        'a finding: the setting cannot be used' \
        '"$WS_ROOT/.agent/scripts/sitrep_checks.sh" --root <repo-dir> --roadmap <repo-dir>/<roadmap path> --list-pointers' \
        'the same file is named as the root'"'"'s document and as a part'"'"'s'
    if grep -qF 'an existing `docs/roadmap.md` or `ROADMAP.md`' "$AUD"; then
        fail "audit-project still guesses the roadmap as docs/roadmap.md or ROADMAP.md"
    else
        pass "audit-project no longer guesses the roadmap's path"
    fi
    no_unquoted_heredoc "$AUD" audit-project
    bash_blocks_parse "$AUD" audit-project
else
    fail "audit-project skill is missing: .claude/skills/audit-project/SKILL.md"
fi

# --- design-discussion (issue 551 part 2): a project's documents come from
# the lookup, a fallback is only a suggestion, and an answer is recorded
# as a setting on a yes.
DD="$SKILLS/design-discussion/SKILL.md"
if [[ -f "$DD" ]]; then
    has "$DD" "design-discussion: a project's goals, design and roadmap come from the lookup; a fallback is asked about" \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> roadmap' \
        'It is a suggestion: ask whether it is the project'"'"'s roadmap (or design) before relying on it' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" set <project> '"'"'<key>=<value>'"'"'' \
        'quoted as one argument in single quotes' \
        'as a write on its own yes' \
        'never as a fault of the project'
    has "$DD" "design-discussion: a broken registry or an unknown project is not a refused setting" \
        'nothing, exit 2 with the reason `the registry <file> has errors`' \
        'Nothing, exit 3: no project is registered under that name'
    if grep -qF 'settled for good by #551' "$DD"; then
        fail "design-discussion still says where a project keeps its documents is unsettled"
    else
        pass "design-discussion no longer calls the documents' location unsettled"
    fi
    bash_blocks_parse "$DD" design-discussion
else
    fail "design-discussion skill is missing: .claude/skills/design-discussion/SKILL.md"
fi

# --- brainstorm (issue 551 part 2): a project's goals, design and roadmap
# come from the lookup, never a path the skill decides.
BS="$SKILLS/brainstorm/SKILL.md"
if [[ -f "$BS" ]]; then
    has "$BS" "brainstorm: a project's goals, design and roadmap come from the lookup" \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <name> goals' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <name> design' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <name> roadmap' \
        'never a path this skill decides'
    has "$BS" "brainstorm: a broken registry or an unknown project is not read as a missing document" \
        'Exit 2 with the reason `the registry <file> has errors`' \
        'and exit 3 (no project registered under `<name>`)' \
        'read no `ARCHITECTURE.md` in their place'
    if grep -qF '`docs/roadmap.md`, else `ROADMAP.md`' "$BS"; then
        fail "brainstorm still decides a project's roadmap as docs/roadmap.md, else ROADMAP.md"
    else
        pass "brainstorm no longer decides a project's roadmap path"
    fi
else
    fail "brainstorm skill is missing: .claude/skills/brainstorm/SKILL.md"
fi

# Where onboard-project's and audit-project's GitHub calls and pushes go
# (#332 PR 4): every gh call names github.com (a bare <owner>/<repo>
# goes to $GH_HOST when that is set), and no push names origin (the
# GitHub remote the github fact names need not be origin).
for _gf in "$ONB" "$AUD"; do
    [[ -f "$_gf" ]] || continue
    _gbad="$(grep -nE -- '-R <owner>/<repo>|gh repo view <owner>|gh api (repos|-X)|git push( -u)? origin' "$_gf")"
    if [[ -n "$_gbad" ]]; then
        fail "$(basename "$(dirname "$_gf")"): a GitHub call without github.com, or a push to origin: $_gbad"
    else
        pass "$(basename "$(dirname "$_gf")"): every gh call names github.com and no push names origin"
    fi
done

# --- run-issue: the host may answer a checkpoint, within the orchestrator's table.
RI="$SKILLS/run-issue/SKILL.md"
has "$RI" "run-issue documents Decided-by: host and the owner-only answers" \
    '**Decided-by**: owner | host (<reason>)' \
    '`merge` and `merge-refused` always wait for the owner, and so do `takeover` at `phase-failed` and `merge` at `findings`' \
    'never lets the host do a phase'"'"'s work itself' '/orchestrator'
has "$RI" "run-issue: the restart words go into every review-issue, plan-task and review-plan handoff until a plan checkpoint answered proceed, on a resumed drive too" \
    'Until a `## Checkpoint` with `**After**: plan` and `**Decision**: proceed` follows the newest `restart` entry, the host quotes that entry'"'"'s words into every `review-issue`, `plan-task` and `review-plan` handoff, on a resumed drive too' \
    'a plan checkpoint answered `revise` routes back to `plan-task` after the `## Plan Authored` entry'
has "$RI" "run-issue: the restart comment is posted only on his yes to its exact text, every time, the resumed drive included" \
    'posted only after the host has shown him the exact comment and he has said yes, every time' \
    'on a no nothing is posted and the host asks him how the restated goal should reach the issue' \
    'the host checks first whether the comment is already there; if not, shows him the comment and posts it on his yes' \
    'When the check itself fails, nothing is asked, posted or dispatched: the "not posted" line goes into the hand-back and the `restart` entry stays the newest'
if tr '\n' ' ' < "$RI" | tr -s ' ' | grep -qF 'shows him the comment and posts it on his yes, unless it is already there'; then
    fail "run-issue: the resumed drive still asks before checking whether the restart comment is already there"
else
    pass "run-issue: the resumed drive checks for the restart comment before asking"
fi

# --- Checkpoint dialogs (#421): run-issue step 6 holds the header and the
# layout (bold stable IDs that count across questions, Qn per question);
# the orchestrator and the standing rules point at it, not restate it.
has "$RI" "run-issue: every dialog opens with the orientation header" \
    'Open every `AskUserQuestion` with: ``` <repo>#<N> (PR #M): <title> — phase X of Y (<phase>); <state> ```'
has "$RI" "run-issue: a turn-ending message opens with the header, or under /orchestrator with its hand-back shape" \
    'A message ending a turn opens with the same header line when the host drives `/run-issue` on its own; under `/orchestrator` it follows that skill'"'"'s hand-back shape instead'
has "$RI" "run-issue: the Dialog layout gives bold stable IDs that continue across questions, and Qn per question" \
    '**Dialog layout.**' '- **F1** <label>:' '**Q1** <the one-sentence question>' \
    'F numbers count across the whole dialog and never restart' \
    '- **F4** README.md' '**Q2** Open a separate issue for F4' \
    'Each `options[].description` says what that answer changes and how hard it is to undo'
has "$ORCH" "orchestrator: dialogs point at run-issue's Dialog layout" \
    '`/run-issue` step 6, "Dialog layout"'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the dialog row's source names run-issue's Dialog layout" \
    '`run-issue/SKILL.md` step 6, Dialog layout'

# --- An issue delivered in several pull requests (issue 459): step 2 asks
# the issue's state before the pull-request probe and stops when it cannot
# read it; on an open issue a merged pull request is an earlier part; step
# 13 says what closes an issue and what the post-merge plan checkpoint
# offers. `next` row 3a is tested in test_dispatch_phase.sh; this pins the
# host prose that feeds it.
has "$RI" "run-issue step 2: the issue state first; closed ends the run; a gh failure stops, never read as open or closed" \
    '`CLOSED` ends the run (`done`; nothing is dispatched). A `gh` failure, no network, or an answer that is neither `OPEN` nor `CLOSED` stops the run with the error: it is never read as open or as closed.' \
    'or for `owner/repo#N` `gh issue view <N> -R owner/repo`'
has "$RI" "run-issue step 2: on an open issue a merged pull request is an earlier part; the surviving old worktree stops the run" \
    'On an open issue a `MERGED` pull request is an earlier part of it' \
    'if local `HEAD` equals a `MERGED` pull request'"'"'s `headRefOid`, the old worktree survived the merge; stop and say so' \
    '`--pr merged` (row 1, `done`) is no longer a probe answer'
has "$RI" "run-issue step 13: what closes the issue, the post-merge plan checkpoint, the hand-merge remedy" \
    'Each part but the last says `Part of #N` in its body; only the last says `Closes #N`.' \
    'A pull request into another base (a package issue'"'"'s pinned base) never closes it' \
    'The loop never closes an issue itself.' \
    '`proceed` (→ `implement`) is offered only when `plan.md` is unchanged since that review and the plan names a part not yet delivered; otherwise the answer is `revise`' \
    '`**Decided-by**: owner`, his words in the body). A `restart` is no remedy there: it starts the rounds over but draws no boundary'
has "$RI" "run-issue steps 11 and 13: a landed merge ends the run; the next part is a fresh /run-issue (issue 459)" \
    '**A landed merge ends the run.** When `merge_pr.sh` reports the pull request merged, the run is `done`: the host reports the merge and does not call `next` again.' \
    'The next part of the issue, if any, starts with a fresh `/run-issue <N>` (step 13).' \
    'and the run that made the merge ends there (step 11): it never calls `next` again. The next part starts with a fresh `/run-issue <N>`'

# --- The hook rule (issue #465, owner-decided 2026-11-13): dispatched
# implement and fix passes skip the script-test hook on every commit and
# run only their own suites; the host runs the full pass at the publish
# checkpoint and again before the merge question when code changed or main
# moved (issue 550), and a failure goes back as a finding that
# address-findings acts on; record-only commits wait for a code push, the
# push before merge_pr.sh, or a parked drive. test_dispatch_phase.sh pins
# the handoff text itself.
AF="$SKILLS/address-findings/SKILL.md"
has "$RI" "run-issue step 4: the hook rule skips the suites on every commit, runs only the pass's own suites, leaves the full pass to the host" \
    '`SKIP=validate-script-tests` on every commit, its progress entry'"'"'s commit included' \
    'It runs no full pre-commit pass.' \
    'The full pass is the host'"'"'s: when the `publish` checkpoint is raised (step 7), where a failed pass runs again once its fix is approved, and again before the merge question when code changed or main moved since the last pass (step 9, "The full pass again, before the merge question").'
has "$RI" "run-issue step 7: the host's full pass runs before the publish dialog is shown, at rounds only once publish is chosen; a failure is answered address by the host, quoted, never fixed by the host" \
    'When `next` prints `action=checkpoint:publish`, the host runs every hook once over the branch, with no SKIP, before the checkpoint dialog is shown: the host answers a failure itself, without asking the owner (below)' \
    'At `checkpoint:rounds` the pass runs only once `publish` is the chosen answer, by the owner or by the host, and before that answer is recorded' \
    '**It fails**: the host answers the checkpoint `address` and fixes nothing itself, without showing the dialog (a second failure in a row is the owner'"'"'s, below).' \
    '**It fails again**: a second failure in a row goes to the owner.' \
    '"In a row" is judged by the previous full-pass result, not by the checkpoints between' \
    'The previous result was a failure when the newest such entry before this pass quotes a full-pass failure and is not one of the two answers that reset it.' \
    'A `merge` answer resets it once that merge landed' \
    'a `merge` answer that quotes a full-pass failure leaves that failure the previous result.' \
    'For the pass before the merge question (step 9) the previous result is read from the newest entry with `**After**: merge`, `findings` or `merge-refused` that ends a pass' \
    'So a failure there that lasts reaches the owner at its second showing before the merge question, whatever checkpoints lie between.' \
    'one with `**After**: merge`, `findings` or `merge-refused` that carries a `Full pass: passed` line or quotes a full-pass failure (the pass before the merge question, step 9). Every pass, step 7'"'"'s included, reads all of these, from the current pull request'"'"'s work only' \
    'step 7'"'"'s pass, which may run before a pull request exists, from the pull-request start step 13 describes' \
    'While the same pull request is still open (`gh pr view <M> --json state,mergedAt` reads `OPEN`)' \
    'was written for the current pull request (its `**When**` not before `gh pr view <M> --json createdAt`' \
    'A failure followed by a `## Checkpoint` with `**Decision**: publish` is not the previous result: that decision is reached only after a pass that passed, or on the owner'"'"'s own say after a failure, and the push ended that run' \
    'A `restart` does not reset it: the previous result is still the last pass'"'"'s.' \
    'When this pass fails and the previous result was a failure too, the host does not answer' \
    'His `## Checkpoint` entry (`**Decided-by**: owner`, his words in the body) quotes the failure as the host'"'"'s would, whatever he answers; on `address` the `address-findings` handoff quotes it too, so that skill'"'"'s step 2 finds it open.' \
    'the host does not answer: it shows the checkpoint dialog with the failure quoted, and the answer is the owner'"'"'s.' \
    'A host `address` answer to a failed full pass does not count toward `/orchestrator`'"'"'s limit of two host `address` answers at `rounds` in a row' \
    '<main checkout>/.venv/bin/pre-commit run --files $(git diff --name-only origin/main...HEAD)' \
    'The pass runs on the exact head that will be pushed' \
    'a run that was cut off has not passed' \
    'that skill'"'"'s step 2 takes it as its open finding until a fix pass'"'"'s `## Implementation` with `**Status**: complete` follows that checkpoint (a `partial` or `failed` one leaves it open, so a retry still fixes it).'
# Issue 550, the merge-script part: that check holds where the root's
# ci_wait is wait, read with ci_wait.sh, never from memory.
has "$RI" "run-issue step 9: after publish CI on each push is the check, confirmed before the merge checkpoint, where the root's ci_wait is wait" \
    'Where this root'"'"'s `ci_wait` is `wait`, after publish CI on each push is the check on a fix pass'"'"'s commits' \
    'confirmed before the merge checkpoint, never assumed' \
    '"$WS_ROOT/.agent/scripts/ci_wait.sh" --root workspace --source' \
    'Never write a root'"'"'s choice into this skill'"'"'s reasoning from memory; read it.'
# Issue 550 part 2a (owner, 2026-11-30, O1, P1, P2): the host's full pass
# runs again before the merge question and on his merge answer, on the
# branch trial-merged with main, and records what it read so the next check
# can tell whether it still stands.
has "$RI" "run-issue step 9: the full pass again before the merge question, with his words, at both points" \
    '**The full pass again, before the merge question**' \
    '"the host re-runs the full local pass before the merge question whenever code changed, or main was merged in, since the last pass"' \
    '"a trial merge with main before the pre-merge local pass: yes"' \
    'At `action=checkpoint:merge`, once the re-fetch above and step 9a have nothing left to route, before the dialog is shown.' \
    'And again at every `action=merge`' \
    'It never waits on GitHub.'
has "$RI" "run-issue step 9: the Full pass line always records the main SHA, in one of three forms" \
    'Full pass: passed on <head sha>, trial-merged with main <main sha>' \
    'Full pass: passed on <head sha>, contains main <main sha>' \
    'Full pass: passed on <head sha>, main <main sha> not merged in' \
    'one line into the body of the `## Checkpoint` that ends it (`publish`, `rounds`, `merge`, `findings` or `merge-refused`)'
has "$RI" "run-issue step 9: origin/main is read once per pass, and that one SHA is merged, diffed and recorded" \
    '`origin/main` tip read once, right after `git fetch origin main`' \
    'and in step 9 the trial merge, the pass'"'"'s file list and this line all use that one SHA, never `origin/main` again' \
    'Step 7'"'"'s pass lists its files against `origin/main`, as its command shows; its line names the SHA read just before that pass.' \
    '`git diff --name-only <main sha>...HEAD`'
has "$RI" "run-issue step 9: a recorded pass stands only for the same head (records aside) and the current main" \
    '_bookkeeping.sh --review <worktree> <its head sha> $(git -C <worktree> rev-parse HEAD) <N>` exits 0' \
    '`trial-merged with` or `contains` with a main SHA equal to the current `origin/main` tip after `git fetch origin main`' \
    'No line, or one that does not stand: the pass runs.'
has "$RI" "run-issue step 9: the trial merge is made in a throw-away worktree, never the issue's, and a leftover is cleaned up" \
    'git worktree add --detach <scratchpad>/trial-merge-issue-<N> HEAD' \
    'git merge --no-ff --no-edit <main sha>' \
    'git worktree remove --force <scratchpad>/trial-merge-issue-<N>' \
    '`git worktree prune` drops one whose folder is already gone' \
    '**Non-zero, with unmerged files: a conflict.** No pass runs: the conflict is the failure'
# The trial merge's three outcomes: only exit 0 runs the pass and lets a passed
# line say `trial-merged with`; a non-zero exit with no unmerged files (a signing
# failure) is operational, handled as the identity script's failure
# (issue 550 part 2a, Codex cold read at 11b20205).
has "$RI" "run-issue step 9: the trial merge's three outcomes, and only exit 0 runs the pass" \
    'The `git merge` itself has three outcomes, told apart by its exit status and, when that is not 0, by whether `git diff --name-only --diff-filter=U` in the trial worktree lists unmerged files' \
    '**Exit 0.** The merge is committed and the pass (below) runs on the merged tree. Only this outcome lets a `Full pass: passed on` line say `trial-merged with`.' \
    'A failure of the pass itself (a hook or suite) on the trial merge'"'"'s tree goes back the same way as a conflict.' \
    '**Non-zero, with no unmerged files** (a commit-signing failure, for one): an operational failure, not a result of the branch. No pass ran, so nothing passed and no failure of the branch is recorded: no `Full pass:` line, `trial-merged with` or otherwise. Handle it as the identity script'"'"'s failure above: remove the trial worktree (below)' \
    'say so to the owner at the checkpoint instead of answering it, or, at `action=merge`, where he has already answered and no dialog is up, do not merge: stop and report it to him.' \
    'say so to the owner at the checkpoint instead of answering it, or, at `action=merge`, do not merge: stop and report it to him.' \
    'After the pass, the conflict or the operational failure, whatever the result, remove the trial worktree'
# The trial merge is committed, so a suite that reads HEAD tests the merged
# tree, not the branch tip (issue 550 part 2a, pre-push review M1).
has "$RI" "run-issue step 9: the trial merge is committed, so HEAD in the trial worktree is the merged tree" \
    'The merge is committed, so `HEAD` in the trial worktree is the merged tree' \
    '`<head sha>` in the record is the branch head the trial worktree was made from, never this merge commit.' \
    'If the identity script fails, the chain stops before the merge: no pass ran, so nothing passed and no failure of the branch is recorded.'
if grep -qF -- 'git merge --no-commit' "$RI"; then
    fail "run-issue step 9: the trial merge is left uncommitted (--no-commit), so HEAD is still the branch tip"
else
    pass "run-issue step 9: the trial merge is not left uncommitted"
fi
has "$RI" "run-issue step 9: the manifest suite imports the tested tree's code, and the guard fails on its own" \
    'export PYTHONPATH="$PWD/tools/repos-manifest/src"' \
    'sys.exit(0 if f.startswith(os.environ["PYTHONPATH"] + "/") else' \
    '<main checkout>/.venv/bin/python -m pytest -q tools/repos-manifest/tests' \
    'A failed guard or import is a failed pass.' \
    'the one run so far (2026-12-01, on a machine other suites were sharing) reached about 18% in about 10 minutes and was stopped' \
    'skipped, never passed'
has "$RI" "run-issue steps 9 and 11: a failure before the question is the host's address; after his merge answer it goes back to him" \
    '`**Decided-by**: host (the full pass failed before the merge question; the owner'"'"'s 2026-11-13 rule sends a failure back as findings)`' \
    '**A failure after his merge answer** (at `action=merge`): no merge.' \
    'A failure there does not merge: it goes back to him at the checkpoint he answered, with the failure quoted (step 9).' \
    'Not when the `## Checkpoint` that holds his merge answer quotes a full-pass failure' \
    'that answer stands as given for the tree that dialog showed' \
    'read it with `grep '"'"'^Full pass: failed on '"'"' <progress.md> | tail -n 1`' \
    'with no manifest count condition, which a failed line can lack when the guard failed or the suite never ran.' \
    'When either moved, the pass runs again, and a failure goes back to him as after his merge answer.' \
    'A pass that fails writes the same line with `failed on` in place of `passed on` into the entry that quotes the failure' \
    'A merge answer he gives to a dialog that quoted a full-pass failure (that one, or the second failure in a row before the question) stands as given, and the pass does not run again for it while the head and main that dialog showed are current'
# Q2 (owner, 2026-11-30): the loop makes no Copilot request; step 9a is the
# cold read alone.
has "$RI" "run-issue steps 9 and 9a: no Copilot request, straight to the cold read, with his words" \
    '**No Copilot review is waited for.**' \
    '"Drop the one Copilot review request the loop makes before each merge, going straight to the cross-model read."' \
    '### 9a. The cold read'
if grep -qF -- '--add-reviewer "@copilot"' "$RI"; then
    fail "run-issue still has the loop's Copilot request (gh pr edit --add-reviewer \"@copilot\")"
else
    pass "run-issue makes no Copilot request of its own"
fi
has "$AF" "address-findings: a host full-pass failure at merge or findings (the pass before the merge question) is an open finding" \
    '`## Checkpoint` entry (`**After**: publish`, `rounds`, `merge` or `findings`, `**Decision**: address`)' \
    'step 9'"'"'s pass before the merge question, a conflict of its trial merge with main included'
# A failure seen only on the trial merge is reproduced by the fix pass on
# the branch merged with main (issue 550 part 2a, pre-push review M3).
has "$RI" "run-issue step 9: a non-conflict failure on the trial merge is handed over with the merge of main first" \
    'Full pass: failed on <head sha>, trial-merged with main <main sha>' \
    'the `address-findings` handoff tells the fix pass to merge that line'"'"'s `<main sha>` into the branch first, after `git fetch origin main`' \
    'A failure of the manifest suite is reproduced with the guarded command under "The manifest suite" (below), run in the issue'"'"'s worktree, never a plain `pytest`' \
    'with the merge of the recorded `<main sha>` first when the pass ran on a trial merge (above)'
has "$AF" "address-findings step 2: a failure seen trial-merged with main is reproduced after merging main into the branch" \
    'whenever the entry says the pass ran `trial-merged with main <main sha>`, a conflict or any other failure, the fix first merges that `<main sha>` into the branch, after `git fetch origin main` (a commit of its own, never the moving `origin/main`): a conflict is resolved in that merge' \
    'a failure of the manifest tool'"'"'s suite is reproduced with run-issue step 9'"'"'s guarded command (`PYTHONPATH` set to the worktree'"'"'s `tools/repos-manifest/src` and the import guard before `pytest`), never a plain `pytest`'
# The script reference names both host passes, not one per pull request
# (issue 550 part 2a, pre-push review M4).
has "$WS_ROOT/.agent/knowledge/script_reference.md" "script reference: the run_script_tests.sh row names the host's pass before the merge question too" \
    'and again before the merge question and on the owner'"'"'s merge answer when code changed or main moved since the last pass, on the branch trial-merged with main (owner, 2026-11-30, issue #550; `run-issue` step 9)'
if grep -qF 'once per pull request, with no SKIP' "$WS_ROOT/.agent/knowledge/script_reference.md"; then
    fail "script reference: the run_script_tests.sh row still says the host runs the full pass once per pull request"
else
    pass "script reference: the run_script_tests.sh row no longer says once per pull request"
fi
TR="$SKILLS/triage-reviews/SKILL.md"
has "$TR" "triage-reviews: the CI vocabulary has none, and an empty ci_checks is never a pass" \
    '**CI**: <all-pass | failures-noted | pending | none>' \
    'An empty list is never a pass' \
    'It is never written as `all-pass`' \
    'A review check-run (`copilot-pull-request-reviewer`, there only when someone requested a Copilot review by hand) is a review, not CI'
has "$RI" "run-issue step 9: CI none is checked again before the merge checkpoint, and a fetch warning is pending on every re-fetch" \
    'After one that recorded `**CI**: none`, read `ci_checks` in this re-fetch'"'"'s output' \
    'there that warning is treated as `pending`, never as CI finished.' \
    'only a head on which still no check ran, read without that warning, is said in the dialog as no CI, never as CI passed.'
# Issue 550 review S7: the reporting half of that rule holds under both
# ci_wait values; only the holds are scoped to `wait`.
has "$RI" "run-issue step 9: a failed check-run fetch is never said as no CI or as passed, whatever the root's ci_wait" \
    'On every re-fetch, whatever triage recorded and whatever this root'"'"'s `ci_wait`, a `Warning: Failed to fetch CI check-runs` on its stderr means CI is not known: it is never said in the dialog as no CI and never as CI passed.' \
    'a failed check-run fetch as not known, as that bullet says'
# A host-written publish after a fix of the pass before the merge question
# does not reset that pass's failure (issue 550 part 2a, pre-push review M2).
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the manifest full-pass-fix publish does not reset a failure of the pass before the merge question" \
    'When the failure it fixed was that of the pass before the merge question, the pass run again here is that one' \
    'this `publish` still does not reset that failure' \
    'a second failure of the pass before the merge question goes to the owner whatever checkpoints lie between'
has "$RI" "run-issue step 9: a second failure before the merge question is the owner's, a publish between notwithstanding" \
    'read from this pull request'"'"'s `merge`, `findings` and `merge-refused` entries alone, so a `publish` checkpoint between does not reset it'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the manifest no-code clause holds every day, in his words (P3)" \
    '"under the manifest work'"'"'s lighter level a pull request that changes no code gets no cross-model read, every day: yes" (owner, 2026-11-30)'
has "$RI" "run-issue step 10: record-only commits wait for a code push, the push before merge_pr.sh, or a parked drive" \
    '**Record-only commits are not pushed after each phase**' \
    '`git rev-list origin/<branch>..HEAD` prints nothing' \
    'Never run `merge_pr.sh` with a record commit or an uncommitted `progress.md` edit outstanding' \
    '**When a drive parks or the session ends**'
# A package issue's merge passes the repo-qualified --pr and --project, never
# --type: merge_pr.sh derives the kind from the repository and refuses a
# --type that differs (issue #522; test_merge_pr.sh pins the refusal).
has "$RI" "run-issue: a package issue's merge passes --pr <owner/repo#M> and --project, never --type" \
    'For a package issue run `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <owner/repo#M>`, with `--project <project>` when the session'"'"'s `project=` is not empty, and never `--type`' \
    'A package issue'"'"'s `merge_pr.sh` passes no `--type` (step 11)' \
    'a package issue'"'"'s merge passes `--pr <owner/repo#M>` and `--project` (when `project=` is not empty) and no `--type`'
has "$AF" "address-findings: a quoted host full-pass failure is an open finding; a dispatched pass skips the suites on every commit and runs only its own" \
    'quotes a failure of the host'"'"'s full pre-commit pass' \
    'set `SKIP=validate-script-tests` on every commit, the step 5 entry'"'"'s commit included' \
    'runs no full pre-commit pass over the branch' \
    '`**Addressed**: host full pass at <head sha> (Checkpoint <its When>)`'
# Issue 550, the triggers part: the workspace's CI runs on main after a
# merge, daily and by hand, never on a pull request. address-findings runs
# in projects too, so its words hold whether a root's pull requests start CI
# or not; neither it nor run-issue names the old triggers or says every push
# starts CI.
has "$AF" "address-findings: CI on the branch's pushes depends on the root's CI setup; the workspace's runs on main after the merge" \
    'Whether CI also checks the branch'"'"'s pushes after publish depends on the root'"'"'s own CI setup' \
    'where it does not, as for the workspace, whose CI runs on `main` after the merge and daily, the host'"'"'s full pass is the check before the merge.' \
    'the workspace'"'"'s (`make lint`, every hook on all files) runs on `main` after a merge, daily and when started by hand, no longer on pull requests; a root whose CI runs on its pull requests checks each push too.'
af_flat="$(tr '\n' ' ' < "$AF" | tr -s ' ')"
ri_flat="$(tr '\n' ' ' < "$RI" | tr -s ' ')"
if grep -qF -- 'feature/**' <<< "$af_flat" || grep -qF -- 'CI checks every push' <<< "$af_flat" \
    || grep -qF -- 'each push starts CI runs' <<< "$ri_flat" \
    || grep -qF -- 'contains the fix and CI checks it, step 9' <<< "$ri_flat"; then
    fail "address-findings / run-issue: still name the old CI triggers or say every push starts CI"
else
    pass "address-findings / run-issue: no old CI trigger, no 'every push starts CI'"
fi
has "$RI" "run-issue step 10: a push starts CI only where the root's pull requests run CI" \
    'and CI checks it where the root'"'"'s pull requests run CI, step 9)' \
    'because each push can start CI runs (the workspace'"'"'s start none now; a root whose pull requests run CI still pays for each)'
# Which suites a dispatched pass runs: the suites named after each changed
# script and every suite that names its file, one grep. The dispatcher
# text, run-issue step 4 and address-findings step 4 carry the same words;
# test_dispatch_phase.sh pins the dispatcher's copy of this fragment.
SUITE_RULE='its `test_<name>.sh` and any `test_<name>_*.sh` (`<name>` is the script'"'"'s file name without a leading `_` and without `.sh` or `.py`), and every suite that names the script'"'"'s file, which one grep lists: `grep -lwF <file name> <worktree>/.agent/scripts/tests/test_*.sh`'
has "$RI" "run-issue step 4: a pass runs the suites named after each changed script and every suite that names its file" "$SUITE_RULE"
has "$AF" "address-findings step 4: a pass runs the suites named after each changed script and every suite that names its file" "$SUITE_RULE"
INDIRECT_RULE='A suite that reaches a script only through another script or an import is left to the host'"'"'s full pass.'
has "$RI" "run-issue step 4: a suite reaching a script only indirectly is the host pass's" "$INDIRECT_RULE"
has "$AF" "address-findings step 4: a suite reaching a script only indirectly is the host pass's" "$INDIRECT_RULE"
# A fix pass's ## Implementation closes the quoted failure: the pass after
# a changes-requested review of that fix (no new checkpoint) must not act
# on it again (issue #465 pre-push review, must-fix).
has "$AF" "address-findings: a host full-pass failure is open only while no complete ## Implementation follows the checkpoint that quotes it" \
    'that failure is an open finding only while no `## Implementation` entry with `**Status**: complete` follows the checkpoint that quotes it.' \
    'does not act on it again or name it in `**Addressed**`, even when its handoff still quotes it.' \
    'A `partial` or `failed` `## Implementation` leaves it open, so a retry still fixes it.' \
    '**`open` is empty and no host full-pass failure is open**'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the hook rule row with the owner's words of 2026-11-13 and 2026-11-30" \
    'The host runs the full pre-commit pass when the `publish` checkpoint is raised and before the push, with no SKIP' \
    '"yes, do the third option on both machines" (owner, 2026-11-13, on the second machine); "yes, one local run before a pr" (owner, 2026-11-13)' \
    'Before the merge question, and again on the owner'"'"'s merge answer, the host runs the full pass again, on the branch merged with current main (a trial merge, nothing pushed), when code changed or main moved since the last one' \
    '"the host re-runs the full local pass before the merge question whenever code changed, or main was merged in, since the last pass"; "a trial merge with main before the pre-merge local pass: yes"; "the manifest tool'"'"'s test suite runs locally before a merge when the branch touches the tool: yes" (owner, 2026-11-30, issue 550)'
for f in "$RI" "$AF"; do
    if grep -qiE 'intermediate (atomic |fix )?commits' "$f"; then
        fail "hook rule: $(basename "$(dirname "$f")") still scopes the SKIP to intermediate commits (issue #465)"
    else
        pass "hook rule: $(basename "$(dirname "$f")") no longer scopes the SKIP to intermediate commits"
    fi
done
# The issue-state block itself, run against a stub gh: a failing gh stops
# with a non-zero exit; CLOSED and OPEN are printed for the host to route.
STATE_BLOCK="$(python3 - "$RI" <<'PYSTATE'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
blocks = [b for b in re.findall(r"```bash\n(.*?)```", text, re.S) if "gh issue view <N>" in b]
print(blocks[0] if len(blocks) == 1 else "")
PYSTATE
)"
if [[ -z "$STATE_BLOCK" ]]; then
    fail "run-issue step 2: exactly one bash block asks gh issue view <N>"
else
    STUB_DIR="$(mktemp -d)"
    STATE_BODY="$(printf '%s\n' "$STATE_BLOCK" | sed -e 's/<N>/7/g' -e 's/ \[-R <owner\/repo>\]//')"
    for st in fail CLOSED OPEN; do
        if [[ "$st" == fail ]]; then
            printf '#!/usr/bin/env bash\necho "gh: could not resolve host" >&2\nexit 1\n' > "$STUB_DIR/gh"
        else
            printf '#!/usr/bin/env bash\necho %s\n' "$st" > "$STUB_DIR/gh"
        fi
        chmod +x "$STUB_DIR/gh"
        out="$(PATH="$STUB_DIR:$PATH" bash -c "$STATE_BODY" 2>&1)"; rc=$?
        if [[ "$st" == fail ]]; then
            [[ "$rc" -ne 0 && "$out" == *"STOP: could not read the state of issue"* ]] \
                && pass "run-issue step 2 block: a failing gh stops the run (rc=$rc)" \
                || fail "run-issue step 2 block: a failing gh did not stop (rc=$rc out=$out)"
        else
            [[ "$rc" -eq 0 && "$out" == *"issue state: $st"* ]] \
                && pass "run-issue step 2 block: gh answering $st prints it for the host" \
                || fail "run-issue step 2 block: $st (rc=$rc out=$out)"
        fi
    done
    rm -rf "$STUB_DIR"
fi

# --- The host's standing rules (#321): every rule carries its reason.
# Rules with reasons are followed by intent, rules without them only
# literally (the 2026-10-15 audit the issue cites); an empty Reason cell
# is the defect this guards. The table is the one under `## Rules`, its
# header `| Rule | Reason | Source |`.
RULES="$WS_ROOT/.agent/knowledge/host_standing_rules.md"
if [[ ! -f "$RULES" ]]; then
    fail "host standing rules file is missing: .agent/knowledge/host_standing_rules.md"
else
    # Cells split on `|` outside backticks, so a code span holding a pipe
    # does not shift the Reason column.
    rules_out="$(python3 - "$RULES" <<'PYRULES'
import re, sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
def cells(row):
    out, cur, code = [], "", False
    for ch in row.strip().strip("|"):
        if ch == "`":
            code = not code
        if ch == "|" and not code:
            out.append(cur.strip()); cur = ""
        else:
            cur += ch
    out.append(cur.strip())
    return out
sec = hdr = found = False
rows = bad = 0
for l in lines:
    if l.startswith("## "):
        sec = l.strip() == "## Rules"; hdr = False; continue
    if not sec or not l.lstrip().startswith("|"):
        continue
    c = cells(l)
    if not hdr:
        hdr = c[:2] == ["Rule", "Reason"]; found = found or hdr; continue
    if set("".join(c)) <= set("-: "):
        continue
    rows += 1
    if len(c) < 2 or not c[0] or not c[1]:
        bad += 1; print("empty: " + l[:100])
print("rows=%d bad=%d header=%s" % (rows, bad, found))
PYRULES
)"
    summary="$(tail -n1 <<< "$rules_out")"
    if [[ "$summary" == *"header=True" && "$summary" == "rows="* && "$summary" != "rows=0 "* && "$summary" == *" bad=0 "* ]]; then
        pass "host standing rules: every rule row has a reason ($summary)"
    else
        fail "host standing rules: a rule without a reason, or no | Rule | Reason | table under ## Rules: $rules_out"
    fi
fi

# --- The workspace roadmap's six paths (#321, #477, #560, #657): the paragraphs
# sit in the Direction section, as prose, Path 1 to Path 6 in order, each
# read as the sit-rep reads it (step 3: the paragraph up to a blank line,
# its number, bold name and first sentence). A path's lines may follow its
# paragraph in a `| Line | Check |` table of their own, after a blank line;
# any other table among the paths (a Path column, say) would change
# sitrep_checks.sh's grammar, and a table row inside a paragraph would be
# read as part of it. The paths run up to the **Format.** paragraph. This
# reads the workspace's own roadmap only; a project's roadmap may have any
# number of Paths paragraphs, or none.
ROADMAP="$WS_ROOT/docs/roadmap.md"
paths_out="$(python3 - "$ROADMAP" <<'PYPATHS' 2>&1
import re, sys
try:
    lines = open(sys.argv[1]).read().split("\n")
except OSError:
    print("docs/roadmap.md is missing"); sys.exit()
def cells(row):
    return [c.strip() for c in row.strip().strip("|").split("|")]
sec = inpaths = table = False
para = None; paras = []
for l in lines + [""]:
    if l.startswith("## "):
        sec = l.strip() == "## Direction"; continue
    if not sec:
        continue
    if not l.strip():
        if para is not None:
            paras.append(para); para = None
        table = False; continue
    if re.match(r"\*\*Path \d+", l):
        inpaths = True; para = l; continue
    if l.startswith("**Format.**"):
        inpaths = False
    if inpaths and l.lstrip().startswith("|"):
        if para is not None:
            print("table row inside a Path paragraph: " + l[:80])
        elif not table:
            table = True
            if cells(l)[:2] != ["Line", "Check"] or len(cells(l)) != 2:
                print("a table other than | Line | Check | among the Paths: " + l[:80])
        continue
    if para is not None:
        para += " " + l
nums = []
for p in paras:
    m = re.match(r"\*\*(Path (\d+))[,.:]?\s*(.*?)\.?\*\*\s*(.*)", p.strip())
    first = re.match(r"(.+?\.\x22?)(?:\s|$)", m.group(4)) if m else None
    if not m or not m.group(3) or not first:
        print("a Path paragraph the sit-rep cannot read (number, bold name, first sentence): " + p[:80])
        continue
    nums.append(int(m.group(2)))
if nums != [1, 2, 3, 4, 5, 6, 7]:
    print("Path paragraphs in ## Direction are %s, not Path 1 to Path 7 in order" % nums)
PYPATHS
)"
if [[ -f "$ROADMAP" && -z "$paths_out" ]]; then
    pass "roadmap: Path 1 to Path 7 paragraphs in ## Direction, readable by the sit-rep, only | Line | Check | tables among them"
else
    fail "roadmap paths: ${paths_out:-docs/roadmap.md is missing}"
fi

# --- research runs in a project session (#331) --------------------------
# The default scope comes from session_root.sh; a project digest needs a
# project issue (no --skill research --type project); a workspace-digest
# write from a project session hands back through capture.sh; and the
# project lessons (rules check, generic queries, pending sources) stay.
RES="$SKILLS/research/SKILL.md"
has "$RES" "research: default scope from the session root" \
    '"$WS_ROOT/.agent/scripts/session_root.sh"' \
    "No \`--scope\` means the digest of the session's root"
has "$RES" "research: --skill research is for workspace worktrees only" \
    '`--skill research` is for workspace worktrees only: `worktree_create.sh` rejects `--skill research --type project`'
has "$RES" "research: a workspace-digest write from a project session hands back" \
    'a workspace-digest **write** from a project session does not create a workspace worktree' \
    "cat > \"\$f\" <<'RESEARCH_TEXT_END' research for the workspace digest:" \
    'a line `EOF` in web text would close it early' \
    '"$WS_ROOT/.agent/scripts/capture.sh" "$(cat "$f")"' \
    "open it only after the user's yes"
has "$RES" "research: project rules read before editing a project digest" \
    "Before editing a project digest (not only before committing it), read the project's \`.agents/README.md\` for rules about what may be committed" \
    'keep project-private data (site names, locations, unpublished results, anything the rules keep in the project) out of their text'
has "$RES" "research: no real locations in web queries" \
    'no real coordinates, bounding boxes, site names or addresses, unless the owner approves that query' \
    'Pass this rule in every sub-agent prompt'
has "$RES" "research: sources-pending mark" \
    '`**Sources**: pending`' '`--refresh` takes pending entries first'
has "$RES" "research: the workspace digest is written in the worktree, not \$WS_ROOT" \
    'at that path relative to the worktree'"'"'s root, never as `$WS_ROOT/.agent/knowledge/research_digest.md`'
has "$RES" "research: the workspace issue is opened with -R naming the workspace repo" \
    'ws_repo="$(cd "$WS_ROOT" && gh repo view --json nameWithOwner --jq .nameWithOwner)"' \
    'GITBUG_CREATE= "$WS_ROOT/.agent/scripts/gh_create_issue.sh" -R "$ws_repo" --title "$(cat "$t")" --body-file "$b"'
has "$RES" "research: hand-back snippets keep the script's exit status and check the repo lookup" \
    '"$(cat "$f")"; rc=$? rm -f "$f"; [ "$rc" -eq 0 ]' \
    'if [ -n "$ws_repo" ]; then' 'rm -f "$t" "$b"; [ "$rc" -eq 0 ]' \
    'git push -u origin HEAD && \'
has "$RES" "research: the worktree path is carried, not a sourced cd" \
    '"$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill research --type workspace --print-path' \
    '"$WS_ROOT/.agent/scripts/worktree_enter.sh" --issue <N> --type project --print-path' \
    'chain every command after `cd "<worktree path>" &&`'
has "$RES" "research: the digest commit sources the identity in its own chain" \
    'source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \ git add <digest path> && \ git commit'
has "$RES" "research: adding research hands back after the survey, instead of steps 5 to 8" \
    'run steps 2 to 4 (step 4 against `$WS_ROOT/.agent/knowledge/research_digest.md` for the workspace digest), then hand the drafted entry back instead of steps 5 to 8'
has "$RES" "research: an ingest hand-back follows Project rules and checks the digest first" \
    'Before handing back, follow Project rules for the hand-back text and check the target digest for related entries'
has "$RES" "research: a project root that is not a git repository has no project digest" \
    'such a project has no project digest: do not pick one of its clones' \
    '`research for the <project> project digest (root is not a git repository):`'
has "$RES" "research: ingest decides the scope before setting anything up" \
    'Decide the scope before anything is set up' \
    'a workspace-digest write from a project session hands back (see Scope) and stops here'
has "$RES" "research: a workspace refresh from a project session hands back" \
    'A refresh of the workspace digest from a project session reads and re-surveys but writes nothing'
has "$RES" "research: the PR is opened through the signing wrapper" \
    '"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --title' '`Closes #<N>` for a project digest'
# The one sentence that names it (to say why not) is filtered out by
# itself, so a real command on any other line still fails.
bare_fill="$(grep -nF 'gh pr create --fill' "$RES" 2>/dev/null \
    | grep -vF 'a bare `gh pr create --fill` does neither' || true)"
if [[ -n "$bare_fill" ]]; then
    fail "research still opens its PR with a bare gh pr create --fill:"
    head -n3 <<< "$bare_fill" | sed 's/^/        /'
else
    pass "research opens no PR with a bare gh pr create --fill"
fi
no_empty_guard="$(grep -nF 'cat ~/.claude/agent-workspace-root' "$RES" | grep -vF 'WS_ROOT="${WS_ROOT:-.}"' || true)"
if [[ -n "$no_empty_guard" ]]; then
    fail "research: a \$WS_ROOT resolution lacks the empty-file guard WS_ROOT=\"\${WS_ROOT:-.}\":"
    head -n3 <<< "$no_empty_guard" | sed 's/^/        /'
else
    pass "research: every \$WS_ROOT resolution also guards an empty file"
fi
# Any argument to capture.sh other than "$(cat <file>)" puts web text in
# double quotes (or single quotes) on the command line itself.
bad_capture="$(grep -nF 'capture.sh" ' "$RES" 2>/dev/null \
    | grep -vF 'capture.sh" "$(cat ' || true)"
if [[ -n "$bad_capture" ]]; then
    fail "research passes capture.sh text other than \"\$(cat <file>)\":"
    head -n3 <<< "$bad_capture" | sed 's/^/        /'
else
    pass "research passes capture.sh its text only as \"\$(cat <file>)\""
fi
if grep -qE "<<-?[[:space:]]*'EOF'" "$RES" 2>/dev/null; then
    fail "research writes web text through a heredoc delimited EOF (a line EOF in it would close the heredoc early)"
else
    pass "research's web-text heredocs use a delimiter other than EOF"
fi
if grep -qF '**Location**: `$WS_ROOT/' "$RES" 2>/dev/null; then
    fail "research still gives a digest location under \$WS_ROOT (the main checkout)"
else
    pass "research gives no digest location under \$WS_ROOT"
fi
if grep -qF 'manifest repo' "$RES" 2>/dev/null; then
    fail "research still says the project digest lives in the manifest repo"
else
    pass "research no longer names the manifest repo"
fi

# --- The README goal with no section name (#477): review-issue tells
# reviews to write that README line's opening words, word for word, in a
# Serves line. Rewording either file alone leaves the instruction naming a
# goal the README no longer states, so both must still carry the phrase.
# (The sit-rep no longer marks work by this phrase: since #563 it marks
# work by the Direction line that names it.)
for f in README.md .claude/skills/review-issue/SKILL.md; do
    if grep -qiF 'A safeguard has to earn its cost' "$WS_ROOT/$f"; then
        pass "unnamed goal phrase: $f carries \"A safeguard has to earn its cost\""
    else
        fail "unnamed goal phrase: $f no longer carries \"A safeguard has to earn its cost\" (review-issue's Serves rule quotes the README line)"
    fi
done

# --- The repository on every gh call (issue 581): review-issue, plan-task
# and review-plan get the repository from issue_repo.sh, never from the
# directory gh runs in, and never from a placeholder an agent fills in.
# Every code block is a new shell, so each fenced block holding a
# `gh issue` or `gh pr` line asks the helper itself (the guard line below,
# before the first such line), and every such line names the repository
# with its host: -R "github.com/$_REPO" (an environment GH_HOST cannot send
# it elsewhere). The guard prints the helper's exit code and points to the
# skill's per-exit table; it does not say "stop" (exit 4 is ordinary).
REPO_GUARD='_REPO=$("$WS_ROOT/.agent/scripts/issue_repo.sh" "<ref>") || { _rc=$?; echo "issue_repo.sh exit $_rc: this block makes no gh call; see the Repository by exit code table"; exit "$_rc"; }'
REPO_FLAG='-R "github.com/$_REPO"'
# gh_blocks_named <file>: prints one line per fault (empty when none) and
# the count of gh-calling blocks on the last line as "blocks=<n>".
gh_blocks_named() {
    awk -v guard="$REPO_GUARD" -v flag="$REPO_FLAG" '
        function done_block() {
            if (ngh > 0) {
                blocks++
                if (!ws) print "block at line " start ": no WS_ROOT line before the guard"
                if (!gpos) print "block at line " start ": no issue_repo.sh guard line"
                else if (gpos > firstgh) print "block at line " start ": the guard comes after the first gh call"
            }
        }
        /^[[:space:]]*```/ {
            if (!inb) { inb = 1; start = NR; ngh = 0; gpos = 0; ws = 0; firstgh = 0; n = 0 }
            else { done_block(); inb = 0 }
            next
        }
        !inb { next }
        { n++ }
        index($0, "WS_ROOT=\"$(cat ~/.claude/agent-workspace-root") && !gpos { ws = 1 }
        $0 == guard && !gpos { gpos = n }
        /(^|[^A-Za-z0-9_-])gh (issue|pr) / && $0 !~ /^[[:space:]]*#/ {
            ngh++
            if (!firstgh) firstgh = n
            if (index($0, flag) == 0) print "line " NR ": gh call without " flag ": " $0
        }
        END { print "blocks=" blocks + 0 }
    ' "$1"
}
for name in review-issue plan-task review-plan; do
    f="$SKILLS/$name/SKILL.md"
    [[ -f "$f" ]] || { fail "expected skill is missing: $name"; continue; }
    out="$(gh_blocks_named "$f")"
    nblocks="${out##*blocks=}"
    faults="$(grep -v '^blocks=' <<< "$out" || true)"
    if [[ -z "$faults" && "$nblocks" -gt 0 ]]; then
        pass "$name: each of its $nblocks gh-calling blocks asks issue_repo.sh first and names $REPO_FLAG on every gh issue/pr line"
    else
        fail "$name: gh calls that do not name the repository from issue_repo.sh (blocks=$nblocks):"
        printf '%s\n' "${faults:-no gh-calling block found}" | head -n5 | sed 's/^/        /'
    fi
    has "$f" "$name: calls issue_repo.sh through \$WS_ROOT, with the per-exit table and the guard" \
        '"$WS_ROOT/.agent/scripts/issue_repo.sh"' '#### Repository by exit code' "$REPO_GUARD" \
        'echo "Repository: $_REPO"' '_REPO_SLUG="$_REPO"' \
        '| any other (127: the script is missing'
    if grep -qF '_REPO_SLUG="<owner/repo>"' "$f"; then
        fail "$name: still leaves the git-bug slug as a placeholder an agent fills in"
    else
        pass "$name: no hand-filled _REPO_SLUG placeholder"
    fi
    if grep -qF 'gh issue view <N> --json url' "$f"; then
        fail "$name: still asks gh issue view <N> --json url (a bare call from the cwd)"
    else
        pass "$name: no bare gh issue view <N> --json url"
    fi
    bash_blocks_parse "$f" "$name"
done
for name in review-issue plan-task; do
    has "$SKILLS/$name/SKILL.md" "$name: a dispatched phase ends partial on exit 4 or 5, naming the text it needs" \
        'A dispatched phase cannot ask the owner.' 'gives exit 4 or 5' '`**Status**: partial`' \
        'naming the text it needs (the title and body of issue `<ref>`)' 'The host asks the owner.'
done
has "$SKILLS/plan-task/SKILL.md" "plan-task: step 4's type is a local comparison with the workspace's repository" \
    'compare the repository step 1 printed with the workspace'"'"'s own, with no `gh` call' \
    '_WS_SLUG=$(extract_gh_slug "$(git -C "$WS_ROOT" remote get-url origin 2>/dev/null)")' \
    'On exit 4 or 5 in step 1 the type is the session'"'"'s root instead'
has "$SKILLS/review-issue/SKILL.md" "review-issue: step 8 records a review with no posted comment" \
    'When step 7 posted nothing (exit 4 or 5 in step 1)' 'No comment was posted: <the reason, from step 1>.'
has "$SKILLS/review-plan/SKILL.md" "review-plan: step 0 finds the repository; exit 4 and 5 review the plan alone" \
    '### 0. Find the repository' 'Issue context unavailable' 'the review rests on the plan alone'
# The session-root rule (issue 581, round 1): an issue's local records are
# read or written only when issue_repo.sh says the issue is this
# checkout's. Each fenced block that persists an entry, resolves the
# work-plans directory or looks for an issue's plan asks the helper first,
# with the guard above (exit 0 only) or the records guard (exit 0, or 4 and
# 5, which only a bare number gives), so a qualified ref naming another
# repository (exit 6) stops the block before the record is touched.
REC_GUARD='"$WS_ROOT/.agent/scripts/issue_repo.sh" "<ref>" >/dev/null; _rc=$?; case "$_rc" in 0|4|5) ;; *) echo "issue_repo.sh exit $_rc: this block reads and writes no records; see the Repository by exit code table"; exit "$_rc" ;; esac'
# records_blocks_guarded <file>: one line per fault, then "blocks=<n>".
records_blocks_guarded() {
    awk -v g1="$REPO_GUARD" -v g2="$REC_GUARD" '
        /^[[:space:]]*```/ {
            if (!inb) { inb = 1; start = NR; guard = 0; ws = 0; hit = 0 }
            else {
                if (hit) blocks++
                inb = 0
            }
            next
        }
        !inb || hit { next }
        index($0, "WS_ROOT=\"$(cat ~/.claude/agent-workspace-root") && !guard { ws = 1 }
        ($0 == g1 || $0 == g2) && ws { guard = 1 }
        /review_progress\.sh persist|resolve_work_plans_dir <N>|work-plans\/issue-<N>\/plan\.md"/ && $0 !~ /^[[:space:]]*#/ {
            hit = 1
            if (!guard) print "block at line " start ": records touched at line " NR " before an issue_repo.sh guard"
        }
        END { print "blocks=" blocks + 0 }
    ' "$1"
}
for name in review-issue plan-task review-plan; do
    f="$SKILLS/$name/SKILL.md"
    [[ -f "$f" ]] || continue
    out="$(records_blocks_guarded "$f")"
    nblocks="${out##*blocks=}"
    faults="$(grep -v '^blocks=' <<< "$out" || true)"
    if [[ -z "$faults" && "$nblocks" -gt 0 ]]; then
        pass "$name: each of its $nblocks records blocks asks issue_repo.sh before touching a record"
    else
        fail "$name: records blocks without an issue_repo.sh guard (blocks=$nblocks):"
        printf '%s\n' "${faults:-no records block found}" | head -n5 | sed 's/^/        /'
    fi
    has "$f" "$name: exit 6 (another repository's issue) stops the skill" \
        '| 6 | Stops before' 'names another repository than this checkout'"'"'s' \
        'from a checkout of that repository (the session-root rule)'
    has "$f" "$name: the exit-4 row names the SSH host alias case" \
        'An origin through an SSH host alias (`git@<alias>:owner/repo.git`) or `ssh.github.com:443` lands here too although `gh` resolves it: only an origin URL on github.com is read as a GitHub repository, so use the bare number there'
    # An issue title is anyone's text: never inside double quotes in a
    # shell command, always through a quoted heredoc.
    if grep -qF '"<issue title>"' "$f"; then
        fail "$name: writes <issue title> inside double quotes (a backtick or \$ in it would run or expand)"
    else
        pass "$name: no <issue title> inside double quotes"
    fi
    has "$f" "$name: the issue title goes through a quoted heredoc" \
        "ISSUE_TITLE=\$(cat <<'TITLE_EOF' <issue title> TITLE_EOF )"
done
has "$SKILLS/plan-task/SKILL.md" "plan-task: the draft PR's head names origin's owner when origin is a fork of \$_REPO" \
    '_HEAD="${_ORIGIN_SLUG%%/*}:$CURRENT_BRANCH"' \
    'gh pr create -R "github.com/$_REPO" --draft --head "$_HEAD"'
has "$SKILLS/plan-task/SKILL.md" "plan-task: an existing PR is matched on the head repository's owner too, and two stop the step" \
    '--json url,headRepositoryOwner' 'select((.headRepositoryOwner.login | ascii_downcase) == \"${_HEAD_OWNER,,}\")' \
    'not editing any:'
has "$SKILLS/plan-task/SKILL.md" "plan-task: steps 6 and 7 resolve what they need in their own shell, free text through quoted heredocs" \
    "SUMMARY=\$(cat <<'SUMMARY_EOF' <one-line summary of the approach> SUMMARY_EOF )" \
    'PLAN_SHA=$("$WS_ROOT/.agent/scripts/review_progress.sh" plan-sha --plan "$WORK_PLANS_DIR/plan.md") || exit 1' \
    "cat <<'ENTRY_BODY' <1-2 sentence summary of the approach> ENTRY_BODY"
if grep -qE '<<ENTRY$' "$SKILLS/plan-task/SKILL.md"; then
    fail "plan-task: an unquoted <<ENTRY heredoc is back (a backtick in the summary would run)"
else
    pass "plan-task: no unquoted ENTRY heredoc"
fi
if grep -qF ".[0].url" "$SKILLS/plan-task/SKILL.md"; then
    fail "plan-task: still takes the first pull request on the branch name (.[0].url)"
else
    pass "plan-task: no first-match pull request lookup"
fi
has "$SKILLS/review-plan/SKILL.md" "review-plan: step 0 names both branch forms and which number <N> is in the PR form" \
    '`feature/ISSUE-<issue>-<description>` (case ignored), else the pull request number `<N>`' \
    '`<N>` is the issue number everywhere except in step 1'"'"'s **PR number** form and the Step 5 note'"'"'s PR lines, where `<N>` is the pull request number and `<issue>` the issue number'
if grep -qF 'wt_registry_worktree_dirs' "$SKILLS/review-plan/SKILL.md"; then
    fail "review-plan: the --issue lookup still searches registered projects' worktrees by number"
else
    pass "review-plan: the --issue lookup searches no registered project's worktrees"
fi
has "$SKILLS/review-plan/SKILL.md" "review-plan: the --issue lookup is this checkout's plan, then the workspace worktree, then a stop naming both paths" \
    'Registered projects'"'"' worktrees are not searched' \
    'echo "No plan for issue <N>: looked at $plan and $plan2.'
has "$SKILLS/review-plan/SKILL.md" "review-plan: the file path form reads only a plan in this checkout, and its example is this checkout's" \
    '**File path** (e.g., `/review-plan ./.agent/work-plans/issue-45/plan.md`)' \
    '_t=$(cd "$(dirname "$PLAN_ARG")" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) && _OWN=$(cd "$_t" && pwd -P)' \
    'if [ -z "$_TOP" ] || [ "$_OWN" != "$_TOP" ]; then' \
    'Run review-plan from ${_OWN:-the checkout that holds it}.'
has "$SKILLS/review-plan/SKILL.md" "review-plan: the PR number form stops where origin is not \$_REPO (it fetches the head from origin)" \
    'if [ "${_ORIGIN_SLUG,,}" != "${_REPO,,}" ]; then' \
    'the PR number form is not supported in this checkout'
# The pin itself catches a block that lost its guard or a gh line that lost
# its -R (a mutation of review-issue's text).
MUT="$(mktemp)"
grep -vxF -- "$REC_GUARD" "$SKILLS/review-issue/SKILL.md" > "$MUT"
if grep -q 'before an issue_repo.sh guard' <<< "$(records_blocks_guarded "$MUT")"; then
    pass "the records-block pin fails a block whose records guard was removed"
else
    fail "the records-block pin did not notice a block whose records guard was removed"
fi
awk -v guard="$REPO_GUARD" '$0 == guard { if (++k == 2) next } { print }' \
    "$SKILLS/review-issue/SKILL.md" > "$MUT"
if grep -q 'no issue_repo.sh guard line' <<< "$(gh_blocks_named "$MUT")"; then
    pass "the gh-block pin fails a block whose guard was removed"
else
    fail "the gh-block pin did not notice a block whose guard was removed"
fi
sed 's| -R "github.com/$_REPO" --body-file| --body-file|' "$SKILLS/review-issue/SKILL.md" > "$MUT"
if grep -q 'gh call without' <<< "$(gh_blocks_named "$MUT")"; then
    pass "the gh-block pin fails a gh line whose -R was removed"
else
    fail "the gh-block pin did not notice a gh line whose -R was removed"
fi
rm -f "$MUT"

# --- review-plan by PR number reads the plan file at the PR head (#579):
# the PR body is a snapshot plan-task copied once, so a review that reads
# it can judge stale text. Step 1 and the Step 5 note fetch the same way.
has "$SKILLS/review-plan/SKILL.md" "review-plan's PR form reads the plan at headRefOid, never the body or a comment" \
    '--json title,baseRefName,headRefName,headRefOid,files,url' \
    'select(test("^[.]agent/work-plans/issue-[0-9]+/plan[.]md$"))' \
    "--json closingIssuesReferences --jq '.closingIssuesReferences[].number'" \
    'Only when that file does not exist at the head' \
    'Never search other worktrees or registered projects' \
    "stop and show git's message; never read another copy" \
    'git cat-file -e "<headRefOid>^{commit}"' \
    'The PR body is a snapshot of the plan' \
    'Never review the body, or a PR comment, as the plan' \
    'git fetch -q origin "pull/<N>/head"' \
    'git show <headRefOid>:./.agent/work-plans/issue-<issue>/plan.md'

echo ""
echo "test_skill_paths: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
