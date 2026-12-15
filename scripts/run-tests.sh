#!/usr/bin/env bash
set -uo pipefail

# Slim test runner for agent workflows (G13): runs flutter test (or profile-mode
# flutter drive with --perf), prints ONLY failures/metrics + summary, and saves
# the full log to a temp file. Exit code is preserved.
#
# Usage:
#   bash .agents/scripts/run-tests.sh [--coverage] [--tag <name>] [--golden-update] [--perf] [--log <file>] [test_path ...]
#
# Examples:
#   bash .agents/scripts/run-tests.sh test/features/cart
#   bash .agents/scripts/run-tests.sh --coverage test/features/cart
#   bash .agents/scripts/run-tests.sh --tag golden test/features/cart        # forces --no-update-goldens
#   bash .agents/scripts/run-tests.sh --tag golden --golden-update test/features/cart/screen_golden_test.dart
#   bash .agents/scripts/run-tests.sh --perf integration_test/features/cart/cart_perf_test.dart

COV=""
TAG=""
GOLD=""
NOUP=""
PERF=""
LOG="${TMPDIR:-/tmp}/agent-flutter-test-last.log"
PATHS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --coverage)      COV="--coverage"; shift ;;
    --tag)           TAG="$2"; shift 2 ;;
    --golden-update) GOLD="--update-goldens"; shift ;;
    --perf)          PERF="1"; shift ;;
    --log)           LOG="$2"; shift 2 ;;
    -h|--help)       sed -n '2,14p' "$0"; exit 0 ;;
    *)               PATHS+=("$1"); shift ;;
  esac
done

mkdir -p "$(dirname "$LOG")" 2>/dev/null || LOG="${TMPDIR:-/tmp}/agent-flutter-test-last.log"

# ---------- Runtime Profile Performance Mode (--perf) ----------
if [[ -n "$PERF" ]]; then
  TARGET="${PATHS[0]:-}"
  if [[ -z "$TARGET" || ! -f "$TARGET" ]]; then
    echo "[run-tests] SKIP: --perf target file missing (${TARGET:-none})."
    exit 0
  fi

  DRIVER="test_driver/perf_driver.dart"
  if [[ ! -f "$DRIVER" ]]; then
    echo "[run-tests] SKIP: ${DRIVER} not found (copy .agents/test_driver/perf_driver.example.dart to ${DRIVER})."
    exit 0
  fi

  # Check if a connected device or emulator is booted (graceful skip if none)
  DEVICES_JSON=$(flutter devices --machine 2>/dev/null || echo "[]")
  if ! echo "$DEVICES_JSON" | grep -q '"id"'; then
    echo "[run-tests] SKIP: No connected device or emulator detected for --perf profiling."
    exit 0
  fi

  rm -f build/perf_summary.json
  CMD=(flutter drive --profile --no-pub --driver="$DRIVER" --target="$TARGET")
  echo "[run-tests] ${CMD[*]}"
  "${CMD[@]}" >"$LOG" 2>&1
  rc=$?

  if [[ $rc -ne 0 ]]; then
    grep -nE "FAILED|Exception|Error:|error:|DriverException" "$LOG" | head -30
    echo "[run-tests] ---- last 3 lines of full log ----"
    tail -n 3 "$LOG"
    echo "[run-tests] full log: $LOG (exit=$rc)"
    exit "$rc"
  fi

  SUMMARY="build/perf_summary.json"
  if [[ -f "$SUMMARY" ]]; then
    AVG_BUILD=$(grep -oE '"average_frame_build_time_millis"[[:space:]]*:[[:space:]]*[0-9.]+' "$SUMMARY" | head -1 | sed 's/.*:[[:space:]]*//' || echo "NA")
    P99_BUILD=$(grep -oE '"99th_percentile_frame_build_time_millis"[[:space:]]*:[[:space:]]*[0-9.]+' "$SUMMARY" | head -1 | sed 's/.*:[[:space:]]*//' || echo "NA")
    AVG_RASTER=$(grep -oE '"average_frame_rasterizer_time_millis"[[:space:]]*:[[:space:]]*[0-9.]+' "$SUMMARY" | head -1 | sed 's/.*:[[:space:]]*//' || echo "NA")
    P99_RASTER=$(grep -oE '"99th_percentile_frame_rasterizer_time_millis"[[:space:]]*:[[:space:]]*[0-9.]+' "$SUMMARY" | head -1 | sed 's/.*:[[:space:]]*//' || echo "NA")
    echo "[perf] avg_frame_build_ms=${AVG_BUILD} | p99_frame_build_ms=${P99_BUILD}"
    echo "[perf] avg_frame_raster_ms=${AVG_RASTER} | p99_frame_raster_ms=${P99_RASTER}"
    echo "[perf] summary_file=${SUMMARY} (exit=0)"
  else
    echo "[perf] WARN: ${SUMMARY} was not generated; check reportKey: 'perf_summary' in traceAction."
  fi
  exit 0
fi

# ---------- Standard Unit / Widget / Golden Test Mode ----------
# Safety: golden runs never update goldens unless explicitly asked.
if [[ -n "$TAG" && -z "$GOLD" ]]; then
  NOUP="--no-update-goldens"
fi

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
