#!/usr/bin/env bash
# .agent/scripts/tests/test_sitrep_root.sh
# Tests for .agent/scripts/sitrep_root.sh (issue #418): the root the sit-rep
# reports on (the session's own, never a fallback to the workspace), what
# can be read there, and which worktrees that root's report lists.
#
# Hermetic: a sandbox workspace (a git repository holding a copy of the
# checkout's .agent/scripts and .agent/project_types), a sandbox registry of
# synthetic project roots, and real git worktrees, all under one
# `mktemp -d` sandbox (honours TMPDIR). HOME is redirected; no gh call, no
# network, no real hosted project.
#
# Run: bash .agent/scripts/tests/test_sitrep_root.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "$SCRIPT_DIR/.." && pwd)"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SB="$(mktemp -d)"
SB="$(cd "$SB" && pwd -P)"
trap 'rm -rf "$SB"' EXIT
GIT_CEILING_DIRECTORIES="$(dirname "$SB")"
export GIT_CEILING_DIRECTORIES
export HOME="$SB/home"
mkdir -p "$HOME"
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

[[ -f "$SRC/sitrep_root.sh" ]] || fail "script under test missing: sitrep_root.sh"

# --- the sandbox workspace ---------------------------------------------------
WSC="$SB/ws"
mkdir -p "$WSC/.agent" "$WSC/docs" "$WSC/.agent/knowledge" "$WSC/projects/inner"
cp -r "$SRC" "$WSC/.agent/scripts"
cp -r "$SRC/../project_types" "$WSC/.agent/project_types"
rm -rf "$WSC/.agent/scripts/tests"
printf '# Design\n' > "$WSC/docs/design.md"
printf '# Digest\n' > "$WSC/.agent/knowledge/research_digest.md"
printf '## Direction\n' > "$WSC/docs/roadmap.md"
printf 'x\n' > "$WSC/projects/inner/README.md"
g -C "$WSC" init -q
g -C "$WSC" remote add origin https://github.com/acme/ws.git
g -C "$WSC" add -A && g -C "$WSC" commit -q -m init
SR="$WSC/.agent/scripts/sitrep_root.sh"

# --- the project roots ------------------------------------------------------
R="$SB/roots"
mkroot() {  # <name> <remote or -> : a git root with one commit on main
    mkdir -p "$R/$1"
    g -C "$R/$1" init -q
    [[ "$2" == - ]] || g -C "$R/$1" remote add origin "$2"
    g -C "$R/$1" commit -q --allow-empty -m init
}
mkroot proj https://github.com/acme/proj.git
mkdir -p "$R/proj/docs"
printf '# Roadmap\n\n## Direction\n\n| Line | Check |\n|---|---|\n| A file | file-exists docs/roadmap.md |\n' > "$R/proj/docs/roadmap.md"
mkroot noroad https://github.com/acme/noroad.git
mkroot both https://github.com/acme/both.git
mkdir -p "$R/both/docs"; printf 'a\n' > "$R/both/docs/roadmap.md"; printf 'b\n' > "$R/both/ROADMAP.md"
mkroot onlyr https://github.com/acme/onlyr.git
printf '# Roadmap\n\nNo section here.\n' > "$R/onlyr/ROADMAP.md"
mkroot named-ws https://github.com/acme/named-ws.git
# parts: a project whose docs/roadmap.md points at a sub-roadmap (Root .);
# partsr: one whose ROADMAP.md points at a part with a Root of its own.
mkroot parts https://github.com/acme/parts.git
mkdir -p "$R/parts/docs/part"
printf '# Roadmap\n\n## Direction\n\n| Line | Check |\n|---|---|\n| Root file | file-exists docs/roadmap.md |\n\n| Sub-roadmap | Root |\n|---|---|\n| `docs/part/roadmap.md` | . |\n' > "$R/parts/docs/roadmap.md"
printf '# Part\n\n## Direction\n\n| Line | Check |\n|---|---|\n| Part file | file-exists docs/part/roadmap.md |\n| Part issue | gh-issue 8 closed |\n' > "$R/parts/docs/part/roadmap.md"
mkroot partsr https://github.com/acme/partsr.git
mkdir -p "$R/partsr/tool/docs"
printf '# Roadmap\n\n## Direction\n\n| Sub-roadmap | Root |\n|---|---|\n| tool/docs/roadmap.md | tool |\n' > "$R/partsr/ROADMAP.md"
printf '# Tool\n\n## Direction\n\n| Line | Check |\n|---|---|\n| Tool open | file-exists docs/missing.md |\n' > "$R/partsr/tool/docs/roadmap.md"
mkroot trunk https://github.com/acme/trunk.git
g -C "$R/trunk" branch -q -m main trunk
g -C "$R/trunk" update-ref refs/remotes/origin/trunk HEAD
g -C "$R/trunk" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk
mkroot nodefault -
g -C "$R/nodefault" branch -q -m main dev
mkroot twodefault -
g -C "$R/twodefault" branch -q master
mkroot other https://github.com/acme/other.git
mkroot dangling https://github.com/acme/dangling.git
g -C "$R/dangling" update-ref refs/remotes/origin/develop HEAD
g -C "$R/dangling" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/develop
mkroot forms https://github.com/acme/forms.git
mkroot gitlab git@gitlab.com:acme/proj.git
mkdir -p "$R/host"
mkroot host/inst https://github.com/acme/inst.git
mkdir -p "$R/fam"
mkroot fam/fam1 https://github.com/acme/fam1.git
mkroot fam/fam2 https://github.com/acme/fam2.git
# Issue #551: roots whose settings name their documents.
mkroot keyed https://github.com/acme/keyed.git
mkdir -p "$R/keyed/docs/arch" "$R/keyed/notes"
printf '# Arch\n' > "$R/keyed/docs/arch/design.md"
printf '# Plan\n\n## Direction\n' > "$R/keyed/notes/plan.md"
printf 'decoy\n' > "$R/keyed/docs/roadmap.md"; printf 'decoy\n' > "$R/keyed/docs/design.md"
g -C "$R/keyed" add -A && g -C "$R/keyed" commit -q -m docs
mkroot nonedoc https://github.com/acme/nonedoc.git
mkdir -p "$R/nonedoc/docs"
printf 'r\n' > "$R/nonedoc/docs/roadmap.md"; printf 'd\n' > "$R/nonedoc/docs/design.md"
g -C "$R/nonedoc" add -A && g -C "$R/nonedoc" commit -q -m docs
mkroot upper https://github.com/acme/upper.git
mkdir -p "$R/upper/docs"; printf 'u\n' > "$R/upper/docs/ROADMAP.md"
mkroot gone https://github.com/acme/gone.git
cat > "$WSC/.agent/projects.local" <<REG
keyed       single_project  $R/keyed
nonedoc     single_project  $R/nonedoc
upper       single_project  $R/upper
gone        single_project  $R/gone
proj        single_project  $R/proj
noroad      single_project  $R/noroad
both        single_project  $R/both
onlyr       single_project  $R/onlyr
workspace   single_project  $R/named-ws
parts       single_project  $R/parts
partsr      single_project  $R/partsr
trunk       single_project  $R/trunk
nodefault   single_project  $R/nodefault
twodefault  single_project  $R/twodefault
other       single_project  $R/other
dangling    single_project  $R/dangling
forms       single_project  $R/forms
gitlab      single_project  $R/gitlab
inst        single_project  $R/host/inst  parent=host
host        project         $R/host
fam1        single_project  $R/fam/fam1  parent=fam
fam2        single_project  $R/fam/fam2  parent=fam
fam         project         $R/fam
inner       single_project  $WSC/projects/inner
REG

# root_of <dir>: runs the helper from <dir>; sets OUT, ERR, RC
root_of() {
    RC=0
    OUT="$(cd "$1" && bash "$SR" 2>"$SB/err")" || RC=$?
    ERR="$(cat "$SB/err")"
}
val() { sed -n "s/^$1=//p" <<< "$OUT"; }

