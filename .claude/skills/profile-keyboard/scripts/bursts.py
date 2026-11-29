#!/usr/bin/env python3
"""Main-thread busy bursts of the keyboard extension in a Time Profiler export.

Usage: bursts.py <time-profile.xml>
A burst is a run of ~1 ms samples with gaps under 2.5 ms: roughly one stretch of main-thread work, e.g. handling
one touch. Budget (iPhone 15 Pro): median ≤ 2 ms typing, ≤ 5 ms on the emoji page, none over 16 ms.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trace_rows import keyboard_main_thread_samples  # noqa: E402

times = sorted(t for t, _ in keyboard_main_thread_samples(sys.argv[1]))
if not times:
    print("no keyboard main-thread samples: was the keyboard on screen and in use while recording?")
    sys.exit(1)

bursts, start, previous = [], times[0], times[0]
for t in times[1:]:
    if t - previous > 2.5:
        bursts.append(previous - start + 1)
        start = t
    previous = t
bursts.append(previous - start + 1)
bursts.sort()
n = len(bursts)


def pct(p):
    return round(bursts[min(n - 1, int(n * p))], 1)


print(f"busy {len(times)} ms in {n} bursts | median {pct(0.5)} ms, p90 {pct(0.9)}, p99 {pct(0.99)}, "
      f"max {round(bursts[-1], 1)} | over 8 ms: {sum(b > 8 for b in bursts)}, over 16 ms: {sum(b > 16 for b in bursts)}")
