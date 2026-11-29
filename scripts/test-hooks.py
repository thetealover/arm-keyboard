#!/usr/bin/env python3
"""Tests for the Claude Code hooks in .claude/hooks/ (run: make hooks-test).

Feeds each hook the JSON Claude Code sends on stdin and checks the exit code: 2 blocks the edit, 0 allows it.
"""
import json
import os
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLOCK = os.path.join(REPO, ".claude/hooks/block-generated.py")
FORMAT = os.path.join(REPO, ".claude/hooks/format-swift.py")
failures = []


def run(hook, stdin):
    if not os.path.exists(hook):
        return None
    return subprocess.run([sys.executable, "-I", hook], input=stdin, capture_output=True, text=True).returncode


def edit(path):
    return json.dumps({"tool_name": "Edit", "tool_input": {"file_path": path}, "hook_event_name": "PreToolUse"})


def expect(label, actual, wanted):
    if actual != wanted:
        failures.append(f"{label}: exit {actual}, expected {wanted}")


for path, wanted in [
    (f"{REPO}/ArmenianKeyboard.xcodeproj/project.pbxproj", 2),
    (f"{REPO}/KeyboardExtension/KeyboardExtension.entitlements", 2),
    (f"{REPO}/Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift", 2),
    (f"{REPO}/project.yml", 0),
    (f"{REPO}/KeyboardExtension/Keys/KeyboardView.swift", 0),
]:
    expect(f"block {os.path.relpath(path, REPO)}", run(BLOCK, edit(path)), wanted)
expect("block on malformed input", run(BLOCK, "not json"), 0)

with tempfile.TemporaryDirectory() as tmp:
    messy = os.path.join(tmp, "Messy.swift")
    with open(messy, "w") as f:
        f.write("func f(){\nreturn\n}\n")
    expect("format exit", run(FORMAT, edit(messy)), 0)
    with open(messy) as f:
        if f.read() == "func f(){\nreturn\n}\n":
            failures.append("format: Messy.swift was not reformatted")

    generated = os.path.join(tmp, "EmojiData.swift")
    with open(generated, "w") as f:
        f.write("func g(){\n}\n")
    expect("format skips EmojiData.swift", run(FORMAT, edit(generated)), 0)
    with open(generated) as f:
        if f.read() != "func g(){\n}\n":
            failures.append("format: EmojiData.swift was modified")
expect("format on malformed input", run(FORMAT, "not json"), 0)

if failures:
    print("hook tests FAILED:\n  " + "\n  ".join(failures))
    sys.exit(1)
print("hook tests passed")
