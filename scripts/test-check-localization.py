#!/usr/bin/env python3
"""Test for scripts/check-localization.py, on a made-up build folder (run: make hooks-test).

1. Strings recorded for a source file that no longer exists are ignored (the build folder keeps them until a clean).
2. A Settings path (`… › …`) stays as iOS shows it in Armenian: iOS has no Armenian interface.
"""
import json
import os
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(REPO, "scripts/check-localization.py")
OBJECTS = "Build/Intermediates.noindex/ArmenianKeyboard.build/Debug-iphonesimulator/ArmenianKeyboard.build/Objects-normal/arm64"
failures = []


def entry(hy):
    return {"localizations": {"hy": {"stringUnit": {"state": "translated", "value": hy}}}}


def run(tmp, catalog, stringsdata):
    derived, sources = os.path.join(tmp, "derived"), os.path.join(tmp, "src")
    os.makedirs(os.path.join(derived, OBJECTS), exist_ok=True)
    os.makedirs(sources, exist_ok=True)
    open(os.path.join(sources, "Live.swift"), "w").close()  # Gone.swift was deleted
    for name, keys in stringsdata.items():
        with open(os.path.join(derived, OBJECTS, f"{name}.stringsdata"), "w") as f:
            json.dump({"tables": {"Localizable": [{"key": k} for k in keys]}}, f)
    path = os.path.join(tmp, "Localizable.xcstrings")
    with open(path, "w") as f:
        json.dump({"strings": catalog}, f)
    env = dict(os.environ, L10N_DERIVED=derived, L10N_SOURCES=sources, L10N_CATALOG=path)
    return subprocess.run([sys.executable, "-I", SCRIPT], env=env, capture_output=True, text=True)


with tempfile.TemporaryDirectory() as tmp:
    result = run(os.path.join(tmp, "a"), {"Hello": entry("Բարև")}, {"Live": ["Hello"], "Gone": ["Old string"]})
    if result.returncode != 0:
        failures.append(f"a deleted file's strings were counted: {result.stdout.strip()}")

    path = "Settings › Keyboards"
    result = run(os.path.join(tmp, "b"), {path: entry("Կարգավորումներ › Ստեղնաշարեր")}, {"Live": [path]})
    if result.returncode == 0 or "path" not in result.stdout:
        failures.append(f"a translated Settings path passed: {result.stdout.strip()}")

    result = run(os.path.join(tmp, "c"), {path: entry(path)}, {"Live": [path]})
    if result.returncode != 0:
        failures.append(f"a Settings path kept as iOS shows it failed: {result.stdout.strip()}")

if failures:
    print("check-localization test FAILED:\n  " + "\n  ".join(failures))
    sys.exit(1)
print("check-localization test passed")
