# Plan: Add the Apache-2.0 license to agent_workspace

## Issue

https://github.com/rolker/agent_workspace/issues/761

## Context

The repository is public and has no license file. The owner chose Apache-2.0 with the line "Copyright 2026 Roland Arsenault and contributors" (2026-12-16). The README gets a short license statement and that line; there are no per-file headers. Nothing is written about employers, institutions or ownership. The Issue Review found no copied third-party material (every shared run is with `ros2_agent_workspace`, the owner's own earlier project), so no notice beyond the standard text is needed.

## Approach

1. **Add `LICENSE`.** The full Apache-2.0 text including the appendix; its `Copyright [yyyy] [name of copyright owner]` placeholder stays as published. Source: `gh api licenses/apache-2.0 --jq .body`, checked against https://www.apache.org/licenses/LICENSE-2.0.txt. Both were fetched on 2026-12-16 (11358 bytes each) and differ in two blank lines only: apache.org starts with one blank line, GitHub's body ends with one extra blank line. Neither file has trailing spaces or tabs. The `trailing-whitespace` hook (excluded only for `.md`) therefore changes nothing; `end-of-file-fixer` would strip GitHub's extra final blank line. So write `gh api licenses/apache-2.0 --jq .body | sed '$d' > LICENSE`. Proof, repeated in the PR description: re-fetch apache.org and run `diff <(tail -n +2 apache.txt) LICENSE` (no output), plus a clean `git diff --check` and a pre-commit run that leaves the file unchanged. Any difference beyond those two blank lines stops the change.
2. **Append a README section** after `## History` (the last section). The goals text and the owner's history are not touched. Text, verbatim:

   ```
   ## License

   agent_workspace is licensed under the Apache License, Version 2.0. The full text is in [`LICENSE`](LICENSE).

   Copyright 2026 Roland Arsenault and contributors
   ```

3. **Set `"license": "Apache-2.0"` in `.claude-plugin/plugin.json`** (SPDX id). The file is generated only for its `skills` key: `user_tier_install.sh --generate-plugin-manifest` (line 869) runs `jq '.skills = $s'`, which keeps other keys, so the field is a one-time hand edit and the generator does not change. `test_plugin_manifest.sh` forbids only the keys commands, agents, hooks, mcpServers, lspServers and outputStyles, so `license` passes; that suite runs `claude plugin validate` when the CLI exists. If validate rejects the field, drop this step and say so in the PR. `marketplace.json` gets nothing.
4. **No `NOTICE` file.** Apache-2.0 does not require one and nothing needs attribution.
5. **Run the checks** listed below, using `SKIP=validate-script-tests` for the commit and running the named suites by hand. The PR description also records the copied-material result (no third-party matches) with the limits given in the Issue Review.

## Files to Change

| File | Change |
|------|--------|
| `LICENSE` | New: Apache-2.0 text, verified as above |
| `README.md` | Append the `## License` section |
| `.claude-plugin/plugin.json` | Add `"license": "Apache-2.0"` |

## Prior Art

The license text comes from GitHub's license API and apache.org, not from any other project. `repos-manifest` and the new ROS packages already use Apache-2.0, so code can move between them. Nothing new is being built.

## Serves

README goal line "A safeguard has to earn its cost" (under "Quality of the work"; minimal form: one file, one section, no headers), and the README goal "Easy to use" (`docs/design.md#the-design`): a stated license tells people who clone the workspace on what terms they can use it. A license is a repository fact, so no design section is touched.

## Design Picture

No change to the design picture. `docs/design.md:339` mentions license headers only as an `audit-project` hygiene item. `audit-project/SKILL.md` has four license mentions: the hygiene checklist in its description (line 3), the per-component metadata question "Does it have a license?" (line 266), the hygiene row "License headers" (line 303), which is always "open issue or queue", and the License column of a component table (line 421). None checks for a root `LICENSE` file, so the new file creates no finding there. I did not run `audit-project`.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One file, one README section, one manifest field; no headers or NOTICE. |
| Look for prior art before building | Standard text from GitHub's API and apache.org, compared byte for byte. |
| Verify before claiming | Copied-material check done in the Issue Review with its method and limits; LICENSE verified by `diff` in the PR. |
| A change includes its consequences | README, plugin manifest and `audit-project` wording checked (above). |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| none | No | Adding a license is neither recorded in an ADR nor in conflict with one. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `README.md` | `check-design-anchors` hook runs on README; this section cites no anchor | Yes: run `test_design_anchors.sh` |
| `.claude-plugin/plugin.json` | `test_plugin_manifest.sh` and `claude plugin validate` | Yes |
| `LICENSE` | Pre-commit hooks (trailing whitespace, end of file) | Yes: handled in step 1 |

Checks to run: `bash .agent/scripts/tests/test_plugin_manifest.sh`, `bash .agent/scripts/tests/test_design_anchors.sh`, `pre-commit run --files LICENSE README.md .claude-plugin/plugin.json` (with `SKIP=validate-script-tests`; `suites_for_files.sh` maps `plugin.json` to many suites but the implement pass runs only the two named), and `jq -e .license .claude-plugin/plugin.json`.

## Open Questions

- None blocking. The README section is placed at the end; the owner may prefer it before "Workspace goals".

## Estimated Scope

Single PR.
