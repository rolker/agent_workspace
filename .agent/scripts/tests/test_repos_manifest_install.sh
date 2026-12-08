#!/usr/bin/env bash
# .agent/scripts/tests/test_repos_manifest_install.sh
# Issues #675, #724: the Makefile installs repos-manifest from PyPI
# (repos-manifest==<pin>) at the version pinned in
# .agent/repos-manifest.version. Checks, against a copy of the real
# Makefile in a sandbox whose venv python3 is a stub that logs its
# arguments (no pip, no network):
#   - the pinned install comes first: a probe (python3 -I) says what the
#     installed repos-manifest needs; only a stale editable install is
#     uninstalled before repos-manifest==<pin> is installed, a copy of the
#     pin's version from anywhere but the index is installed over with
#     --force-reinstall, and only after the install is ros-manifest
#     uninstalled and the stamp written; a failing install or probe
#     uninstalls nothing, so the working tool stays;
#   - that probe, run by a real python3 against fake dist-info
#     directories: stale editable; live editable at the pin's version or
#     another; the pin's version from the index (no direct_url.json) or
#     another version from it; the git tag installed before the tool was
#     on PyPI, at the pin's version or another; another revision, a fork
#     or a local install at the pin's version; none; the index copy whose
#     command is missing or runs a Python that is gone (#! line or pip's
#     #!/bin/sh wrapper, elsewhere or in the venv's own bin) or is itself
#     not executable is reinstalled; so is a copy pip counts as the pin's
#     version though its version text differs (a local label, trailing
#     zeros, a zero epoch), while a pre-release of the pin is not;
#   - make repair reruns the pinned install;
#   - the pin file is a prerequisite of the stamp: an unchanged pin does
#     nothing on the stamp make setup uses, a newer pin reinstalls at the
#     new version; make install-repos-manifest always runs the install, so
#     over a current stamp it still repairs a missing command;
#   - REPOS_MANIFEST_SRC=<path> installs that path editable instead, always
#     runs and leaves no stamp, so a plain run goes back to the pin; the
#     path is stripped, made absolute and taken as it is (spaces, shell
#     characters), and one that is no directory or has no pyproject.toml
#     is refused before pip runs; one of blanks alone counts as unset;
#   - REPOS_MANIFEST_SRC installs first as well: a failing editable install
#     uninstalls nothing;
#   - a failing uninstall or install leaves no stamp.
#   - the tracked .agent/repos-manifest.version is one bare X.Y.Z line,
#     at or above the ros2_colcon adapter's _RC_MANIFEST_MIN_VERSION.
# Then, with real pip in real venvs (network: PyPI, and GitHub for the
# git-tag copies), at the tracked pin: a fresh venv gets the PyPI release
# (no direct_url.json) and a second run neither force-reinstalls it nor,
# by the stamp make setup uses, calls pip; the git-tag copy of the pin's
# version is replaced by the PyPI one; and the git-tag copy at 0.1.0 with
# its stamp, which every machine held before #724, moves to the PyPI
# release by make setup's stamp route, then a second run calls no pip.
# Offline, those cases are skipped at once (a 5-second reachability
# check with curl, an HTTP error counting as unreachable), each source on
# its own, and with no curl all of them; with CI set they fail instead.
# Each make, pip or git clone there has 180 seconds in all (timeout, where
# it exists), and a failing pip or git clone shows its output. CI also
# installs the pin (validate.yml) and checks its version. pip there reads
# no pip config file and none of the caller's PIP_* settings or Python
# path, and caches inside the case's sandbox, and git (pip's git+ installs,
# the editable case's clone) reads no global or system gitconfig, so a
# mirror, index, target, url.insteadOf or cache of the caller's neither
# changes the source nor is written to.
# Sandboxes are mktemp -d directories, removed on exit; nothing outside
# them is touched.
# Run: bash .agent/scripts/tests/test_repos_manifest_install.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

mk_ws() {  # a workspace-shaped repo: Makefile, pin, stub venv, setup-dev stamp
    local sb
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent" "$sb/.venv/bin" "$sb/.make"
    cp "$REAL_ROOT/Makefile" "$sb/Makefile"
    printf '0.1.0\n' > "$sb/.agent/repos-manifest.version"
    touch "$sb/requirements.txt"
    # The stub python3 logs one line per call; FAIL_ON (texts separated by
    # |) makes a call whose arguments contain one of them exit 1. The
    # probe (python3 -I) prints PROBE_OUT (stale, force; none means keep);
    # with REAL_PY set, it runs in the real python REAL_PY names instead.
    cat > "$sb/.venv/bin/python3" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$(dirname "$0")/../../pip.log"
if [[ -n "${REAL_PY:-}" && "${1:-}" == -I ]]; then exec "$REAL_PY" "$@"; fi
IFS='|' read -ra pats <<< "${FAIL_ON:-}"
for p in "${pats[@]}"; do [[ -n "$p" && "$*" == *"$p"* ]] && exit 1; done
if [[ "${1:-}" == -I && -n "${PROBE_OUT:-}" ]]; then echo "$PROBE_OUT"; fi
exit 0
STUB
    chmod +x "$sb/.venv/bin/python3"
    git -C "$sb" init --quiet -b main
    # Older than everything the test touches later, newer than requirements.txt.
    touch -d '-1 hour' "$sb/requirements.txt"
    touch -d '-30 minutes' "$sb/.make/setup-dev.done" "$sb/.agent/repos-manifest.version"
    echo "$sb"
}
mkcheckout() {  # <dir>...: a stand-in repos-manifest checkout (a pyproject.toml)
    local d
    for d in "$@"; do mkdir -p "$d" && : > "$d/pyproject.toml"; done
}
run_make() {  # <sb> [make args...]
    local sb="$1"; shift
    (cd "$sb" && make --no-print-directory -f "$sb/Makefile" "$@" 2>&1)
}

# ---- fresh install: order, the pinned requirement, stamp ----
sb="$(mk_ws)"
rc=0; out="$(PROBE_OUT=stale run_make "$sb" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 4 \
      && "${calls[0]}" == "-I -c import json, os, "*"direct_url.json"*" 0.1.0" \
      && "${calls[1]}" == "-m pip uninstall -qq -y repos-manifest" \
      && "${calls[2]}" == "-m pip install --quiet repos-manifest==0.1.0" \
      && "${calls[3]}" == "-m pip uninstall -qq -y ros-manifest" ]]; then
    pass "fresh install, stale editable found: uninstall it, install the pin from PyPI, then uninstall ros-manifest"
