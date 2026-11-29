#!/usr/bin/env python3
"""PostToolUse hook (Edit|Write): run swift-format on an edited Swift file, using the repository's .swift-format.

Never fails the edit: formatter problems are reported on stderr and the hook exits 0. Skips EmojiData.swift.
"""
import json
import os
import subprocess
import sys

try:
    path = json.load(sys.stdin).get("tool_input", {}).get("file_path", "") or ""
except (ValueError, AttributeError):
    sys.exit(0)

if path.endswith(".swift") and os.path.basename(path) != "EmojiData.swift" and os.path.isfile(path):
    result = subprocess.run(["xcrun", "swift-format", "format", "--in-place", path], capture_output=True, text=True)
    if result.returncode != 0:
        print(f"swift-format could not format {path}: {result.stderr.strip()[:300]}", file=sys.stderr)
sys.exit(0)
