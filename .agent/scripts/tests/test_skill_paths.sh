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
# Path scan scope: SKILL.md files and the references/*.md files beside them
# (a carved skill, issue 258) ONLY; a carved skill's reference files are also
# checked to be named in its SKILL.md. The tracked .claude/settings.json keeps its two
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
#      NOT guarded: docs/, README.md, CLAUDE.md and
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
    # A carved skill's references/ files (issue 258) are scanned the same
    # way, each on its own, since they are read in the same sessions.
    refs=()
    for rf in "$d"references/*.md; do [[ -f "$rf" ]] && refs+=("$rf"); done
    for sf in "$f" ${refs[@]+"${refs[@]}"}; do
        what="$name ($scope)"
        [[ "$sf" == "$f" ]] || what="$name ($scope) references/$(basename "$sf")"
        # A reference file has no frontmatter (reference_problems below
        # fails one that opens with ---), so none is stripped from it.
        isref=0; [[ "$sf" == "$f" ]] || isref=1
        body="$(awk -v isref="$isref" '
            !isref && NR == 1 && $0 == "---" { fm = 1; next }
            fm { if ($0 == "---") fm = 0; next }
            /^## Workspace root[[:space:]]*$/ { skip = 1; next }
            skip && /^## / { skip = 0 }
            /skill-paths: patterns-not-commands/ { tbl = 1; next }
            tbl && /^[[:space:]]*\|/ { next }
            tbl && /^[[:space:]]*$/ { next }
            tbl { tbl = 0 }
            !skip { print }
        ' "$sf")"

        hits="$(grep -nE "$BAD_RE" <<< "$body" || true)"
        if [[ -z "$hits" ]]; then
            pass "$what: no workspace-relative paths outside the idiom section"
        else
            n=$(grep -c . <<< "$hits")
            fail "$what: $n workspace-relative reference(s) -- write them as \$WS_ROOT/.agent/scripts/... :"
            head -n3 <<< "$hits" | sed 's/^/        /'
        fi
    done

    # A skill that uses $WS_ROOT, in its SKILL.md or in a reference file,
    # must also say where it comes from, in its SKILL.md itself: the entry
    # file is the one always loaded, and its own commands use $WS_ROOT, so a
    # source line only in a reference file is not read before they run...
    if grep -q '\$WS_ROOT' "$f" ${refs[@]+"${refs[@]}"}; then
        if grep -q 'agent-workspace-root' "$f"; then
            pass "$name ($scope): \$WS_ROOT is resolved from ~/.claude/agent-workspace-root in SKILL.md"
        else
            fail "$name ($scope): uses \$WS_ROOT but its SKILL.md never says it comes from ~/.claude/agent-workspace-root"
        fi

        # ...and EVERY resolution must carry the `|| echo .` fallback. The
        # user tier is optional (ADR-0016, and --check says so), so without
        # the fallback $WS_ROOT is empty on a machine that never installed
        # it and every command becomes `/.agent/scripts/...` -- a regression
        # on the relative path this idiom replaced.
        bare=$(grep -nF 'cat ~/.claude/agent-workspace-root' "$f" ${refs[@]+"${refs[@]}"} /dev/null \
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

# A carved skill's reference files (issue 258): every `references/<file>`
# its SKILL.md names exists, every file in references/ is named in SKILL.md
# (so none is reached only through another reference file), a name in a
# reference file is also named in SKILL.md, each is a readable file, none is empty or
# whitespace only (a procedure deleted but kept as a file), no reference
# file opens with a `---` line (it has no frontmatter), and a reference file of more
# than 100 lines opens with a table of contents (a `Contents` heading in its
# first ten lines), so a partial read still sees what it holds. It runs for
# every skill that has a references/ folder or whose SKILL.md names a
# `references/` path, so a SKILL.md whose folder was deleted still fails.
# reference_problems <skill dir>: prints one line per problem.
reference_problems() {
    local d="$1" named r rf r2
    named="$(grep -oE 'references/[A-Za-z0-9_.-]+\.md' "$d/SKILL.md" | sort -u)"
    while IFS= read -r r; do
        [[ -z "$r" || -f "$d/$r" ]] && continue
        echo "SKILL.md names $r, which does not exist"
    done <<< "$named"
    for rf in "$d"/references/*; do
        [[ -e "$rf" ]] || continue
        r="references/$(basename "$rf")"
        if [[ "$rf" != *.md ]]; then
            echo "$r is not a .md file"; continue
        fi
        grep -qxF "$r" <<< "$named" || echo "$r is not named in SKILL.md"
        # A folder named x.md, or a file that cannot be read, is not a reference
        # file at all; said apart from an empty one, and nothing else is read.
        if [[ ! -f "$rf" || ! -r "$rf" ]]; then
            echo "$r is not a readable file"; continue
        fi
        grep -q '[^[:space:]]' "$rf" || echo "$r is empty"
        while IFS= read -r r2; do
            [[ -z "$r2" ]] && continue
            grep -qxF "$r2" <<< "$named" || echo "$r names $r2, which SKILL.md does not name"
        done < <(grep -oE 'references/[A-Za-z0-9_.-]+\.md' "$rf" | sort -u)
        [[ "$(head -n 1 "$rf")" == "---" ]] && echo "$r opens with a --- line; a reference file has no frontmatter"
        if (( $(wc -l < "$rf") > 100 )) && ! head -n 10 "$rf" | grep -qE '^#+ Contents[[:space:]]*$'; then
            echo "$r is over 100 lines and does not open with a Contents heading"
        fi
    done
    return 0
}
for d in "$SKILLS"/*/; do
    d="${d%/}"
    [[ -f "$d/SKILL.md" ]] || continue
    [[ -d "$d/references" ]] || grep -qE 'references/[A-Za-z0-9_.-]+\.md' "$d/SKILL.md" || continue
    name="$(basename "$d")"
    problems="$(reference_problems "$d")"
    if [[ -z "$problems" ]]; then
        pass "$name: every reference file is named in SKILL.md and exists, and each over 100 lines opens with its contents"
    else
        while IFS= read -r p; do fail "$name: $p"; done <<< "$problems"
    fi
done
# The guard on a fixture: a SKILL.md naming a reference file whose whole
# references/ folder is gone must fail, and so must one naming a file the
# folder lacks.
RP_FIX="$(mktemp -d)" || RP_FIX=""
# Stop at once without a folder: the fixture would be written under /.
[[ -n "$RP_FIX" && -d "$RP_FIX" ]] || { echo "test_skill_paths: mktemp -d failed" >&2; exit 2; }
printf '# S\n\n- Before a write, read `references/writes.md`; it holds the writes.\n' > "$RP_FIX/SKILL.md"
if grep -qF 'SKILL.md names references/writes.md, which does not exist' <<< "$(reference_problems "$RP_FIX")"; then
    pass "reference guard: a SKILL.md naming references/<file> with no references/ folder fails"
else
    fail "reference guard: a SKILL.md naming references/<file> with no references/ folder passes"
fi
mkdir "$RP_FIX/references"
printf '## Other\n' > "$RP_FIX/references/other.md"
rp_out="$(reference_problems "$RP_FIX")"
if grep -qF 'SKILL.md names references/writes.md, which does not exist' <<< "$rp_out" \
    && grep -qF 'references/other.md is not named in SKILL.md' <<< "$rp_out"; then
    pass "reference guard: a missing named file and an unnamed file in references/ both fail"
else
    fail "reference guard: a missing named file or an unnamed file in references/ passes ($rp_out)"
fi
printf -- '- Before a write, read `references/fm.md`; it holds the frontmatter case.\n' >> "$RP_FIX/SKILL.md"
printf -- '---\n## Fm\n\nA body with no closing line.\n' > "$RP_FIX/references/fm.md"
if grep -qF 'references/fm.md opens with a --- line; a reference file has no frontmatter' <<< "$(reference_problems "$RP_FIX")"; then
    pass "reference guard: a reference file that opens with a --- line fails"
else
    fail "reference guard: a reference file that opens with a --- line passes"
