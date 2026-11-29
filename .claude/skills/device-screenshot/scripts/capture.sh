#!/usr/bin/env bash
# Capture the owner's iPhone screen, keep only a horizontal band (the keyboard), and delete the full image at once.
# Usage: capture.sh <out-dir> <offset-px> <height-px>   (pixels from the top on a 1179x2556 iPhone 15 Pro screen)
# Prints the cropped file's path after checking its height, so nothing else on screen is ever looked at.
set -euo pipefail
out="$1"; offset="$2"; height="$3"
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
device="$(python3 -I "$repo/scripts/device-udid.py")"
mkdir -p "$out"
full="$out/full-$$.png"; crop="$out/keyboard-$$.png"
trap 'rm -f "$full"' EXIT   # the full screenshot never outlives this script, whatever fails
xcrun devicectl device capture screenshot --device "$device" --destination "$full" -q > /dev/null
sips --cropOffset "$offset" 0 -c "$height" 1179 "$full" --out "$crop" > /dev/null
rm -f "$full"
got="$(sips -g pixelHeight "$crop" | awk '/pixelHeight/ {print $2}')"
if [ "$got" != "$height" ]; then rm -f "$crop"; echo "crop failed (got $got px); nothing kept" >&2; exit 1; fi
echo "$crop"
