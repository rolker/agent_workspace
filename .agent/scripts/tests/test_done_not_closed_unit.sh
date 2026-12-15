#!/usr/bin/env bash
# .agent/scripts/tests/test_done_not_closed_unit.sh
# Thin wrapper so run_script_tests.sh's `test_*.sh` glob picks up the
# done-and-never-closed check's unit tests (test_done_not_closed.py, issue
# #644 part (b)), as test_review_viewer.sh does for review_viewer.py.
# Bytecode is never written: the library sits in the workspace repo.
#
# Run: bash .agent/scripts/tests/test_done_not_closed_unit.sh
#
# Selection declaration for run_script_tests.sh --files (issue #410): the
# module is named only as a `unittest` argument, which suites_for_files.sh
# cannot derive.
# covers: .agent/scripts/tests/test_done_not_closed.py
# The check and the scripts it runs are farther from this suite than
# suites_for_files.sh follows on its own (issue #465).
# covers: .agent/background_checks/done_not_closed
# covers: .agent/scripts/session_root.sh .agent/scripts/sitrep_root.sh

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cd "$SCRIPT_DIR"
exec env PYTHONDONTWRITEBYTECODE=1 python3 -m unittest test_done_not_closed -v
