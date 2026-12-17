## Needs register

For a design the user can no longer review as one document. *(Untested in this skill:
it let him decide every group of one large design, which is not yet rewritten from its
log; #370, 2026-12-09 and 2026-12-16.)* Its files are working drafts on the anchor
issue's branch; each decision's reason is still recorded as Step 7 (`references/record.md`) says.

1. **Pull out every need.** Agents read the whole record and write one row per need: a
   thing the design must do, allow, avoid or guarantee, or a constraint it must respect,
   in plain words, not a mechanism unless the mechanism was asked for. A row holds the
   need (the user's own words when he said it), its origin, a quote or the field event,
   its source (file and heading or line, and the date), a theme, a level and notes
   (duplicates, conflicts, a later reversal). A need that was dropped later still gets a
   row, with the reversal in its notes.
2. **Origin, exactly one:** `owner` (the user's own idea or words; approving an agent's
   proposal is not this), `owner-approved` (agent wording the record shows him
   accepting), `field` (a bug, a fix, a measurement or another event), or `agent` (no
   sign of his acceptance and no field event). Unsure between `agent`, `owner-approved`
   and `owner`: pick the weaker, in that order, and say why in the notes.
3. **Level, exactly one:** purpose, theme, part, sub-design, detail or process. A need
   that fits no theme is kept and shown first, never forced into one: those rows show
   which themes are missing.
4. **Agree the structure** (Step 5, structure before items). The test for where a row
   goes is which group a reader would look in to find it. Rows are then merged into one
   row per distinct need, every origin listed strongest first (`owner`, `field`,
   `owner-approved`, `agent`), with where each stands in the design now.
5. **Walk each group.** The user sees only what needs him, in this order: (a) the
   group's topic headings and the rows that leave it for a lower-level list (Step 5),
   for one yes; (b) each conflict between needs, one per message, with proposed
   wording; (c) batches with no new wording: field lessons the design does not cover,
   needs marked dropped that his words or a field event still support, needs that trace
   only to an agent (candidates to drop), and items earlier groups sent to this one.
   Each item names where the agent places it (covered by a passage, a lower-level list,
   dropped); one that needs new wording at this level leaves the batch and is settled
   like a conflict. One yes accepts every placement in the batch. *Why, for the
   agent-only batch: of 28 such needs in three groups, none led to new top-level wording
   (#370, 2026-12-16).*
6. **Log, then rewrite.** Each decision is one entry in `reasons.md` (Step 7, "The
   record", `references/record.md`), in the order made, the section where its text lives left empty and filled
   in when the design is rewritten: the one case where an entry is committed before its draft text
   (Step 7, "Drafts live in the documents from the first session", `references/writes.md`). The design is
   rewritten from that log, not edited in place: drafted beside it one heading per
   message, and put in its place only on the user's yes.
