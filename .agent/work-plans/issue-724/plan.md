# Plan: Install repos-manifest from PyPI (0.2.0) instead of the git tag

## Issue

https://github.com/rolker/agent_workspace/issues/724

## Context

The Makefile installs `git+https://github.com/rolker/repos-manifest@v<pin>`; CI does the same in two jobs. 0.2.0 is on PyPI (0.1.0 never was). The keep/force probe (`REPOS_MANIFEST_PROBE`) keeps a copy only when its `direct_url.json` names the git tag, so a PyPI copy would be force-reinstalled on every run.

Established by a real `pip install repos-manifest==0.2.0` into a throwaway venv (issue review action): the dist-info holds `INSTALLER` (`pip`), `METADATA`, `RECORD`, `REQUESTED`, `WHEEL`, `entry_points.txt`, `licenses/`, `top_level.txt` and **no `direct_url.json`**. So an index install is recognised by version == pin and no `direct_url.json`; a git-tag, fork, local or editable copy always has one.

## Approach

1. **Pin** — `.agent/repos-manifest.version` 0.1.0 -> 0.2.0.
2. **Probe rule** (Makefile `REPOS_MANIFEST_PROBE`, text arguments change from URL + `v<pin>` to the bare pin) — answers:
   - `stale`: unchanged (editable whose source directory is gone).
   - `keep`: none installed; editable; version != pin (plain `pip install` upgrades or downgrades); or version == pin, **no `direct_url.json`** (an index install) and the command check `ok` holds.
   - `force`: version == pin with any `direct_url.json` (leftover git-tag copy at 0.2.0, fork, other revision, local install), or the command missing/foreign/not executable, or the probe fails.
   The `vcs_info`/URL comparison goes away, as does `REPOS_MANIFEST_URL` (only the Makefile uses it).
