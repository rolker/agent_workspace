# ADR-0024: The `session_distro` Adapter Verb

## Status

Accepted (2026-11-30, #503 part 3). Extends
[ADR-0011](0011-project-type-adapter-contract.md)'s adapter contract with
one verb, as [ADR-0019](0019-repo-pin-verb.md) extended it with
`repo_pin`: the contract is now 14 verbs.

## Context

A root the manifest tool sets up holds one directory per ROS distro,
`<root>/<distro>/`. Which distro a call works on was decided by the owner
on 2026-11-18: "yes, the directory the session is started in decides."
The `ros2_colcon` adapter's tool route applies that rule to every verb
(issue 503 part 1): a call from `<root>/<d>/` or below it chooses `d`; a
call from anywhere else on a root with one distro chooses that one; with
several distros and the call in none of them, the call is refused.

A package worktree lives in the project's registered worktrees directory,
which is in no distro's directory. A call from inside it (`adapter build`,
`validate`, `env`, or `/run-issue`'s phases there) therefore could not tell
which distro the worktree was made for, and on a root with several
distros it was refused. The distro has to be decided where the worktree
is made, from the directory `worktree_create.sh` is called from, and
recorded with the worktree. `worktree_create.sh` is generic and must not
read a type's files or branch on the type (ADR-0011), so it needs the
answer from the adapter; the verb passes ADR-0011's test ("the workflow
needs this, and the how differs per project type").

Adding a verb changes ADR-0011's decision text (its verb table), so per
[ADR-0008](0008-permit-cross-reference-addendums-in-adrs.md) it is a new
ADR, with only a Status-line note on ADR-0011, the route ADR-0012 and
ADR-0019 took.

## Decision

Add `session_distro` to `REQUIRED_VERBS` (14 verbs):

- `session_distro` prints the distro the calling directory chooses, one
  line, and exits 0; or prints nothing and exits 0 when the type or route
  has no such choice; or exits 1 with the reason on stderr.
- **`ros2_colcon`**, on the tool route, answers by the same function every
  other verb uses to choose its distro (`_rc_tool_distro_select`), so the
  answer and every verb's choice cannot differ, and refuses where they
  refuse: several distros and the call in none of them, nothing resolved,
  the chosen distro not resolved. On the bootstrap route it prints
  nothing: there the registry line or `bootstrap.yaml` sets the distro,
  not the session.
- **`single_project`** has no distro and prints nothing.
- `worktree_create.sh` asks the verb first for a package worktree, from
  the directory it was called from (`--from`), so a refusal comes before
  anything is made, and records a non-empty answer in the worktree's
  `.worktree-repos` header as `distro=<d>`. An empty answer writes no
  field.
- `ros2_colcon` reads that header from inside the worktree: when the
  calling directory is in no distro's directory, the worktree's own
  `distro=` chooses the distro (an unresolved one is refused, never
  replaced by another). A worktree made before the field existed falls
  through to the other rules, as before.

No flag carries the distro (`worktree_create.sh` has no `--distro`): the
calling directory keeps deciding, as the owner said on 2026-11-18, and a
`--distro` flag would collide with the meaning `setup --distro` already
has.

## Consequences

**Positive:**
- The distro a session works on follows into the package worktrees it
  makes, with no flag, and every adapter call from inside the worktree
  uses it.
- `worktree_create.sh` and the other generic scripts stay free of type
  knowledge: they record and pass on what the adapter printed.

**Negative:**
- The contract grows to 14 verbs; every future type implements one more
  (printing nothing is enough for a type without a distro), and
  `validate_adapter.sh` makes skipping it impossible.
- A worktree records the distro of the directory it was made from; it is
  not changed afterwards. Reusing that worktree from another distro's
  directory needs the recorded distro checked against the session's,
  which the worktree entry path does.

## References

- [ADR-0011](0011-project-type-adapter-contract.md) — the adapter contract
  this extends (+1 verb, 14 total)
- [ADR-0019](0019-repo-pin-verb.md) — the previous extension (+1 verb)
- [ADR-0012](0012-worktree-composition-is-an-adapter-concern.md) — package
  worktrees and their `.worktree-repos` manifest, whose header records the
  answer
- [ADR-0023](0023-a-session-may-start-in-a-subdirectory-of-a-root-outside-git.md)
  — a session may start in `<root>/<distro>/`, the directory this verb reads
- [ADR-0008](0008-permit-cross-reference-addendums-in-adrs.md) — why this is
  a new ADR rather than an edit of ADR-0011's verb table
- Issue #503 (the manifest tool's layout for `ros2_colcon`), part 3
