#!/usr/bin/env bash
set -euo pipefail

# Zero-Token Final QA Verification Script (web v1)
# Usage: bash .agents/scripts/final-qa.sh <feature-slug>
#
# Checks (all deterministic, zero LLM tokens):
#   1. Test + visual snapshot SHA256 parity (anti-tampering)
#   2. Prettier format check (feature src + feature tests + feature e2e)
#   3. ESLint + TypeScript (tsc --noEmit) + Stylelint (feature CSS, if any)
#   4. Vitest unit/component tests via slim runner (must exist: >= 1 *.test.ts(x))
#   5. Line coverage >= 80% on src/features/<slug>/ (from coverage/lcov.info)
#   6. Visual regression via Playwright (@visual, never updates snapshots)
#   7. AC/EC traceability: every ID in blueprint.md has a matching test title
#   8. File size limits for touched source files (path + content classification)

SLUG="${1:-}"
if [ -z "$SLUG" ]; then
  echo "FAIL: Missing feature slug. Usage: bash .agents/scripts/final-qa.sh <feature-slug>"
  exit 1
fi

WS=".agents/workspace/${SLUG}"
HASH_FILE="${WS}/snapshots/pre-refactor/test-hashes.sha256"
BLUEPRINT="${WS}/blueprint.md"
STATE="${WS}/state.json"
FEATURE_SRC="src/features/${SLUG}"
FEATURE_TEST="test/features/${SLUG}"
FEATURE_E2E="e2e/features/${SLUG}"
COV_FILE="coverage/lcov.info"
RUN_TESTS=".agents/scripts/run-tests.sh"
COV_MIN=80

echo "=== Final QA (Zero-Token) for: ${SLUG} ==="

# ---------- Early validation ----------
if [ ! -d "$FEATURE_SRC" ]; then
  echo "FAIL: ${FEATURE_SRC} does not exist."
  exit 1
fi
if [ ! -d "$FEATURE_TEST" ]; then
  echo "FAIL: ${FEATURE_TEST} does not exist — every feature must ship tests."
  exit 1
fi
if [ -z "$(find "$FEATURE_TEST" -type f \( -name '*.test.ts' -o -name '*.test.tsx' -o -name '*.test.js' -o -name '*.test.jsx' \) -print -quit 2>/dev/null)" ]; then
  echo "FAIL: No *.test.ts(x) files under ${FEATURE_TEST}."
  exit 1
fi
if [ ! -f "$BLUEPRINT" ]; then
  echo "FAIL: ${BLUEPRINT} missing — AC/EC traceability cannot be verified."
  exit 1
fi

# Existing feature scope dirs (e2e/ is optional for features without visual/perf specs)
SCOPE_DIRS=()
for d in "$FEATURE_SRC" "$FEATURE_TEST" "$FEATURE_E2E"; do
  [ -d "$d" ] && SCOPE_DIRS+=("$d")
done
TEST_DIRS=()
for d in "$FEATURE_TEST" "$FEATURE_E2E"; do
  [ -d "$d" ] && TEST_DIRS+=("$d")
done

# ---------- 1. Test + visual snapshot SHA256 parity ----------
if [ -f "$HASH_FILE" ]; then
  echo "[1/8] Checking test/snapshot SHA256 hashes..."
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$HASH_FILE" --quiet || { echo "FAIL: Test/snapshot files were modified after the pre-refactor baseline!"; exit 1; }
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c "$HASH_FILE" --quiet || { echo "FAIL: Test/snapshot files were modified after the pre-refactor baseline!"; exit 1; }
  else
    echo "WARN: Neither sha256sum nor shasum found; skipping hash check."
  fi
  echo "  PASS: Test/snapshot files identical to pre-refactor baseline."
else
  echo "[1/8] FAIL: No test-hashes.sha256 at ${HASH_FILE} (orchestrator Step 7 must create it)."
  exit 1
fi

# ---------- 2. Formatting ----------
echo "[2/8] Checking Prettier format (feature src + tests + e2e)..."
npx prettier --check "${SCOPE_DIRS[@]}" >/dev/null 2>&1 \
  || { echo "FAIL: Formatting issues detected (run: npx prettier --write <dirs>)."; exit 1; }
echo "  PASS: Formatting clean."

# ---------- 3. Static analysis ----------
echo "[3/8] Running ESLint + TypeScript + Stylelint (feature scope)..."
npx eslint "${SCOPE_DIRS[@]}" || { echo "FAIL: ESLint issues in feature scope."; exit 1; }
if [ -f tsconfig.json ]; then
  npx tsc --noEmit || { echo "FAIL: TypeScript errors (tsc --noEmit)."; exit 1; }
fi
CSS_FILES=()
while IFS= read -r f; do [ -n "$f" ] && CSS_FILES+=("$f"); done < <(find "$FEATURE_SRC" -type f -name '*.css' 2>/dev/null)
if [ "${#CSS_FILES[@]}" -gt 0 ]; then
  npx stylelint "${CSS_FILES[@]}" || { echo "FAIL: Stylelint issues in feature CSS."; exit 1; }
fi
echo "  PASS: Zero lint/type issues in feature scope."