else
    fail "fresh install (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi
if [[ -f "$sb/.make/repos-manifest.done" ]]; then
    pass "fresh install writes the stamp"
else
    fail "fresh install: no stamp"
fi

# ---- no stale editable: install first, repos-manifest is never uninstalled ----
sb2="$(mk_ws)"
rc=0; out="$(PROBE_OUT=keep run_make "$sb2" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb2/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* \
      && "${calls[1]}" == "-m pip install --quiet repos-manifest==0.1.0" \
      && "${calls[2]}" == "-m pip uninstall -qq -y ros-manifest" \
      && -f "$sb2/.make/repos-manifest.done" ]]; then
    pass "no stale editable: the pin is installed from PyPI first, only ros-manifest is uninstalled after it"
else
    fail "no stale editable (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi

# ---- the pin's version from another source: installed over, without deps ----
sb2="$(mk_ws)"
rc=0; out="$(PROBE_OUT=force run_make "$sb2" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb2/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* \
      && "${calls[1]}" == "-m pip install --quiet --force-reinstall repos-manifest==0.1.0" \
      && "${calls[2]}" == "-m pip uninstall -qq -y ros-manifest" \
      && -f "$sb2/.make/repos-manifest.done" ]]; then
    pass "the pin's version from another source: installed with --force-reinstall and its dependencies (no --no-deps), nothing uninstalled first"
else
    fail "force reinstall (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi

# ---- a failing probe answers force: the reinstall heals what it could not read ----
sb2="$(mk_ws)"
rc=0; out="$(FAIL_ON="-I -c" run_make "$sb2" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb2/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* \
      && "${calls[1]}" == "-m pip install --quiet --force-reinstall repos-manifest==0.1.0" \
      && "${calls[2]}" == "-m pip uninstall -qq -y ros-manifest" \
      && -f "$sb2/.make/repos-manifest.done" \
      && "$out" == *"repos-manifest: the installed copy could not be read (above); reinstalling it"* ]]; then
    pass "a failing probe: said so, then the pin is reinstalled (--force-reinstall), nothing uninstalled first"
else
    fail "failing probe (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi

