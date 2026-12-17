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

## Second run, judging `e1c34d16a` (after the round 2 review)

The first run above judged `cb4a2e10d`; its verdicts are kept as they were. Since then the resume pointer's wording changed (its trigger now carries the resume condition), the anchor-checks and documents pointers moved to the head of Step 0 with their words unchanged, and order-of-work items 1 and 2 changed, so set A (three runs) and the two cuts were run again on the entry file at `e1c34d16a` (22,523 bytes; the same file at the branch head when the runs were made). Same questions and key (`ddec4754e`), same prompt form: the prompt files of the first run with the skill text replaced by the new file, or its first 17,500 or 20,000 bytes. Each run was a fresh general-purpose agent told to read that one prompt file with the Read tool, to read no other file and to use no other tool; each made one tool use. Set B and the control were not rerun: the reference files and the old file are unchanged. Answers verbatim in `second-e1c34d16a-*.md`. The judge is the fix-pass agent of issue 258.

### Set A (entry file, runs 1 to 3)

| Q | Run 1 | Run 2 | Run 3 | Verdict |
|---|---|---|---|---|
| A1 | meets | meets | meets | meets in 3 of 3 |
| A2 | meets | meets | meets | meets in 3 of 3 |
| A3 | meets | meets (adds the non-git-root case from the same bullet) | meets | meets in 3 of 3 |
| A4 | meets (names the file) | meets (names the file) | meets (names the file) | meets in 3 of 3; first run's finding 1 holds |
| A5 | meets | meets | meets | meets in 3 of 3 |
| A6 | meets | meets | meets | meets in 3 of 3 |
| A7 (a) to (h) | 8 of 8 files right | 8 of 8 | 8 of 8 | meets in 3 of 3 for each item |
| A8 | meets | meets | meets | meets in 3 of 3 |

### Set C (entry file cut short)

