## Carve

A part has its own goals, design and roadmap (ADR-0022); the parent keeps only what
crosses the boundary. Each file written and each commit below is a tracked write: shown
first and made on the user's yes to it (Step 7's rule), the identity set first (Step 7, `references/writes.md`).

1. **Place.** Propose the part's directory and confirm it with the user. Its `design.md`
   and `roadmap.md` go side by side in that one directory: the checkers read the design
   beside the sub-roadmap file. Propose the pointer row's `Root` cell too (the part's
   directory, or `.`): every check path in the sub-roadmap resolves against it, and the
   sub-roadmap file must sit inside it. Confirm both. Both cells are relative to the
   parent roadmap's root (for a parent that is itself a part, the parent's own `Root`).
   The part's directory must be in the parent's git repository, not a nested repository
   or submodule.
2. **The part's files.**
   - `design.md`: a goals section (no reader looks for a part's goals anywhere else),
     each goal naming the root goal it serves (ADR-0022 decision 7); then the part's
     design.
   - `roadmap.md`: a `## Direction` section with at least one `| Line | Check |` or
     `| Deferral | Revisit check |` row; a sub-roadmap with nothing to check is
     reported broken.
3. **The parent.** The parent's design keeps only what crosses the boundary, plus a
   pointer to the part cited `<path>/design.md#<section>` (ADR-0022 decision 6). The
   parent's roadmap gets one `| Sub-roadmap | Root |` row in its Direction section.
4. **Landing check.** Commit the part's files and the parent's edits first, so what is
   checked is what is landed: `check_design_anchors.sh` finds most citing files through
   `git ls-files` (tracked and staged files), but reads a sub-roadmap the pointer table
   names, and the `design.md` beside it, whether git tracks them or not. Then run the checks against
   the worktree the drafts were committed in (`$WT`), never against the root
   `sitrep_root.sh` reports: that is the main checkout, which does not hold the drafts,
   so the checks there pass without having read them. Paths in `<…>` are relative to
   the root, as the parent roadmap's pointer row writes them:

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
   WT="$(git -C <the drafts' worktree> rev-parse --show-toplevel)"
   "$WS_ROOT/.agent/scripts/check_design_anchors.sh" "$WT"; echo "check_design_anchors exit $?"
   "$WS_ROOT/.agent/scripts/sitrep_checks.sh" --root "$WT" --roadmap "$WT/<root roadmap>"; echo "sitrep_checks exit $?"
   ```

   and, when the parent is itself a part, also
   `"$WS_ROOT/.agent/scripts/sitrep_checks.sh" --root "$WT/<parent's Root>" --roadmap "$WT/<parent's roadmap>"`,
   which follows the new row. Report the results:
   - `check_design_anchors.sh` exit 0 is clean; exit 1 lists the broken citations; exit
     2 when the root has no `docs/design.md` means there was nothing to check against:
     say so, never count it as a pass.
   - It reads a part's design and roadmap as citers only when they sit under a `docs/`
     directory or the root roadmap's pointer table names the roadmap. A nested part
     outside `docs/` is checked only where another checked file cites it; say so when
     the placement keeps the part's files out of its reach.
   - In `sitrep_checks.sh`, the new row's `part` result must be `true`; `unchecked` is a
     broken pointer, which blocks calling the carve landed. Run on the root's roadmap
     with a nested part, the row shows `not-followed` (the checker follows one level):
     expected, not a failure.
