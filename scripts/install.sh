#!/usr/bin/env bash
set -euo pipefail

# Setup script for Flutter Agents Workflow
# Run from the root of your target Flutter project:
#   Case A (repo already copied/cloned into .agents/):
#     bash .agents/scripts/install.sh
#   Case B (repo cloned elsewhere):
#     bash /path/to/flutter-agents-workflow/scripts/install.sh

if [ ! -f "pubspec.yaml" ]; then
  echo "FAIL: Run this script from the root of your Flutter project (pubspec.yaml not found)."
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TARGET_AGENTS="$(pwd)/.agents"

echo "=== Installing Flutter Agents Workflow ==="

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

# 3. Initialize test_driver/perf_driver.dart at project root (non-destructive)
if [ ! -f "test_driver/perf_driver.dart" ]; then
  mkdir -p "test_driver"
  cp "${TARGET_AGENTS}/test_driver/perf_driver.example.dart" "test_driver/perf_driver.dart"
  echo "  [3/4] Created test_driver/perf_driver.dart for profile-mode runtime perf tests."
else
  echo "  [3/4] Kept existing test_driver/perf_driver.dart."
fi

# 4. Ensure scripts are executable and workspace directory exists
chmod +x "${TARGET_AGENTS}/scripts/"*.sh
mkdir -p "${TARGET_AGENTS}/workspace"
echo "  [4/4] Made .agents/scripts/*.sh executable and initialized .agents/workspace/."

echo ""
echo "=== Setup Complete ==="
echo "Next steps:"
echo "  1. Review and customize .agents/CONVENTIONS.md (keep <= 100 lines)."
echo "  2. Ensure 'integration_test' (sdk: flutter) is in pubspec.yaml dev_dependencies if using --perf."
echo "  3. Start your first feature with agents/orchestrator.md."