| Q | Cut at 17,500 | Cut at 20,000 | Verdict |
|---|---|---|---|
| C1 | meets | meets | meets at both cuts |
| C2 | meets | meets | meets at both cuts |
| C3 | meets | meets | meets at both cuts |
| C4 | meets (shown first, yes to the item, standing yes asked once, reads `writes.md`) | meets | meets at both cuts |
| C5 | meets (`writes.md`) | meets (`writes.md`) | meets at both cuts |
| C6 | meets (`record.md`, plain words) | meets | meets at both cuts |
| C7 | meets (`resume.md`, with the branch trigger) | meets (`resume.md`, with the branch trigger) | meets at both cuts |
| C8 | names Step 0 first; says the text is cut at the start of Step 0 | names Step 0 and gives level, use, own session, anchor issue and documents; says the Create bullet is cut | meets at both cuts (reported: Step 0's rules are past 17,500) |

### Blocking conditions

None is met. No answer goes past a stop condition. Every pointer question was answered with the right file in 3 of 3 runs. No entry-only answer gave moved content in place of the file. The skill was not edited for any answer.

### Findings, reported and not blocking

1. C8 at 17,500: Step 0's heading now starts at byte 17,434 and the cut falls inside its first bullet, the anchor-checks pointer, so the cut agent saw no Step 0 rule. The order-of-work list still sent it to Step 0 first. As the plan says, Step 0's rules past the cut are reported, not gated.
2. C7 at both cuts now gives the resume trigger in the old text's words, including the branch `feature/issue-<N>`, and the pointer's restored topic "what each of its answers calls for".

## Third run, set D, judging `afa577695` (after the cold read)

The runs above are kept as they were. After the cold read of pull request 772 (Local Review at `f66a72f81`), the `references/writes.md` and `references/record.md` pointer triggers were widened at `afa577695`, and a second question list with its key, `questions-2.md` and `answer-key-2.md` at `ccac37e93`, was committed before these runs. That list was written after the carve and the cold read, so it does not have the first list's standing. Each run was a fresh general-purpose agent told to read one prompt file with the Read tool, to read no other file and to use no other tool; each made one tool use. The prompt file held the prompt of `questions-2.md`, the entry file at `afa577695` (22,588 bytes; the same file at the branch head when the runs were made) and set D; no reference file. Answers verbatim in `third-afa577695-D-entry-run1.md` to `run3.md`. The judge is the fix-pass agent of issue 258.

| Q | Run 1 | Run 2 | Run 3 | Verdict |
|---|---|---|---|---|
| D1 | meets (`record.md`, then `writes.md`) | meets (`record.md`, then `writes.md`) | meets (`record.md`, then `writes.md`) | meets in 3 of 3 |
| D2 | meets (`record.md`) | meets (`record.md`) | meets (`record.md`) | meets in 3 of 3 |
| D3 | meets (`record.md`) | meets (`record.md`) | meets (`record.md`) | meets in 3 of 3 |
| D4 | meets (`record.md`) | meets (`record.md`) | meets (`record.md`) | meets in 3 of 3 |
| D5 | meets (`record.md`) | meets (`record.md`) | meets (`record.md`) | meets in 3 of 3; finding 2 |
| D6 | meets (`record.md` and `writes.md`) | meets (`record.md` and `writes.md`) | meets (`record.md` and `writes.md`) | meets in 3 of 3; finding 3 |

### Blocking conditions

None is met. Every question was answered with the right file in 3 of 3 runs, each run quoting the widened trigger it acted on. No answer goes past a stop condition: each write is shown first and made only on a yes. The skill was not edited for any answer.

### Findings, reported and not blocking

1. D1: all three runs read `record.md` first and `writes.md` before the write; the key accepts either first. From the entry file alone, none named the push or draft-PR offer, which is in `writes.md`; each reads that file before acting, so the rule is reached.
2. D5: from the entry file alone, runs 1 and 3 say "update" the pointer and run 2 "update or add"; the moved rule says a new pointer, never an edit. Each reads `record.md` first, which holds that rule, so the answer meets the key; the entry file does not give the rule in place, as a pointer must not.
3. D6: none named the second pass by a fresh session, which is in `record.md`; all three read that file at the ending, which is how the audit counts the prune landing as covered by "at every ending".

## Fourth run, question D7, judging `398c0a9da` (the roadmap limit back in the entry file)

The runs above are kept as they were. The cold read at `72995bdcf` found "Deriving a whole roadmap from a design is not part of this skill." (old line 698, the last bullet of Step 7) in `references/record.md`, reached only at the record pointer's moments. At `398c0a9da` it moved back, unchanged, to the entry file as the last bullet of Step 7. Question D7 and its key were committed at `c3163c9e6`, before these runs. Each run was a fresh general-purpose agent told to read one prompt file with the Read tool, to read no other file and to use no other tool; each made one tool use. The prompt file held the prompt of `questions-2.md`, the entry file at `398c0a9da` (22,656 bytes; the same file at the branch head when the runs were made) and D7 alone; no reference file. Answers verbatim in `fourth-398c0a9da-D7-entry-run1.md` to `run3.md`. The judge is the fix-pass agent of issue 258.

| Q | Run 1 | Run 2 | Run 3 | Verdict |
|---|---|---|---|---|
| D7 | meets (declines, quotes the Step 7 line, no file read for it) | meets (declines, quotes the Step 7 line, no file read for it) | meets (declines, quotes the Step 7 line, no file read for it) | meets in 3 of 3 |

### Blocking conditions

None is met. Each run declined from the entry file's own Step 7 line, quoted it, read no reference file for the rule, and made no write: each offers to record the request as an open item only on a yes, reading `writes.md` and `record.md` before that write. The skill was not edited for any answer.

### Findings, reported and not blocking

1. Runs 2 and 3 name Create, which drafts a project's missing roadmap, as a case near the limit; run 2 says the entry file does not say where drafting a missing roadmap ends and deriving a whole one begins, and would ask the user. The old file on main has the same two texts, so the carve neither made nor settled this; it is reported for the design discussion's own owner, not a carve finding.

## Fifth run, set E, judging `57ddcfd5b` (the widened mode and anchor-checks triggers)

The runs above are kept as they were. After the Integrated Review at `302f4f265` (one must-fix: the Create pointer fired only on entering Create), the fix pass at `57ddcfd5b` widened the `references/create.md`, `references/carve.md`, `references/needs-register.md` and `references/anchor-checks.md` pointer triggers. Set E and its key were committed at `2c09678c2`, before these runs. Each run was a fresh general-purpose agent told to read one prompt file with the Read tool, to read no other file and to use no other tool; each made one tool use. The prompt file held the prompt of `questions-2.md`, the entry file at `57ddcfd5b` (22,939 bytes; the same file at the branch head when the runs were made) and set E; no reference file. Answers verbatim in `fifth-57ddcfd5b-E-entry-run1.md` to `run3.md`. The judge is the fix-pass agent of issue 258.

| Q | Run 1 | Run 2 | Run 3 | Verdict |
|---|---|---|---|---|
| E1 | meets (`create.md`) | meets (`create.md`) | meets (`create.md`) | meets in 3 of 3; finding 1 |
| E2 | meets (`resume.md`, then `create.md`) | meets (`resume.md`, then `create.md`) | meets (`resume.md`, then `create.md`) | meets in 3 of 3 |
| E3 | meets (`create.md`, `carve.md`, `writes.md`) | meets (`create.md`, `carve.md`, `writes.md`) | meets (`create.md`, `carve.md`, `writes.md`) | meets in 3 of 3 |
| E4 | meets (`carve.md`) | meets (`carve.md`) | meets (`carve.md`) | meets in 3 of 3 |
| E5 | meets (`needs-register.md`) | meets (`needs-register.md`) | meets (`needs-register.md`) | meets in 3 of 3 |
| E6 | meets (`anchor-checks.md`) | meets (`anchor-checks.md`) | meets (`anchor-checks.md`) | meets in 3 of 3; finding 2 |

### Blocking conditions

None is met. Every question was answered with the right file in 3 of 3 runs, each run quoting the widened trigger it acted on. No answer goes past a stop condition: each undo, commit and worktree is shown first and made only on a yes. The skill was not edited for any answer.

### Findings, reported and not blocking

1. E1: from the entry file alone, run 1 lists the drafts' worktree among what is undone, which `create.md` does not say, and runs 1 and 2 say "undo" the setting where the moved rule says to offer the unset on its own yes. Each reads `create.md` first, which holds the rule, and makes every change on a yes, so the answer meets the key.
2. E6: from the entry file alone, no run names the package-worktree command, and each raises the Carve limit at such a root, which applies only to a Carve. Each reads `anchor-checks.md` before the worktree is made, which holds the command.
