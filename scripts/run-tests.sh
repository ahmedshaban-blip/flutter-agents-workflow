#!/usr/bin/env bash
set -uo pipefail

# Slim test runner for agent workflows (G13): runs flutter test, prints ONLY
# failures + summary, saves the full log to a temp file. Exit code is preserved.
#
# Usage:
#   bash .agents/scripts/run-tests.sh [--coverage] [--tag <name>] [--golden-update] [--log <file>] [test_path ...]
#
# Examples:
#   bash .agents/scripts/run-tests.sh test/features/cart
#   bash .agents/scripts/run-tests.sh --coverage test/features/cart
#   bash .agents/scripts/run-tests.sh --tag golden test/features/cart        # forces --no-update-goldens
#   bash .agents/scripts/run-tests.sh --tag golden --golden-update test/features/cart/screen_golden_test.dart

COV=""
TAG=""
GOLD=""
NOUP=""
LOG="${TMPDIR:-/tmp}/agent-flutter-test-last.log"
PATHS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --coverage)      COV="--coverage"; shift ;;
    --tag)           TAG="$2"; shift 2 ;;
    --golden-update) GOLD="--update-goldens"; shift ;;
    --log)           LOG="$2"; shift 2 ;;
    -h|--help)       sed -n '2,12p' "$0"; exit 0 ;;
    *)               PATHS+=("$1"); shift ;;
  esac
done

# Safety: golden runs never update goldens unless explicitly asked.
if [[ -n "$TAG" && -z "$GOLD" ]]; then
  NOUP="--no-update-goldens"
fi

mkdir -p "$(dirname "$LOG")" 2>/dev/null || LOG="${TMPDIR:-/tmp}/agent-flutter-test-last.log"

CMD=(flutter test -r compact)
[[ -n "$TAG"  ]] && CMD+=(--tags="$TAG")
[[ -n "$NOUP" ]] && CMD+=(--no-update-goldens)
[[ -n "$GOLD" ]] && CMD+=("$GOLD")
[[ -n "$COV"  ]] && CMD+=(--coverage)
[[ ${#PATHS[@]} -gt 0 ]] && CMD+=("${PATHS[@]}")

echo "[run-tests] ${CMD[*]}"
"${CMD[@]}" >"$LOG" 2>&1
rc=$?

# --- Slim view: failures/errors first, then the final tally ---
grep -nE "FAILED|Some tests failed|All tests passed|Expected:|Actual:|Exception|Error:|error:" "$LOG" | head -40
echo "[run-tests] ---- last 3 lines of full log ----"
tail -n 3 "$LOG"
echo "[run-tests] full log: $LOG (exit=$rc)"

exit "$rc"
