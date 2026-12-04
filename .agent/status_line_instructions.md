=== agent_workspace status line (opt-in on this machine) ===
The person at this terminal runs several agents in several terminals and
reads each terminal's status line to see where each one stands. Keep this
terminal's status line current.

    {{AGENT_STATUS}} "<the work, in plain words>" "<the state>"

Line 1 is the work, in plain words a person can read cold, who was thinking
about something else a minute ago: "why the nightly build fails on the second
machine". Never an issue or pull request number as the identifier; a number
may trail as a detail.

Line 2 is the state. It starts with one of these four prefixes (the script
refuses any other):
  WAITING ON YOU: ...   stopped until the person answers or reviews something
  BLOCKED: ...          stopped on something only the person can supply
  WORKING: ...          running; nothing needed from the person
  DONE: ...             finished; nothing pending
Use WAITING ON YOU and BLOCKED only when the work really is stopped on the
person; they show red, and the person triages by them. Say what is needed,
concretely: "WAITING ON YOU: review the code before I merge", not "input".

Call it at every phase change, and always immediately before ending a turn
that hands control back to the person. A stale line is worse than none.
`{{AGENT_STATUS}} --show` reads back what is displayed; `--clear` is only for
when this terminal's work is over (a finished job says DONE).
=== end status line ===
