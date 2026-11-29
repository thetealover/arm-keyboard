#!/usr/bin/env python3
"""Named functions where the keyboard's main thread spent the most samples (≈ ms), inclusive.

Usage: hotspots.py <time-profile.xml> [count]
Unsymbolicated frames (0x…) are skipped. Our own code shows by name (e.g. KeyboardView.drawOverlay()).
"""
import collections
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trace_rows import keyboard_main_thread_samples  # noqa: E402

count = int(sys.argv[2]) if len(sys.argv) > 2 else 20
inclusive = collections.Counter()
total = 0
for _, frames in keyboard_main_thread_samples(sys.argv[1]):
    total += 1
    for name in set(frames):
        if name and not name.startswith("0x"):
            inclusive[name] += 1
print(f"{total} main-thread samples")
for name, samples in inclusive.most_common(count):
    print(f"{samples:6}  {name[:110]}")
