#!/usr/bin/env python3
"""Compare two folders of PNGs pixel for pixel (decoded with macOS `sips`). Exit 1 on any difference.

Usage: compare-images.py <before-dir> <after-dir>
"""
import os
import subprocess
import sys
import tempfile

before, after = sys.argv[1], sys.argv[2]
names = sorted(n for n in os.listdir(before) if n.endswith(".png"))
if sorted(n for n in os.listdir(after) if n.endswith(".png")) != names:
    print("different sets of images")
    sys.exit(1)


def pixels(path, tmp):
    out = os.path.join(tmp, "x.bmp")
    subprocess.run(["sips", "-s", "format", "bmp", path, "--out", out], check=True, capture_output=True)
    with open(out, "rb") as f:
        return f.read()


changed = []
with tempfile.TemporaryDirectory() as tmp:
    for n in names:
        a, b = os.path.join(before, n), os.path.join(after, n)
        with open(a, "rb") as fa, open(b, "rb") as fb:
            same_bytes = fa.read() == fb.read()
        if not same_bytes and pixels(a, tmp) != pixels(b, tmp):
            changed.append(n)
print(f"{len(names) - len(changed)}/{len(names)} identical" + (": changed " + ", ".join(changed) if changed else ""))
sys.exit(1 if changed else 0)
