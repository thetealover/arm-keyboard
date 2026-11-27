#!/usr/bin/env bash
# Core package tests, then the host-run TouchTracker tests. Stops at the first failure.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
swift test --package-path "$repo/Packages/KeyboardCore"
"$repo/scripts/test-tracker.sh"
