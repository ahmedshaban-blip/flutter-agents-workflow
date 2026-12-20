#!/usr/bin/env bash
set -uo pipefail

# Slim test runner for agent workflows (G13): runs Vitest (unit/component) or
# Playwright (visual, e2e, and --perf), prints ONLY failures/metrics + summary,
# and saves the full log to a temp file. Exit code is preserved.
#
# Usage:
#   bash .agents/scripts/run-tests.sh [--coverage] [--tag <name>] [--update-snapshots] [--perf] [--log <file>] [test_path ...]
#
# Runner selection: paths under e2e/ or any --tag/--perf use Playwright; everything else uses Vitest.
#
# Examples:
#   bash .agents/scripts/run-tests.sh test/features/cart
#   bash .agents/scripts/run-tests.sh --coverage test/features/cart
#   bash .agents/scripts/run-tests.sh --tag visual e2e/features/cart                 # never updates snapshots
#   bash .agents/scripts/run-tests.sh --tag visual --update-snapshots e2e/features/cart/cart.visual.spec.ts
#   bash .agents/scripts/run-tests.sh --perf e2e/features/cart/cart.perf.spec.ts

COV=""
TAG=""
UPDATE=""
PERF=""
LOG="${TMPDIR:-/tmp}/agent-web-test-last.log"
PATHS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --coverage)         COV="1"; shift ;;
    --tag)              TAG="$2"; shift 2 ;;
    --update-snapshots) UPDATE="1"; shift ;;
    --perf)             PERF="1"; shift ;;
    --log)              LOG="$2"; shift 2 ;;
    -h|--help)          sed -n '2,16p' "$0"; exit 0 ;;
    *)                  PATHS+=("$1"); shift ;;
  esac
done

mkdir -p "$(dirname "$LOG")" 2>/dev/null || LOG="${TMPDIR:-/tmp}/agent-web-test-last.log"

# ---------- Runtime Performance Mode (--perf) ----------
if [[ -n "$PERF" ]]; then
  TARGET="${PATHS[0]:-}"
  if [[ -z "$TARGET" || ! -f "$TARGET" ]]; then
    echo "[run-tests] SKIP: --perf target file missing (${TARGET:-none})."
    exit 0
  fi

  HELPER="e2e/perf/perf-helper.ts"
  if [[ ! -f "$HELPER" ]]; then
    echo "[run-tests] SKIP: ${HELPER} not found (copy .agents/test_driver/perf_helper.example.ts to ${HELPER})."
    exit 0
  fi

  rm -f build/perf_summary.json
  CMD=(npx playwright test --project=perf --reporter=line "$TARGET")
  echo "[run-tests] ${CMD[*]}"
  "${CMD[@]}" >"$LOG" 2>&1
  rc=$?

  if grep -qE "Executable doesn't exist|browserType\.launch: Target .* closed|Please run the following command to download" "$LOG"; then
    echo "[run-tests] SKIP: no Playwright browser installed (run: npx playwright install chromium)."
    echo "[run-tests] full log: $LOG (exit=0)"
    exit 0
  fi

  if [[ $rc -ne 0 ]]; then
    grep -nE "failed|Error:|Expected|Received|Timeout|budget" "$LOG" | head -30
    echo "[run-tests] ---- last 3 lines of full log ----"
    tail -n 3 "$LOG"
    echo "[run-tests] full log: $LOG (exit=$rc)"
    exit "$rc"
  fi

  SUMMARY="build/perf_summary.json"
  if [[ -f "$SUMMARY" ]]; then
    jget() { grep -oE "\"$1\"[[:space:]]*:[[:space:]]*[0-9.]+" "$SUMMARY" | head -1 | sed 's/.*:[[:space:]]*//' || true; }
    LCP=$(jget lcp_ms); INP=$(jget inp_ms); CLS=$(jget cls); TBT=$(jget tbt_ms)
    JANK=$(jget jank_frame_pct); HEAP=$(jget heap_retained_ratio)
    echo "[perf] lcp_ms=${LCP:-NA} | inp_ms=${INP:-NA} | cls=${CLS:-NA}"
    echo "[perf] tbt_ms=${TBT:-NA} | jank_frame_pct=${JANK:-NA} | heap_retained_ratio=${HEAP:-NA}"
    echo "[perf] summary_file=${SUMMARY} (exit=0)"
  else
    echo "[perf] WARN: ${SUMMARY} was not generated; check collectPerfSummary(...) in the perf spec."
  fi
  exit 0
fi

# ---------- Visual / E2E (Playwright) ----------
USE_PW=""
if [[ -n "$TAG" ]]; then USE_PW="1"; fi
for p in "${PATHS[@]:-}"; do
  case "$p" in e2e/*|e2e) USE_PW="1" ;; esac
done

if [[ -n "$USE_PW" ]]; then
  CMD=(npx playwright test --reporter=line)
  [[ -n "$TAG" ]]    && CMD+=(--grep "@${TAG}")
  [[ -n "$UPDATE" ]] && CMD+=(--update-snapshots)
  [[ ${#PATHS[@]} -gt 0 ]] && CMD+=("${PATHS[@]}")

  echo "[run-tests] ${CMD[*]}"
  "${CMD[@]}" >"$LOG" 2>&1
  rc=$?

# ---------- Unit / Component (Vitest) ----------
else
  CMD=(npx vitest run)
  [[ -n "$COV" ]] && CMD+=(--coverage)
  [[ ${#PATHS[@]} -gt 0 ]] && CMD+=("${PATHS[@]}")

  echo "[run-tests] ${CMD[*]}"
  "${CMD[@]}" >"$LOG" 2>&1
  rc=$?
fi

# --- Slim view: failures/errors first, then the final tally ---
grep -nE "FAIL|×|failed|AssertionError|Error:|Expected|Received|Test Files|Tests +[0-9]|passed|skipped|Snapshot .* missing|A snapshot doesn't exist" "$LOG" | head -40
echo "[run-tests] ---- last 3 lines of full log ----"
tail -n 3 "$LOG"
echo "[run-tests] full log: $LOG (exit=$rc)"

exit "$rc"