fi
printf -- '- Before a write, read `references/blank.md` and `references/void.md`.\n' >> "$RP_FIX/SKILL.md"
printf ' \n\t\n' > "$RP_FIX/references/blank.md"
: > "$RP_FIX/references/void.md"
rp_out="$(reference_problems "$RP_FIX")"
if grep -qF 'references/blank.md is empty' <<< "$rp_out" \
    && grep -qF 'references/void.md is empty' <<< "$rp_out" \
    && ! grep -qF 'references/other.md is empty' <<< "$rp_out"; then
    pass "reference guard: an empty and a whitespace-only reference file both fail"
else
    fail "reference guard: an empty or a whitespace-only reference file passes ($rp_out)"
fi
printf -- '- Before a write, read `references/dir.md`.\n' >> "$RP_FIX/SKILL.md"
mkdir "$RP_FIX/references/dir.md"
rp_out="$(reference_problems "$RP_FIX")"
if grep -qF 'references/dir.md is not a readable file' <<< "$rp_out" \
    && ! grep -qF 'references/dir.md is empty' <<< "$rp_out"; then
    pass "reference guard: a folder named references/<x>.md fails as not a readable file, not as empty"
else
    fail "reference guard: a folder named references/<x>.md passes or is called empty ($rp_out)"
fi
rm -f "$RP_FIX/SKILL.md" "$RP_FIX/references/other.md" "$RP_FIX/references/fm.md" \
    "$RP_FIX/references/blank.md" "$RP_FIX/references/void.md"
rmdir "$RP_FIX/references/dir.md" "$RP_FIX/references" "$RP_FIX"

if [[ "$scoped" -gt 0 ]]; then
    pass "scanned $scoped project-capable skill(s)"
else
    fail "no skill declares session_scope project or both -- the scoped set is empty, so this test proves nothing"
fi

# The frontmatter set itself: the scoped skills are a deliberate list, and a
# typo in the field name would silently drop a skill from the user tier.
for name in start-task plan-task review-plan review-code triage-reviews \
            test-engineering sitrep run-issue review-issue address-findings \
            orchestrator research brainstorm inspiration-tracker \
            design-discussion; do
    f="$SKILLS/$name/SKILL.md"
    [[ -f "$f" ]] || { fail "expected skill is missing: $name"; continue; }
    [[ "$(scope_of "$f")" == "both" ]] \
        && pass "$name declares session_scope: both" \
        || fail "$name should declare session_scope: both (got '$(scope_of "$f")')"
done
# Checked only when its folder exists: the skill is specific to one site, and
# its own text tells a fork that it may delete the folder.
name=unh-brand-guidelines
if [[ -d "$SKILLS/$name" ]]; then
    f="$SKILLS/$name/SKILL.md"
    [[ "$(scope_of "$f")" == "both" ]] \
        && pass "$name declares session_scope: both" \
        || fail "$name should declare session_scope: both (got '$(scope_of "$f")')"
