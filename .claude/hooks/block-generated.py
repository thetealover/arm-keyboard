#!/usr/bin/env python3
"""PreToolUse hook (Edit|Write): refuse edits to generated files. Exit 2 blocks the edit; stderr tells Claude why.

Generated: the Xcode project and entitlements (from project.yml via `make generate`) and EmojiData.swift (from
Tools/emoji/generate.py). Malformed input never blocks.
"""
import json
import sys

try:
    path = json.load(sys.stdin).get("tool_input", {}).get("file_path", "") or ""
except (ValueError, AttributeError):
    sys.exit(0)

if ".xcodeproj/" in path or path.endswith(".entitlements"):
    print(f"{path} is generated from project.yml: edit project.yml and run `make generate`.", file=sys.stderr)
    sys.exit(2)
if path.endswith("/EmojiData.swift"):
    print(f"{path} is generated: change Tools/emoji/generate.py and run it (regenerate-emoji skill).",
          file=sys.stderr)
    sys.exit(2)
sys.exit(0)
