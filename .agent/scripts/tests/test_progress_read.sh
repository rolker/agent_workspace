#!/usr/bin/env bash
# .agent/scripts/tests/test_progress_read.sh
# Thin wrapper so run_script_tests.sh's `test_*.sh` glob picks up the
# progress_read.py unit tests (test_progress_read.py), matching this repo's
# existing shell-test naming convention while keeping the Python-side
# assertions in a real unittest module (richer parametrization than a
# shell fixture would allow).
#
# Run: bash .agent/scripts/tests/test_progress_read.sh
#
# Selection declaration for run_script_tests.sh --files (issue #410): the
# module is named only as a `unittest` argument, which suites_for_files.sh
# cannot derive. The module reads the two vocabulary records, which are
# documents two steps from this file, past the lookup's bound (issue #465).
# covers: .agent/scripts/tests/test_progress_read.py
# covers: docs/decisions/0013-progress-md-entry-type-vocabulary.md
# covers: docs/decisions/0025-backport-entry-type.md

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cd "$SCRIPT_DIR"
exec python3 -m unittest test_progress_read -v
