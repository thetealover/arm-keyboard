#!/usr/bin/env python3
"""Compare the strings the app's SwiftUI code uses (from the last build's .stringsdata) with
ArmenianKeyboard/Localizable.xcstrings. Fails if a used string is missing or lacks an Armenian (hy) translation,
or if a Settings path (`… › …`) is translated: iOS has no Armenian interface, so paths stay as iOS shows them.

L10N_DERIVED, L10N_SOURCES and L10N_CATALOG override the paths (for scripts/test-check-localization.py).
"""
import glob, json, os, sys

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# `make` builds into .build/DerivedData; plain Xcode builds go to ~/Library/Developer/Xcode/DerivedData.
patterns = ([os.environ["L10N_DERIVED"]] if "L10N_DERIVED" in os.environ else
            [os.path.join(repo, ".build/DerivedData"),
             os.path.expanduser("~/Library/Developer/Xcode/DerivedData/ArmenianKeyboard-*")])
sources = os.environ.get("L10N_SOURCES", os.path.join(repo, "ArmenianKeyboard"))
catalog_path = os.environ.get("L10N_CATALOG", os.path.join(repo, "ArmenianKeyboard/Localizable.xcstrings"))

# Only the simulator build that `make l10n` has just made; a stale device build would still list old strings.
suffix = "Build/Intermediates.noindex/ArmenianKeyboard.build/Debug-iphonesimulator/ArmenianKeyboard.build/Objects-normal/*/*.stringsdata"
paths = next((found for base in patterns if (found := glob.glob(os.path.join(base, suffix)))), [])
# The build folder keeps the strings of deleted files until a clean build: count only files that still exist.
existing = {os.path.splitext(name)[0] for _, _, names in os.walk(sources) for name in names if name.endswith(".swift")}
used = set()
for path in paths:
    if os.path.splitext(os.path.basename(path))[0] not in existing:
        continue
    for entries in json.load(open(path)).get("tables", {}).values():
        used.update(e["key"] for e in entries)
catalog = json.load(open(catalog_path))["strings"]


def hy(key):
    return catalog[key].get("localizations", {}).get("hy", {}).get("stringUnit", {})


missing = sorted(used - set(catalog))
untranslated = sorted(k for k in used & set(catalog) if hy(k).get("state") != "translated")
translated_paths = sorted(k for k in used & set(catalog) if "›" in k and hy(k).get("value") != k)
unused = sorted(set(catalog) - used)
print(f"used: {len(used)}  missing: {missing}  untranslated(hy): {untranslated}  unused: {unused}")
if translated_paths:
    print(f"Settings path translated (keep it as iOS shows it): {translated_paths}")
sys.exit(1 if missing or untranslated or translated_paths or not used else 0)