# ---- the probe itself, run by a real python3 ----
# The probe text comes from the Makefile through make, as the recipe runs
# it; a venv made --without-pip (no network) holds fake dist-info
# directories. A distribution with no Name and a json.py in the directory
# make runs in (which, without -I, would answer "stale" every time) change
# nothing. A copy from the index is a dist-info with no direct_url.json,
# as a real `pip install repos-manifest==<version>` leaves it (INSTALLER,
# METADATA, RECORD and the rest; PEP 610 writes direct_url.json only for
# a copy from a URL, a directory or an editable install; the real-pip
# cases below check it). The venv's bin/repos-manifest is written per case: by default
# a command whose #! line is the venv's Python; missing, one whose #! line
# is a Python that is gone (a renamed workspace), or pip's #!/bin/sh
# wrapper exec'ing the venv's Python or one that is gone.
RVENV="$SANDBOX/realvenv"
if python3 -m venv --without-pip "$RVENV" >/dev/null 2>&1 \
   && SITE="$("$RVENV/bin/python" -I -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')" \
   && [[ -d "$SITE" ]]; then
    DI="$SITE/repos_manifest-0.1.0.dist-info"
    mkdir -p "$SITE/noname-1.0.dist-info"
    printf 'Metadata-Version: 2.1\nVersion: 1.0\n' > "$SITE/noname-1.0.dist-info/METADATA"
    live="$(mkdir -p "$SANDBOX/live-checkout" && cd "$SANDBOX/live-checkout" && pwd -P)"
    # pip's wrapper for a Python path that is long or has a space.
    sh_wrap() { printf '#!/bin/sh\n%s\n%s\n' "'''exec' \"$1\" \"\$0\" \"\$@\"" "' '''"; }
    probe_case() {  # <name> <direct_url.json text, "index" (a dist-info without one) or "none"> <expect: stale|force|keep> [version] [command: good|none|stale|gone|sh-good|sh-stale|noexec]
        local name="$1" du="$2" want="$3" ver="${4:-0.1.0}" cmd="${5:-good}" sb rc out opts=""
        rm -rf "$DI"
        rm -f "$RVENV/bin/repos-manifest"
        case "$cmd" in
            good) printf '#!%s\n' "$RVENV/bin/python3" > "$RVENV/bin/repos-manifest" ;;
            stale) printf '#!%s\n' "$SANDBOX/old-workspace/.venv/bin/python3" > "$RVENV/bin/repos-manifest" ;;
            gone) printf '#!%s\n' "$RVENV/bin/python3.0" > "$RVENV/bin/repos-manifest" ;;
            sh-good) sh_wrap "$RVENV/bin/python3" > "$RVENV/bin/repos-manifest" ;;
            sh-stale) sh_wrap "$SANDBOX/old workspace/.venv/bin/python3" > "$RVENV/bin/repos-manifest" ;;
            noexec) printf '#!%s\n' "$RVENV/bin/python3" > "$RVENV/bin/repos-manifest" ;;
        esac
        # pip writes the command executable; noexec is one whose mode was lost.
        if [[ -f "$RVENV/bin/repos-manifest" ]]; then
            if [[ "$cmd" == noexec ]]; then chmod 644 "$RVENV/bin/repos-manifest"; else chmod 755 "$RVENV/bin/repos-manifest"; fi
        fi
        if [[ "$du" != none ]]; then
            mkdir -p "$DI"
            printf 'Metadata-Version: 2.1\nName: repos-manifest\nVersion: %s\n' "$ver" > "$DI/METADATA"
            printf 'pip\n' > "$DI/INSTALLER"
            [[ "$du" == index ]] || printf '%s\n' "$du" > "$DI/direct_url.json"
        fi
        sb="$(mk_ws)"
        printf 'print("stale")\nraise SystemExit(0)\n' > "$sb/json.py"
        [[ "$want" == force ]] && opts="--force-reinstall "
        rc=0; out="$(REAL_PY="$RVENV/bin/python" run_make "$sb" install-repos-manifest)" || rc=$?
        if [[ "$rc" -eq 0 ]] && grep -qxF -- "-m pip install --quiet ${opts}repos-manifest==0.1.0" "$sb/pip.log" \
           && { if [[ "$want" == stale ]]; then grep -qxF -- "-m pip uninstall -qq -y repos-manifest" "$sb/pip.log"
                else ! grep -qxF -- "-m pip uninstall -qq -y repos-manifest" "$sb/pip.log"; fi; }; then
            pass "probe with a real python3, $name: $want"
        else
            fail "probe, $name (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
        fi
    }
    GH="https://github.com/rolker/repos-manifest"
    probe_case "stale editable" '{"url": "file:///nonexistent/tools/repos-manifest", "dir_info": {"editable": true}}' stale
    probe_case "stale editable, %20 in its path" '{"url": "file:///nonexistent/a%20b", "dir_info": {"editable": true}}' stale
    # pip finds an editable copy at the pin's version "already satisfied"
    # by repos-manifest==<pin>, so only --force-reinstall goes back to the
    # pin (the real-pip REPOS_MANIFEST_SRC case below shows it); at another
    # version a plain install replaces it.
    probe_case "live editable at the pin's version" "{\"url\": \"file://$live\", \"dir_info\": {\"editable\": true}}" force
    probe_case "live editable at another version" "{\"url\": \"file://$live\", \"dir_info\": {\"editable\": true}}" keep 0.0.9
    probe_case "the pin's version from the index (no direct_url.json)" index keep
    probe_case "the pin's version from the index, its command missing" index force 0.1.0 none
    probe_case "the pin's version from the index, its command's #! a Python that is gone (a renamed workspace)" index force 0.1.0 stale
    probe_case "the pin's version from the index, its command's #! a Python in the venv's bin that is gone (python3.0)" index force 0.1.0 gone
    probe_case "the pin's version from the index, its command not executable (mode lost)" index force 0.1.0 noexec
    probe_case "the pin's version from the index, pip's #!/bin/sh wrapper exec'ing the venv's Python" index keep 0.1.0 sh-good
    probe_case "the pin's version from the index, pip's #!/bin/sh wrapper exec'ing a Python that is gone" index force 0.1.0 sh-stale
    probe_case "another version from the index (a plain install moves it)" index keep 0.0.9
    # pip's repos-manifest==0.1.0 matches these too, so a plain install
    # would keep them: the probe reads them as the pin's version (force).
    # A pre-release of the pin is not matched, so a plain install moves it.
    probe_case "the pin's version with a local label from the index (0.1.0+local)" index force 0.1.0+local
    probe_case "the pin's version with a trailing zero from the index (0.1.0.0)" index force 0.1.0.0
    probe_case "the pin's version written short from the index (0.1)" index force 0.1
    probe_case "the pin's version with a zero epoch from the index (0!0.1.0)" index force '0!0.1.0'
    probe_case "a pre-release of the pin's version from the index (0.1.0rc1)" index keep 0.1.0rc1
    probe_case "a version that only starts like the pin's (0.1.0.1)" index keep 0.1.0.1
    probe_case "none installed, no command" none keep 0.1.0 none
    # The git tag, as installed before the tool was on PyPI: at the pin's
    # version pip would keep it, so it is installed over (the migration);
    # at another version (the 0.1.0 every machine held) a plain install
    # moves it, as the real-pip case below shows.
    probe_case "the git tag at the pin's version (installed before the tool was on PyPI)" "{\"url\": \"$GH\", \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"v0.1.0\", \"commit_id\": \"abc\"}}" force
    probe_case "the git tag at the pin's version, URL ending .git" "{\"url\": \"$GH.git\", \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"v0.1.0\", \"commit_id\": \"abc\"}}" force
    probe_case "the git tag at another version" "{\"url\": \"$GH\", \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"v0.0.9\", \"commit_id\": \"abc\"}}" keep 0.0.9
    probe_case "the pin's version at another revision (main)" "{\"url\": \"$GH\", \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"main\", \"commit_id\": \"abc\"}}" force
    probe_case "the pin's version from a fork" "{\"url\": \"https://github.com/someone/repos-manifest\", \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"v0.1.0\", \"commit_id\": \"abc\"}}" force
    probe_case "the pin's version from a local non-editable install" "{\"url\": \"file://$live\", \"dir_info\": {}}" force
    probe_case "none installed" none keep
    # What the probe cannot read: a corrupt or non-object direct_url.json
    # answers force (the recipe's fallback); one it reads with a null
    # dir_info or vcs_info is read, not a crash (another version: keep);
    # a dist-info with no METADATA beside the index copy changes nothing.
    probe_case "a corrupt direct_url.json" '{not json' force
    probe_case "a direct_url.json that is a list" '[]' force
    probe_case "another version with a dir_info of null (read, not a crash)" "{\"url\": \"$GH\", \"dir_info\": null, \"vcs_info\": {\"vcs\": \"git\", \"requested_revision\": \"v0.0.9\", \"commit_id\": \"abc\"}}" keep 0.0.9
    probe_case "the pin's version with a vcs_info of null" "{\"url\": \"$GH\", \"vcs_info\": null}" force
    mkdir -p "$SITE/nometa-1.0.dist-info"
    probe_case "the pin's version from the index, beside a dist-info with no METADATA" index keep
    rm -rf "$SITE/nometa-1.0.dist-info"
    rm -rf "$DI"
else
    fail "could not make a venv --without-pip for the probe cases (python3 -m venv)"
fi

# ---- unchanged pin: the stamp (make setup's route) does nothing ----
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
: > "$sb/pip.log"
rc=0; out="$(run_make "$sb" "$sb/.make/repos-manifest.done")" || rc=$?
if [[ "$rc" -eq 0 && ! -s "$sb/pip.log" ]]; then
    pass "unchanged pin: the stamp make setup depends on is up to date, pip is not called"
else
    fail "unchanged pin (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi

# ---- make install-repos-manifest always runs, so it repairs a missing command ----
# The step the ros2_colcon adapter names for a missing or broken tool: with
# the stamp current, the probe still runs, and its answer (force: the
# index copy's command is missing, as the real-python probe cases show)
# reinstalls the pin; with nothing to repair it is a plain install.
: > "$sb/pip.log"
rc=0; out="$(PROBE_OUT=force run_make "$sb" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* \
      && "${calls[1]}" == "-m pip install --quiet --force-reinstall repos-manifest==0.1.0" \
      && "${calls[2]}" == "-m pip uninstall -qq -y ros-manifest" \
      && -f "$sb/.make/repos-manifest.done" ]]; then
    pass "stamp current, command missing: make install-repos-manifest probes and reinstalls the pin (--force-reinstall)"
else
    fail "install-repos-manifest over a current stamp, command missing (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi
