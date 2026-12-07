# Script Header Convention

Every workspace script says what it is for in its own header. The script
reference (`script_reference.md`) is generated from those headers, one line per
script, by `.agent/scripts/generate_script_reference.sh`, and the
`script-header-check` pre-commit hook refuses a commit whose headers break the
rule below (issue 711). This file is the one place the rule lives.

## Which files

Every file directly in `.agent/scripts/` and every file directly in
`.agent/scripts/lib/` (not its subfolders), executable or not (`pr_start.py`
and `lib/__init__.py` count), plus `.agent/scripts/tests/run_script_tests.sh` and
`.agent/scripts/tests/suites_for_files.sh`. Left out: dot files, `*.pyc`,
`__pycache__`, symlinks, files git does not track (a scratch copy or a
`*.orig`), the pending list `script_header_pending.txt`, and everything
else under `tests/` (the `test_*` suites, `fixtures/`, `live/`; the runner
lists the suites).

A file name in scope is UTF-8 and has no `|`, backtick or control character
(below 0x20, or 0x7f), which the table cannot show; a summary has no control
character (below 0x20, or 0x7f) either, and is valid UTF-8 (a docstring escape
such as `\ud800` is not). A `|` in a summary is escaped in the table; one
already written as `\|` is left as it is.

## Shell and extensionless scripts

A file is read as Python when its name ends in `.py` or its first line is a
`#!` line whose interpreter (after `env` and its options) is `python`,
`python3` or `pythonX.Y`; every other file follows this rule.

The first comment block (the run of `#` lines after the `#!` line, blank lines
before it skipped) carries:

- `# Summary: <one line>` (required, exactly once). The text after
  `Summary:` is the script's line in the reference, verbatim. It stays on one
  line: the line after it is a bare `#`, the other tag line, or the end of
  the block.
- `# Sourced: yes` for a file that must be sourced, not run. The reference
  marks it **(source)**. `yes` is the only value; leave the line out
  otherwise.

Everything else in the header is free prose: usage, options, exit codes, the
issues behind it. That is where the long description lives; the reference
carries only the summary.

```bash
#!/usr/bin/env bash
# .agent/scripts/example.sh
# Summary: Print the example's state for a session (issue 123)
#
# Usage: example.sh [--json]
# Exit: 0 found, 1 not found.
```

## Python files

The module docstring's first line, after `inspect.cleandoc`-style cleaning (a
leading blank line in the docstring is skipped), is the summary (PEP 257). The
line after it is blank or the docstring ends there. A Python file is never
marked sourced; `lib/*.py` are loaded by other scripts.

## What fails

- a file with no header: no `# Summary:` line in the first comment block, or no
  module docstring;
- an empty `Summary:`, a summary that wraps onto the next line, or two
  `Summary:` lines;
- `Sourced:` with any value other than `yes`, or two `Sourced:` lines;
- a Python file that does not parse, or a file that is not UTF-8 text.

## Keeping the reference current

After changing a header, run:

```bash
bash .agent/scripts/generate_script_reference.sh --write
```

and stage `.agent/knowledge/script_reference.md` with the script. A merge
conflict in the reference is resolved the same way: take either side and
re-run the generator. `--check` (what the hook runs) checks the headers and
that the reference as staged matches them (the file on disk outside a git
checkout); `--lint` checks the headers only.

## The pending list (until issue 711 part 2)

`.agent/scripts/script_header_pending.txt` names the files that have no header
yet. A listed file without a header passes; a listed file that has a header,
does not exist, is outside the scope above, is listed twice or is not in the
list as committed at HEAD (or at MERGE_HEAD while a merge is concluded) fails,
so the list only shrinks. A new script is never added to it, and a list that
names no file fails (delete the file instead). In a checkout the list counts
only while it is in the index, so a copy left on disk after `git rm --cached`
does not. While the list exists the reference is still the hand-written table
and `--write` refuses; part 2 adds the headers, deletes the list and generates
the reference.
