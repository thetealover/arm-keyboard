#!/usr/bin/env python3
"""Export the screenshots a UI-test run attached, named after their attachment names.

Usage: export-shots.py <result.xcresult> <out-dir> [prefix]
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

result, out = sys.argv[1], sys.argv[2]
prefix = sys.argv[3] if len(sys.argv) > 3 else ""
os.makedirs(out, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", result, "--output-path", tmp],
                   check=True, capture_output=True)
    with open(os.path.join(tmp, "manifest.json")) as f:
        manifest = json.load(f)
    count = 0
    for test in manifest:
        for attachment in test.get("attachments", []):
            name = attachment.get("suggestedHumanReadableName", attachment["exportedFileName"])
            if not name.startswith("step"):
                continue  # automatic attachments (failure screenshots, logs)
            base = name.split("_")[0]
            target = os.path.join(out, f"{prefix}{base}.png")
            shutil.copy(os.path.join(tmp, attachment["exportedFileName"]), target)
            count += 1
print(f"{count} screenshots in {out}")
