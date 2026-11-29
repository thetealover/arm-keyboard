#!/usr/bin/env python3
"""Print the UDID of the first paired iPhone that devicectl can reach (cable or Wi-Fi); exit 1 if none."""
import json, subprocess, sys, tempfile, os

with tempfile.TemporaryDirectory() as tmp:
    out = os.path.join(tmp, "devices.json")
    subprocess.run(["xcrun", "devicectl", "list", "devices", "--json-output", out],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    try:
        devices = json.load(open(out))["result"]["devices"]
    except (OSError, KeyError, ValueError):
        devices = []

for d in devices:
    props = d.get("hardwareProperties", {})
    conn = d.get("connectionProperties", {})
    if props.get("deviceType") == "iPhone" and props.get("reality") == "physical" \
            and conn.get("pairingState") == "paired" and conn.get("tunnelState") != "unavailable":
        print(props["udid"])
        sys.exit(0)
print("No paired iPhone is reachable. Unlock it, join the Mac's Wi-Fi, or connect the cable.", file=sys.stderr)
sys.exit(1)
