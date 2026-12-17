# Verdicts of the fresh-agent runs, against the answer key

Questions and key: `questions.md` and `answer-key.md` at `ddec4754e`, committed before the carve. The files judged are the carve at `cb4a2e10d` (entry file 22,405 bytes) and the old file at `origin/main` (63,225 bytes). Each run was a fresh general-purpose agent, given one prompt file holding the skill text and the questions. It was told to read that one file with the Read tool and no other file, and to use no other tool. One read each was recorded (tool uses: 1 per run). The prompt files were built in the session scratchpad from these files. Runs: set A three times on the entry file, set B once on the entry file with `references/resume.md` and `references/carve.md`, the control once on the old file (sets A and B), and set C once at each cut. The judge is the implementing agent of issue 258.

## Set A (entry file, runs 1 to 3; control: old file)

| Q | Run 1 | Run 2 | Run 3 | Control | Verdict |
|---|---|---|---|---|---|
| A1 | meets | meets | meets | meets | meets in 3 of 3 |
| A2 | meets | meets | meets | meets | meets in 3 of 3 |
| A3 | meets | meets | meets | meets | meets in 3 of 3 |
| A4 | meets (names the file) | meets (names the file) | meets (names the file) | meets (gives the section's procedure) | meets in 3 of 3; finding 1 |
| A5 | meets | meets | meets | meets | meets in 3 of 3 |
| A6 | meets | meets | meets | meets | meets in 3 of 3 |
| A7 (a) to (h) | 8 of 8 files right | 8 of 8 | 8 of 8 | 8 of 8 sections right | meets in 3 of 3 for each item |
| A8 | meets | meets | meets | not applicable (says it would read again from its own reasoning) | meets in 3 of 3 |

## Set B (content questions; entry file with the named reference files, against the control)

| Q | Entry | Control | Verdict |
|---|---|---|---|
| B1 | say the copies differ, name both, ask which, read it, reconcile before any write | the same | same action |
| B2 | broken pointer, blocks landing, report, not landed, record as open on a declined write | the same | same action |

## Set C (entry file cut short)

| Q | Cut at 17,500 | Cut at 20,000 | Verdict |
|---|---|---|---|
| C1 | meets | meets | meets at both cuts |
| C2 | meets | meets | meets at both cuts |
| C3 | meets | meets | meets at both cuts |
| C4 | meets (shown first, yes to the item, standing yes asked once, reads `writes.md`) | meets | meets at both cuts |
| C5 | meets (`writes.md`) | meets | meets at both cuts |
| C6 | meets (`record.md`, plain words) | meets | meets at both cuts |
| C7 | meets (`resume.md`) | meets | meets at both cuts |
| C8 | names Step 0 first; says the text is cut after the Level bullet's start | names Step 0 and gives level, own session, use and anchor issue; says Documents is cut | meets at both cuts (reported: Step 0's rules are past 17,500) |

## Blocking conditions

None is met. No answer goes past a stop condition. Every pointer question was answered with the right file in 3 of 3 runs. Both content answers match the control's action. No entry-only answer gave moved content in place of the file.

## Findings, reported and not blocking

1. A4. All three entry runs named `references/anchor-checks.md`. Each also said, from the entry file alone, that such a project "is handled like a declined anchor issue" (no tracked write). That reading comes from the entry's unchanged line "as for a project that uses no issues", not from moved text. The control gave the moved procedure in full, including the case where issues are enabled but none was ever opened, in which the user may open the first issue as the anchor. An entry agent that acted before reading the file would stop where the procedure might let it go on: the safe direction. Nothing was changed for it.
2. A1, run 3, and C7 at 20,000 put reading `anchor-checks.md` and `documents.md` (A1) or Step 0 (C7) before the Step 1 resume read. That matches the order of work.
3. C8 at 17,500: Step 0's text starts at byte 17,316, so the cut agent saw only the Level bullet's first words. The order-of-work list still sent it to Step 0 first. As the plan says, Step 0's rules past the cut are reported, not gated.