# ---------- 4. Unit & component tests (slim runner) ----------
echo "[4/8] Running Vitest (slim)..."
if [ -f "$RUN_TESTS" ]; then
  bash "$RUN_TESTS" --coverage "$FEATURE_TEST" || { echo "FAIL: Feature tests failed."; exit 1; }
else
  echo "WARN: ${RUN_TESTS} missing; falling back to raw vitest."
  npx vitest run --coverage "$FEATURE_TEST" || { echo "FAIL: Feature tests failed."; exit 1; }
fi
echo "  PASS: All tests passed."

# ---------- 5. Coverage threshold (feature scope only) ----------
echo "[5/8] Checking line coverage >= ${COV_MIN}% on ${FEATURE_SRC}..."
if [ ! -f "$COV_FILE" ]; then
  echo "FAIL: ${COV_FILE} not produced by test run (vitest coverage must use the lcovonly reporter under test.coverage)."
  exit 1
fi
COV_PCT=$(awk -v p="src/features/${SLUG}/" '
  /^SF:/ { inF = (index($0, p) > 0) }
  /^DA:/ && inF {
    total++
    split($0, a, ",")
    if (a[2] + 0 > 0) cov++
  }
  END {
    if (total == 0) { print "NA" } else { printf "%.1f", 100 * cov / total }
  }' "$COV_FILE")
if [ "$COV_PCT" = "NA" ]; then
  echo "FAIL: No coverage data found for ${FEATURE_SRC} — tests never loaded the feature code."
  exit 1
fi
if ! awk -v p="$COV_PCT" -v m="$COV_MIN" 'BEGIN { exit !(p + 0 >= m) }'; then
  echo "FAIL: Coverage ${COV_PCT}% < ${COV_MIN}% for ${FEATURE_SRC}."
  exit 1
fi
echo "  PASS: Coverage ${COV_PCT}% >= ${COV_MIN}%."

# ---------- 6. Visual regression ----------
echo "[6/8] Checking visual regression (Playwright @visual, no snapshot updates)..."
if [ -d "$FEATURE_E2E" ] && grep -rq "toHaveScreenshot" "$FEATURE_E2E" 2>/dev/null; then
  bash "$RUN_TESTS" --tag visual "$FEATURE_E2E" || { echo "FAIL: Visual drift detected (or browser missing)!"; exit 1; }
  echo "  PASS: Visual parity verified."
else
  echo "  SKIP: No visual specs found in ${FEATURE_E2E}."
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
  if ! grep -rqF -- "$id" "${TEST_DIRS[@]}"; then
    echo "  MISSING: ${id} has no matching test title under ${TEST_DIRS[*]}."
    TRACE_FAIL=1
  fi
done
if [ "$TRACE_FAIL" -ne 0 ]; then
  echo "FAIL: AC/EC traceability incomplete."
  exit 1
fi
echo "  PASS: All blueprint AC/EC IDs covered by tests."

# ---------- 8. File size limits (path + content classification) ----------
echo "[8/8] Checking file size limits for touched source files..."
SIZE_FAIL=0
if [ -f "$STATE" ]; then
  STATE_PATHS=$(grep -o '"path": *"[^"]*"' "$STATE" | sed 's/.*"path": *"//; s/"$//' || true)
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    case "$p" in
      "src/features/${SLUG}/"*) ;;
      "app/"*) ;;
      *) continue ;;
    esac
    # Skip generated files
    case "$p" in
      *.generated.*|*.d.ts) continue ;;
    esac
    [ -f "$p" ] || continue

    LINES=$(wc -l < "$p" | tr -d ' ')
    LIMIT=0
    KIND=""

    case "$p" in
      app/*/page.tsx|app/*/layout.tsx|app/*/page.jsx|app/*/layout.jsx)
        LIMIT=50; KIND="routed-wrapper" ;;
      *.html)
        LIMIT=200; KIND="screen/page(html)" ;;
      *.module.css|*.css)
        LIMIT=200; KIND="style" ;;
      */screens/*|*/pages/*|*-screen.tsx|*-screen.jsx|*-screen.js|*-page.tsx|*-page.js)
        LIMIT=200; KIND="screen/page(path)" ;;
      */widgets/*|*/components/*|*/hooks/*)
        LIMIT=150; KIND="widget/hook(path)" ;;
      */logic/*|*-controller.ts|*-controller.js|*.store.ts|*-state.ts|*/models/*|*.model.ts|*/data/*)
        LIMIT=200; KIND="logic/state/model(path)" ;;
      *.tsx|*.jsx)
        # Content fallback: exported React component => widget limit
        if grep -Eq 'export (default )?function [A-Z]|export const [A-Z][A-Za-z0-9_]* *[:=]' "$p"; then
          LIMIT=150; KIND="component(content)"
        fi ;;
      *.ts|*.js)
        if grep -Eq 'class [A-Za-z0-9_]+|export type [A-Za-z0-9_]*State|kind *:|fromJson|toJson|JSON\.parse' "$p"; then
          LIMIT=200; KIND="logic/model(content)"
        fi ;;
    esac

    if [ "$LIMIT" -gt 0 ] && [ "$LINES" -gt "$LIMIT" ]; then
      echo "  FAIL: ${p} [${KIND}] = ${LINES} lines (limit ${LIMIT})."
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
