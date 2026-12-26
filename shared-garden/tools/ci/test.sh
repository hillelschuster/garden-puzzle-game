#!/usr/bin/env bash
# All checks: recorded reference games, every tests/**/test_*.gd, and the server's own tests
# if server/ci_test.sh exists. Run from shared-garden/.
set -uo pipefail
# The app talks to the live server; the checks here never do (server/ci_test.sh starts its own).
export SHARED_GARDEN_SERVER=off
python3 reference/gen_fixtures.py /tmp/fixtures.jsonl || exit 1
status=0
godot --headless --path . --import > /tmp/import.log 2>&1 || status=1
cat /tmp/import.log
PARITY_FILE=/tmp/fixtures.jsonl timeout 600 godot --headless --path . res://tests/run_tests.tscn > /tmp/test.log 2>&1 || status=1
cat /tmp/test.log
# Godot can report a broken script and still exit 0.
# (The import log is left out: on a clean checkout it can complain before class names are known.)
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" /tmp/test.log; then status=1; fi
if [ -f server/ci_test.sh ]; then bash server/ci_test.sh || status=1; fi
if [ $status -ne 0 ]; then
  # Shown on the commit's check run, so the failure can be read without the full log.
  grep -hE -A2 "SCRIPT ERROR|Parse Error|Failed to load|^FAIL|^ERROR" /tmp/import.log /tmp/test.log | head -30 |
    awk '{printf "%s%%0A", $0}' | sed 's/^/::error title=tests::/'
  echo
else
  echo "::notice title=tests::$(grep -hE '^parity:|tests, [0-9]+ failed' /tmp/test.log | tr '\n' ' ')"
fi
exit $status