echo "TEST: the workspace root: every check runs, the record name is workspace"
root_of "$WSC"
[[ $RC -eq 0 && "$(val root)" == "$WSC" && "$(val type)" == workspace && "$(val record_name)" == workspace \
    && "$(val roadmap)" == "$WSC/docs/roadmap.md" && "$(val own_repo)" == yes && "$(val default_branch)" == main \
    && "$(val pr_source)" == acme/ws ]] \
    && pass "workspace: root, type, record name, roadmap, own repository, default branch, pull-request source" \
    || fail "workspace: rc=$RC '$OUT' err='$ERR'"
[[ "$(grep -c '^check_.*=run$' <<< "$OUT")" -eq 6 && "$(grep -c '^check_' <<< "$OUT")" -eq 6 ]] \
    && pass "workspace: all six Problems checks run" || fail "workspace checks: '$OUT'"
mkdir -p "$WSC/worktrees/workspace"
g -C "$WSC" worktree add -q -b feature/issue-3 "$WSC/worktrees/workspace/issue-workspace-3" 2>/dev/null
root_of "$WSC/worktrees/workspace/issue-workspace-3"
[[ $RC -eq 0 && "$(val root)" == "$WSC" && "$(val type)" == workspace ]] \
    && pass "workspace: a session in a workspace worktree reports the main checkout" || fail "workspace worktree: rc=$RC '$OUT' err='$ERR'"

echo "TEST: a project root with a Direction section in docs/roadmap.md"
root_of "$R/proj"
[[ $RC -eq 0 && "$(val root)" == "$R/proj" && "$(val type)" == project && "$(val project)" == proj \
    && "$(val record_name)" == proj && "$(val roadmap)" == "$R/proj/docs/roadmap.md" \
    && "$(val own_repo)" == yes && "$(val pr_source)" == acme/proj ]] \
    && pass "project: its own root, record name and roadmap, never the workspace's" || fail "project: rc=$RC '$OUT' err='$ERR'"
[[ "$(val check_decision_register)" == "skipped (docs/design.md not in this root)" \
    && "$(val check_research_digest)" == "skipped (.agent/knowledge/research_digest.md not in this root)" \
    && "$(val check_design_anchors)" == "skipped (docs/design.md not in this root)" \
    && "$(val check_documentation)" == "skipped (docs/design.md not in this root)" ]] \
    && pass "project: each workspace-shaped check is skipped, naming the file" || fail "project checks: '$OUT'"
OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/proj" --roadmap "$(val roadmap)" 2>&1)"
[[ "$(cut -f1-3 <<< "$OUTR")" == $'line\tA file\ttrue' ]] \
    && pass "project: the check runner reads the project's own Direction rows" || fail "project rows: '$OUTR'"

echo "TEST: a project root's own design files turn its checks on"
mkdir -p "$R/other/docs" "$R/other/.agent/knowledge"
printf '# D\n' > "$R/other/docs/design.md"; printf '# R\n' > "$R/other/.agent/knowledge/research_digest.md"
root_of "$R/other"
[[ "$(val check_decision_register)" == "skipped (docs/design.md not on the default branch main)" \
    && "$(val check_research_digest)" == "skipped (.agent/knowledge/research_digest.md not on the default branch main)" \
    && "$(val check_documentation)" == "skipped (docs/design.md not on the default branch main)" \
    && "$(val check_design_anchors)" == run ]] \
    && pass "design files only in the working tree: the history checks say they are not on the default branch" || fail "other uncommitted: '$OUT'"
g -C "$R/other" add -A && g -C "$R/other" commit -q -m design
root_of "$R/other"
# Five: the four design and digest checks and part_merged (it has no roadmap).
[[ "$(grep -c '^check_.*=run$' <<< "$OUT")" -eq 5 && "$(val check_roadmap_rows)" == skipped* ]] && pass "project with its own docs/design.md and digest committed: the checks run" || fail "other checks: '$OUT'"
g -C "$R/other" checkout -q -b older HEAD~1
root_of "$R/other"
[[ "$(val check_decision_register)" == run && "$(val check_research_digest)" == run && "$(val check_documentation)" == run \
    && "$(val check_design_anchors)" == "skipped (docs/design.md not in this root)" ]] \
    && pass "the root checked out on an older branch: the history checks read the default branch, which has the files" || fail "other on older branch: '$OUT'"
g -C "$R/other" checkout -q main

echo "TEST: no roadmap, or a roadmap with no Direction section"
root_of "$R/noroad"
[[ $RC -eq 0 && "$(val roadmap)" == "" && "$OUT" == *$'\nroadmap=\n'* ]] \
    && pass "no roadmap: roadmap= is empty" || fail "noroad: rc=$RC '$OUT'"
root_of "$R/onlyr"
[[ "$(val roadmap)" == "$R/onlyr/ROADMAP.md" ]] && pass "only ROADMAP.md: it is the roadmap" || fail "onlyr: '$OUT'"
OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/onlyr" --roadmap "$(val roadmap)" 2>&1)"
[[ "$(cut -f1-3 <<< "$OUTR")" == $'section\t(no Direction section)\tunchecked' ]] \
    && pass "no Direction section: one section row, no line invented" || fail "onlyr rows: '$OUTR'"

echo "TEST: the goals/design/roadmap settings (issue #551)"
mkdir -p "$WSC/.agent/projects.d"
printf 'design=docs/arch/design.md#Overview\nroadmap=notes/plan.md\n' > "$WSC/.agent/projects.d/keyed"
printf 'design=none\nroadmap=none\n' > "$WSC/.agent/projects.d/nonedoc"
printf 'design=docs/gone.md\n' > "$WSC/.agent/projects.d/gone"
root_of "$R/keyed"
[[ $RC -eq 0 && "$(val roadmap)" == "$R/keyed/notes/plan.md" && "$(val design)" == "$R/keyed/docs/arch/design.md" \
    && "$(val roadmap_why)" == "" && "$(val design_why)" == "" ]] \
    && pass "set: roadmap= and design= are the settings' files (the #heading dropped), not the candidates" || fail "keyed: rc=$RC '$OUT' err='$ERR'"
[[ "$(grep -c '^check_.*=run$' <<< "$OUT")" -eq 5 && "$(val check_research_digest)" == "skipped (.agent/knowledge/research_digest.md not in this root)" \
    && "$(val check_roadmap_rows)" == run && "$(val roadmap_default)" == "$R/keyed/notes/plan.md" ]] \
    && pass "set: the design checks run on the setting's file" || fail "keyed checks: '$OUT'"
root_of "$R/nonedoc"
[[ $RC -eq 0 && "$(val roadmap)" == "" && "$(val design)" == "" \
    && "$(val roadmap_why)" == *"roadmap=none"* && "$(val design_why)" == *"design=none"* \
    && "$(val check_design_anchors)" == "skipped (this project keeps no design document (design=none in its settings))" \
    && "$(val check_documentation)" == skipped* && "$(val check_decision_register)" == skipped* ]] \
    && pass "none: empty roadmap= and design= with the reason; the design checks are skipped though the candidates exist" || fail "nonedoc: '$OUT'"
OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/nonedoc" 2>&1)"
[[ "$(cut -f1-2 <<< "$OUTR")" == $'section\t(roadmap not found: '"$R"'/nonedoc keeps no roadmap (roadmap=none))' ]] \
    && pass "none: the check runner, given no roadmap, does not read the candidate either" || fail "nonedoc rows: '$OUTR'"
RC=0; OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/nonedoc" --list-paths 2>&1)" || RC=$?
[[ $RC -eq 0 && -z "$OUTR" ]] \
    && pass "none: --list-paths, given no roadmap, lists nothing (the candidate is not read)" || fail "nonedoc list-paths rc=$RC '$OUTR'"
# The path rows and --list-paths (issue #563) read the setting's file, both
# with the roadmap sitrep_root.sh gives (as the sit-rep passes it) and with
# none given (the checker's own lookup); the candidate is a decoy.
printf '%s\n' '## Direction' '' '**Path 1, Kept.** Set roadmap. More.' '' '| Line | Check |' '|---|---|' \
    '| Kept line | file-exists notes/plan.md |' '' '**Acceptance case.** From the setting.' > "$R/keyed/notes/plan.md"
printf '%s\n' '## Direction' '' '**Path 1, Decoy.** Candidate.' '' '| Line | Check |' '|---|---|' \
    '| Decoy line | file-exists docs/roadmap.md |' '' '**Acceptance case.** From the candidate.' > "$R/keyed/docs/roadmap.md"
