#!/usr/bin/env bash
# Runs the keyboard extension's TouchTracker tests on the host (no simulator needed).
# Builds a throwaway SwiftPM package that compiles Keyboard/TouchTracker.swift together with
# KeyboardTests/*.swift against Packages/KeyboardCore. Kept under .build/ (git-ignored) so reruns are incremental.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
pkg="$repo/.build/tracker-harness"
tests="$pkg/Tests/TrackerTests"
rm -rf "$tests"
mkdir -p "$tests"
cat > "$pkg/Package.swift" <<SWIFT
// swift-tools-version: 5.10
import PackageDescription
let package = Package(
    name: "TrackerHarness",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "$repo/Packages/KeyboardCore")],
    targets: [.testTarget(name: "TrackerTests",
                          dependencies: [.product(name: "KeyboardCore", package: "KeyboardCore")],
                          path: "Tests/TrackerTests")]
)
SWIFT
ln -s "$repo/Keyboard/TouchTracker.swift" "$tests/TouchTracker.swift"
for f in "$repo"/KeyboardTests/*.swift; do ln -s "$f" "$tests/$(basename "$f")"; done
swift test --package-path "$pkg"