: > "$sb/pip.log"
rc=0; out="$(PROBE_OUT=keep run_make "$sb" install-repos-manifest)" || rc=$?
mapfile -t calls < "$sb/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* \
      && "${calls[1]}" == "-m pip install --quiet repos-manifest==0.1.0" ]]; then
    pass "stamp current, nothing to repair: make install-repos-manifest still runs the probe and a plain install"
else
    fail "install-repos-manifest over a current stamp, keep (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi

# ---- pin bump: the pin file is a prerequisite, so the stamp is stale ----
printf '0.2.0\n' > "$sb/.agent/repos-manifest.version"
touch -d '+1 minute' "$sb/.agent/repos-manifest.version"
if ! (cd "$sb" && make -q -f "$sb/Makefile" "$sb/.make/repos-manifest.done" 2>/dev/null); then
    pass "a pin file newer than the stamp makes the stamp stale"
else
    fail "pin bump: make -q says the stamp is up to date"
fi
rc=0; out="$(run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -eq 0 ]] && grep -qxF -- "-m pip install --quiet repos-manifest==0.2.0" "$sb/pip.log"; then
    pass "pin bump reinstalls at the new version"
else
    fail "pin bump (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi

# ---- REPOS_MANIFEST_SRC: editable install of a local checkout ----
# Runs even with an up-to-date stamp (the pinned install done first), and
# leaves no stamp, so the next plain run goes back to the pin.
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
: > "$sb/pip.log"
mkcheckout "$SANDBOX/checkout/repos-manifest"
srcdir="$(cd "$SANDBOX/checkout/repos-manifest" && pwd -P)"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC="$SANDBOX/checkout/repos-manifest")" || rc=$?
mapfile -t calls < "$sb/pip.log" 2>/dev/null || calls=()
if [[ "$rc" -eq 0 && "${#calls[@]}" -eq 2 \
      && "${calls[0]}" == "-m pip install --quiet -e $srcdir" \
      && "${calls[1]}" == "-m pip uninstall -qq -y ros-manifest" ]]; then
    pass "REPOS_MANIFEST_SRC installs that path editable first, even over an up-to-date stamp, then drops ros-manifest"
else
    fail "REPOS_MANIFEST_SRC (rc=$rc calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:300})"
fi
if [[ ! -e "$sb/.make/repos-manifest.done" ]]; then
    pass "REPOS_MANIFEST_SRC leaves no stamp"
else
    fail "REPOS_MANIFEST_SRC left the stamp"
fi
# A failing editable install uninstalls nothing: the installed tool stays.
sb2="$(mk_ws)"
run_make "$sb2" install-repos-manifest >/dev/null
: > "$sb2/pip.log"
rc=0; out="$(FAIL_ON="pip install --quiet -e" run_make "$sb2" install-repos-manifest REPOS_MANIFEST_SRC="$SANDBOX/checkout/repos-manifest")" || rc=$?
if [[ "$rc" -ne 0 && ! -e "$sb2/.make/repos-manifest.done" ]] \
   && grep -qxF -- "-m pip install --quiet -e $srcdir" "$sb2/pip.log" \
   && ! grep -qF "uninstall" "$sb2/pip.log"; then
    pass "REPOS_MANIFEST_SRC whose editable install fails uninstalls nothing: the tool stays"
else
    fail "REPOS_MANIFEST_SRC left the stamp"
fi
: > "$sb/pip.log"
rc=0; out="$(run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -eq 0 ]] && grep -qxF -- "-m pip install --quiet repos-manifest==0.1.0" "$sb/pip.log" \
   && [[ -f "$sb/.make/repos-manifest.done" ]]; then
    pass "after REPOS_MANIFEST_SRC, a plain run goes back to the pin"
else
    fail "back to the pin (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi

# ---- REPOS_MANIFEST_SRC: blanks around it, a relative path, shell characters ----
# The path reaches the shell through the environment: a space, a quote, a
# $ or a ; in it is taken as it is; surrounding blanks are stripped; a
# relative path is made absolute from where make runs.
odd="$SANDBOX/odd dir/it's \$HOME; true"
mkcheckout "$odd"
odd="$(cd "$odd" && pwd -P)"
sb="$(mk_ws)"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC="  $odd  ")" || rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$(head -n 1 "$sb/pip.log")" == "-m pip install --quiet -e $odd" ]]; then
    pass "REPOS_MANIFEST_SRC with a space, a quote, \$ and ; and blanks around it: installed as that one path"
else
    fail "odd REPOS_MANIFEST_SRC (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
# Two blanks in a row inside the path are kept (only the ends are trimmed).
two="$SANDBOX/two  spaces/repos-manifest"
mkcheckout "$two"
two="$(cd "$two" && pwd -P)"
sb="$(mk_ws)"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC=" $two ")" || rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$(head -n 1 "$sb/pip.log")" == "-m pip install --quiet -e $two" ]]; then
    pass "REPOS_MANIFEST_SRC with two blanks in a row: kept as they are"
else
    fail "double-blank REPOS_MANIFEST_SRC (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
sb="$(mk_ws)"
mkcheckout "$sb/rel/repos-manifest"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC=rel/repos-manifest)" || rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$(head -n 1 "$sb/pip.log")" == "-m pip install --quiet -e $(cd "$sb/rel/repos-manifest" && pwd -P)" ]]; then
    pass "a relative REPOS_MANIFEST_SRC is made absolute from where make runs"
else
    fail "relative REPOS_MANIFEST_SRC (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
# CDPATH exported, holding a directory with the same relative path: the
# path is still read from where make runs, and one that is missing there
# is refused, not found through CDPATH (cd would print it, and src would
# hold two lines).
sb="$(mk_ws)"
mkcheckout "$sb/rel/repos-manifest" "$SANDBOX/cdp/rel/repos-manifest" "$SANDBOX/cdp/only/repos-manifest"
rc=0; out="$(CDPATH="$SANDBOX/cdp" run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC=rel/repos-manifest)" || rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$(head -n 1 "$sb/pip.log")" == "-m pip install --quiet -e $(cd "$sb/rel/repos-manifest" && pwd -P)" ]]; then
    pass "with CDPATH exported, a relative REPOS_MANIFEST_SRC is still taken from where make runs"
else
    fail "CDPATH, relative path present (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