root_of "$R/keyed"
for ra in given own; do
    a=(); [[ $ra == own ]] || a=(--roadmap "$(val roadmap)")
    RC=0; LP="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/keyed" "${a[@]}" --list-paths 2>&1)" || RC=$?
    [[ $RC -eq 0 && "$LP" == $'group\tPath 1, Kept\tSet roadmap.\nacceptance\tPath 1, Kept\tFrom the setting.' ]] \
        && pass "set ($ra roadmap): --list-paths gives the setting's paths and acceptance case, not the candidate's" || fail "keyed list-paths ($ra) rc=$RC '$LP'"
    RC=0; OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$R/keyed" "${a[@]}" 2>&1)" || RC=$?
    [[ $RC -eq 0 && "$(cut -f1-3 <<< "$OUTR")" == $'path\tPath 1, Kept\ttrue\nline\tKept line\ttrue' ]] \
        && pass "set ($ra roadmap): the path rows are the setting's file's" || fail "keyed path rows ($ra) rc=$RC '$OUTR'"
done
printf '%s\n' "$OUTR" > "$SB/rows-keyed.tsv"
NS="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --next-steps-from "$SB/rows-keyed.tsv" 2>&1)"
[[ "$NS" == $'Path 1, Kept\tnone open' ]] && pass "set: the next step is the setting's path's" || fail "keyed next steps: '$NS'"
root_of "$R/upper"
[[ "$(val roadmap)" == "$R/upper/docs/ROADMAP.md" ]] && pass "unset: docs/ROADMAP.md is a candidate (the shared list)" || fail "upper: '$OUT'"
root_of "$R/gone"
[[ "$(val design)" == "$R/gone/docs/gone.md" && "$(val design_why)" == *"docs/gone.md does not exist"* \
    && "$(val check_design_anchors)" == "skipped (docs/gone.md not in this root)" ]] \
    && pass "a setting naming a missing file: that file is named, not docs/design.md" || fail "gone: '$OUT'"
printf 'design=../x.md\n' > "$WSC/.agent/projects.d/gone"
root_of "$R/gone"
[[ $RC -eq 0 && "$(val design)" == "" && "$(val design_why)" == "the design setting cannot be read: "* \
    && "$(val check_documentation)" == "skipped (the design setting cannot be read: "* ]] \
    && pass "an invalid settings file: no design, the checks skipped with the reason" || fail "gone invalid: '$OUT' err='$ERR'"
rm -f "$WSC/.agent/projects.d/gone"

echo "TEST: a project's roadmap points at a sub-roadmap (issue #488): one code path for every root"
# A stub gh for the checks below: no network; issue 8 is closed.
mkdir -p "$SB/bin"
printf '#!/usr/bin/env bash\necho CLOSED\n' > "$SB/bin/gh"; chmod +x "$SB/bin/gh"
root_of "$R/parts"
OUTR="$(PATH="$SB/bin:$PATH" bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$(val root)" --roadmap "$(val roadmap)" 2>&1)"
[[ "$(cut -f1-3 <<< "$OUTR")" == $'line\tRoot file\ttrue\npart\tdocs/part/roadmap.md\ttrue\nsubline\tdocs/part/roadmap.md: Part file\ttrue\nsubline\tdocs/part/roadmap.md: Part issue\ttrue' ]] \
    && pass "project (docs/roadmap.md): the pointer is followed through sitrep_root.sh's root and roadmap" || fail "parts rows: '$OUTR'"
root_of "$R/partsr"
OUTR="$(PATH="$SB/bin:$PATH" bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$(val root)" --roadmap "$(val roadmap)" 2>&1)"
[[ "$(val roadmap)" == "$R/partsr/ROADMAP.md" && "$(cut -f1-3 <<< "$OUTR")" == $'part\ttool/docs/roadmap.md\ttrue\nsubline\ttool/docs/roadmap.md: Tool open\tfalse' ]] \
    && pass "project (ROADMAP.md): a part with a Root of its own is read relative to that Root; a pointer-only section has no section row" || fail "partsr rows: '$OUTR'"
printf '%s\n' "$OUTR" > "$SB/rows-partsr.tsv"
NS="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --next-steps-from "$SB/rows-partsr.tsv" 2>&1)"
[[ "$NS" == $'(root)\tnone open\ntool/docs/roadmap.md\tTool open\tfalse' ]] \
    && pass "project: the part's next step is given by its path from the saved rows" || fail "partsr next steps: '$NS'"
# The workspace session: the same grammar, on a copy of its roadmap that
# points at a part (the original is put back after).
cp "$WSC/docs/roadmap.md" "$SB/ws-roadmap.bak"
mkdir -p "$WSC/docs/part"
printf '## Direction\n\n| Sub-roadmap | Root |\n|---|---|\n| docs/part/roadmap.md | . |\n| docs/part/missing.md | . |\n' > "$WSC/docs/roadmap.md"
printf '## Direction\n\n| Line | Check |\n|---|---|\n| WS part | file-exists docs/design.md |\n' > "$WSC/docs/part/roadmap.md"
root_of "$WSC"
OUTR="$(bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$(val root)" --roadmap "$(val roadmap)" 2>&1)"
[[ "$(cut -f1-4 <<< "$OUTR")" == $'part\tdocs/part/roadmap.md\ttrue\tread\nsubline\tdocs/part/roadmap.md: WS part\ttrue\tfile-exists docs/design.md\npart\tdocs/part/missing.md\tunchecked\tnot found' ]] \
    && pass "workspace session: the same pointer grammar, a broken pointer reported" || fail "ws rows: '$OUTR'"
cp "$SB/ws-roadmap.bak" "$WSC/docs/roadmap.md"
rm -f "$WSC/docs/part/roadmap.md" "$SB/ws-roadmap.bak"
rmdir "$WSC/docs/part"

root_of "$R/both"
[[ "$(val roadmap)" == "$R/both/docs/roadmap.md" ]] && pass "both present: docs/roadmap.md comes first" || fail "both: '$OUT'"

echo "TEST: roots with no git repository of their own"
root_of "$R/host"
[[ $RC -eq 0 && "$(val type)" == project && "$(val project)" == host && "$(val own_repo)" == no \
    && "$(val pr_source)" == none && "$(val default_branch)" == "" ]] \
    && pass "hosting root with no repository: own_repo=no, pr_source=none, no default branch" || fail "host: rc=$RC '$OUT' err='$ERR'"
root_of "$WSC/projects/inner"
[[ $RC -eq 0 && "$(val root)" == "$WSC/projects/inner" && "$(val own_repo)" == no && "$(val pr_source)" == none ]] \
    && pass "a registered root inside the workspace tree: not the workspace's repository" || fail "inner: rc=$RC '$OUT' err='$ERR'"
mkdir -p "$WSC/projects/inner/docs"; printf '# D\n' > "$WSC/projects/inner/docs/design.md"
root_of "$WSC/projects/inner"
[[ "$(val check_documentation)" == "skipped (this root is not a git repository of its own)" \
    && "$(val check_decision_register)" == "skipped (this root is not a git repository of its own)" \
    && "$(val check_design_anchors)" == run ]] \
    && pass "no repository of its own: the checks that read history are skipped, saying why" || fail "inner checks: '$OUT'"

echo "TEST: a project named workspace does not share the workspace's record column"
root_of "$R/named-ws"
[[ "$(val record_name)" == "project:workspace" && "$(val project)" == workspace ]] \
    && pass "project named workspace: record_name=project:workspace" || fail "named-ws: '$OUT'"

echo "TEST: the default branch"
root_of "$R/trunk"
[[ "$(val default_branch)" == trunk ]] && pass "origin/HEAD names trunk: default_branch=trunk" || fail "trunk: '$OUT'"
root_of "$R/nodefault"
[[ $RC -eq 0 && "$OUT" == *$'\ndefault_branch=\n'* && "$(val pr_source)" == none ]] \
    && pass "no origin/HEAD, neither main nor master: default branch empty (cannot tell)" || fail "nodefault: '$OUT'"
root_of "$R/twodefault"
[[ "$OUT" == *$'\ndefault_branch=\n'* ]] && pass "both main and master: default branch empty, never a guess" || fail "twodefault: '$OUT'"