fi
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
        '| `phase-failed` | `retry` | `takeover` |' '| `findings` | `address`, for a blocking finding only: `next` raises `findings` only with a blocking box open' \
        'When every open box is a suggestion by its text and only its label blocks (a misspelt one, such as `(suggestions)` or `(suggestion; Codex)`), the host does not answer: the owner does' \
        '| `merge` (deferring open findings); `address` when every open box is a suggestion by its text |' \
        '"No, ask me (Recommended)"). When every open box' \
        '| `publish` | `publish`; `address` only with a must-fix open.' '"No, publish (Recommended)") | `address` on suggestions alone |' \
        '| `rounds` | `publish`, `address` | — |' \
        '| `merge` | — | every answer |' '| `merge-refused` | — | every answer |' \
        'never lets the host do a phase'"'"'s work itself'
    has "$ORCH" "orchestrator: a repeated host answer is capped at two in a row (retry, revise at plan, address at rounds)" \
        'two host `retry` answers in a row for the same phase' \
        'two host `revise` answers at `plan` in a row' \
        'two host `address` answers at `rounds` in a row' \
        "that checkpoint's next answer is the owner's"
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
    if grep -qF -- '--skill review-issue`' <<< "$(tr '\n' ' ' < "$ORCH" | tr -s ' ')"; then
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
    if grep -qE 'without asking \(the owner already decided it\)|signed comment on the issue being driven is inside the outward boundary' <<< "$(tr '\n' ' ' < "$ORCH" | tr -s ' ')"; then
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
# Issue 258 carved the skill into SKILL.md and references/; each pin reads
# the file its text moved to, and a removed-text pin reads them all.
DD_DIR="$SKILLS/design-discussion"
DD="$DD_DIR/SKILL.md"
DD_ANCHOR="$DD_DIR/references/anchor-checks.md"
DD_DOCS="$DD_DIR/references/documents.md"
DD_RESUME="$DD_DIR/references/resume.md"
DD_WRITES="$DD_DIR/references/writes.md"
DD_RECORD="$DD_DIR/references/record.md"
DD_CREATE="$DD_DIR/references/create.md"
DD_NEEDS="$DD_DIR/references/needs-register.md"
dd_all() { cat "$DD" "$DD_DIR"/references/*.md 2>/dev/null; }
if [[ -f "$DD" ]]; then
    # The negative pins match on text read once into a variable, never on
    # a pipe from dd_all: the nine files are over the 64 KiB pipe buffer,
    # so under pipefail an early match by grep -q can kill the writer with
    # status 141 and the pin would pass with the forbidden text present.
    dd_raw="$(dd_all)"
    # Flattened like has(), so a re-wrapped old text is still found.
    dd_all_flat="$(tr '\n' ' ' <<< "$dd_raw" | tr -s ' ')"
    has "$DD_DOCS" "design-discussion: a project's goals, design and roadmap come from the lookup; a fallback is asked about" \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> roadmap' \
        'It is a suggestion: ask whether it is the project'"'"'s roadmap (or design) before relying on it' \
        '"$WS_ROOT/.agent/scripts/project_setting.sh" set <project> '"'"'<key>=<value>'"'"'' \
        'quoted as one argument in single quotes' \
        'as a write on its own yes' \
        'never as a fault of the project'
    has "$DD_DOCS" "design-discussion: a broken registry or an unknown project is not a refused setting" \
        'nothing, exit 2 with the reason `the registry <file> has errors`' \
        'Nothing, exit 3: no project is registered under that name'
    if grep -qF 'settled for good by #551' <<< "$dd_raw"; then
        fail "design-discussion still says where a project keeps its documents is unsettled"
    else
        pass "design-discussion no longer calls the documents' location unsettled"
    fi
    # Issue 596 part A: a root that is not a git repository (a folder of
    # package repositories) does not stop on its own github and issues
    # facts; the anchor names its repository. The two-case rule keys on the
    # audit's fixed evidence phrase, checked in both files so a rewording of
    # the audit breaks here rather than silently in the skill.
    DD_NOT_GIT='the root is not the top of a git repository, so it has no remote of its own'
    has "$DD_ANCHOR" "design-discussion step 0: the two-case stop rule keys on the audit's evidence for a root that is not a repository" \
        "\`github\` is \`no\` with the evidence \`$DD_NOT_GIT\`" \
        "\`github\` is \`no\` with any other evidence, or \`unknown\`" \
        'gh repo view github.com/<owner/repo> --json hasIssuesEnabled --jq .hasIssuesEnabled'
    has "$WS_ROOT/.agent/scripts/project_integration_audit.sh" "project_integration_audit.sh: the github fact's evidence for a root that is not a repository is the phrase design-discussion keys on" \
        "fact github no \"$DD_NOT_GIT\""
    # Flattened like has(), so a re-wrapped old stop is still found.
    if grep -qF '`github` is `no` or `unknown`' <<< "$dd_all_flat"; then
        fail "design-discussion still stops on github no or unknown for every root"
    else
        pass "design-discussion no longer stops on github no for a root that is not a repository"
    fi
    has "$DD_ANCHOR" "design-discussion step 0: a part in a package repository anchors there, a project-wide level on the home repository" \
        'A part that lives inside one package repository anchors on an issue of that repository' \
        "anchors on an issue of the project's home repository" \
        '# home_repo:' \
        'project_setting.sh set <project> home_repo=<repo>' \
        'Never fall back to the root and never guess a repository'
    has "$DD_ANCHOR" "design-discussion step 0: the anchor's package worktree route, its layer asked, --base when needed" \
        '/start-task --issue <owner/repo#N> --type project --project <project> --layer <layer> --package-repos <repo>' \
        'The layer is read from the checkout'"'"'s own path, so the two cannot disagree' \
        'Add `--base <branch>` naming the branch the drafts'"'"' branch starts from in two cases'
    has "$DD" "design-discussion: the level's own session bullet covers a root that is not a repository" \
        'At a root that is a repository of its own, `gh`, `sitrep_root.sh` and the worktree route all act on the session'"'"'s root'
    has "$DD_RESUME" "design-discussion step 1: a package anchor is read with -R and re-entered without --layer" \
        '/start-task --issue <owner/repo#N> --type project --project <project>`, never with `--layer` or `--package-repos` again'
    has "$DD_WRITES" "design-discussion step 7: a package anchor's comments and draft PR name its repository and base" \
        'each of these calls adds `-R github.com/<owner/repo>`' \
        '"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --draft -R github.com/<owner/repo> --base <base>' \
        "source it in the anchor repository's checkout (Step 0, \`references/anchor-checks.md\`) instead"
    has "$DD" "design-discussion carve: a carve at a root that is not a git repository is not supported yet" \
        'A carve at a root that is not a git repository is not supported yet'
    has "$DD_ANCHOR" "design-discussion step 0: the home checkout is records_home_root from the session's directory, and its refusal stops for every reason" \
        '(source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && records_home_root "$PWD")' \
        'When it refuses, show its message as printed and stop before any tracked write, whatever the reason'
    has "$DD_ANCHOR" "design-discussion step 0: the anchor checkout is the top of its own repository under the root, so a nested root never anchors on the enclosing repository" \
        'The same evidence is printed for a root nested inside another git repository' \
        'The checkout must be a repository of its own under the root: `git -C <checkout> rev-parse --show-toplevel` prints the checkout itself' \
        'and the checkout is not the root'
    has "$DD_ANCHOR" "design-discussion step 0: the anchor's owner/repo comes from scope_for_pr, origin's own URL must name github.com, and gh in the checkout must resolve the same repository" \
        '"$WS_ROOT/.agent/scripts/adapter" --project <project> scope_for_pr <checkout>' \
        'When it fails, show its message and stop before any tracked write' \
        'check that origin'"'"'s own URL names github.com, without printing the URL' \
        "git -C <checkout> remote get-url origin | grep -Eiq '^(https://([^/@]+@)?github\\.com/" \
        '(cd <checkout> && gh repo view --json nameWithOwner --jq .nameWithOwner)'
    # The round 1 text took <owner/repo> from the origin URL itself.
    if grep -qF 'is its checkout'"'"'s origin, `git -C <checkout> remote get-url origin`' <<< "$dd_all_flat"; then
        fail "design-discussion still takes <owner/repo> from the origin URL"
    else
        pass "design-discussion no longer takes <owner/repo> from the origin URL"
    fi
    has "$DD_ANCHOR" "design-discussion step 0: at a root of several distros the session is started in the distro's folder, and at the root itself the skill stops" \
        '"$WS_ROOT/.agent/scripts/adapter" --from "$PWD" --project <project> session_distro' \
        'a discussion there is held in a session started inside the distro'"'"'s folder' \
        'the fix is a session started in the distro'"'"'s folder'
    if grep -qF 'run the check that line prints' <<< "$dd_all_flat"; then
        fail "design-discussion still runs project_setting.sh list's several-distros check after a not-resolved stop"
    else
        pass "design-discussion has one several-distros rule, with no exception to the home stop"
    fi
    has "$DD_ANCHOR" "design-discussion step 0: a repository name on several lines of adapter repos is asked, and the checkout and the layer come from the one line chosen" \
        'When the name is on more than one line, show those lines and ask which one; the checkout and the layer (below) both come from that one line'
    has "$DD_ANCHOR" "design-discussion step 0: a session_distro refusal is shown as it is and stops" \
        'A refusal: show its message as it is and stop before any tracked write; when it says the root holds several distros'
    has "$DD_ANCHOR" "design-discussion step 0: the layer check names _unnamed, and the pin is read with repo_pin" \
        'A layer folder under `layers/main/` is named `<layer>_ws`, so the layer is its name without the `_ws`; anywhere else the folder'"'"'s name is the layer' \
        'or `_unnamed` when the layer folder is the root itself or a distro'"'"'s folder' \
        '"$WS_ROOT/.agent/scripts/adapter" --project <project> repo_pin <repo> --layer <layer>'
    # The order, not only the phrases: in the anchor repository's checks, the
    # distro, the checkout, scope_for_pr, the issues test, the layer and the pin
    # each come before the one place the anchor issue is offered.
    dd_flat="$(tr '\n' ' ' < "$DD_ANCHOR" | tr -s ' ')"
    dd_order_ok=1 dd_prev=0
    for dd_mark in '  - The distro. At a root' 'The checkout must be a repository of its own' \
            'scope_for_pr <checkout>` (ADR-0011)' '  - The issues test of the `yes` case, on that repository' \
            'The layer is read from the checkout'"'"'s own path' 'repo_pin <repo> --layer <layer>`' \
            '  - Only now offer the anchor issue' '/start-task --issue <owner/repo#N> --type project --project <project> --layer'; do
        dd_mark="$(tr -s ' ' <<< "$dd_mark")"
        dd_rest="${dd_flat#*"$dd_mark"}"
        if [[ "$dd_rest" == "$dd_flat" ]]; then dd_order_ok=0; break; fi
        dd_pos=$(( ${#dd_flat} - ${#dd_rest} ))
        if (( dd_pos <= dd_prev )); then dd_order_ok=0; break; fi
        dd_prev=$dd_pos
    done
    if (( dd_order_ok )); then
        pass "design-discussion step 0: every anchor-repository check comes before the anchor issue is offered, and the worktree after it"
    else
        fail "design-discussion step 0: the anchor-repository checks are out of order, or one is missing ('$dd_mark')"
    fi
    has "$DD" "design-discussion step 0: the anchor issue's offer waits for the anchor repository's checks" \
        'the offer waits until every check under the anchor repository (`references/anchor-checks.md`) has passed'
    has "$DD_ANCHOR" "design-discussion: the qualified ref is spelled as scope_for_pr printed it" \
        '`<owner/repo>` spelled exactly as `scope_for_pr` printed it, case included'
    has "$DD_WRITES" "design-discussion: the base's refusal stops the draft PR" \
        'When it refuses or prints no `base=` line, show that and open no pull request'
    has "$DD_RECORD" "design-discussion: the state file records a package anchor's base" \
        'for an anchor in a package repository, the base branch too (Step 1)'
    has "$DD_RESUME" "design-discussion: a resume runs again with the base the state file names" \
        'run again with the base the state file names if it differs'
    has "$DD_ANCHOR" "design-discussion: a package anchor's drafts are in the owning checkout dispatch_phase.sh where prints" \
        '"$WS_ROOT/.agent/scripts/dispatch_phase.sh" where --issue <owner/repo#N> --type project --project <project>` prints' \
        'Call it `<drafts>`' \
        'A document'"'"'s path in the drafts is its path under the anchor repository'"'"'s checkout'
    has "$DD_WRITES" "design-discussion: a package anchor's writes run in <drafts>, never the worktree's top folder" \
        '`<worktree>` is `<drafts>`, the owning repository'"'"'s checkout inside the package worktree, never the worktree'"'"'s top folder' \
        'push and run it from `<drafts>` (Step 0, `references/anchor-checks.md`)' \
        '"$WS_ROOT/.agent/scripts/dispatch_phase.sh" base --issue <owner/repo#N> --type project --project <project>` prints'
    # Issue 370, Create: the place is recorded first, drafts are reviewed in
    # the viewer with their notes outside the drafts' repository, and at a
    # root that is not a git repository the two checks' limits are said.
    has "$DD_CREATE" "design-discussion create: the review viewer, a fresh notes file each round in the session scratchpad, and only exit 0 with approve as a yes" \
        '"$WS_ROOT/.agent/scripts/review_viewer.py" <draft.md> --notes <session scratchpad>/<name>-<round>.notes.md' \
        'with a notes file new this round' \
        'Only exit 0 with `**Decision**: approve` is the yes to commit the draft' \
        'show the draft whole in the conversation, where the user'"'"'s yes is the yes to commit'
    has "$DD_CREATE" "design-discussion create: only the missing documents, and their settings recorded after the anchor and its checks, unset if abandoned" \
        'Create records and drafts only the design or roadmap the project lacks' \
        'Once the anchor issue exists and every Step 0 check that can refuse has passed, tell the user the branch the documents land on' \
        '`project_setting.sh unset <project> <key>`'
    has "$DD_CREATE" "design-discussion create: at a root that is not a repository, sitrep_checks runs on the drafts and says which lines it could not check" \
        '`sitrep_checks.sh --root <drafts> --roadmap <drafts>/<roadmap>`' \
        'say which lines were not checked, and do not call the roadmap landed on them' \
        'later work of rolker/agent_workspace#596'
    has "$DD_CREATE" "design-discussion create: sitrep_checks runs only on a drafted roadmap, and part rows must be true" \
        '`sitrep_checks.sh` only when Create drafted the roadmap' \
        'a `part` row not `true` included'
    has "$DD_CREATE" "design-discussion create: at a root that is not a repository, check_design_anchors reads only docs/design.md, never the setting" \
        '`check_design_anchors.sh <drafts>` reads `<drafts>/docs/design.md` and the fixed roadmap names there, not the settings' \
        'say those were not checked, never that the check passed'
    # Issue 370, Part D: the record (reasons and state) is kept in tracked
    # files beside the design, a state file per anchor issue, read on resume
    # from the files with no gh call; the issue's pointer is only a fallback,
    # and a discussion kept the old way is never mixed with files.
    has "$DD_RECORD" "design-discussion step 7: the record is a design_record/ folder beside the design, reasons.md per level and state-<N>.md per discussion" \
        'a folder `design_record/` beside the level'"'"'s design file: `docs/design_record/` for the workspace' \
        '`reasons.md`, one per level: one entry per decision' \
        '`state-<N>.md`, one per discussion, N the anchor issue'"'"'s number' \
        'A decision that is reversed has its entry revised in place; git keeps what it said before' \
        'It holds nothing git says better, such as whether a commit is pushed' \
        'offer to remove the file in the last commit: a state file is not history'
    has "$DD_RECORD" "design-discussion step 7: the pointer comment says only where the record is, is offered for file records only, and is replaced by a new one, never edited" \
        'For a record kept in files, after the branch'"'"'s first push, offer one comment on the anchor issue whose body opens with the line `## Design record: <level>`' \
        '"The record is kept in these files; this comment only says where."' \
        'offer a new pointer, never an edit; the latest for the level wins' \
        'It is for a person reading the issue, and for a session whose `--dir` finds nothing (Step 1, `none`, `references/resume.md`)'
    has "$DD_RESUME" "design-discussion step 1: a resume runs design_record.sh, whose header holds its usage; its paths are absolute or from the repository's top" \
        'Else run `"$WS_ROOT/.agent/scripts/design_record.sh" --issue <N> --dir <record folder> --doc <design> --doc <roadmap>`' \
        '(paths absolute or from the repository'"'"'s top; its header lists the options and answers) and act on each'
    has "$DD_RESUME" "design-discussion step 1: one rule per answer of the script (exits, fetch, shallow, worktree, local, uncommitted, in flight, diverged, none)" \
        '- Exit 1 or 2: show its message and stop; for a missing base, pass `--base`.' \
        '`fetch=failed`: say origin could not be checked. `shallow=yes`: say `behind=` and `branch_commits=` may be short in this clone.' \
        '`worktree=`: every write goes there (`none`: the worktree route makes it first).' \
        '`local=behind`: first run `git merge --ff-only origin/feature/issue-<N>` in that worktree; when it refuses, say so and ask.' \
        '`uncommitted=`: say each; an uncommitted state file is the newest state, read first and never written over.' \
        '`in-flight`: read the state file and `reasons.md` at `ref=`, and the `## Design draft:` comments the state file lists' \
        'A `behind=` line is a commit after the state file: say the state may be behind (expected after a session cut off), offer a new one.' \
        '`diverged` (exit 3): say the two copies differ, name both, ask which to read; read it, and reconcile the two before any write.' \
        '`none`: an uncommitted state file is the state. Else look for the record, in order: this level'"'"'s pointer (its latest `## Design record: <level>` comment, Step 7, `references/record.md`) naming another folder or a branch it merged into (run again with that `--dir` or `--base`), the old way (Step 7, `references/record.md`), `## Design draft:` comments.' \
        'With none of those but `reasons.md` entries for issue <N> at `ref=` or `branch_commits=` above 0 (name the branch and that count), say no state file was found:' \
        'ended, cut off, folder moved (ask where), or other work on the issue.' \
        'Read the entries; say which when they or the user make it plain, else ask.' \
        'Then offer a state file, started only on a yes. Else it is new.'
    has "$DD_RESUME" "design-discussion step 1: a package anchor passes its checkout and its merge target to the script" \
        'pass `-C <checkout>` and `--base` the merge target: what `dispatch_phase.sh base` prints' \
        'or asked of the user when the branch merged elsewhere and was deleted'
    has "$DD_RECORD" "design-discussion: a discussion kept the old way has a concrete test, keeps its comments untouched, keeps its write rules and is never half in files" \
        'there is no pointer for the level or `reasons.md` entry for issue <N> at `ref=`, and the issue holds signed comments from this skill not headed `## Brainstorm:`, `## Design draft:` or `## Design record:`.' \
        'one `reasons.md` index entry for issue <N> linking the old reasons' \
        'they are never edited, deleted or copied whole' \
        'the one exception to one entry per decision' \
        'never half in comments and half in files' \
        'records as it did to its end: each reason and the state as signed comments on the anchor issue, each on its own yes' \
        '**A discussion kept the old way** (read only when Step 1 finds `none`, `references/resume.md`)'
    has "$DD_RECORD" "design-discussion step 7: the second pass reads the issue's comments too for a record kept the old way or in Design draft comments" \
        'reads only the tracked record (the documents and the record'"'"'s files, above; for an old-way or `## Design draft:` record, its comments too)'
    has "$DD_RECORD" "design-discussion step 7: the state file is removed in the last commit; reasons entries carry the issue to tell discussions apart; a Carve's record is beside the part" \
        'offer to remove the file in the last commit: a state file is not history' \
        'with the anchor issue'"'"'s number (it tells two discussions'"'"' entries apart)' \
        'resolve the merge conflict by keeping both' \
        'a Carve'"'"'s record goes beside the part'"'"'s own design, not the parent'"'"'s'
    has "$DD_DOCS" "design-discussion: an unrecorded document's answer is an open item as No document says (Step 0 Documents)" \
        'keep the answer as an open item as Step 7 "No document" (`references/record.md`) says'
    has "$DD_CREATE" "design-discussion: Create's confirmed branch is kept as No document says (Create step 2)" \
        'is kept as Step 7 "No document" (`references/record.md`) says'
    has "$DD_NEEDS" "design-discussion: the needs register's log is the one early entry" \
        'left empty and filled in when the design is rewritten: the one case where an entry is committed before its draft text'
    has "$DD" "design-discussion: the record needs the anchor issue" \
        '**No anchor issue, no record.**' \
        'the drafts and the record files go on its branch, and the pointer on the issue (Step 7)'
    has "$DD_RECORD" "design-discussion: a level with no place for the folder yet falls back to a headed comment the state file takes in" \
        'Until there is a design file or a roadmap to put the record beside, and for a document that belongs in another repository (Step 0, `references/anchor-checks.md`), they go in a signed comment on the anchor issue instead' \
        'opening with `## Design draft: <document or level>`. When the state file is first written it takes in their open items, and it lists each such comment'"'"'s link' \
        'a later comment'"'"'s link goes into the state file at the same stop'
    # Removed text (the old record in comments, the git prose the script
    # replaced, ended read from the pointer), flattened like has(), in the
    # entry file and every reference file.
    for dd_old in 'as a signed comment on the anchor issue (the decision, its reason' \
            'offer a state comment on the anchor issue' 'the next state comment offered' \
            'Undecided state' '"The why"' 'the drafts are on this machine only' \
            'state-<owner>-<repo>-<N>.md' 'marks an ended discussion' 'means the discussion ended' \
            'git ls-tree -r --name-only' 'git rev-list --left-right' 'a merge conflict keeps both' \
            'Step 1 resumes from the files and needs none' 'uncommitted=not-checked' \
            'the pointer offered at the move if the branch is pushed' '`test_design_record.sh` tests each case' \
            'The merge target is the branch the drafts'"'"' pull request targets' \
            'Committing a draft with its `reasons.md` entry applies to file records only' \
            'the issue holds a pointer to the record' \
            'with `reasons_exists=yes` or `ref=` the branch' \
            'status=ended' 'moved_to=' 'ended_by=' 'what Step 1 reads as ended' \
            'say the discussion ended or was cut off' 'the `behind=` list may be short' \
            'never an edit; the latest wins' 'the issue'"'"'s latest `## Design record:` comment'; do
        if grep -qF -- "$dd_old" <<< "$dd_all_flat"; then
            fail "design-discussion still says the removed text: '$dd_old'"
        else
            pass "design-discussion no longer says '$dd_old'"
        fi
    done
    if grep -qE 'Create is not available yet|Create comes in Part 2|comes in Part 2' <<< "$dd_all_flat"; then
        fail "design-discussion still says Create is not available"
    else
        pass "design-discussion no longer says Create is not available"
    fi
    # The writes.md and record.md pointers stay inside the part of the
    # entry file that survives a compaction (issue 258). Claude Code
    # re-attaches only the first 5,000 tokens of an invoked skill; the
    # limit takes that as 17,500 bytes, an estimate in bytes, not a
    # measured token count (.agent/knowledge/research_digest.md, entry
    # "Keeping a Large Agent Skill Small").
    DD_CUT_BYTES=17500
    # dd_pointer_end <file> <reference file>: prints "<count> <end>", the
    # number of lines that say to read references/<reference file> and the
    # byte offset, from the start of the file, where the first of them
    # ends; prints "0" when no line says it.
    dd_pointer_end() {
        LC_ALL=C awk -v n="read \`references/$2\` in this skill's folder" \
            'index($0, n) { c++; if (c == 1) e = o + length($0) } { o += length($0) + 1 }
             END { if (c) print c, e; else print 0 }' "$1"
    }
    # dd_cut_problems <file>: one failure message per pointer not found,
    # found on more than one line, or past the cut.
    dd_cut_problems() {
        local r count end phrase
        for r in writes.md record.md; do
            read -r count end <<< "$(dd_pointer_end "$1" "$r")"
            phrase="read \`references/$r\` in this skill's folder"
            if (( count == 0 )); then
                echo "the line that says to read references/$r is not found. The test finds it by the phrase \"$phrase\"; keep that phrase in the pointer line, or change the test's pattern (dd_pointer_end in .agent/scripts/tests/test_skill_paths.sh) in the same change."
            elif (( count > 1 )); then
                echo "the phrase \"$phrase\" is on $count lines. It must appear on one line only: the test measures the first line that carries it, so a second copy could hide a pointer that has moved past the cut."
            elif (( end > DD_CUT_BYTES )); then
                echo "the references/$r pointer ends at byte $end, past $DD_CUT_BYTES. Claude Code re-attaches only the first 5,000 tokens of an invoked skill after a compaction, taken here as $DD_CUT_BYTES bytes, and the writes.md and record.md pointers are how an agent in mid-conversation finds the write and record rules. Move text that sits ahead of the pointer into a reference file; do not shorten the pointers."
            fi
        done
        return 0
    }
    dd_cut_out="$(dd_cut_problems "$DD")"
    if [[ -z "$dd_cut_out" ]]; then
        pass "design-discussion: the writes.md and record.md pointers end by byte $DD_CUT_BYTES ($(dd_pointer_end "$DD" writes.md | cut -d' ' -f2), $(dd_pointer_end "$DD" record.md | cut -d' ' -f2))"
    else
        while IFS= read -r p; do
            fail "design-discussion: $p"
        done <<< "$dd_cut_out"
    fi
    # The pin on copies: filler ahead of the pointers, a pointer line
    # removed, and a pointer line repeated near the top must each fail,
    # each with its own message. The filler is DD_CUT_BYTES zeros and a newline, so any
    # pointer after it is past the cut whatever the file holds.
    DD_CUT_FIX="$(mktemp -d)" || DD_CUT_FIX=""
    [[ -n "$DD_CUT_FIX" && -d "$DD_CUT_FIX" ]] || { echo "test_skill_paths: mktemp -d failed" >&2; exit 2; }
    { printf '%0*d\n' "$DD_CUT_BYTES" 0; cat "$DD"; } > "$DD_CUT_FIX/filler.md"
    dd_fix_out="$(dd_cut_problems "$DD_CUT_FIX/filler.md")"
    if grep -qF 'the references/record.md pointer ends at byte' <<< "$dd_fix_out" \
            && grep -qF 'Move text that sits ahead of the pointer into a reference file' <<< "$dd_fix_out"; then
        pass "cut pin: filler that moves the record.md pointer past byte $DD_CUT_BYTES fails with the move-text message"
    else
        fail "cut pin: filler that moves the record.md pointer past byte $DD_CUT_BYTES does not fail with the move-text message"
    fi
    awk '!index($0, "read `references/writes.md` in this skill'"'"'s folder")' "$DD" > "$DD_CUT_FIX/removed.md"
    dd_fix_out="$(dd_cut_problems "$DD_CUT_FIX/removed.md")"
    if grep -qF 'the line that says to read references/writes.md is not found. The test finds it by the phrase' <<< "$dd_fix_out" \
            && grep -qF "keep that phrase in the pointer line, or change the test's pattern" <<< "$dd_fix_out" \
            && ! grep -qF 'Move text that sits ahead' <<< "$dd_fix_out"; then
        pass "cut pin: a removed writes.md pointer line fails with the not-found message"
    else
        fail "cut pin: a removed writes.md pointer line does not fail with the not-found message"
    fi
    dd_rec_line="$(grep -F 'read `references/record.md` in this skill'"'"'s folder' "$DD")"
    { head -n 1 "$DD"; printf '%s\n' "$dd_rec_line"; tail -n +2 "$DD"; } > "$DD_CUT_FIX/repeated.md"
    dd_fix_out="$(dd_cut_problems "$DD_CUT_FIX/repeated.md")"
    if grep -qF 'in this skill'"'"'s folder" is on 2 lines. It must appear on one line only' <<< "$dd_fix_out"; then
        pass "cut pin: a record.md pointer line repeated near the top fails with the one-line message"
    else
        fail "cut pin: a record.md pointer line repeated near the top does not fail with the one-line message"
    fi
    rm -f "$DD_CUT_FIX/filler.md" "$DD_CUT_FIX/removed.md" "$DD_CUT_FIX/repeated.md"
    rmdir "$DD_CUT_FIX"
    # A file with no bash block is not parsed (bash_blocks_parse fails on it).
    for dd_f in "$DD" "$DD_DIR"/references/*.md; do
        grep -q '^[[:space:]]*```bash' "$dd_f" || continue
        bash_blocks_parse "$dd_f" "design-discussion ${dd_f#"$DD_DIR"/}"
    done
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
if grep -qF 'shows him the comment and posts it on his yes, unless it is already there' <<< "$(tr '\n' ' ' < "$RI" | tr -s ' ')"; then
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
# run only their own suites. The host runs no full pass of its own, before
# the push or before the merge (owner, 2026-12-04, issue 696: "Drop it
# now"); CI on main after the merge and the nightly check where it is
# switched on catch the rest.
# Record-only commits wait for a code push, the push before merge_pr.sh, or
# a parked drive. test_dispatch_phase.sh pins the handoff text itself.
AF="$SKILLS/address-findings/SKILL.md"
has "$RI" "run-issue step 4: the hook rule skips the suites on every commit, runs only the pass's own suites, and the host runs no full pass (issue 696)" \
    '`SKIP=validate-script-tests` on every commit, its progress entry'"'"'s commit included' \
    'It runs no full pre-commit pass.' \
    '2026-12-04, issue 696: "Drop it now", which dropped the host'"'"'s local run before a pull request that his 2026-11-13 "yes, one local run before a pr" had set)' \
    'The host runs no full pre-commit pass of its own, before the push or before the merge (owner, 2026-12-04: "This is the kind of test I don'"'"'t want to have to wait on, especially if we run it nightly"; his choice, "Drop it now", issue 696).'
has "$RI" "run-issue step 7: publish goes straight to the dialog and the push, no host pass first (issue 696)" \
    '`action=checkpoint:publish`, and a `rounds` checkpoint answered `publish`, go straight to the checkpoint dialog and its record (step 6) and, on `publish`, to the push below: the host runs no full pass first'
# Issue 550, the merge-script part: that check holds where the root's
# ci_wait is wait, read with ci_wait.sh, never from memory.
has "$RI" "run-issue step 9: after publish CI on each push is the check, confirmed before the merge checkpoint, where the root's ci_wait is wait" \
    'Where this root'"'"'s `ci_wait` is `wait`, after publish CI on each push is the check on a fix pass'"'"'s commits' \
    'confirmed before the merge checkpoint, never assumed' \
    '"$WS_ROOT/.agent/scripts/ci_wait.sh" --root workspace --source' \
    'Never write a root'"'"'s choice into this skill'"'"'s reasoning from memory; read it.'
# Issue 696 (owner, 2026-12-04): no local pass before the merge question or
# on the merge answer; under never no CI wait and no local pass hold the
# merge (a running review check-run and his answer still do), and CI on main
# and the nightly check where it is switched on catch a bad merge: CI's
# failure in the sit-rep's failing-CI line, the nightly check's in its
# background-check results.
has "$RI" "run-issue step 9: no host pass before the merge, his words, and the sit-rep pointer (issue 696)" \
    'The host runs no full local pass before the merge question or on the merge answer: the owner dropped it on 2026-12-04 ("This is the kind of test I don'"'"'t want to have to wait on, especially if we run it nightly"; his choice, "Drop it now", issue 696).' \
    'So under `never`, the workspace'"'"'s setting included, no CI wait and no local pass hold the merge; only a review check-run still in progress (`merge_pr.sh`) and the owner'"'"'s own answer do.' \
    'whose failure shows in the sit-rep'"'"'s line for a failing CI run on the default branch, and the nightly check where it is switched on, which runs the shell suites and whose failures show in the sit-rep'"'"'s background-check results.' \
    'No local pass runs on his merge answer (step 9).'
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
# The script reference is generated from one-line summaries (issue 711), so
# this rule lives in the runner's own header.
RST="$WS_ROOT/.agent/scripts/tests/run_script_tests.sh"
has "$RST" "run_script_tests.sh header: the host runs no full pass (issue 696)" \
    'the host runs no full pass of its own (owner, 2026-12-04, issue #696)'
if grep -qF "the host runs the main checkout's" "$RST"; then
    fail "run_script_tests.sh header still has the host run the main checkout's pre-commit over the branch"
else
    pass "run_script_tests.sh header no longer has the host run pre-commit over the branch"
fi
TR="$SKILLS/triage-reviews/SKILL.md"
has "$TR" "triage-reviews: the CI vocabulary has none, and an empty ci_checks is never a pass" \
    '**CI**: <all-pass | failures-noted | pending | none>' \
    'An empty list is never a pass' \
    'It is never written as `all-pass`' \
    'A review check-run (`copilot-pull-request-reviewer`, there only when someone requested a Copilot review by hand) is a review, not CI'
has "$TR" "triage-reviews: the label vocabulary names cross-confirmed as a label to write, and a hint holding a blocking word blocks (issue 777)" \
    'Write `must-fix`, `cross-confirmed` (a must-fix two or more sources raised, listed first) or `suggestion`; `should-fix` and no label are read only on older entries.' \
    'A hint holding `must-fix`, `cross-confirmed` or `should-fix` anywhere blocks, whatever its first word'
has "$RI" "run-issue step 9: CI none is checked again before the merge checkpoint, and a fetch warning is pending on every re-fetch" \
    'After one that recorded `**CI**: none`, read `ci_checks` in this re-fetch'"'"'s output' \
    'there that warning is treated as `pending`, never as CI finished.' \
    'only a head on which still no check ran, read without that warning, is said in the dialog as no CI, never as CI passed.'
# Issue 550 review S7: the reporting half of that rule holds under both
# ci_wait values; only the holds are scoped to `wait`.
has "$RI" "run-issue step 9: a failed check-run fetch is never said as no CI or as passed, whatever the root's ci_wait" \
    'On every re-fetch, whatever triage recorded and whatever this root'"'"'s `ci_wait`, a `Warning: Failed to fetch CI check-runs` on its stderr means CI is not known: it is never said in the dialog as no CI and never as CI passed.' \
    'a failed check-run fetch as not known, as that bullet says'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the manifest no-code clause holds every day, in his words (P3)" \
    '"under the manifest work'"'"'s lighter level a pull request that changes no code gets no cross-model read, every day: yes" (owner, 2026-11-30)'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the manifest-work rule's host-written publish has one case, the fix pass (issue 777), and the merge is his alone (issue 696)" \
    'The one case: the `## Implementation` of the one fix pass for a must-fix' \
    '- `merge`: his answer alone, every answer. On his'
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the manifest-work follow-up issue takes triage's suggestions from every Integrated Review of the pull request, open or deferred, once each, and the checkpoint body feeds the merge question (issue 777)" \
    "with the suggestions from the \`publish\` checkpoint's body and from triage's suggestion boxes across this pull request's \`## Integrated Review\` entries, each suggestion once where several list it" \
    "that is open or carries that deferral, never only the open ones and never only the latest entry's." \
    "the host takes them from this checkpoint's body for the merge question and the follow-up issue."
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the review depth row states issue 777's verdict rule, a suggestions-only round goes to publish" \
    'review-code writes `approved` at zero must-fix, its suggestions left as open boxes, and `changes-requested` with any must-fix, also where `verdict` gives `ship=recommended`' \
    'So a round whose findings are all suggestions goes to the `publish` checkpoint, never to address-findings and the next round'
flat777="$(tr '\n' ' ' < "$WS_ROOT/.agent/knowledge/host_standing_rules.md" | tr -s ' ')"
if grep -qF -- 'review-code writes `changes-requested` whenever any finding survives' <<< "$flat777" \
        || grep -qF -- "checkpoint's body for the \`findings\` question" <<< "$flat777"; then
    fail "host standing rules: still says review-code writes changes-requested for any finding, or sends the checkpoint body to the findings question (issue 777)"
else
    pass "host standing rules: no text says review-code writes changes-requested for a suggestion, or sends the checkpoint body to the findings question (issue 777)"
fi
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
has "$AF" "address-findings: a dispatched pass skips the suites on every commit and runs only its own; the host runs none either" \
    'set `SKIP=validate-script-tests` on every commit, the step 5 entry'"'"'s commit included' \
    'runs no full pre-commit pass over the branch, and the host runs none either (owner, 2026-12-04, issue 696).'
# Issue 696 review: with the host-pass finding gone, a CI failure the
# owner answered `address` (run-issue step 9) is address-findings' open
# finding, so that route does not end in "nothing to address".
has "$AF" "address-findings step 2: a CI failure quoted in an address checkpoint is an open finding until a complete Implementation follows" \
    '- **A CI failure answered `address`** — when the handoff quotes failing CI checks, or the newest `## Checkpoint` entry with `**After**: merge` or `findings` and `**Decision**: address` quotes them' \
    'never by being the newest checkpoint of any kind: after a failed fix pass, a `retry` at `phase-failed` is newer and quotes nothing.' \
    'Reproduce the failure locally with the command the failing check runs (a suite, a hook, a build or a workflow step)' \
    '- **`open` is empty and no quoted CI failure is open**' \
    '`**Addressed**: CI failure at <head sha> (Checkpoint <its When>)`'
# The skill's own awk line, run on a fixture timeline (issue 696 round-2
# review): the address checkpoint is found past a newer retry checkpoint
# and a later merge answer, and nothing is found where none was written.
CI_AWK="$(grep -m1 -E "^[[:space:]]*awk '/\^## /\{ck=" "$AF" | sed -E 's/^[[:space:]]+//')"
FIX="$(mktemp)"
printf '%s\n' '## Integrated Review' '**Status**: complete' '' \
    '## Checkpoint' '**Status**: complete' '**After**: merge' '**Decision**: address' '' 'CI failed: lint' '' \
    '## Implementation' '**Status**: failed' '' \
    '## Checkpoint' '**Status**: complete' '**After**: phase-failed' '**Decision**: retry' '' \
    '## Checkpoint' '**Status**: complete' '**After**: findings' '**Decision**: merge' > "$FIX"
ci_line="$(bash -c "${CI_AWK//<progress.md>/\"\$1\"}" _ "$FIX" 2>&1)"
if [[ -n "$CI_AWK" && "$ci_line" == "4" ]]; then
    pass "address-findings step 2: the awk line finds the address checkpoint past a newer retry (line 4)"
else
    fail "address-findings step 2: the awk line printed '$ci_line', not 4 (awk: ${CI_AWK:-not found})"
fi
printf '%s\n' '## Checkpoint' '**After**: rounds' '**Decision**: address' '' \
    '## Checkpoint' '**After**: phase-failed' '**Decision**: retry' > "$FIX"
ci_line="$(bash -c "${CI_AWK//<progress.md>/\"\$1\"}" _ "$FIX" 2>&1)"
if [[ -n "$CI_AWK" && -z "$ci_line" ]]; then
    pass "address-findings step 2: the awk line finds nothing where no merge or findings checkpoint was answered address"
else
    fail "address-findings step 2: the awk line printed '$ci_line' where nothing was expected"
fi
rm -f "$FIX"
has "$RI" "run-issue step 9: the address answer to a CI failure quotes the checks for address-findings" \
    'its body quoting the failing checks (the `address-findings` handoff quotes them too, and that skill'"'"'s step 2 takes them as an open finding)'
# Issue 550, the triggers part: the workspace's CI runs on main after a
# merge, daily and by hand, never on a pull request. address-findings runs
# in projects too, so its words hold whether a root's pull requests start CI
# or not; neither it nor run-issue names the old triggers or says every push
# starts CI.
has "$AF" "address-findings: CI on the branch's pushes depends on the root's CI setup; the workspace's runs on main after the merge" \
    'Whether CI checks the branch'"'"'s pushes after publish depends on the root'"'"'s own CI setup' \
    'where it does not, as for the workspace, whose CI runs on `main` after the merge and daily, that CI and the nightly check where it is switched on catch a failure after the merge.' \
    'the workspace'"'"'s (`make lint`, every hook on all files) runs on `main` after a merge, daily and when started by hand, no longer on pull requests; a root whose CI runs on its pull requests checks each push too'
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
# Which suites a pass runs (issue 775): one command, the runner's --no-full
# mode, and a pointer to the runner's header, which holds the rule. The
# dispatcher text, run-issue step 4, address-findings step 4 and
# run-issue-light step 2 carry the same command; test_dispatch_phase.sh pins
# the dispatcher's copy. The old file-name recipe, which missed the suites
# that scan other suites, is gone from all three skills.
# (run-issue and address-findings run in project sessions too, so they
# name the runner under <worktree>/.)
SUITE_CMD='/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>`'
SUITE_POINTER='what its exit 3 means, is in that runner'"'"'s header'
RIL="$SKILLS/run-issue-light/SKILL.md"
has "$RI" "run-issue step 4: a pass runs the one --no-full command and the runner's header holds the rule" "$SUITE_CMD" "$SUITE_POINTER"
has "$AF" "address-findings step 4: a pass runs the one --no-full command and the runner's header holds the rule" "$SUITE_CMD" "$SUITE_POINTER"
has "$RIL" "run-issue-light step 2: the one --no-full command and the runner's header holds the rule" "$SUITE_CMD" "$SUITE_POINTER"
for f in "$RI" "$AF" "$RIL"; do
    if grep -qF -e 'test_<name>' -e 'grep -lwF' -e 'reaches a script only through' "$f"; then
        fail "${f#"$WS_ROOT"/}: still spells the old file-name suite recipe (issue 775)"
    else
        pass "${f#"$WS_ROOT"/}: no old file-name suite recipe (issue 775)"
    fi
done
# Issue 675: the manifest tool's suite step went with the tool's copy in
# this repository (its own repository runs that suite on every pull
# request), so neither skill names the removed path.
for f in "$RI" "$AF"; do
    if grep -qF "tools/repos-manifest" "$f"; then
        fail "${f#"$WS_ROOT"/}: still names tools/repos-manifest (removed by issue 675)"
    else
        pass "${f#"$WS_ROOT"/}: names no tools/repos-manifest step (issue 675)"
    fi
done
has "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "host standing rules: the hook rule row with the owner's 2026-12-04 words, what still holds apart from what was dropped" \
    'The host runs no full pre-commit pass of its own, neither before the push nor before the merge question nor on the owner'"'"'s merge answer.' \
    'under `never` (the workspace'"'"'s setting) no CI wait and no local pass hold the merge (a review check-run still in progress and the owner'"'"'s answer still do)' \
    '"This is the kind of test I don'"'"'t want to have to wait on, especially if we run it nightly"; offered options, he chose "Drop it now", knowing GitHub CI runs on `main` after the merge (owner, 2026-12-04, issue 696).' \
    'Still in force: "yes, do the third option on both machines" (owner, 2026-11-13: the SKIP on every commit and the pass'"'"'s own suites)' \
    'dropped by issue 675: the tool moved to its own repository (rolker/repos-manifest), so no pass here changes it, and that repository requires its test suite on every pull request. Dropped by issue 696: "yes, one local run before a pr" (owner, 2026-11-13)'
# Issue 696: nothing that drives the loop, and no current design text,
# keeps the host's full pass. The checks look for its structural markers,
# not for phrases: the pass's own command (`pre-commit run`, or the main
# checkout's `.venv/bin/pre-commit`; main's run-issue had it once, and a
# dispatched pass is told by the handoff, never these files, to run no such
# command), the `Full pass:` record field, the step heading "The full pass
# again", the trial worktree's name `trial-merge-issue`, and the
# `**Addressed**: host full pass` form. dispatch_phase.sh's handoff is
# pinned by test_dispatch_phase.sh. design.md's Review loop and Merge
# gate are also pinned positively.
has "$WS_ROOT/docs/design.md" "design.md: the review loop and the merge gate say the host runs no local pass (issue 696)" \
    'The host runs no full local pre-commit pass, before the push or before the merge (owner, 2026-12-04, issue 696' \
    'The workspace is on `never` with no local pass before the merge (issue 696)'
host_pass_markers() {  # <file>: prints the markers of the host's full pass it holds
    tr '\n' ' ' < "$1" | tr -s ' ' \
        | grep -oE 'pre-commit run|\.venv/bin/pre-commit|Full pass:|The full pass again|trial-merge-issue|\*\*Addressed\*\*: host full pass' \
        | sort -u | paste -sd, -
}
for f in "$RI" "$AF" "$ORCH" "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "$WS_ROOT/docs/design.md"; do
    rel="${f#"$WS_ROOT"/}"
    found="$(host_pass_markers "$f")"
    if [[ -n "$found" ]]; then
        fail "issue 696: $rel still has a marker of the host's full pass ($found)"
    else
        pass "issue 696: $rel has no marker of the host's full pass"
    fi
done
# The check itself catches a host pass written back in other words: a
# scratch run-issue with a host step that runs the command before the push
# (the round-2 review's case), and main's run-issue.
MUT="$(mktemp)"
{ cat "$RI"; printf '%s\n' '' '### 7b. Before the push' '' \
    'The host runs every hook over the branch once, with no SKIP:' \
    '`.venv/bin/pre-commit run --files $(git diff --name-only origin/main...HEAD)`'; } > "$MUT"
if [[ -n "$(host_pass_markers "$MUT")" ]]; then
    pass "issue 696: the marker check fails a run-issue whose host runs pre-commit before the push"
else
    fail "issue 696: the marker check missed a run-issue whose host runs pre-commit before the push"
fi
if git -C "$WS_ROOT" cat-file -e "main:.claude/skills/run-issue/SKILL.md" 2>/dev/null \
    && git -C "$WS_ROOT" show "main:.claude/skills/run-issue/SKILL.md" > "$MUT" 2>/dev/null \
    && ! grep -qF 'issue 696' "$MUT"; then
    if [[ -n "$(host_pass_markers "$MUT")" ]]; then
        pass "issue 696: the marker check fails main's run-issue from before the change"
    else
        fail "issue 696: the marker check passes main's run-issue from before the change"
    fi
fi
rm -f "$MUT"
# One wording for the nightly check (issue 696 review): "where it is
# switched on", never "once it is on" or "where one is on".
for f in "$RI" "$AF" "$WS_ROOT/.agent/knowledge/host_standing_rules.md" "$WS_ROOT/docs/design.md" "$WS_ROOT/.agent/scripts/dispatch_phase.sh" "$WS_ROOT/.agent/scripts/ci_wait.sh" "$SKILLS/onboard-project/SKILL.md"; do
    rel="${f#"$WS_ROOT"/}"
    flat="$(tr '\n#' '  ' < "$f" | tr -s ' ')"
    if grep -qE 'nightly check,? once (it is )?on|nightly check where one is on' <<< "$flat"; then
        fail "issue 696: $rel words the nightly check other than \"where it is switched on\""
    else
        pass "issue 696: $rel words the nightly check one way"
    fi
done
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
# The default scope comes from session_root.sh; a project digest goes to the
# project's home repository through a --skill research --type project
# worktree, and to the inbox only when the home lookup refuses (#728); a
# workspace-digest write from a project session hands back through
# capture.sh; and the project lessons (rules check, generic queries, pending
# sources) stay.
RES="$SKILLS/research/SKILL.md"
has "$RES" "research: default scope from the session root" \
    '"$WS_ROOT/.agent/scripts/session_root.sh"' \
    "No \`--scope\` means the digest of the session's root"
has "$RES" "research: a project digest goes through a --skill research project worktree of the home repository (#728)" \
    '"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill research --type project' \
    '`.agents/workspace-context/research_digest.md` in the project'"'"'s home repository'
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
    '"$WS_ROOT/.agent/scripts/worktree_enter.sh" --skill research --type project --print-path' \
    'chain every command after `cd "<worktree path>" &&`'
has "$RES" "research: the digest commit sources the identity in its own chain" \
    'source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" && \ git add "<digest path>" && \'
has "$RES" "research: a project-repository commit checks every staged file and the message for private sources (#728)" \
    'git add "<digest path>" && \ "$WS_ROOT/.agent/scripts/check_private_sources.sh" && \ "$WS_ROOT/.agent/scripts/check_private_sources.sh" --text "$m" "commit message" && \ git commit -F "$m"; rc=$?'
has "$RES" "research: a run ends with a summary for the owner, private-drawn text never committed (#728)" \
    '### End-of-run summary' \
    'what is new since the last run, and what it means for the root'"'"'s work' \
    'It is never committed, and never put in a pull request, an issue or a comment.'
has "$RES" "research: adding research hands back after the survey, instead of steps 5 to 8" \
    'run steps 2 to 4 (step 4 against `$WS_ROOT/.agent/knowledge/research_digest.md` for the workspace digest), then hand the drafted entry back instead of steps 5 to 8'
has "$RES" "research: an ingest hand-back follows Project rules and checks the digest first" \
    'Before handing back, follow Project rules for the hand-back text and check the target digest for related entries'
has "$RES" "research: a project with no home repository hands the entry back to the inbox (#728)" \
    'never pick one of the clones by hand' \
    '`research for the <project> project digest (no home repository):`'
has "$RES" "research: ingest decides the scope before setting anything up" \
    'Decide the scope before anything is set up' \
    'a workspace-digest write from a project session hands back (see Scope) and stops here'
has "$RES" "research: a workspace refresh from a project session hands back" \
    'A refresh of the workspace digest from a project session reads and re-surveys but writes nothing'
has "$RES" "research: the PR is opened through the signing wrapper" \
    '"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --title' 'A `--skill research` worktree, workspace or project, has no issue, so the body names none.'
# --- inspiration-tracker runs for every root (#728) ----------------------
# The root comes from session_root.sh; the skill worktree is of the root's
# type, a project's in its home repository; records go to the root's
# <records> folder; a project-repository commit checks the staged files and
# the message for private sources; the PR goes through the signing wrapper;
# and a run ends with a summary for the owner.
TRK="$SKILLS/inspiration-tracker/SKILL.md"
has "$TRK" "inspiration-tracker: the root comes from session_root.sh" \
    '"$WS_ROOT/.agent/scripts/session_root.sh"'
has "$TRK" "inspiration-tracker: a skill worktree per root, a project's of its home repository" \
    '"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill inspiration-tracker --type workspace' \
    '"$WS_ROOT/.agent/scripts/worktree_create.sh" --skill inspiration-tracker --type project' \
    '| project | `--skill inspiration-tracker --type project`, of the project'"'"'s home repository | `.agents/workspace-context/` |'
has "$TRK" "inspiration-tracker: private-folder calls name the root" \
    '"$WS_ROOT/.agent/scripts/private_folder.sh" is-private --dir "<root>" "<name>"'
has "$TRK" "inspiration-tracker: commits check every staged file and the message for private sources" \
    'git add <files> && \ "$WS_ROOT/.agent/scripts/check_private_sources.sh" && \ "$WS_ROOT/.agent/scripts/check_private_sources.sh" --text "$m" "commit message" && \ git commit -F "$m"; rc=$?'
has "$TRK" "inspiration-tracker: the PR goes through the signing wrapper" \
    '"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --title "Update inspiration digest: <name>" --body-file "$b"'
has "$TRK" "inspiration-tracker: a run ends with a summary for the owner, private-drawn text never committed" \
    '### 12. End-of-run summary' \
    'It is never committed, and never put in a pull request, an issue or a comment.'
has "$TRK" "inspiration-tracker: shared public clones are keyed by the entry's repository and checked against it (#728)" \
    'CLONE_DIR="$MAIN_ROOT/.agent/scratchpad/inspiration/$REPO"' \
    'if [ "$HAVE" != "$REPO" ]; then' \
    'never by `<name>`'
# The clone's origin is read by extract_gh_slug, whose host is anchored:
# an unanchored strip through 'github.com[:/]' let notgithub.com/org/repo
# pass as org/repo before the fetch and reset (#728).
has "$TRK" "inspiration-tracker: a shared clone's origin is read with the anchored extract_gh_slug (#728)" \
    'source "$WS_ROOT/.agent/scripts/_issue_helpers.sh" # extract_gh_slug' \
    'HAVE=$(extract_gh_slug "$(git -C "$CLONE_DIR" remote get-url origin 2>/dev/null)")'
if grep -nF 'github\.com[:/]' "$TRK" >/dev/null; then
    fail "inspiration-tracker still strips an origin through an unanchored github.com[:/]"
else
    pass "inspiration-tracker strips no origin through an unanchored host"
fi
_slug_of() { (source "$WS_ROOT/.agent/scripts/_issue_helpers.sh" && extract_gh_slug "$1"); }
for _u in https://notgithub.com/org/repo.git git@notgithub.com:org/repo.git https://github.com.evil.example/org/repo; do
    if [ -z "$(_slug_of "$_u")" ]; then
        pass "extract_gh_slug gives no slug for $_u"
    else
        fail "extract_gh_slug gives '$(_slug_of "$_u")' for $_u"
    fi
done
for _u in https://github.com/org/repo.git git@github.com:org/repo.git; do
    if [ "$(_slug_of "$_u")" = org/repo ]; then
        pass "extract_gh_slug gives org/repo for $_u"
    else
        fail "extract_gh_slug gives '$(_slug_of "$_u")' for $_u"
    fi
done
unset _u
if grep -nF 'scratchpad/inspiration/<name>' "$TRK" >/dev/null; then
    fail "inspiration-tracker still keys a shared clone by <name>"
else
    pass "inspiration-tracker keys no shared clone by <name>"
fi
# The check runs on every staged file (git commit commits the whole index),
# never on named files only (#728).
if grep -nE 'check_private_sources\.sh" <' "$RES" "$TRK" >/dev/null; then
    fail "research or inspiration-tracker checks only named files before a commit"
else
    pass "research and inspiration-tracker check every staged file before a commit"
fi
if grep -nE '^[[:space:]]*gh pr create' "$TRK" >/dev/null; then
    fail "inspiration-tracker still opens its PR with a bare gh pr create"
else
    pass "inspiration-tracker opens no PR with a bare gh pr create"
fi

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