: > "$sb/pip.log"
rc=0; out="$(CDPATH="$SANDBOX/cdp" run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC=only/repos-manifest)" || rc=$?
if [[ "$rc" -ne 0 && ! -s "$sb/pip.log" && -f "$sb/.make/repos-manifest.done" \
      && "$out" == *"REPOS_MANIFEST_SRC: only/repos-manifest is not a directory"* ]]; then
    pass "with CDPATH exported, a relative REPOS_MANIFEST_SRC found only through CDPATH: refused, nothing uninstalled"
else
    fail "CDPATH, relative path only under CDPATH (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
sb="$(mk_ws)"
mkcheckout "$sb/-"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC=-)" || rc=$?
if [[ "$rc" -eq 0 ]] && [[ "$(head -n 1 "$sb/pip.log")" == "-m pip install --quiet -e $(cd "$sb/-" && pwd -P)" ]]; then
    pass "REPOS_MANIFEST_SRC=- is the directory named -, not the last directory"
else
    fail "REPOS_MANIFEST_SRC=- (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
: > "$sb/pip.log"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC="$SANDBOX/no such checkout")" || rc=$?
if [[ "$rc" -ne 0 && ! -s "$sb/pip.log" && -f "$sb/.make/repos-manifest.done" \
      && "$out" == *"REPOS_MANIFEST_SRC: $SANDBOX/no such checkout is not a directory"* ]]; then
    pass "a REPOS_MANIFEST_SRC that is not a directory: refused, nothing uninstalled, the pinned install's stamp kept"
else
    fail "missing REPOS_MANIFEST_SRC (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
# A directory that is no repos-manifest checkout (no pyproject.toml):
# refused before the working tool is uninstalled.
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
: > "$sb/pip.log"
mkdir -p "$SANDBOX/not-a-checkout"
notco="$(cd "$SANDBOX/not-a-checkout" && pwd -P)"
rc=0; out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC="$SANDBOX/not-a-checkout")" || rc=$?
if [[ "$rc" -ne 0 && ! -s "$sb/pip.log" && -f "$sb/.make/repos-manifest.done" \
      && "$out" == *"REPOS_MANIFEST_SRC: $notco has no pyproject.toml, so it is not a repos-manifest checkout"* ]]; then
    pass "a REPOS_MANIFEST_SRC with no pyproject.toml: refused, nothing uninstalled, the pinned install's stamp kept"
else
    fail "REPOS_MANIFEST_SRC without pyproject.toml (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
# A REPOS_MANIFEST_SRC of blanks alone, from the environment or the command
# line, is unset: the pin is installed and the stamp written, even
# when make runs in a directory holding a pyproject.toml (which a blank
# path would otherwise resolve to and install editable).
for how in env cmdline; do
    sb="$(mk_ws)"
    : > "$sb/pyproject.toml"
    rc=0
    if [[ "$how" == env ]]; then
        out="$(REPOS_MANIFEST_SRC="   " run_make "$sb" install-repos-manifest)" || rc=$?
    else
        out="$(run_make "$sb" install-repos-manifest REPOS_MANIFEST_SRC="   ")" || rc=$?
    fi
    if [[ "$rc" -eq 0 && -f "$sb/.make/repos-manifest.done" ]] \
       && grep -qxF -- "-m pip install --quiet repos-manifest==0.1.0" "$sb/pip.log" \
       && ! grep -qF -- " -e " "$sb/pip.log"; then
        pass "REPOS_MANIFEST_SRC of blanks alone ($how): the pin is installed, the stamp written"
    else
        fail "blank REPOS_MANIFEST_SRC ($how) (rc=$rc log=$(cat "$sb/pip.log" 2>/dev/null) out=${out:0:300})"
    fi
done
if grep -qxE '\.PHONY:.*\bFORCE\b.*' "$REAL_ROOT/Makefile" && [[ "$(grep -m1 '^\.PHONY:' "$REAL_ROOT/Makefile")" != *FORCE* ]]; then
    pass "FORCE is .PHONY, on a line of its own (no /make_FORCE skill)"
else
    fail "FORCE is not .PHONY on a line of its own"
fi

# ---- a pin bump whose install fails (offline): nothing uninstalled ----
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
printf '0.2.0\n' > "$sb/.agent/repos-manifest.version"
touch -d '+1 minute' "$sb/.agent/repos-manifest.version"
: > "$sb/pip.log"
rc=0; out="$(FAIL_ON="pip install --quiet" run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -ne 0 && ! -e "$sb/.make/repos-manifest.done" ]] \
   && grep -qxF -- "-m pip install --quiet repos-manifest==0.2.0" "$sb/pip.log" \
   && ! grep -qF "uninstall" "$sb/pip.log"; then
    pass "a pin bump whose install fails uninstalls nothing: the working tool stays, no stamp"
else
    fail "failed pin-bump install (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi
# A failing ros-manifest uninstall after the install: no stamp.
sb="$(mk_ws)"
rc=0; out="$(FAIL_ON="uninstall -qq -y ros-manifest" run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -ne 0 && ! -f "$sb/.make/repos-manifest.done" ]]; then
    pass "a failing uninstall of ros-manifest after the install leaves no stamp"
else
    fail "failing ros-manifest uninstall (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi

# ---- a failing uninstall stops the recipe before the stamp ----
sb="$(mk_ws)"
rc=0; out="$(PROBE_OUT=stale FAIL_ON="uninstall -qq -y repos-manifest" run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -ne 0 && ! -f "$sb/.make/repos-manifest.done" ]] && ! grep -qF "pip install" "$sb/pip.log"; then
    pass "a failing uninstall of a stale editable install stops the recipe: no install, no stamp"
else
    fail "failing uninstall (rc=$rc log=$(cat "$sb/pip.log") out=${out:0:300})"
fi

# ---- a failing install after a pin bump removes the old stamp ----
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
printf '0.2.0\n' > "$sb/.agent/repos-manifest.version"
touch -d '+1 minute' "$sb/.agent/repos-manifest.version"
rc=0; out="$(FAIL_ON="pip install --quiet repos-manifest==" run_make "$sb" install-repos-manifest)" || rc=$?
if [[ "$rc" -ne 0 && ! -e "$sb/.make/repos-manifest.done" ]]; then
    pass "a failing install leaves no stamp, so the next make setup tries again"
else
    fail "failing install (rc=$rc stamp=$(ls "$sb/.make") out=${out:0:300})"
fi