root_of "$R/dangling"
[[ "$(val default_branch)" == main ]] \
    && pass "origin/HEAD names a branch with no local branch: falls through to the one of main/master" || fail "dangling: '$OUT'"
mkdir -p "$R/nodefault/docs" "$R/nodefault/.agent/knowledge"
printf '# D\n' > "$R/nodefault/docs/design.md"; printf '# R\n' > "$R/nodefault/.agent/knowledge/research_digest.md"
root_of "$R/nodefault"
[[ "$(val check_decision_register)" == "skipped (no default branch)" \
    && "$(val check_research_digest)" == "skipped (no default branch)" \
    && "$(val check_documentation)" == "skipped (no default branch)" \
    && "$(val check_design_anchors)" == run ]] \
    && pass "no default branch: the checks that read it are skipped, saying so; design_anchors still runs" || fail "nodefault checks: '$OUT'"

echo "TEST: the pull-request source is a github.com repository only"
root_of "$R/gitlab"
[[ $RC -eq 0 && "$(val own_repo)" == yes && "$(val pr_source)" == none ]] \
    && pass "an origin on another host (scp-style gitlab.com): pr_source=none, never a guess" || fail "gitlab: rc=$RC '$OUT'"
why_ok=true
for c in "gitlab|origin not recognised as GitHub" "nodefault|no origin remote" "host|this root is not a git repository of its own" "proj|"; do
    root_of "$R/${c%%|*}"
    [[ "$OUT" == *$'\npr_source_why='"${c#*|}"$'\n'* ]] || { why_ok=false; echo "    ${c%%|*}: '$OUT'"; }
done
root_of "$R/gitlab"
$why_ok && [[ "$OUT" != *gitlab.com* ]] \
    && pass "pr_source_why: an origin not recognised as GitHub, no origin, no repository of its own; empty with a source; the URL never printed" || fail "pr_source_why (cases above)"
forms_ok=true
while IFS='|' read -r url want; do
    g -C "$R/forms" remote set-url origin "$url"
    root_of "$R/forms"
    [[ "$(val pr_source)" == "$want" ]] || { forms_ok=false; echo "    $url: got '$(val pr_source)', want '$want'"; }
done <<'URLS'
https://github.com/acme/forms.git|acme/forms
https://github.com/acme/forms|acme/forms
https://token@github.com/acme/forms.git|acme/forms
git@github.com:acme/forms.git|acme/forms
git@GitHub.com:Acme/Forms.git|Acme/Forms
ssh://git@github.com/acme/forms.git|acme/forms
ssh://git@github.com:22/acme/forms.git|acme/forms
git://github.com/acme/forms.git|acme/forms
https://github.com/acme/my.repo.git|acme/my.repo
https://gitlab.com/acme/forms.git|none
git@gitlab.com:acme/forms.git|none
ssh://git@github.com.evil.example/acme/forms.git|none
git@github.com.evil.example:acme/forms.git|none
https://evil.example/github.com/acme/forms.git|none
https://github.com/acme/forms/extra|none
/srv/git/acme/forms.git|none
acme/forms|none
github-work:acme/forms.git|none
URLS
$forms_ok && pass "each github.com form gives <owner>/<repo>; another host, a lookalike host, a path or an ssh alias gives none" || fail "URL forms (cases above)"
g -C "$R/forms" config url."https://github.com/".insteadOf "gh:"
g -C "$R/forms" remote set-url origin "gh:acme/viaalias.git"
root_of "$R/forms"
[[ "$(val pr_source)" == acme/viaalias ]] \
    && pass "a git insteadOf shorthand is read as git rewrites it" || fail "insteadOf: '$OUT'"

echo "TEST: a malformed registry: exit 2, the reason said, no root"
cp "$WSC/.agent/projects.local" "$SB/projects.saved"
printf 'broken\n' >> "$WSC/.agent/projects.local"
root_of "$R/proj"
[[ $RC -eq 2 && -z "$OUT" && "$ERR" == *"could not be decided"* && "$ERR" != *"is in no root"* ]] \
    && pass "malformed registry: exit 2, nothing printed, not called outside every root" || fail "malformed: rc=$RC '$OUT' err='$ERR'"
cp "$SB/projects.saved" "$WSC/.agent/projects.local"

echo "TEST: a directory outside every root: nothing on stdout, exit 1, no workspace fallback"
mkdir -p "$SB/elsewhere"
root_of "$SB/elsewhere"
[[ $RC -eq 1 && -z "$OUT" && "$ERR" == *"no sit-rep"* ]] \
    && pass "outside every root: exit 1, nothing printed, the reason on stderr" || fail "elsewhere: rc=$RC '$OUT' err='$ERR'"
RC=0; OUT="$(cd "$SB/elsewhere" && bash "$SR" --worktrees 2>/dev/null)" || RC=$?
[[ $RC -eq 1 && -z "$OUT" ]] && pass "outside every root, --worktrees: exit 1, no list" || fail "elsewhere --worktrees: rc=$RC '$OUT'"

echo "TEST: usage"
RC=0; bash "$SR" --bogus >/dev/null 2>&1 || RC=$?
[[ $RC -eq 2 ]] && pass "unknown option exits 2" || fail "usage rc=$RC"
RC=0; (cd "$WSC" && bash "$SR" --rows x >/dev/null 2>&1) || RC=$?
[[ $RC -eq 2 ]] && pass "--rows without --worktrees exits 2" || fail "--rows alone rc=$RC"

# --- worktrees --------------------------------------------------------------
# proj: plain worktrees 4, 12, 13; package worktree 20 (bare header, both
# checkouts acme/proj) and 21 (header names acme/pkgx). other: 6. inst
# (an instance of the hosting root host): 5. The workspace: 3 (above).
wt() {  # <root dir> <name> <issue>: a plain worktree in the root's worktrees/
    mkdir -p "$1/worktrees"
    g -C "$1" worktree add -q -b "feature/issue-$3" "$1/worktrees/issue-$2-$3" 2>/dev/null
}
wt "$R/proj" proj 4; wt "$R/proj" proj 12; wt "$R/proj" proj 13
wt "$R/other" other 6; wt "$R/host/inst" inst 5; wt "$R/fam/fam1" fam1 7
pkg() {  # <n> <header issue> <origin of checkout b>
    local d="$R/proj/worktrees/issue-proj-$1"
    mkdir -p "$d/src"
    g init -q "$d/src/a"; g -C "$d/src/a" remote add origin https://github.com/acme/proj.git
    g init -q "$d/src/b"; g -C "$d/src/b" remote add origin "$3"
    printf '# project=proj issue=%s layer=l1\n/o/a\tsrc/a\tfeature/issue-%s\n/o/b\tsrc/b\tfeature/issue-%s\n' "$2" "$1" "$1" > "$d/.worktree-repos"
}
pkg 20 20 git@github.com:acme/proj.git
pkg 21 acme/pkgx#21 https://github.com/acme/pkgx.git
pkg 22 22 https://github.com/acme/pkgx.git
pkg 23 ACME/Proj#23 https://github.com/acme/pkgx.git
pkg 24 24 git@gitlab.com:acme/proj.git
pkg 25 acme/proj#25 https://github.com/acme/proj.git
printf '# project=proj issue=acme/proj#25 layer=l1\n/o/a\tsrc/a\tfeature/issue-25\n/o/b\tsrc/b\tfeature/issue-25-b\n' > "$R/proj/worktrees/issue-proj-25/.worktree-repos"
g -C "$R/proj/worktrees/issue-proj-24/src/a" remote set-url origin git@gitlab.com:acme/proj.git

# wts <dir> [rows file]: --worktrees from <dir>; sets RC, OUT (one
# "<type> <repo> <issue> <own>" line per kept entry), JSON
wts() {
    RC=0
    JSON="$(cd "$1" && bash "$SR" --worktrees ${2:+--rows "$2"} 2>"$SB/err")" || RC=$?
    OUT="$(python3 -c '
import json, sys
for w in json.load(sys.stdin)["worktrees"]:
    print("%s %s %s %s" % (w["type"], w.get("repo"), w.get("issue"), w.get("own")))' <<< "$JSON" 2>&1 | sort)"
}
printf 'line\tProject other validates\tfalse\tscript adapter --project other validate\t2026-11-09\nline\tProject issue\tfalse\tgh-issue acme/proj#12 closed\t2026-11-09\ndeferral\tLater\tfalse\tgh-issue acme/proj#13 closed\t2026-11-09\n' > "$SB/rows-ws.tsv"

