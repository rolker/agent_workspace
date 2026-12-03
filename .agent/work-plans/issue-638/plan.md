# Sitrep default-branch reads

The short default-branch name can resolve to a tag on a different
commit. Sitrep promises to report committed branch facts.

## Approach

- Qualify the branch in `sitrep_root.sh` when checking for committed
  files. Preserve the existing no-branch guard, literal path handling,
  regular-file check, and short branch output.
- In sitrep's Git-facts recipe, derive a qualified local ref from the
  nonempty default branch name. Use it for history ranges, date and file
  queries, and the carried-work helper. Preserve the short name for
  reporting and for constructing the remote-tracking ref. Leave the
  carried-work helper's ref interface intact.
- Add distinguishing tag fixtures in the root check and the tests that
  execute the skill recipe. Exercise the reported history and the
  carried-work call. Keep the fixture setup's own refs unambiguous.

## Verification

Run `test_sitrep_root.sh`, `test_sitrep_checks.sh`,
`test_sitrep_carried.sh`, and the workspace publish checks. The
collision fixtures must fail before the fix and pass after it.

## Design Picture

No change. This corrects the existing default-branch reporting contract
in `docs/design.md#documentation-layers`.
