## Create

Create records and drafts only the design or roadmap the project lacks: a document that
exists, or one answered `none`, is kept as it is, and no setting is recorded for a
document this run does not draft. Each setting and commit is made on the user's yes to
it (Step 7), the identity set first (`references/writes.md`); an uncommitted review draft (step 4) that is
rejected or abandoned is removed. *Untested as written; one use of this shape came
before it (#370, 2026-12-04).*

1. **Inventory.** While the anchor question is asked, a cheaper read-only agent lists in
   the background the designs, decision records and their status, gaps and stale
   claims. The first drafts mostly point to those documents (`references/writes.md`, Step 7, in the design
   itself), with "no design yet" where it found nothing.
2. **The branch.** Once the anchor issue exists and every Step 0 check that can refuse
   has passed, tell the user the branch the documents land on, the one the drafts' pull
   request targets, and ask whether it is the one: at a single-repository root, the
   default branch the worktree starts from; in a package worktree, the base Step 7 (`references/writes.md`)
   passes as `--base` (the pin's branch or the worktree's `--base`). The branch the user
   confirms, or on a no the fact that the skill has no route for another branch yet
   (say so, and ask whether to go on or stop), is kept as Step 7 "No document" (`references/record.md`) says:
   the record's folder waits for step 3.
3. **Record the place.** Then record the `design` or `roadmap` setting for each missing
   document that has none, as Step 0 "Documents" (`references/documents.md`) says, before drafting it. A setting
   already recorded is kept, never replaced: its missing file is drafted at the path it
   names. The record's folder goes beside the design (Step 7, "The record", `references/record.md`), so its
   first write waits for this step too. Until the drafts are merged and pulled, readers
   of the setting find no file: `doc` answers exit 1 ("not written yet"), and at a
   single-repository root `check_design_anchors.sh` exits 2 on a recorded `design`. A resumed Create that finds
   this goes on from the drafts on the anchor issue's branch and does not write them
   again; a draft not on the branch is taken from the worktree if it is there, else
   drafted as step 4 says, and is reviewed before it is committed. If Create is
   abandoned before its drafts merge, offer to unset each setting it recorded
   (`project_setting.sh unset <project> <key>`, its own yes). *Why: it put the new files
   where the readers look (#370, 2026-12-04).*
4. **Review.** Write each draft, uncommitted, into its file in the drafts' worktree
   (`<drafts>` at a root that is not a git repository), and check a draft roadmap as
   step 5 says (step 6's form at such a root) before showing it. Show each draft whole
   in the review viewer, as a background command, with a notes file new this round (an
   old one is moved aside only at the viewer's first write) outside the drafts'
   repository; from round 2, add `--previous <session scratchpad>/<name>-<last
   round>.reviewed` when that file exists, to see what changed:

   ```bash
   "$WS_ROOT/.agent/scripts/review_viewer.py" <draft.md> --notes <session scratchpad>/<name>-<round>.notes.md
   ```

   Read the notes when it exits, before the session ends (the scratchpad may be
   cleared). Only exit 0 with `**Decision**: approve` is the yes to commit the draft;
   any other decision approves nothing. On exit 1 (a usage error or a failed window) or
   exit 2 (no display or no tkinter), show the draft whole in the conversation, where
   the user's yes is the yes to commit. A purpose question answered "not sure" stays
   open in the state file and does not block the drafts. *Why: both worked in the one
   use (#370, 2026-12-04).*
5. **Landing check.** Commit the drafts, then run the Carve section's commands (`references/carve.md`) against
   the drafts' worktree: `check_design_anchors.sh` always, passing only on exit 0, and
   `sitrep_checks.sh` only when Create drafted the roadmap, with it as `--roadmap`. Give
   each row one check. It passes on exit 0 with every row `true`, except, as expected on
   a new roadmap, a `line`, `deferral`, `subline` or `subdeferral` row that is `false`
   (not yet true, or not yet due), a `path` row with no lines yet, and a `not-followed`
   part row. Name any other row (a `part` row not `true` included), and do not call the
   roadmap landed on it.
6. **At a root that is not a git repository.** Each file is drafted under `<drafts>`
   (Step 0, `references/anchor-checks.md`). Three limits; say each and record it as open in the state file:
   - A document that belongs in another of the project's repositories is not written by
     this route (Step 0, `references/anchor-checks.md`): record its draft on the anchor issue (Step 7, "No document", `references/record.md`).
   - `sitrep_checks.sh --root <drafts> --roadmap <drafts>/<roadmap>` (`<roadmap>` the
     path under the checkout, not the setting's) resolves check paths against the
     checkout and takes a bare `gh-issue <N>`'s repository from its `origin` (write an
     issue of another repository as `gh-issue <owner/repo>#<N>`). A check path relative
     to the project root, or into another of its repositories, is read under the
     checkout too, where it gives `false` or a wrong `true`. Read each line's check
     yourself, whatever the script printed: for a check naming such a path, say which
     lines were not checked, and do not call the roadmap landed on them. Reading such a
     roadmap across the root's repositories is later work of rolker/agent_workspace#596
     (design-discussion at a root with no repository; open).
   - `check_design_anchors.sh <drafts>` reads `<drafts>/docs/design.md` and the fixed
     roadmap names there, not the settings, so a design drafted at `docs/design.md` is
     checked. A design elsewhere, or a roadmap's pointer table under another name, is
     not read: say those were not checked, never that the check passed.