# ---- the tracked pin: one bare X.Y.Z line, at or above the adapter's floor ----
# The tests above write their own pin; this reads the real one, so a
# malformed pin (a leading v, a blank or second line, a version not of
# three parts) or one below the
# ros2_colcon adapter's _RC_MANIFEST_MIN_VERSION fails here, not after the
# merge. Three parts, the form of the tool's own version: the Makefile's
# probe compares the installed version with the pin as text, so a pin of
# 0.2 would not match an installed 0.2.0. Releases are compared as the adapter compares them: trailing .0
# parts dropped, then sort -V.
PIN_FILE="$REAL_ROOT/.agent/repos-manifest.version"
ADAPTER="$REAL_ROOT/.agent/project_types/ros2_colcon/adapter.sh"
release() { local v="$1"; while [[ "$v" == *.0 ]]; do v="${v%.0}"; done; printf '%s\n' "$v"; }
if git -C "$REAL_ROOT" ls-files --error-unmatch -- .agent/repos-manifest.version >/dev/null 2>&1; then
    pass ".agent/repos-manifest.version is tracked"
else
    fail ".agent/repos-manifest.version is not tracked"
fi
pin="$(cat "$PIN_FILE" 2>/dev/null || true)"
if [[ "$pin" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [[ "$(cat "$PIN_FILE"; echo x)" == "$pin"$'\n'x ]]; then
    pass "the tracked pin is one bare X.Y.Z line ($pin)"
else
    fail "the tracked pin is not one bare X.Y.Z line: $(od -c "$PIN_FILE" 2>&1 | head -n 3 | tr '\n' '~')"
fi
floor="$(sed -n 's/^_RC_MANIFEST_MIN_VERSION=\([0-9][0-9.]*\)$/\1/p' "$ADAPTER")"
if [[ -z "$floor" ]]; then
    fail "no _RC_MANIFEST_MIN_VERSION=<version> line in $ADAPTER"
elif [[ "$(printf '%s\n%s\n' "$(release "$pin")" "$(release "$floor")" | sort -V | head -n 1)" == "$(release "$floor")" ]]; then
    pass "the tracked pin $pin is at or above the adapter's floor $floor"
else
    fail "the tracked pin $pin is below the adapter's floor $floor"
fi

# ---- make repair reruns the pinned install, over an up-to-date stamp ----
# After a rename the command's #! line is dead; repair reruns the install
# (make -W on the pin), whose probe then reinstalls it. Read with make -n,
# as test_precommit_hook_path.sh reads repair, since repair's own steps
# remake the venv.
sb="$(mk_ws)"
run_make "$sb" install-repos-manifest >/dev/null
out="$(cd "$sb" && make -n --no-print-directory -f "$sb/Makefile" repair 2>&1)"
req_line="$(grep -n -- "--force-reinstall -r $sb/requirements.txt" <<< "$out" | head -n 1 | cut -d: -f1)"
pin_line="$(grep -n -F -- "\"repos-manifest==\$pin\"" <<< "$out" | head -n 1 | cut -d: -f1)"
if [[ -f "$sb/.make/repos-manifest.done" && -n "$req_line" && -n "$pin_line" && "$pin_line" -gt "$req_line" ]] \
   && grep -qF -- "-I -c \"import json, os, shlex" <<< "$out"; then
    pass "make repair reruns the pinned install with its probe, after the dev tools, though the stamp is up to date"
else
    fail "make repair (req_line=$req_line pin_line=$pin_line out=${out:0:400})"
fi

# ---- help names the variable ----
out="$(run_make "$(mk_ws)" help)"
if [[ "$out" == *"install-repos-manifest"*"REPOS_MANIFEST_SRC=<path>"* ]]; then
    pass "make help names install-repos-manifest and REPOS_MANIFEST_SRC"
else
    fail "help text (${out:0:300})"
fi

# ---- real pip in real venvs: the PyPI release, and the move from the git tag ----
# Not fabricated metadata: each case makes a venv with pip, runs the real
# Makefile's recipe in it at the tracked pin and reads what pip left. The
# venv's python3 is a wrapper that logs each call to pip.log, as the stub
# does, and runs the venv's own Python (python-real, the venv's python3
# moved aside, so the venv and the #! lines pip writes stay in it). pip
# runs cut off from the caller's pip config and PIP_* settings, with its
# cache in the case's sandbox (real_env), one retry and a 15-second
# timeout. Each source is checked
# first with one 5-second request, so an offline run skips at once rather
# than wait out pip: PyPI for every case, GitHub for the git-tag copies
# and the checkout installed editable; with CI set an unreachable source
# fails instead. make setup runs as it is: the git-bug stamp is made
# current, so it reaches only the repos-manifest stamp.
REAL_PIN="$(cat "$REAL_ROOT/.agent/repos-manifest.version" 2>/dev/null || true)"
GH_URL="https://github.com/rolker/repos-manifest"
real_skip() {  # <what>: SKIP, or FAIL with CI set
    if [[ -n "${CI:-}" ]]; then fail "$1 (CI is set, so the network is required)"; else echo "  SKIP: $1"; fi
}
# -f: an HTTP error page (a proxy's or a captive portal's) is not reachable.
real_reach() { curl -fsS -o /dev/null --max-time 5 "$1" 2>/dev/null; }
# Each real-pip command (make, pip, git clone) gets 180 seconds in all,
# where timeout exists: pip's 15-second timeout is per request, and the
# git clones pip and the editable case make have none of their own.
# -k 10 kills what ignores the TERM. timeout runs the command outside the
# suite's process group, so a cancelled suite run leaves it running into
# the removed sandbox until the deadline, at most 190 seconds.
REAL_DEADLINE=()
if command -v timeout >/dev/null 2>&1; then REAL_DEADLINE=(timeout -k 10 180); fi
real_shown() {  # <command...>: runs it quietly; on failure, shows its last 20 lines
    local out rc=0
    out="$("$@" 2>&1)" || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        echo "    (exit $rc$([[ "$rc" -eq 124 && ${#REAL_DEADLINE[@]} -gt 0 ]] && echo ", out of time"); its last lines:)"
        [[ -z "$out" ]] || printf '%s\n' "$out" | tail -n 20 | sed 's/^/    | /'
    fi
    return "$rc"
}
real_env() {  # <sb> <command...>: the command with pip cut off from the caller's pip
    # config, PIP_* settings, Python path and cache: no config file is read
    # (PIP_CONFIG_FILE=/dev/null), every PIP_* variable is unset but the ones
    # set here, and the cache is <sb>/pip-cache, so the install comes from
    # PyPI whatever the caller's index, mirror, target or cache say. git (the
    # git+ installs, the editable case's clone) reads no global or system
    # gitconfig (GIT_CONFIG_GLOBAL=/dev/null, GIT_CONFIG_NOSYSTEM=1) and no
    # config the caller's GIT_CONFIG_* variables pass, so no url.insteadOf
    # moves the GitHub source, and never prompts; the whole
    # command runs under REAL_DEADLINE.
    local sb="$1" v
    shift
    local -a drop=()
    for v in $(compgen -e); do
        case "$v" in PIP_* | PYTHONPATH | PYTHONHOME | PYTHONUSERBASE | GIT_CONFIG*) drop+=(-u "$v") ;; esac
    done
    env "${drop[@]}" PIP_CONFIG_FILE=/dev/null PIP_CACHE_DIR="$sb/pip-cache" PYTHONNOUSERSITE=1 \
        PIP_RETRIES=1 PIP_TIMEOUT=15 PIP_DISABLE_PIP_VERSION_CHECK=1 \
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 \
        "${REAL_DEADLINE[@]}" "$@"
}
real_make() {  # <sb> [make args...]
    local sb="$1"; shift
    (cd "$sb" && real_env "$sb" make --no-print-directory -f "$sb/Makefile" "$@" 2>&1)
}
real_pip() {  # <sb> <pip install args...>: pip run directly, not logged; its output shown on failure
    local sb="$1"; shift
    real_shown real_env "$sb" "$sb/.venv/bin/python-real" -m pip install --quiet "$@"
}
mk_real_ws() {  # <pin>: a workspace-shaped repo with a real venv; prints its path
    local sb bin
    sb="$(mktemp -d -p "$SANDBOX")"
    bin="$sb/.venv/bin"
    mkdir -p "$sb/.agent" "$sb/.make"
    cp "$REAL_ROOT/Makefile" "$sb/Makefile"
    printf '%s\n' "$1" > "$sb/.agent/repos-manifest.version"
    touch "$sb/requirements.txt"
    python3 -I -m venv "$sb/.venv" >/dev/null 2>&1 && mv "$bin/python3" "$bin/python-real" || return 1
    cat > "$bin/python3" <<'WRAP'
#!/usr/bin/env bash
echo "$*" >> "$(dirname "$0")/../../pip.log"
exec "$(dirname "$0")/python-real" "$@"
WRAP
    chmod +x "$bin/python3"
    git -C "$sb" init --quiet -b main
    touch -d '-1 hour' "$sb/requirements.txt"
    touch -d '-30 minutes' "$sb/.make/setup-dev.done" "$sb/.agent/repos-manifest.version"
    touch -d '-20 minutes' "$sb/.make/git-bug.done"
    echo "$sb"
}
real_state() {  # <sb>: "<installed version> <direct_url.json: yes|no> <the command's --version>"
    # The command runs through real_env, so no PYTHONPATH or user site of the
    # caller's shadows the installed package.
    local sb="$1"
    printf '%s %s\n' \
        "$("$sb/.venv/bin/python-real" -I -c 'import importlib.metadata as m; d = m.distribution("repos-manifest"); print(d.version, "no" if d.read_text("direct_url.json") is None else "yes")' 2>&1)" \
        "$(real_env "$sb" "$sb/.venv/bin/repos-manifest" --version 2>&1)"
}
PIN_LINE="-m pip install --quiet repos-manifest==$REAL_PIN"
FORCE_LINE="-m pip install --quiet --force-reinstall repos-manifest==$REAL_PIN"
if ! command -v curl >/dev/null 2>&1; then
    real_skip "real pip cases: no curl to check that PyPI and GitHub can be reached"
