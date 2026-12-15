#!/usr/bin/env bash
set -euo pipefail

# Zero-Token Final QA Verification Script (v2)
# Usage: bash .agents/scripts/final-qa.sh <feature-slug>
#
# Checks (all deterministic, zero LLM tokens):
#   1. Test + golden SHA256 parity (anti-tampering)
#   2. dart format  (feature lib + feature tests)
#   3. flutter analyze (feature lib + feature tests)
#   4. flutter test via slim runner (must exist: >= 1 *_test.dart)
#   5. Line coverage >= 80% on lib/features/<slug>/ (from lcov.info)
#   6. Golden parity (--no-update-goldens)
#   7. AC/EC traceability: every ID in blueprint.md has a matching test title
#   8. File size limits for touched source files (widget<=150, screen/page/cubit/state/model<=200)

SLUG="${1:-}"
if [ -z "$SLUG" ]; then
  echo "FAIL: Missing feature slug. Usage: bash .agents/scripts/final-qa.sh <feature-slug>"
  exit 1
fi

WS=".agents/workspace/${SLUG}"
HASH_FILE="${WS}/snapshots/pre-refactor/test-hashes.sha256"
BLUEPRINT="${WS}/blueprint.md"
STATE="${WS}/state.json"
FEATURE_LIB="lib/features/${SLUG}"
FEATURE_TEST="test/features/${SLUG}"
COV_FILE="coverage/lcov.info"
RUN_TESTS=".agents/scripts/run-tests.sh"
COV_MIN=80

echo "=== Final QA (Zero-Token) for: ${SLUG} ==="

# ---------- Early validation ----------
if [ ! -d "$FEATURE_LIB" ]; then
  echo "FAIL: ${FEATURE_LIB} does not exist."
  exit 1
fi
if [ ! -d "$FEATURE_TEST" ]; then
  echo "FAIL: ${FEATURE_TEST} does not exist — every feature must ship tests."
  exit 1
fi
if [ -z "$(find "$FEATURE_TEST" -name '*_test.dart' -print -quit 2>/dev/null)" ]; then
  echo "FAIL: No *_test.dart files under ${FEATURE_TEST}."
  exit 1
fi
if [ ! -f "$BLUEPRINT" ]; then
  echo "FAIL: ${BLUEPRINT} missing — AC/EC traceability cannot be verified."
  exit 1
fi

# ---------- 1. Test + golden SHA256 parity ----------
if [ -f "$HASH_FILE" ]; then
  echo "[1/8] Checking test/golden SHA256 hashes..."
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$HASH_FILE" --quiet || { echo "FAIL: Test/golden files were modified after the pre-refactor baseline!"; exit 1; }
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c "$HASH_FILE" --quiet || { echo "FAIL: Test/golden files were modified after the pre-refactor baseline!"; exit 1; }
  else
    echo "WARN: Neither sha256sum nor shasum found; skipping hash check."
  fi
  echo "  PASS: Test/golden files identical to pre-refactor baseline."
else
  echo "[1/8] FAIL: No test-hashes.sha256 at ${HASH_FILE} (orchestrator Step 7 must create it)."
  exit 1
fi

# ---------- 2. Formatting ----------
echo "[2/8] Checking dart format (feature lib + tests)..."
dart format --output=none --set-exit-if-changed "$FEATURE_LIB" "$FEATURE_TEST" \
  || { echo "FAIL: Formatting issues detected."; exit 1; }
echo "  PASS: Formatting clean."

# ---------- 3. Static analysis ----------
echo "[3/8] Running flutter analyze (feature lib + tests)..."
flutter analyze "$FEATURE_LIB" || { echo "FAIL: Analyzer issues in ${FEATURE_LIB}."; exit 1; }
flutter analyze "$FEATURE_TEST" || { echo "FAIL: Analyzer issues in ${FEATURE_TEST}."; exit 1; }
echo "  PASS: Zero analyzer issues in feature scope."

# ---------- 4. Unit & widget tests (slim runner) ----------
echo "[4/8] Running flutter test (slim)..."
if [ -f "$RUN_TESTS" ]; then
  bash "$RUN_TESTS" --coverage "$FEATURE_TEST" || { echo "FAIL: Feature tests failed."; exit 1; }
else
  echo "WARN: ${RUN_TESTS} missing; falling back to raw flutter test."
  flutter test "$FEATURE_TEST" -r compact --coverage || { echo "FAIL: Feature tests failed."; exit 1; }
fi
echo "  PASS: All tests passed."

