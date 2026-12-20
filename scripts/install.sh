#!/usr/bin/env bash
set -euo pipefail

# Setup script for the Web Agents Workflow (html / react / nextjs)
# Run from the root of your target web project:
#   Case A (repo already copied/cloned into .agents/):
#     bash .agents/scripts/install.sh
#   Case B (repo cloned elsewhere):
#     bash /path/to/flutter-agents-workflow/scripts/install.sh

if [ ! -f "package.json" ]; then
  echo "FAIL: Run this script from the root of your web project (package.json not found)."
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TARGET_AGENTS="$(pwd)/.agents"

echo "=== Installing Web Agents Workflow ==="

# 1. Copy workflow files into .agents/ if running from an external clone
if [ "$REPO_ROOT" != "$TARGET_AGENTS" ]; then
  mkdir -p "$TARGET_AGENTS"
  for item in GLOBAL_POLICIES.md CONVENTIONS.example.md README.md agents scripts test_driver; do
    if [ -e "${REPO_ROOT}/${item}" ]; then
      rm -rf "${TARGET_AGENTS:?}/${item}"
      cp -R "${REPO_ROOT}/${item}" "${TARGET_AGENTS}/${item}"
    fi
  done
  echo "  [1/4] Copied workflow files to .agents/"
else
  echo "  [1/4] Workflow already inside .agents/"
fi

# 2. Initialize .agents/CONVENTIONS.md from template (non-destructive)
if [ ! -f "${TARGET_AGENTS}/CONVENTIONS.md" ]; then
  cp "${TARGET_AGENTS}/CONVENTIONS.example.md" "${TARGET_AGENTS}/CONVENTIONS.md"
  echo "  [2/4] Created .agents/CONVENTIONS.md (edit it to match your project, <= 100 lines)."
else
  echo "  [2/4] Kept existing .agents/CONVENTIONS.md."
fi

# 3. Initialize perf helper, Vitest config, and Playwright config (non-destructive)
mkdir -p "e2e/perf"
if [ ! -f "e2e/perf/perf-helper.ts" ]; then
  cp "${TARGET_AGENTS}/test_driver/perf_helper.example.ts" "e2e/perf/perf-helper.ts"
  echo "  [3/4] Created e2e/perf/perf-helper.ts for browser performance specs."
else
  echo "  [3/4] Kept existing e2e/perf/perf-helper.ts."
fi
if [ ! -f "vitest.config.ts" ] && [ ! -f "vitest.config.mts" ] && [ ! -f "vitest.config.js" ]; then
  cp "${TARGET_AGENTS}/test_driver/vitest.config.example.ts" "vitest.config.ts"
  echo "  [3/4] Created vitest.config.ts (lcovonly coverage -> coverage/lcov.info)."
else
  echo "  [3/4] Kept existing vitest config (ensure coverage reporter 'lcovonly' under test.coverage)."
fi
if [ ! -f "playwright.config.ts" ]; then
  cp "${TARGET_AGENTS}/test_driver/playwright.config.example.ts" "playwright.config.ts"
  echo "  [3/4] Created playwright.config.ts (visual / perf projects)."
else
  echo "  [3/4] Kept existing playwright.config.ts."
fi

# 4. Ensure scripts are executable and workspace directory exists
chmod +x "${TARGET_AGENTS}/scripts/"*.sh
mkdir -p "${TARGET_AGENTS}/workspace"
echo "  [4/4] Made .agents/scripts/*.sh executable and initialized .agents/workspace/."

echo ""
echo "=== Setup Complete ==="
echo "Next steps:"
echo "  1. Review and customize .agents/CONVENTIONS.md (keep <= 100 lines)."
echo "  2. Ensure these devDependencies exist: typescript, @types/node, vitest, @vitest/coverage-v8, @testing-library/react, @playwright/test, prettier, eslint, stylelint (for CSS)."
echo "  3. Verify vitest.config.* puts coverage under test.coverage with reporter 'lcovonly' (-> coverage/lcov.info) and playwright.config.ts starts your production build."
echo "  4. Install browsers once for visual/perf runs: npx playwright install chromium"
echo "  5. Start your first feature with agents/orchestrator.md."