elif ! real_reach "https://pypi.org/simple/repos-manifest/"; then
    real_skip "real pip cases: PyPI (pypi.org) is unreachable"
elif ! command -v python3 >/dev/null 2>&1 || ! python3 -I -c 'import ensurepip' >/dev/null 2>&1; then
    real_skip "real pip cases: python3 cannot make a venv with pip (ensurepip missing)"
else
    # (a) a fresh venv: the PyPI release, with no direct_url.json.
    if ra="$(mk_real_ws "$REAL_PIN")"; then
        rc=0; out="$(real_make "$ra" install-repos-manifest)" || rc=$?
        st="$(real_state "$ra")"
        if [[ "$rc" -eq 0 && -f "$ra/.make/repos-manifest.done" && "$st" == "$REAL_PIN no $REAL_PIN" ]] \
           && grep -qxF -- "$PIN_LINE" "$ra/pip.log" && ! grep -qF -- "--force-reinstall" "$ra/pip.log"; then
            pass "real pip, a fresh venv: make install-repos-manifest installs $REAL_PIN from PyPI, no direct_url.json, the command answers $REAL_PIN"
        else
            fail "real pip, fresh venv (rc=$rc state=$st log=$(tr '\n' '~' < "$ra/pip.log") out=${out:0:400})"
        fi
        # (b) a second run: the probe answers keep, so no --force-reinstall;
        # then make setup by the stamp calls no pip at all.
        : > "$ra/pip.log"
        rc=0; out="$(real_make "$ra" install-repos-manifest)" || rc=$?
        if [[ "$rc" -eq 0 ]] && grep -qxF -- "$PIN_LINE" "$ra/pip.log" \
           && ! grep -qF -- "--force-reinstall" "$ra/pip.log" && ! grep -qF -- "uninstall -qq -y repos-manifest" "$ra/pip.log"; then
            pass "real pip, a second make install-repos-manifest: the real probe keeps the PyPI copy (no --force-reinstall)"
        else
            fail "real pip, second run (rc=$rc log=$(tr '\n' '~' < "$ra/pip.log") out=${out:0:400})"
        fi
        : > "$ra/pip.log"
        rc=0; out="$(real_make "$ra" setup)" || rc=$?
        if [[ "$rc" -eq 0 && ! -s "$ra/pip.log" && "$out" == *"Setup complete."* ]]; then
            pass "real pip, make setup over the current stamp: pip is not called"
        else
            fail "real pip, make setup over the stamp (rc=$rc log=$(tr '\n' '~' < "$ra/pip.log") out=${out:0:400})"
        fi
    else
        fail "real pip: could not make a venv with pip (python3 -m venv)"
    fi
    if ! real_reach "$GH_URL"; then
        real_skip "real pip cases from GitHub (the git-tag copies, the editable checkout): github.com is unreachable"
    elif ! command -v git >/dev/null 2>&1; then
        real_skip "real pip cases from GitHub: no git"
    else
        # (c) the git tag at the pin's version (a copy pip would keep):
        # installed over with --force-reinstall, the PyPI copy left; a
        # further run is a plain install.
        rcw="$(mk_real_ws "$REAL_PIN")" || rcw=""
        if [[ -n "$rcw" ]] && real_pip "$rcw" "git+$GH_URL@v$REAL_PIN" \
           && [[ "$(real_state "$rcw")" == "$REAL_PIN yes $REAL_PIN" ]]; then
            : > "$rcw/pip.log"
            rc=0; out="$(real_make "$rcw" install-repos-manifest)" || rc=$?
            st="$(real_state "$rcw")"
            if [[ "$rc" -eq 0 && "$st" == "$REAL_PIN no $REAL_PIN" ]] && grep -qxF -- "$FORCE_LINE" "$rcw/pip.log"; then
                pass "real pip, the git tag v$REAL_PIN installed: make installs the PyPI copy over it (--force-reinstall), no direct_url.json left"
            else
                fail "real pip, git tag at the pin (rc=$rc state=$st log=$(tr '\n' '~' < "$rcw/pip.log") out=${out:0:400})"
            fi
            : > "$rcw/pip.log"
            rc=0; out="$(real_make "$rcw" install-repos-manifest)" || rc=$?
            if [[ "$rc" -eq 0 ]] && grep -qxF -- "$PIN_LINE" "$rcw/pip.log" && ! grep -qF -- "--force-reinstall" "$rcw/pip.log"; then
                pass "real pip, after the move from the git tag: a further run is a plain install (no --force-reinstall)"
            else
                fail "real pip, run after the git-tag move (rc=$rc log=$(tr '\n' '~' < "$rcw/pip.log") out=${out:0:400})"
            fi
        else
            fail "real pip: could not install git+$GH_URL@v$REAL_PIN into a fresh venv"
        fi
        # (d) what every machine held before #724: the git tag v0.1.0 and the
        # stamp the old recipe wrote at pin 0.1.0. The pin moves on, newer
        # than the stamp; make setup (the stamp route) runs the probe, which
        # answers keep (another version), and a plain install moves it to
        # the PyPI release. A second make setup calls no pip.
        rd="$(mk_real_ws 0.1.0)" || rd=""
        if [[ -n "$rd" ]] && real_pip "$rd" "git+$GH_URL@v0.1.0" \
           && [[ "$(real_state "$rd")" == "0.1.0 yes 0.1.0" ]]; then
            touch -d '-10 minutes' "$rd/.make/repos-manifest.done"
            printf '%s\n' "$REAL_PIN" > "$rd/.agent/repos-manifest.version"
            : > "$rd/pip.log"
            rc=0; out="$(real_make "$rd" setup)" || rc=$?
            st="$(real_state "$rd")"
            mapfile -t calls < "$rd/pip.log" 2>/dev/null || calls=()
            if [[ "$rc" -eq 0 && "$st" == "$REAL_PIN no $REAL_PIN" && -f "$rd/.make/repos-manifest.done" \
                  && "${#calls[@]}" -eq 3 && "${calls[0]}" == "-I -c "* && "${calls[1]}" == "$PIN_LINE" \
                  && "${calls[2]}" == "-m pip uninstall -qq -y ros-manifest" ]]; then
                pass "real pip, the git tag v0.1.0 with its stamp: make setup after the pin bump installs $REAL_PIN from PyPI (a plain install), no direct_url.json left"
            else
                fail "real pip, git tag v0.1.0 to the PyPI pin (rc=$rc state=$st calls=$(printf '[%s] ' "${calls[@]}") out=${out:0:400})"
            fi
            : > "$rd/pip.log"
            rc=0; out="$(real_make "$rd" setup)" || rc=$?
            if [[ "$rc" -eq 0 && ! -s "$rd/pip.log" ]]; then
                pass "real pip, a second make setup after the move from v0.1.0: pip is not called"
            else
                fail "real pip, second make setup after v0.1.0 (rc=$rc log=$(tr '\n' '~' < "$rd/pip.log") out=${out:0:400})"
            fi
        else
            fail "real pip: could not install git+$GH_URL@v0.1.0 into a fresh venv"
        fi
        # (e) after REPOS_MANIFEST_SRC=<a checkout at the pin's version>, a
        # plain run goes back to the PyPI copy: pip finds the editable copy
        # "already satisfied" by repos-manifest==<pin>, so the probe must
        # answer force. The editable install's __editable__*.pth (the path
        # hook to the checkout) is there after it and gone after the force
        # reinstall, so nothing in the venv still reaches the checkout.
        re="$(mk_real_ws "$REAL_PIN")" || re=""
        if [[ -n "$re" ]] && real_shown real_env "$re" git clone --quiet --depth 1 --branch "v$REAL_PIN" "$GH_URL" "$re/checkout"; then
            rc=0; out="$(real_make "$re" install-repos-manifest REPOS_MANIFEST_SRC="$re/checkout")" || rc=$?
            re_site="$("$re/.venv/bin/python-real" -I -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])' 2>/dev/null)" || re_site=""
            re_pth() { compgen -G "$re_site/__editable__*repos_manifest*.pth" | tr '\n' ' '; }
            if [[ "$rc" -eq 0 && "$(real_state "$re")" == "$REAL_PIN yes $REAL_PIN" && -d "$re_site" && -n "$(re_pth)" ]]; then
                : > "$re/pip.log"
                rc=0; out="$(real_make "$re" install-repos-manifest)" || rc=$?
                st="$(real_state "$re")"
                if [[ "$rc" -eq 0 && "$st" == "$REAL_PIN no $REAL_PIN" && -z "$(re_pth)" ]] && grep -qxF -- "$FORCE_LINE" "$re/pip.log"; then
                    pass "real pip, an editable checkout at the pin's version: a plain run replaces it with the PyPI copy (--force-reinstall), its __editable__ .pth gone"
                else
                    fail "real pip, back from an editable checkout (rc=$rc state=$st pth=[$(re_pth)] log=$(tr '\n' '~' < "$re/pip.log") out=${out:0:400})"
                fi
            else
                fail "real pip: REPOS_MANIFEST_SRC install of the v$REAL_PIN checkout (rc=$rc state=$(real_state "$re") site=$re_site pth=[$(re_pth)] out=${out:0:400})"
            fi
        else
            fail "real pip: could not clone $GH_URL at v$REAL_PIN"
        fi
    fi
fi

echo ""
echo "test_repos_manifest_install: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