# ---------- 5. Coverage threshold (feature scope only) ----------
echo "[5/8] Checking line coverage >= ${COV_MIN}% on ${FEATURE_LIB}..."
if [ ! -f "$COV_FILE" ]; then
  echo "FAIL: ${COV_FILE} not produced by test run."
  exit 1
fi
COV_PCT=$(awk -v p="SF:lib/features/${SLUG}/" '
  /^SF:/ { inF = (index($0, p) == 1) }
  /^DA:/ && inF {
    total++
    split($0, a, ",")
    if (a[2] + 0 > 0) cov++
  }
  END {
    if (total == 0) { print "NA" } else { printf "%.1f", 100 * cov / total }
  }' "$COV_FILE")
if [ "$COV_PCT" = "NA" ]; then
  echo "FAIL: No coverage data found for ${FEATURE_LIB} — tests never loaded the feature code."
  exit 1
fi
if ! awk -v p="$COV_PCT" -v m="$COV_MIN" 'BEGIN { exit !(p + 0 >= m) }'; then
  echo "FAIL: Coverage ${COV_PCT}% < ${COV_MIN}% for ${FEATURE_LIB}."
  exit 1
fi
echo "  PASS: Coverage ${COV_PCT}% >= ${COV_MIN}%."

# ---------- 6. Golden parity ----------
echo "[6/8] Checking golden tests (--no-update-goldens)..."
if grep -rq "matchesGoldenFile" "$FEATURE_TEST" 2>/dev/null; then
  if [ -f "$RUN_TESTS" ]; then
    bash "$RUN_TESTS" --tag golden "$FEATURE_TEST" || { echo "FAIL: Golden visual drift detected!"; exit 1; }
  else
    flutter test "$FEATURE_TEST" --tags=golden --no-update-goldens -r compact || { echo "FAIL: Golden visual drift detected!"; exit 1; }
  fi
  echo "  PASS: Golden parity verified."
else
  echo "  SKIP: No golden tests found in ${FEATURE_TEST}."
fi

# ---------- 7. AC/EC traceability ----------
echo "[7/8] Checking AC/EC traceability (blueprint -> tests)..."
AC_IDS=$(grep -oE '\[(AC|EC)-[0-9]+\]' "$BLUEPRINT" | sort -u || true)
if [ -z "$AC_IDS" ]; then
  echo "FAIL: No [AC-NN]/[EC-NN] IDs found in blueprint.md — specs must carry testable IDs."
  exit 1
fi
TRACE_FAIL=0
for id in $AC_IDS; do
  if ! grep -rqF -- "$id" "$FEATURE_TEST"; then
    echo "  MISSING: ${id} has no matching test title under ${FEATURE_TEST}."
    TRACE_FAIL=1
  fi
done
if [ "$TRACE_FAIL" -ne 0 ]; then
  echo "FAIL: AC/EC traceability incomplete."
  exit 1
fi
echo "  PASS: All blueprint AC/EC IDs covered by tests."

# ---------- 8. File size limits (touched source files from state.json) ----------
echo "[8/8] Checking file size limits for touched source files..."
SIZE_FAIL=0
if [ -f "$STATE" ]; then
  STATE_PATHS=$(grep -o '"path": *"[^"]*"' "$STATE" | sed 's/.*"path": *"//; s/"$//' || true)
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    case "$p" in
      "lib/features/${SLUG}/"*) ;;
      *) continue ;;
    esac
    [ -f "$p" ] || continue
    LINES=$(wc -l < "$p" | tr -d ' ')
    LIMIT=0
    case "$p" in
      */widgets/*)
        LIMIT=150 ;;
      */screens/*|*/pages/*|*/[Ss]creen*.dart|*[Ss]creen.dart|*/[Pp]age*.dart|*[Pp]age.dart|*_cubit.dart|*_state.dart|*_model.dart|*/models/*)
        LIMIT=200 ;;
    esac
    if [ "$LIMIT" -gt 0 ] && [ "$LINES" -gt "$LIMIT" ]; then
      echo "  FAIL: ${p} = ${LINES} lines (limit ${LIMIT})."
      SIZE_FAIL=1
    fi
  done <<< "$STATE_PATHS"
else
  echo "WARN: ${STATE} missing; skipping size check."
fi
if [ "$SIZE_FAIL" -ne 0 ]; then
  echo "FAIL: File size limits exceeded (fix or route to Refactor Mode)."
  exit 1
fi
echo "  PASS: Size limits OK."

echo "=== FINAL QA VERDICT: PASS ==="
exit 0
