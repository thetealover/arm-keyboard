#!/usr/bin/env python3
"""Check that a built ArmenianKeyboard.app still carries a correctly configured keyboard extension.

Usage: check-bundle.py <path to ArmenianKeyboard.app> [<build intermediates dir>]
With the intermediates dir (…/Intermediates.noindex/ArmenianKeyboard.build/Debug-iphonesimulator), the
expanded entitlements of both targets are checked too.
Exits 1 listing every mismatch. Guards against project.yml changes that build fine but drop or break the
extension (the keyboard would vanish from Settings) or change the identifiers (the owner would lose settings).
"""
import os, plistlib, sys

APP_ID = "dev.armphonetic.k1b9daa00"
EXTENSION_ID = APP_ID + ".keyboard"
APP_GROUP = "group." + APP_ID
TEAM = "6MHVYY8X2K"
NAME = "ABoard"  # owner, 2026-12-08: the name under the icon, in Settings and in the keyboard list

app = sys.argv[1]
problems = []

def load(path):
    try:
        with open(path, "rb") as f:
            return plistlib.load(f)
    except OSError:
        problems.append(f"missing {os.path.relpath(path, os.path.dirname(app))}")
        return {}

app_info = load(os.path.join(app, "Info.plist"))
ext_info = load(os.path.join(app, "PlugIns/KeyboardExtension.appex/Info.plist"))
ext = ext_info.get("NSExtension", {})

def expect(label, actual, wanted):
    if actual != wanted:
        problems.append(f"{label}: {actual!r}, expected {wanted!r}")

expect("app CFBundleIdentifier", app_info.get("CFBundleIdentifier"), APP_ID)
expect("extension CFBundleIdentifier", ext_info.get("CFBundleIdentifier"), EXTENSION_ID)
expect("NSExtensionPointIdentifier", ext.get("NSExtensionPointIdentifier"), "com.apple.keyboard-service")
if not str(ext.get("NSExtensionPrincipalClass", "")).endswith(".KeyboardViewController"):
    problems.append(f"NSExtensionPrincipalClass: {ext.get('NSExtensionPrincipalClass')!r}")
expect("PrimaryLanguage", ext.get("NSExtensionAttributes", {}).get("PrimaryLanguage"), "hy")
expect("RequestsOpenAccess", ext.get("NSExtensionAttributes", {}).get("RequestsOpenAccess"), True)

expect("app CFBundleDisplayName", app_info.get("CFBundleDisplayName"), NAME)
expect("extension CFBundleDisplayName", ext_info.get("CFBundleDisplayName"), NAME)

expect("app AppGroupIdentifier", app_info.get("AppGroupIdentifier"), APP_GROUP)
expect("extension AppGroupIdentifier", ext_info.get("AppGroupIdentifier"), APP_GROUP)

if len(sys.argv) > 2:
    intermediates = sys.argv[2]
    for target, bundle_id in [("ArmenianKeyboard.build/ArmenianKeyboard.app", APP_ID),
                              ("KeyboardExtension.build/KeyboardExtension.appex", EXTENSION_ID)]:
        ent = load(os.path.join(intermediates, target + "-Simulated.xcent"))
        expect(f"{bundle_id} application-identifier", ent.get("application-identifier"), f"{TEAM}.{bundle_id}")
        expect(f"{bundle_id} application-groups", ent.get("com.apple.security.application-groups"), [APP_GROUP])

if problems:
    print("bundle check FAILED:\n  " + "\n  ".join(problems))
    sys.exit(1)
print("bundle check passed: app and keyboard extension intact")