echo "TEST: --worktrees from the workspace: its own plus what its Direction lines name"
wts "$WSC" "$SB/rows-ws.tsv"
want=$'main None None yes\nproject other 6 no\nproject proj 12 no\nworkspace workspace 3 yes'
[[ $RC -eq 0 && "$OUT" == "$want" ]] \
    && pass "workspace: its own worktree and main kept; adapter --project and <owner/repo>#N name project work; an un-named project worktree (and a deferral's) dropped" \
    || fail "workspace --worktrees: rc=$RC got '$OUT' err='$(cat "$SB/err")'"
[[ "$(python3 -c 'import json,sys; print(sorted(json.load(sys.stdin)))' <<< "$JSON")" == "['worktrees']" ]] \
    && pass "the output is {\"worktrees\": [...]}" || fail "shape: '$JSON'"
wts "$WSC"
[[ "$OUT" == $'main None None yes\nworkspace workspace 3 yes' ]] \
    && pass "workspace, no rows file: only its own worktrees" || fail "workspace no rows: '$OUT'"
wts "$WSC" "$SB/missing.tsv"
[[ $RC -eq 0 && "$OUT" == $'main None None yes\nworkspace workspace 3 yes' ]] \
    && pass "workspace, rows file missing: only its own worktrees, no error" || fail "workspace missing rows: rc=$RC '$OUT'"

echo "TEST: --worktrees from a project root: its own, plus workspace work its Direction names"
printf 'line\tWorkspace work\tfalse\tgh-issue acme/ws#3 closed\t2026-11-09\n' > "$SB/rows-p.tsv"
wts "$R/proj" "$SB/rows-p.tsv"
want=$'project proj 12 yes\nproject proj 13 yes\nproject proj 20 yes\nproject proj 21 no\nproject proj 22 no\nproject proj 23 yes\nproject proj 24 no\nproject proj 25 yes\nproject proj 4 yes\nworkspace workspace 3 no'
[[ $RC -eq 0 && "$OUT" == "$want" ]] \
    && pass "project: its plain worktrees own; a package worktree own when its header or agreeing checkouts are this repository; another root's dropped; a named workspace worktree kept, not own" \
    || fail "project --worktrees: rc=$RC got '$OUT' err='$(cat "$SB/err")'"
wts "$R/proj/worktrees/issue-proj-4"
[[ $RC -eq 0 && "$OUT" == *"project proj 4 yes"* && "$OUT" != *workspace* ]] \
    && pass "project: a session in one of its worktrees lists the same root" || fail "project from a worktree: rc=$RC '$OUT' err='$(cat "$SB/err")'"

echo "TEST: --worktrees does not find a worktree under the retired <ws>/worktrees/project/<name>/ (issue #265 part 4)"
mkdir -p "$WSC/worktrees/project/proj"
g -C "$R/proj" worktree add -q -b feature/issue-30 "$WSC/worktrees/project/proj/issue-proj-30" 2>/dev/null
wts "$R/proj" "$SB/rows-p.tsv"
[[ $RC -eq 0 && "$OUT" == "$want" && "$JSON" != *"worktrees/project"* ]] \
    && pass "project: the retired-location worktree is not listed, own or otherwise" \
    || fail "retired location: rc=$RC got '$OUT' err='$(cat "$SB/err")'"
g -C "$R/proj" worktree remove --force "$WSC/worktrees/project/proj/issue-proj-30"
g -C "$R/proj" branch -q -D feature/issue-30
rm -rf "$WSC/worktrees/project"