3. **Install command** (`REPOS_MANIFEST_PIN_INSTALL`) — `pip install --quiet [--force-reinstall] "repos-manifest==<pin>"`; drop the `v` prefix and the URL. Order (install first, uninstall only a stale editable, then drop old name, touch stamp) is unchanged. Rewrite the Makefile comment block (lines ~202-244: "a git tag ... until the tool is on PyPI", the "fetches and builds" and probe prose, the probe's doc comment) to say the PyPI release and the no-`direct_url.json` rule.
4. **CI** (`.github/workflows/validate.yml`, the only change in that file; CI change is Ask-First, covered by the owner's request for this issue) — in both jobs (lines 31-34 and 57-60) replace `pip install "git+https://github.com/rolker/repos-manifest@v$(cat .agent/repos-manifest.version)"` with `pip install "repos-manifest==$(cat .agent/repos-manifest.version)"`; keep the `repos-manifest --version` test; reword the comment at lines 54-56 ("the check fails when the tag or the pin is wrong" -> "when the release or the pin is wrong"). No other workflow lines change.
5. **Tests** (`.agent/scripts/tests/test_repos_manifest_install.sh`, hermetic stub-pip part) — change expected pip calls to `repos-manifest==0.1.0`-style strings (fixture pin value stays whatever the fixtures write; the real tracked pin check stays), rewrite probe cases (the pinned-tag/fork/revision cases become the new rule) with these explicit cases: PyPI copy at the pin, no `direct_url.json` -> keep; PyPI copy at the pin, command missing/stale/noexec -> force; PyPI copy at another version -> keep (plain install moves it; asserted via no `--force-reinstall`); leftover git-tag copy at the pin (`direct_url.json` with vcs_info) -> force (the migration); fork, local non-editable -> force; stale/live editable, corrupt json, none -> unchanged answers. Update the header comment, which now says the suite is no longer pure "hermetic, no pip, no network" (the real-pip section of step 6 creates real venvs and downloads), and fix the line-35/36 remark "the real install of the pinned tag is checked in CI".
5a. **CI-workflow suite** (`.agent/scripts/tests/test_validate_workflow.sh`) — it pins the install line exactly and finds it in its mutation cases by a `git\+https://github.com/rolker/repos-manifest` pattern, so step 4 would break it. Change `EXPECTED_INSTALL` (line 61) to `pip install "repos-manifest==$(cat .agent/repos-manifest.version)"`; rewrite the match patterns at about lines 267, 275, 280 and 320 to match `pip install "repos-manifest==` (the editable-replacement case at 280 rewrites that line to `pip install -e tools/repos-manifest`); keep each `expect_bad` message unchanged and confirm each mutation still fails for the stated reason (run the suite; check no case passes vacuously).
6. **Real-pip cases** (same file, new section, not fabricated metadata). Needs network. A short reachability check first (bounded `curl --max-time 5` to `https://pypi.org/simple/repos-manifest/`; a separate one to github for case c) so an offline run prints SKIP at once instead of waiting out pip's timeout and retries; with `CI` set an unreachable network fails instead (as the tool-route tests do). Pip calls in the section also carry `--retries 1 --timeout 15`. In a mktemp sandbox with a real venv: (a) `make install-repos-manifest` on a fresh venv installs 0.2.0 from PyPI, `repos-manifest --version` == pin, dist-info has no `direct_url.json`; (b) the real probe answers keep for that copy, so a second `make install-repos-manifest` runs pip without `--force-reinstall` (checked via a pip wrapper log) and `make setup`'s stamp route does not call pip; (c) migration: `pip install git+https://github.com/rolker/repos-manifest@v0.2.0` into a second real venv (skip separately if github is unreachable), then make leaves a PyPI copy (dist-info without `direct_url.json`), and a further run is a no-op force-wise. Clean sandboxes with a trap.
7. **Text** — `docs/design.md` line 632 reworded (no "git tag until the tool is on PyPI"; "`repos-manifest==<version>` from PyPI"); the ADR-0009 Decision register row (line 1335, current-state text, "at the tag pinned in") reworded to "at the version pinned in `.agent/repos-manifest.version`, from PyPI", and its Re-examined cell left as is; history rows (1557, 1560) left as written; add a new dated row to the Change log table (`docs/design.md#change-log`), Section column "Registry and adapters, Decision register", the last column carrying the document's line count after the change. Then grep for "tag" over the Makefile, `validate.yml`, both test files and design.md's current-state rows, plus "git tag"/"not on PyPI" over `.agent/knowledge` and skills, and fix what is now untrue (Makefile lines ~259 and ~263 "the pinned tag" are in the probe comment step 3 rewrites). The `make help` text for `install-repos-manifest` says "at the pinned version"; no change needed. Grep for remaining "git tag"/"not on PyPI" claims (acceptance line 4), including `.agent/knowledge` and skills, and fix any.
8. **Verify** — run the touched suites only (`test_repos_manifest_install.sh`, `test_validate_workflow.sh`, plus `pre-commit` on changed files); the host runs the full pass. Run `make -n` style acceptance by hand: fresh venv installs 0.2.0, second run no reinstall.

## Files to Change

| File | Change |
|------|--------|
| `.agent/repos-manifest.version` | 0.1.0 -> 0.2.0 |
| `Makefile` | probe rule, install command, drop `REPOS_MANIFEST_URL`, comments |
| `.agent/scripts/tests/test_validate_workflow.sh` | `EXPECTED_INSTALL` and the mutation cases' match patterns follow the new install line |
| `.github/workflows/validate.yml` | two install steps switch to `repos-manifest==<pin>`; comment at lines 54-56 reworded |
| `.agent/scripts/tests/test_repos_manifest_install.sh` | new expectations, explicit PyPI/migration cases, real-pip section |
| `docs/design.md` | line 632 and the ADR-0009 Decision register row (line 1335) reworded; new dated Change log row (Registry and adapters, Decision register) with line count |

## Prior Art

The existing probe and its test harness (stub venv, `probe_case`, real-python probe against fake dist-info) are reused and edited, not rewritten. Rejected: a requirements.txt line (kept as a make target per the Makefile's tier-1 reasoning: pin in one file read by make and CI); parsing `INSTALLER` (it says `pip` for git installs too, so it distinguishes nothing). The `direct_url.json` absence rule is PEP 610's: only direct (non-index) installs write it.

## Serves

Goal "Easy to use" (installing the tool by a plain release pin) and "Quality of the work" (a safeguard that does not reinstall a good copy); design section `docs/design.md#registry-and-adapters` (tool install paragraph, line ~632).

## Design Picture

Small wording change to `docs/design.md#registry-and-adapters` only (the install source); how the parts fit is unchanged.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Verify before claiming | Keep rule taken from a real PyPI install's dist-info; tested against real pip, not only fabricated metadata |
| A safeguard has to earn its cost | The probe stops reinstalling a good PyPI copy on every run |
| Keep one current design | design.md line 632 updated; dated history row at 1557 untouched |
| Only what's needed | Editable `REPOS_MANIFEST_SRC` path unchanged; unused URL variable removed |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0009 (venv, no bare pip) | Yes | Install stays a make target into the shared venv; tests use their own venvs |
| ADR-0016 | No | Venv location unchanged |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Pin to 0.2.0 | adapter floor `_RC_MANIFEST_MIN_VERSION` (0.1.0) stays valid; pin-vs-floor test | Yes (test unchanged, still passes) |
| Probe arguments | Makefile comments, test header, `make repair` path (reuses the same install) | Yes |
| validate.yml install lines | both jobs | Yes |
| `test_validate_workflow.sh` pins the CI install line | new `EXPECTED_INSTALL`, mutation patterns, run in step 8 | Yes (step 5a) |
| ADR-0009 Decision register row says "at the tag pinned" | reword; name Decision register in the change-log row | Yes (step 7) |
| New real-pip tests need network | fast reachability check, SKIP offline, fail under CI; suite header rewritten | Yes |
| New or generated skills/scripts docs | none expected | Checked by grep in step 7 |

## Open Questions

- PR body (step for the publisher): say why a PyPI copy at another version is `keep`, not `force` as the issue review's consequence note had it: version != pin is already `keep` today, and a plain `pip install repos-manifest==<pin>` moves any other version (the test asserts no `--force-reinstall`).
- None blocking. Judgement call: the real-pip migration case (c) installs from github, so it skips separately when only github is unreachable.

## Estimated Scope

Single PR.
