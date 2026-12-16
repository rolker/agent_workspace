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
`__pycache__`, symlinks, files git ignores (a `*.orig`), and everything else
under `tests/` (the `test_*` suites, `fixtures/`, `live/`; the runner lists
the suites). In a git checkout a file git does not track counts for
`--write` but not for `--check` or `--lint` until it is staged; [Keeping the
reference current](#keeping-the-reference-current) gives each mode's files.

A file name in scope is UTF-8 and has no `|`, backtick or control character
(below 0x20, or 0x7f), which the table cannot show; a summary has no control
character (below 0x20, or 0x7f) either, and is valid UTF-8 (a docstring escape
such as `\ud800` is not). A `|` in a summary is escaped in the table; one
already written as `\|` is left as it is. A `<` outside a code span is written
`&lt;`, so a placeholder still shows; put command lines and paths with
placeholders in backticks.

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

Some scripts print part of their header as help text. That part follows the
user rule in [`writing_guide.md`](writing_guide.md), and the rest of the header
follows the developer rule.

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

and stage `.agent/knowledge/script_reference.md` with the script, and any
new script too. A merge conflict in the reference is resolved the same way:
take either side and re-run the generator.

The two kinds of run take different files in a git checkout:

- `--write` runs before staging, so it reads the working copies: of every
  file git tracks whose working copy is a regular file (one staged as a
  symlink or submodule counts once it is a regular script), of a file added
  with `git add -N`, and of a new script git does not track yet (an untracked
  file git ignores, such as a `*.orig`, is left out). A new script gets its
  row before its first `git add`. A file a sparse checkout leaves off the
  disk (skip-worktree) is read from the index.
- `--check` (what the hook runs, on every commit) checks the headers and
  that the reference matches them; `--lint` checks the headers only. Both
  read the index, what is staged, so a header edit, a new script or a
  regenerated reference counts once it is staged. Untracked files and files
  added with `git add -N` are left out until they are added, and an index git
  cannot read stops the run. When the reference does not match, `--check`
  names each untracked or `git add -N` script it finds, since `--write` gave
  it a row that only staging it makes true.

Outside a checkout all three read the files on disk.
