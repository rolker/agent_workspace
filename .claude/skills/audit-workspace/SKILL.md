---
name: audit-workspace
description: Check the workspace against its own standards. Find rules without enforcement, drifted ADRs, stale docs, and missing consequences. Run periodically.
---

# Audit Workspace

## Usage

```
/audit-workspace
```

## Overview

**Lifecycle position**: Utility/periodic — run periodically to check workspace
governance health. Not tied to the per-issue lifecycle.

Periodic governance health check — the "garbage collection" pattern. Verifies
that the workspace follows its own rules. Reports findings in the conversation.

**Not the same as a structural validation script** — those scripts check
structural config (repos match config files, projects are set up correctly).
This skill checks governance: are rules enforced? Are docs current? Are ADRs
still accurate?

## Checklist

### 1. Principles enforcement

For each principle in `docs/principles.md`, check whether an enforcement
mechanism exists:

| Principle | Enforcement | Status |
|---|---|---|
| A change includes its consequences | PR template consequence checklist | OK / Missing / Not needed |
| Enforce what matters, as simply as possible | Pre-commit hooks, CI checks | OK / Missing / Not needed |
| ... | ... | ... |

Flag a principle that exists only as documentation when a breach would cost
more than a check ("Enforce what matters, as simply as possible"). A
principle whose breaches are cheap or caught in review may stay unenforced:
mark it `Not needed` with the reason in the Enforcement column, rather than
flagging it every run. The summary counts `OK` and `Not needed` as enforced.

### 2. ADR accuracy

Accepted ADRs are history (ADR-0017): drift between an old ADR and the code
is expected after a design change and is not an error. For each ADR in
`docs/decisions/`:

- Check the Status line: an ADR that is superseded or scoped names the ADR
  that did it, and that link resolves
- Check that the consequences it lists were addressed when it was accepted
- Where the implementation no longer matches the Decision, check that
  `docs/design.md` records the current behaviour; flag the design document
  if it does not, and note the ADR as "superseded in practice, not yet
  superseded on paper" rather than asking for the ADR to be edited
- When you check an ADR against the code, list under Register updates in
  the report the cell that changes: that ADR's `Re-examined` cell in the
  Decision register (`docs/design.md#decision-register`) becomes
  `yes <today>`, with today's date as `YYYY-MM-DD` (for example
  "ADR-0002 Re-examined: yes 2026-10-12"). If the standing the check finds
  differs from the ADR's `Standing` cell, whether it moves away from
  `in force` or back to it (Provisional to `in force`), also list that
  cell change with one line: for `superseded`, the ADR that replaced it;
  for `superseded in practice`, what the code does instead. Do not edit
  the register. After
  the report, ask the user whether to open a small PR that applies the
  listed cells through the normal issue and worktree flow; that PR adds the
  `docs/design.md` change-log row like any other change

### 3. Script headers

Scripts carry a header (`.agent/knowledge/script_header_convention.md`),
and the `script-header-check` hook checks the headers (issue 711). Run
`bash .agent/scripts/generate_script_reference.sh --check` and report
anything it prints, then compare headers with the scripts:

- A summary or header prose that doesn't match the script's actual behavior → **inaccurate**
- A `# Sourced: yes` on a script meant to be run, or none on one that must be sourced → **inaccurate**

While `.agent/scripts/script_header_pending.txt` exists (until issue 711
part 2), the table in `.agent/knowledge/script_reference.md` is still
hand-written and nothing checks it against the scripts, so also compare it:

- Scripts listed in the table that don't exist → **stale reference**
- Scripts that exist but aren't in the table → **undocumented**
- Descriptions that don't match the script's actual behavior → **inaccurate**

Once the list is gone the hook checks that the generated reference matches
the headers, and this comparison is the hook's job, not this audit's.

### 4. Template validity

For each template in `.agent/templates/`:

- Is it referenced somewhere (AGENTS.md, knowledge docs, skills)?
- Does it reference files that exist?
- Is it consistent with current conventions (e.g., `.agents/` not
  `agent_context/`)?

### 5. Consequences map currency

Read the consequences map in `.agent/knowledge/principles_review_guide.md`:

- Do the "If you change..." items still exist at the listed paths?
- Are there new high-impact files not covered by the map?

### 6. Instruction file consistency

Check that framework adapter files are consistent with `AGENTS.md`:

- `.github/copilot-instructions.md`
- `CLAUDE.md`

Flag any rules in AGENTS.md that should be reflected in adapters but aren't.

### 7. Stale worktrees

```bash
.agent/scripts/worktree_list.sh
```

List any worktrees that appear abandoned (no recent commits, merged PRs).

## Report Format

```markdown
## Workspace Audit

**Date**: YYYY-MM-DD

### Summary

| Category | Findings |
|---|---|
| Principles enforcement | X of Y enforced |
| ADR accuracy | X of Y current |
| Script references | X stale, Y undocumented |
| Templates | X issues |
| Consequences map | X gaps |
| Instruction consistency | X issues |
| Stale worktrees | X found |

### Findings

#### <Category>

| Item | Status | Details |
|---|---|---|
| ... | OK / Issue | ... |

### Register updates

- ADR-NNNN Re-examined: yes YYYY-MM-DD
- ADR-NNNN Standing: <new value>: <the ADR that replaced it, or what the code does instead> (only when the standing found differs from the register cell)

### Recommended Actions

- [ ] <specific action items>
```

## Guidelines

- **Report, don't fix** — this skill identifies issues. Fixing them should
  be separate issues with their own worktrees. That includes the Decision
  register's `Re-examined` dates (step 2): the audit reports them, and a
  separate PR writes them.
- **Be specific** — "`example.sh`'s summary says it prints JSON, but it
  prints a table unless given `--json`" is actionable. "Some references may be stale"
  is not.
- **Don't nitpick** — focus on things that would confuse agents or humans.
  Minor formatting inconsistencies aren't worth flagging.
- **Run periodically** — after a batch of PRs merge, or when starting a
  new work cycle. Not after every commit.
