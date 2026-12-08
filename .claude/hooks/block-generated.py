#!/usr/bin/env python3
"""PreToolUse hook (Edit|Write): refuse edits to generated files. Exit 2 blocks the edit; stderr tells Claude why.

Generated: the Xcode project and entitlements (from project.yml via `make generate`), EmojiData.swift (from
Tools/emoji/generate.py) and the keyboard's word list, KeyboardExtension/Words/words.txt (from Tools/words/generate.py
via `make words`). Malformed input never blocks.
"""
import json
import sys

try:
    path = json.load(sys.stdin).get("tool_input", {}).get("file_path", "") or ""
except (ValueError, AttributeError):
    sys.exit(0)

lowered = path.lower()  # macOS file systems are case-insensitive
if ".xcodeproj/" in lowered or lowered.endswith(".entitlements"):
    print(f"{path} is generated from project.yml: edit project.yml and run `make generate`.", file=sys.stderr)
    sys.exit(2)
if lowered.endswith("/emojidata.swift"):
    print(f"{path} is generated: change Tools/emoji/generate.py and run it (regenerate-emoji skill).",
          file=sys.stderr)
    sys.exit(2)
if lowered.endswith("/keyboardextension/words/words.txt"):
    print(f"{path} is generated: change Tools/words/generate.py and run `make words` (regenerate-words skill).",
          file=sys.stderr)
    sys.exit(2)
sys.exit(0)
