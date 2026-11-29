#!/usr/bin/env python3
"""Test for scripts/walkthrough-shots.sh: a failing UI-test run must still restore the simulator's appearance
and text size, print why it failed, and exit non-zero. Uses stub `xcrun`/`xcodebuild`, so no simulator is touched.
"""
import os
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(REPO, "scripts/walkthrough-shots.sh")
failures = []

with tempfile.TemporaryDirectory() as tmp:
    bin_dir, log = os.path.join(tmp, "bin"), os.path.join(tmp, "calls.log")
    os.makedirs(bin_dir)
    with open(os.path.join(bin_dir, "xcrun"), "w") as f:
        f.write(f"""#!/bin/sh
echo "xcrun $*" >> "{log}"
case "$*" in
  "simctl ui iPhone 18 Pro appearance") echo light ;;
  "simctl ui iPhone 18 Pro content_size") echo large ;;
esac
exit 0
""")
    with open(os.path.join(bin_dir, "xcodebuild"), "w") as f:
        f.write(f"""#!/bin/sh
echo "xcodebuild $*" >> "{log}"
echo "error: -[WalkthroughUITests testSteps] : XCTAssertTrue failed - step 0 title"
exit 65
""")
    for tool in ("xcrun", "xcodebuild"):
        os.chmod(os.path.join(bin_dir, tool), 0o755)

    if not os.path.exists(SCRIPT):
        failures.append("scripts/walkthrough-shots.sh does not exist")
    else:
        env = dict(os.environ, PATH=bin_dir + os.pathsep + os.environ["PATH"], SIM="iPhone 18 Pro",
                   APPEARANCE="dark", TEXT="accessibility-extra-large", OUT=os.path.join(tmp, "shots"),
                   RESULT=os.path.join(tmp, "r.xcresult"), LOGS=tmp)
        result = subprocess.run(["bash", SCRIPT], env=env, capture_output=True, text=True, cwd=REPO)
        calls = open(log).read() if os.path.exists(log) else ""
        if result.returncode == 0:
            failures.append("exit 0 although the UI test failed")
        if "XCTAssertTrue failed" not in result.stdout + result.stderr:
            failures.append("the failure reason was not printed")
        tail = calls[calls.rfind("xcodebuild"):]
        if "simctl ui iPhone 18 Pro appearance light" not in tail:
            failures.append("appearance not restored to light after the failed run")
        if "simctl ui iPhone 18 Pro content_size large" not in tail:
            failures.append("text size not restored to large after the failed run")

if failures:
    print("walkthrough-shots test FAILED:\n  " + "\n  ".join(failures))
    sys.exit(1)
print("walkthrough-shots test passed")
