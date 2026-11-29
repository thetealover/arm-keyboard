#!/usr/bin/env bash
# Tap through the first-launch walkthrough on a fresh install and save a screenshot per step (make walkthrough-shots).
#
# Settings (environment): SIM (simulator name), WALKTHROUGH_LANG (en, hy), APPEARANCE (light, dark),
# TEXT (content size, e.g. large, accessibility-extra-large); OUT, RESULT, LOGS for paths.
# The simulator's appearance and text size are restored however the run ends; failures print their reason.
set -uo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo"

sim="${SIM:-iPhone 18 Pro}"
lang="${WALKTHROUGH_LANG:-en}"
appearance="${APPEARANCE:-light}"
text="${TEXT:-large}"
out="${OUT:-.build/walkthrough-shots}"
result="${RESULT:-.build/walkthrough.xcresult}"
logs="${LOGS:-.build/logs}"
mkdir -p "$out" "$logs"

xcrun simctl boot "$sim" 2>/dev/null || true
old_appearance="$(xcrun simctl ui "$sim" appearance 2>/dev/null || echo light)"
old_text="$(xcrun simctl ui "$sim" content_size 2>/dev/null || echo large)"
restore() {
    xcrun simctl ui "$sim" appearance "$old_appearance" > /dev/null 2>&1 || true
    xcrun simctl ui "$sim" content_size "$old_text" > /dev/null 2>&1 || true
}
trap restore EXIT

# A fresh install, so the walkthrough shows (removing the app also removes its App Group data).
bundle_id="$(awk -F' = ' '/^BUNDLE_ID_PREFIX/ {print $2}' Config/Identifiers.xcconfig)"
xcrun simctl uninstall "$sim" "$bundle_id" 2>/dev/null || true
xcrun simctl ui "$sim" appearance "$appearance"
xcrun simctl ui "$sim" content_size "$text"

prefix="$(echo "$sim" | tr ' ' '-')-$lang-$appearance-$text-"
for old in "$out/$prefix"step*.png; do [ -e "$old" ] && rm -f "$old"; done
[ -d "$result" ] && rm -r "$result"

status=0
TEST_RUNNER_WALKTHROUGH_LANG="$lang" xcodebuild -project ArmenianKeyboard.xcodeproj -scheme ArmenianKeyboard \
    -derivedDataPath .build/DerivedData test -destination "platform=iOS Simulator,name=$sim" \
    -only-testing:ArmenianKeyboardUITests -resultBundlePath "$result" > "$logs/walkthrough.log" 2>&1 || status=$?
if [ "$status" -ne 0 ]; then
    grep -E "error:|XCTAssert|failed" "$logs/walkthrough.log" | head -20 || true
    echo "UI test failed (exit $status); full log: $logs/walkthrough.log"
fi
if [ -d "$result" ]; then
    python3 -I scripts/export-shots.py "$result" "$out" "$prefix" || status=1
fi
exit "$status"
