#!/usr/bin/env bash
# Record 30 s of Time Profiler on the paired iPhone and export the time-profile table.
# Usage: record.sh <output-dir> [seconds]   (writes <output-dir>/keyboard.trace and time-profile.xml)
set -euo pipefail
out="$1"; seconds="${2:-30}"
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
device="$(python3 -I "$repo/scripts/device-udid.py")"
mkdir -p "$out"
rm -rf "$out/keyboard.trace"
xcrun xctrace record --template 'Time Profiler' --device "$device" --all-processes \
    --time-limit "${seconds}s" --output "$out/keyboard.trace" > /dev/null
xcrun xctrace export --input "$out/keyboard.trace" \
    --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > "$out/time-profile.xml"
echo "$out/time-profile.xml"
