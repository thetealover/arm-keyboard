#!/usr/bin/env python3
"""Check that a built ArmenianKeyboard.app still carries a correctly configured keyboard extension.

Usage: check-bundle.py <path to ArmenianKeyboard.app>
Exits 1 listing every mismatch. Guards against project.yml changes that build fine but drop or break the
extension (the keyboard would vanish from Settings) or change the identifiers (the owner would lose settings).
"""
import os, plistlib, sys

APP_ID = "dev.armphonetic.k1b9daa00"
EXTENSION_ID = APP_ID + ".keyboard"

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

if problems:
    print("bundle check FAILED:\n  " + "\n  ".join(problems))
    sys.exit(1)
print("bundle check passed: app and keyboard extension intact")
