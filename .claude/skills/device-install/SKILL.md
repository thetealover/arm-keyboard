---
name: device-install
description: Build and install the app and keyboard on the owner's iPhone (cable or Wi-Fi), and get the new keyboard build loaded — use after any change the owner should try on the device.
---
# Install on the owner's iPhone

1. `make device`. It finds the paired iPhone (`scripts/device-udid.py`), builds with the team from
   `Config/Identifiers.xcconfig`, and installs. Over Wi-Fi this works when the phone is paired (it is), on the same
   network as the Mac, and unlocked.
2. Tell the owner to switch away from the keyboard and back with the globe key: iOS keeps the old extension
   running until then. Installing also closes our keyboard, so iOS shows another one until they switch back.
3. Then say exactly what to check, as a short numbered list.

When it fails:
- "No paired iPhone is reachable" / device "unavailable": ask the owner to unlock the phone, join the Mac's
  Wi-Fi, or plug in the cable once. Don't retry in a loop.
- A keychain password prompt or signing/certificate errors: stop and ask the owner. Never try to work around the
  keychain or signing.
- "invalid code signature / profile not trusted" on launch: the owner trusts the developer in
  Settings › General › VPN & Device Management.
- Free signing expires after 7 days; `make device` again renews it.