# field <issue> <name>: a field of the kept entry with that issue, from $JSON
field() { python3 -c '
import json, sys
for w in json.load(sys.stdin)["worktrees"]:
    if str(w.get("issue")) == sys.argv[1]:
        v = w.get(sys.argv[2], "(absent)")
        print("\n".join(v) if isinstance(v, list) else v)' "$1" "$2" <<< "$JSON"; }
PKG="$R/proj/worktrees/issue-proj"
wts "$R/proj" "$SB/rows-p.tsv"
[[ "$(field 4 pr_branch)" == feature/issue-4 && "$(field 20 pr_branch)" == feature/issue-20 \
    && "$(field 23 pr_branch)" == feature/issue-23 && "$(field 21 pr_branch)" == "" && "$(field 3 pr_branch)" == "" ]] \
    && pass "pr_branch: a plain own worktree's branch; an own package worktree's branch of its repository's checkouts, not the comma-joined list; none when not own" \
    || fail "pr_branch: 4='$(field 4 pr_branch)' 20='$(field 20 pr_branch)' 23='$(field 23 pr_branch)' 21='$(field 21 pr_branch)' 3='$(field 3 pr_branch)'"
[[ "$(field 20 branch)" == "feature/issue-20,feature/issue-20" ]] || fail "fixture: package 20's branch is not the comma-joined list: '$(field 20 branch)'"
[[ "$(field 4 repository)" == acme/proj && "$(field 4 repository_dirs)" == "$PKG-4" && "$(field 4 repository_why)" == "" \
    && "$(field 21 repository)" == acme/pkgx && "$(field 21 repository_dirs)" == "$PKG-21/src/b" \
    && "$(field 20 repository)" == acme/proj && "$(field 20 repository_dirs)" == "$PKG-20/src/a"$'\n'"$PKG-20/src/b" \
    && "$(field 22 repository)" == "" && "$(field 22 repository_dirs)" == "" \
    && "$(field 22 repository_why)" == "its checkouts are not all in one GitHub repository" \
    && "$(field 24 repository)" == "" && "$(field 24 own)" == no ]] \
    && pass "repository: a plain worktree's origin; a package worktree's header or agreeing checkouts, with those checkouts; none (with why) when they disagree or are not on GitHub" \
    || fail "repository fields: $JSON"
[[ "$(field 4 named)" == no && "$(field 12 named)" == no && "$(field 3 named)" == yes ]] \
    && pass "named: workspace work a gh-issue <owner/repo>#N check names is named; the root's own unnamed work is not" \
    || fail "named: 4='$(field 4 named)' 12='$(field 12 named)' 3='$(field 3 named)'"
wts "$R/proj"
[[ "$(field 4 named)" == "(absent)" ]] && pass "named: absent without a rows file (the path cannot be told)" || fail "named without rows: '$(field 4 named)'"

echo "TEST: --worktrees reads Direction checks by the check runner's grammar, names without regard to case"
printf '%s\n' \
    $'line\tBare numbers (#4, #13)\tfalse\tgh-issue 12 closed\t2026-11-09' \
    $'line\tAn argument\tfalse\tfile-contains docs/a.md gh-issue acme/ws#3 closed\t2026-11-09' \
    $'line\tTwo checks\tfalse\t`file-exists a.md` ; `gh-issue ACME/Proj#21 closed`\t2026-11-09' \
    $'line\tNot a state\tfalse\tgh-issue acme/proj#22 later\t2026-11-09' > "$SB/rows-g.tsv"
wts "$R/proj" "$SB/rows-g.tsv"
[[ $RC -eq 0 && "$OUT" != *workspace* ]] \
    && pass "a gh-issue reference inside a file-contains argument names nothing (the workspace worktree is not kept)" || fail "grammar keep: rc=$RC '$OUT'"
[[ "$(field 4 named)" == yes && "$(field 13 named)" == yes && "$(field 12 named)" == yes \
    && "$(field 21 named)" == no && "$(field 22 named)" == no && "$(field 20 named)" == no ]] \
    && pass "named: (#N) lists and gh-issue N name own work; another repository's issue of the same number is not named by a bare number; a malformed state names nothing" \
    || fail "named by grammar: 4='$(field 4 named)' 13='$(field 13 named)' 12='$(field 12 named)' 21='$(field 21 named)' 22='$(field 22 named)' 20='$(field 20 named)'"
printf '%s\n' $'line\tCased\tfalse\t`file-exists a.md` ; `gh-issue Acme/PkgX#21 closed`\t2026-11-09' > "$SB/rows-c.tsv"
wts "$R/proj" "$SB/rows-c.tsv"
[[ "$(field 21 named)" == yes ]] && pass "named: a backticked check after \` ; \` with Acme/PkgX matches acme/pkgx" || fail "named by case: '$(field 21 named)'"
printf 'line\tW\tfalse\tgh-issue ACME/proj#12 closed\t2026-11-09\n' > "$SB/rows-wc.tsv"
wts "$WSC" "$SB/rows-wc.tsv"
[[ "$OUT" == *"project proj 12 no"* ]] && pass "(b): gh-issue ACME/proj#12 keeps acme/proj's worktree 12" || fail "(b) case: '$OUT'"

echo "TEST: --worktrees: a followed sub-roadmap's lines name work, marked by the sub-roadmap's path (issue #488)"
printf '%s\n' \
    $'line\tRoot names 12\tfalse\tgh-issue 12 closed\t2026-11-18' \
    $'part\tdocs/part/roadmap.md\ttrue\tread\t2026-11-18' \
    $'subline\tdocs/part/roadmap.md: Part names 4 and 12\tfalse\tgh-issue 4 closed ; gh-issue 12 closed\t2026-11-18' \
    $'subline\tdocs/part/roadmap.md: Part names workspace 3\tfalse\tgh-issue acme/ws#3 closed\t2026-11-18' \
    $'part\tdocs/gone/roadmap.md\tunchecked\tnot found\t2026-11-18' \
    $'subline\tdocs/gone/roadmap.md: Orphan\tfalse\tgh-issue 13 closed\t2026-11-18' \
    $'subdeferral\tdocs/part/roadmap.md: Later\tfalse\tgh-issue 20 closed\t2026-11-18' > "$SB/rows-sub.tsv"
wts "$R/proj" "$SB/rows-sub.tsv"
[[ $RC -eq 0 && "$OUT" == *"workspace workspace 3 no"* ]] \
    && pass "sub-roadmap: a gh-issue <owner/repo>#N in a part's line keeps that worktree" || fail "sub keep: rc=$RC '$OUT'"
[[ "$(field 4 named)" == no && "$(field 4 named_part)" == docs/part/roadmap.md \
    && "$(field 3 named_part)" == docs/part/roadmap.md \
    && "$(field 12 named)" == yes && "$(field 12 named_part)" == docs/part/roadmap.md \
    && "$(field 13 named_part)" == "" && "$(field 20 named_part)" == "" ]] \
    && pass "named_part: a part's gh-issue names own and other work by the part's path; a root line still sets named; rows after an unfollowed part row and a part's deferrals name nothing" \
    || fail "named_part: 4='$(field 4 named)/$(field 4 named_part)' 3='$(field 3 named_part)' 12='$(field 12 named)/$(field 12 named_part)' 13='$(field 13 named_part)' 20='$(field 20 named_part)'"
printf '%s\n' \
    $'part\tdocs/a/roadmap.md\ttrue\tread\t2026-11-18' \
    $'subline\tdocs/a/roadmap.md: A names acme/proj#12\tfalse\tgh-issue acme/proj#12 closed\t2026-11-18' \
    $'part\tdocs/b/roadmap.md\ttrue\tread\t2026-11-18' \
    $'subline\tdocs/b/roadmap.md: B names 12\tfalse\tgh-issue 12 closed\t2026-11-18' > "$SB/rows-order.tsv"
wts "$R/proj" "$SB/rows-order.tsv"
[[ "$(field 12 named_part)" == docs/a/roadmap.md ]] \
    && pass "named_part: the first followed part that names the work wins, whichever form names it" \
    || fail "named_part order: 12='$(field 12 named_part)'"
wts "$R/proj"
[[ "$(field 4 named_part)" == "(absent)" ]] && pass "named_part: absent without a rows file" || fail "named_part without rows: '$(field 4 named_part)'"

echo "TEST: --worktrees: named_path is the group whose lines name the work (issue #563)"
printf '%s\n' \
    $'path\tno path\ttrue\tlines\t2026-11-23' \
    $'line\tUngrouped names 13\tfalse\tgh-issue 13 closed\t2026-11-23' \
    $'path\tPath 1, One\ttrue\tlines\t2026-11-23' \
    $'line\tP1 names 4\tfalse\tgh-issue 4 closed\t2026-11-23' \
    $'path\tPath 2, Two\ttrue\tlines\t2026-11-23' \
    $'line\tP2 names (#4, #12)\tfalse\tnone\t2026-11-23' \
    $'path\tPath 3, Three\tunchecked\tno lines (no design yet)\t2026-11-23' \
    $'path\tAcross the paths\ttrue\tgroup\t2026-11-23' \
    $'line\tAcross names workspace 3\tfalse\tgh-issue acme/ws#3 closed\t2026-11-23' \
    $'deferral\tLater\tfalse\tgh-issue 20 closed\t2026-11-23' \
    $'part\tdocs/part/roadmap.md\ttrue\tread\t2026-11-23' \
    $'subline\tdocs/part/roadmap.md: Part names 21\tfalse\tgh-issue acme/pkgx#21 closed\t2026-11-23' > "$SB/rows-paths.tsv"
wts "$R/proj" "$SB/rows-paths.tsv"
[[ $RC -eq 0 && "$(field 13 named_path)" == "no path" && "$(field 4 named_path)" == "Path 1, One" \
    && "$(field 12 named_path)" == "Path 2, Two" && "$(field 3 named_path)" == "Across the paths" \
    && "$(field 20 named_path)" == "" && "$(field 21 named_path)" == "" ]] \
    && pass "named_path: lines above the first path are 'no path'; named in two paths, the first wins; Across is a group; a deferral or a part's line names no path" \
    || fail "named_path: 13='$(field 13 named_path)' 4='$(field 4 named_path)' 12='$(field 12 named_path)' 3='$(field 3 named_path)' 20='$(field 20 named_path)' 21='$(field 21 named_path)'"
[[ "$(field 4 named)" == yes && "$(field 12 named)" == yes && "$(field 3 named)" == yes && "$(field 13 named)" == yes \
    && "$(field 20 named)" == no && "$(field 21 named_part)" == docs/part/roadmap.md ]] \
    && pass "named and named_part are unchanged beside named_path" \
    || fail "named beside named_path: 4=$(field 4 named) 12=$(field 12 named) 3=$(field 3 named) 13=$(field 13 named) 20=$(field 20 named) 21=$(field 21 named_part)"
wts "$R/proj" "$SB/rows-g.tsv"
[[ "$(field 4 named)" == yes && "$(field 4 named_path)" == "" ]] \
    && pass "named_path: empty when the rows hold no path row (a section not written as paths)" || fail "named_path no paths: '$(field 4 named_path)'"
wts "$R/proj"
[[ "$(field 4 named_path)" == "(absent)" ]] && pass "named_path: absent without a rows file" || fail "named_path without rows: '$(field 4 named_path)'"

wt "$R/parts" parts 8; wt "$R/parts" parts 9
root_of "$R/parts"
PATH="$SB/bin:$PATH" bash "$WSC/.agent/scripts/sitrep_checks.sh" --root "$(val root)" --roadmap "$(val roadmap)" > "$SB/rows-parts.tsv" 2>/dev/null
wts "$R/parts" "$SB/rows-parts.tsv"
[[ "$(field 8 named)" == no && "$(field 8 named_part)" == docs/part/roadmap.md && "$(field 9 named_part)" == "" ]] \
    && pass "project: a worktree for an issue the sub-roadmap's gh-issue check names is marked with the sub-roadmap's path" \
    || fail "parts named_part: 8='$(field 8 named)/$(field 8 named_part)' 9='$(field 9 named_part)'"

echo "TEST: a package worktree whose checkouts of its repository disagree on the branch"
wts "$R/proj"
[[ "$(field 25 own)" == yes && "$(field 25 pr_branch)" == "" && "$(field 25 branch)" == "feature/issue-25,feature/issue-25-b" ]] \
    && pass "two branches in its repository's checkouts: pr_branch empty, never one picked" || fail "pkg 25: own='$(field 25 own)' pr_branch='$(field 25 pr_branch)' branch='$(field 25 branch)'"

echo "TEST: a copy of the helper in a workspace worktree lists from the main checkout's registry"
WTC="$WSC/worktrees/workspace/issue-workspace-3"
[[ -f "$WTC/.agent/scripts/sitrep_root.sh" && ! -e "$WTC/.agent/projects.local" ]] || fail "fixture: the worktree copy is missing, or has a registry of its own"
RC=0; JSON="$(cd "$WSC" && bash "$WTC/.agent/scripts/sitrep_root.sh" --worktrees --rows "$SB/rows-ws.tsv" 2>"$SB/err")" || RC=$?
OUT="$(python3 -c '
import json, sys
for w in json.load(sys.stdin)["worktrees"]:
    print("%s %s %s %s" % (w["type"], w.get("repo"), w.get("issue"), w.get("own")))' <<< "$JSON" 2>&1 | sort)"
[[ $RC -eq 0 && "$OUT" == $'main None None yes\nproject other 6 no\nproject proj 12 no\nworkspace workspace 3 yes' ]] \
    && pass "the worktree copy keeps the Direction-named project worktrees, as the main checkout's copy does" || fail "worktree copy: rc=$RC '$OUT' err='$(cat "$SB/err")'"

echo "TEST: names_of reads a check cell as sitrep_checks.sh does"
# The same cells go through the runner (a stub gh records each reference
# it is asked about; a stub adapter each project it validates) and through
# names_of; the two lists must agree. NBSP is no space to the runner.
NB=$'\xc2\xa0'
PAR="$SB/parity"
mkdir -p "$PAR/bin" "$PAR/runner/.agent/scripts" "$PAR/mark"
cp "$SRC/sitrep_checks.sh" "$SRC/_issue_helpers.sh" "$SRC/_project_registry.sh" "$PAR/runner/.agent/scripts/"
printf 'proj  single_project  %s\nother  single_project  %s\n' "$R/proj" "$R/other" > "$PAR/runner/.agent/projects.local"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$2" >> "%s/mark/adapter"\n' "$PAR" > "$PAR/runner/.agent/scripts/adapter"
printf '#!/usr/bin/env bash\nprintf "%%s#%%s\\n" "$2" "$5" >> "%s/mark/gh"\necho CLOSED\n' "$PAR" > "$PAR/bin/gh"
chmod +x "$PAR/runner/.agent/scripts/adapter" "$PAR/bin/gh"
{ printf '## Direction\n\n| Line | Check |\n|---|---|\n'
  for c in 'gh-issue 31 closed' '`gh-issue 32 open`' '`file-exists a.md` ; `gh-issue Acme/Other#33 closed`' \
           'file-contains docs/a.md gh-issue 34 closed' 'gh-issue 35 later' "gh-issue${NB}36 closed" "gh-issue 37 closed${NB}" \
           '` gh-issue acme/proj#38 CLOSED `' 'gh-issue   039   closed' 'gh-issue acme/proj#40 closed extra' \
           'gh-issue 41 closed ; script adapter --project proj validate' 'script adapter --project other extra validate' \
           '`script adapter --project other validate`' "script adapter --project${NB}other validate" 'gh-issue #42 closed'; do
      printf '| L | %s |\n' "$c"
  done; } > "$PAR/roadmap.md"
PATH="$PAR/bin:$PATH" SITREP_SCRIPTS_DIR="$PAR/runner/.agent/scripts" \
    bash "$PAR/runner/.agent/scripts/sitrep_checks.sh" --root "$R/proj" --roadmap "$PAR/roadmap.md" > "$PAR/rows" 2>/dev/null
runner="$( { sed 's/#0*\([0-9]\)/#\1/' "$PAR/mark/gh" 2>/dev/null | tr 'A-Z' 'a-z'; sed 's/^/project:/' "$PAR/mark/adapter" 2>/dev/null; } | sort -u)"
lib="$(sed -n "/^read -r -d '' PYLIB <<'PY'\$/,/^PY\$/p" "$SRC/sitrep_root.sh" | sed '1d;$d')"
ours="$(python3 -c "$lib"$'\n''import sys
out = set()
for row in open(sys.argv[1], encoding="utf-8"):
    f = row.rstrip("\n").split("\t")
    if len(f) >= 4 and f[0] == "line":
        b, i, p = names_of("", f[3])
        out |= {"acme/proj#" + n for n in b} | i | {"project:" + x for x in p}
print("\n".join(sorted(out)))' "$PAR/rows")"
[[ -n "$runner" && "$runner" == "$ours" ]] \
    && pass "names_of and the runner name the same references and projects, NBSP, backticks, case and malformed checks included" \
    || fail "parity: runner='$runner' names_of='$ours'"

echo "TEST: the helper writes nothing: no temporary file, the roots' trees unchanged"
mkdir -p "$SB/tmpcheck"
before="$(g -C "$WSC" status --porcelain; g -C "$R/proj" status --porcelain)"
(cd "$R/proj" && TMPDIR="$SB/tmpcheck" bash "$SR" >/dev/null 2>&1; TMPDIR="$SB/tmpcheck" bash "$SR" --worktrees --rows "$SB/rows-g.tsv" >/dev/null 2>&1)
(cd "$WSC" && TMPDIR="$SB/tmpcheck" bash "$SR" --worktrees --rows "$SB/rows-ws.tsv" >/dev/null 2>&1)
after="$(g -C "$WSC" status --porcelain; g -C "$R/proj" status --porcelain)"
[[ -z "$(ls -A "$SB/tmpcheck")" && "$before" == "$after" ]] \
    && pass "both modes: nothing in TMPDIR, git status unchanged" || fail "writes: tmp='$(ls -A "$SB/tmpcheck")' before='$before' after='$after'"

echo "TEST: an adapter check naming a parent root names the instance the adapter resolves it to"
printf '%s\n' $'line\tHost validates\tfalse\tscript adapter --project host validate\t2026-11-09' \
    $'line\tFamily validates\tfalse\tscript adapter --project fam validate\t2026-11-09' > "$SB/rows-parent.tsv"
wts "$WSC" "$SB/rows-parent.tsv"
[[ $RC -eq 0 && "$OUT" == *"project inst 5 no"* && "$(field 5 named)" == yes ]] \
    && pass "a parent with one instance: its instance's worktree is kept and named" || fail "parent one instance: rc=$RC '$OUT' named='$(field 5 named)'"
[[ "$OUT" != *fam1* ]] \
    && pass "a parent with several instances and no default: names nothing, as the adapter fails on it" || fail "parent several instances: '$OUT'"

echo "TEST: --worktrees from a linked worktree of the workspace outside its tree"
# session_root.sh takes such a worktree as the workspace's; the lister's
# guard would refuse it as a starting directory.
g -C "$WSC" worktree add -q -b feature/issue-9 "$SB/outside-wt" 2>/dev/null
RC=0; JSON="$(cd "$SB/outside-wt" && bash "$SR" --worktrees 2>"$SB/err")" || RC=$?
OUT="$(python3 -c '
import json, sys
for w in json.load(sys.stdin)["worktrees"]:
    print("%s %s %s %s" % (w["type"], w.get("repo"), w.get("issue"), w.get("own")))' <<< "$JSON" 2>&1 | sort)"
[[ $RC -eq 0 && "$OUT" == *"main None None yes"* && "$OUT" == *"workspace workspace 3 yes"* ]] \
    && pass "a linked worktree outside the tree: exit 0, the workspace's worktrees listed" || fail "outside worktree: rc=$RC '$OUT' err='$(cat "$SB/err")'"
g -C "$WSC" worktree remove --force "$SB/outside-wt"

echo "TEST: --worktrees from a hosting root: its instances' worktrees, none its own"
wts "$R/host"
[[ $RC -eq 0 && "$OUT" == "project inst 5 no" ]] \
    && pass "hosting root: an instance's worktree is listed, not own (no repository of its own)" || fail "host --worktrees: rc=$RC '$OUT' err='$(cat "$SB/err")'"

echo "TEST: --worktrees passes a worktree_list.sh failure through"
cp "$WSC/.agent/scripts/worktree_list.sh" "$SB/wl.saved"
printf '#!/usr/bin/env bash\necho "registry broken" >&2\nexit 3\n' > "$WSC/.agent/scripts/worktree_list.sh"
RC=0; OUT="$(cd "$WSC" && bash "$SR" --worktrees 2>"$SB/err")" || RC=$?
[[ $RC -eq 3 && -z "$OUT" && "$(cat "$SB/err")" == *"registry broken"* ]] \
    && pass "a failing worktree_list.sh: its exit status and stderr, never an empty list" || fail "failure: rc=$RC '$OUT' err='$(cat "$SB/err")'"
printf '#!/usr/bin/env bash\necho "not json"\n' > "$WSC/.agent/scripts/worktree_list.sh"
RC=0; OUT="$(cd "$WSC" && bash "$SR" --worktrees 2>"$SB/err")" || RC=$?
[[ $RC -eq 1 && -z "$OUT" && "$(cat "$SB/err")" == *"no worktree list"* ]] \
    && pass "output that is not JSON: exit 1, said so, no list" || fail "not json: rc=$RC '$OUT' err='$(cat "$SB/err")'"
cp "$SB/wl.saved" "$WSC/.agent/scripts/worktree_list.sh"

echo "TEST: the carried-work checks (issue #632): the roadmap on the default branch, and a GitHub repository"
root_of "$WSC"
[[ "$(val check_roadmap_rows)" == run && "$(val check_part_merged)" == run && "$(val roadmap_default)" == "$WSC/docs/roadmap.md" ]] \
    && pass "workspace: both run on its committed roadmap" || fail "ws carried: '$OUT'"
# proj's docs/roadmap.md was written after its only commit: it is in the
# working tree, not on main.
root_of "$R/proj"
[[ "$(val roadmap)" == "$R/proj/docs/roadmap.md" && "$(val roadmap_default)" == "$R/proj/docs/roadmap.md" \
    && "$(val check_roadmap_rows)" == "skipped (docs/roadmap.md not on the default branch main)" \
    && "$(val check_part_merged)" == run ]] \
    && pass "a roadmap only in the working tree: not on the default branch; part_merged still runs" || fail "proj carried: '$OUT'"
root_of "$R/noroad"
[[ "$(val roadmap)" == "" && "$(val roadmap_default)" == "$R/noroad/docs/roadmap.md" \
    && "$(val check_roadmap_rows)" == "skipped (docs/roadmap.md not in this root)" ]] \
    && pass "no roadmap anywhere: skipped, not in this root" || fail "noroad carried: '$OUT'"
mkdir -p "$R/noroad/docs"; printf 'r\n' > "$R/noroad/docs/roadmap.md"
g -C "$R/noroad" add -A && g -C "$R/noroad" commit -q -m roadmap
g -C "$R/noroad" checkout -q -b gone-roadmap
g -C "$R/noroad" rm -q docs/roadmap.md && g -C "$R/noroad" commit -q -m drop
root_of "$R/noroad"
[[ "$(val roadmap)" == "" && "$(val roadmap_default)" == "$R/noroad/docs/roadmap.md" && "$(val check_roadmap_rows)" == run ]] \
    && pass "a roadmap only on the default branch (the branch checked out dropped it): runs on main's copy" || fail "noroad on branch: '$OUT'"
g -C "$R/noroad" checkout -q main
# With no setting, the default branch's own candidate: main holds only
# ROADMAP.md, the working tree also has an untracked docs/roadmap.md.
g -C "$R/noroad" mv docs/roadmap.md ROADMAP.md && g -C "$R/noroad" commit -q -m move
printf 'r\n' > "$R/noroad/docs/roadmap.md"
root_of "$R/noroad"
[[ "$(val roadmap)" == "$R/noroad/docs/roadmap.md" && "$(val roadmap_default)" == "$R/noroad/ROADMAP.md" \
    && "$(val check_roadmap_rows)" == run ]] \
    && pass "no setting: the candidate the default branch holds, not the working tree's first" || fail "noroad candidate: '$OUT'"
before_tag="$OUT"
g -C "$R/noroad" tag main refs/heads/main^
root_of "$R/noroad"
[[ $RC -eq 0 && "$OUT" == "$before_tag" ]] \
    && pass "a tag named main does not change the default branch's roadmap candidate" || fail "noroad tag: '$OUT'"
g -C "$R/noroad" tag -d main >/dev/null
rm -f "$R/noroad/docs/roadmap.md"
# A directory at the first candidate's path on the default branch is not
# a roadmap: the next candidate that is a file is taken.
mkdir -p "$R/noroad/docs/roadmap.md" && printf 'x\n' > "$R/noroad/docs/roadmap.md/inner"
g -C "$R/noroad" add -A && g -C "$R/noroad" commit -q -m dir
root_of "$R/noroad"
[[ "$(val roadmap_default)" == "$R/noroad/ROADMAP.md" && "$(val check_roadmap_rows)" == run ]] \
    && pass "a directory at docs/roadmap.md on the default branch: ROADMAP.md, the file, is taken" || fail "noroad dir: '$OUT'"
# A committed symlink there is a blob too, but holds its target's path, not
# a roadmap: it is passed over the same way.
g -C "$R/noroad" rm -rq docs/roadmap.md && mkdir -p "$R/noroad/docs" && ln -s ../elsewhere.md "$R/noroad/docs/roadmap.md"
g -C "$R/noroad" add -A && g -C "$R/noroad" commit -q -m symlink
[[ "$(g -C "$R/noroad" ls-tree main -- docs/roadmap.md)" == 120000\ blob\ * ]] || fail "noroad symlink: the symlink was not committed"
root_of "$R/noroad"
[[ "$(val roadmap_default)" == "$R/noroad/ROADMAP.md" && "$(val check_roadmap_rows)" == run ]] \
    && pass "a committed symlink at docs/roadmap.md on the default branch: ROADMAP.md, the file, is taken" || fail "noroad symlink: '$OUT'"
# file_on_default on its own (no caller passes these paths today: the
# candidates are fixed and a setting names an existing file): the entry
# must name the path itself, so `docs/`, whose first child is a file, is
# not a file; a leading ./ names the same path.
fod_repo="$SB/fod"
mkdir -p "$fod_repo/docs" && printf 'r\n' > "$fod_repo/docs/a.md"
g -C "$fod_repo" init -q && g -C "$fod_repo" add -A && g -C "$fod_repo" commit -q -m one
fod="$(sed -n '/^file_on_default() {/,/^}/p' "$SRC/sitrep_root.sh")"
# shellcheck disable=SC2034  # ROOT and DEFAULT_BRANCH are read by the eval'd function
if [[ -n "$fod" ]] && (eval "$fod"; ROOT="$fod_repo" DEFAULT_BRANCH=main
        file_on_default docs/a.md && file_on_default ./docs/a.md \
        && ! file_on_default docs/ && ! file_on_default docs && ! file_on_default docs/b.md); then
    pass "file_on_default: docs/a.md and ./docs/a.md are files; docs/, docs and a missing path are not"
else
    fail "file_on_default: '$fod'"
fi
root_of "$R/nonedoc"
[[ "$(val roadmap_default)" == "" && "$(val check_roadmap_rows)" == "skipped (this project keeps no roadmap document (roadmap=none in its settings))" \
    && "$(val check_part_merged)" == run ]] \
    && pass "roadmap=none: the stale-row check skipped with the reason" || fail "nonedoc carried: '$OUT'"
printf 'r\n' > "$R/gitlab/ROADMAP.md"
g -C "$R/gitlab" add -A && g -C "$R/gitlab" commit -q -m roadmap
root_of "$R/gitlab"
[[ "$(val check_roadmap_rows)" == "skipped (no GitHub repository for this root: origin not recognised as GitHub)" \
    && "$(val check_part_merged)" == "skipped (no GitHub repository for this root: origin not recognised as GitHub)" ]] \
    && pass "no GitHub repository: both skipped, saying why" || fail "gitlab carried: '$OUT'"
root_of "$R/host"
[[ "$(val check_part_merged)" == "skipped (no GitHub repository for this root: this root is not a git repository of its own)" ]] \
    && pass "no repository of its own: part_merged skipped" || fail "host carried: '$OUT'"

echo ""
echo "test_sitrep_root: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
