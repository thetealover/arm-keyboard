#!/usr/bin/env python3
"""Tests for the Claude Code setup in .claude/ (run: make hooks-test): hooks, allowlist, screenshot script.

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
    (f"{REPO}/ArmenianKeyboard.XCODEPROJ/project.pbxproj", 2),
    (f"{REPO}/KeyboardExtension/Info.ENTITLEMENTS", 2),
    (f"{REPO}/KeyboardExtension/KeyboardExtension.entitlements", 2),
    (f"{REPO}/Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift", 2),
    (f"{REPO}/KeyboardExtension/Words/words.txt", 2),
    (f"{REPO}/KeyboardExtension/Words/words-LICENSE.txt", 0),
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

# The shared allowlist must stay narrow: no rule may allow arbitrary commands, screen capture or profiling
# without the owner's say (final review: `make *`, `python3 -I scripts/*`, `xcrun devicectl *`, `xcrun xctrace *`).
with open(os.path.join(REPO, ".claude/settings.json")) as f:
    allow = json.load(f)["permissions"]["allow"]
for rule in allow:
    if rule.startswith("Bash(make") and (rule.endswith(" *)") or rule.endswith(":*)")):
        failures.append(f"allowlist: {rule} lets make take -f/--eval/variables")
    if rule.startswith("Bash(python3") and "*" in rule.split(".py", 1)[0]:
        failures.append(f"allowlist: {rule} does not name one script")
    if "xctrace" in rule or rule in ("Bash(xcrun devicectl *)", "Bash(xcodebuild *)"):
        failures.append(f"allowlist: {rule} is broader than the device workflow needs")

# capture.sh must never leave the full screenshot behind, even when cropping fails.
capture = os.path.join(REPO, ".claude/skills/device-screenshot/scripts/capture.sh")
with tempfile.TemporaryDirectory() as tmp:
    fake_bin, out = os.path.join(tmp, "bin"), os.path.join(tmp, "out")
    os.makedirs(fake_bin)
    with open(os.path.join(fake_bin, "xcrun"), "w") as f:
        f.write("""#!/usr/bin/env python3
import json, sys
args = sys.argv[1:]
if "--json-output" in args:
    json.dump({"result": {"devices": [{"hardwareProperties": {"deviceType": "iPhone", "reality": "physical",
        "udid": "FAKE"}, "connectionProperties": {"pairingState": "paired", "tunnelState": "connected"}}]}},
        open(args[args.index("--json-output") + 1], "w"))
elif "--destination" in args:
    open(args[args.index("--destination") + 1], "wb").write(b"fake screenshot")
""")
    with open(os.path.join(fake_bin, "sips"), "w") as f:
        f.write("#!/bin/sh\nexit 1\n")
    for tool in ("xcrun", "sips"):
        os.chmod(os.path.join(fake_bin, tool), 0o755)
    env = dict(os.environ, PATH=fake_bin + os.pathsep + os.environ["PATH"])
    result = subprocess.run([capture, out, "1480", "1000"], env=env, capture_output=True, text=True)
    left = [n for n in os.listdir(out)] if os.path.isdir(out) else []
    if result.returncode == 0:
        failures.append("capture.sh succeeded although cropping failed")
    if any(n.startswith("full-") for n in left):
        failures.append(f"capture.sh left the full screenshot behind: {left}")

if failures:
    print("hook tests FAILED:\n  " + "\n  ".join(failures))
    sys.exit(1)
print("hook tests passed")
