#!/usr/bin/env python3
"""Compare the strings the app's SwiftUI code uses (from the last build's .stringsdata) with
ArmenianKeyboard/Localizable.xcstrings. Fails if a used string is missing or lacks an Armenian (hy) translation."""
import glob, json, os, sys

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# `make` builds into .build/DerivedData; plain Xcode builds go to ~/Library/Developer/Xcode/DerivedData.
patterns = [os.path.join(repo, ".build/DerivedData"),
            os.path.expanduser("~/Library/Developer/Xcode/DerivedData/ArmenianKeyboard-*")]
# Only the simulator build that `make l10n` has just made; a stale device build would still list old strings.
suffix = "Build/Intermediates.noindex/ArmenianKeyboard.build/Debug-iphonesimulator/ArmenianKeyboard.build/Objects-normal/*/*.stringsdata"
paths = next((found for base in patterns if (found := glob.glob(os.path.join(base, suffix)))), [])
used = set()
for path in paths:
    for entries in json.load(open(path)).get("tables", {}).values():
        used.update(e["key"] for e in entries)
catalog = json.load(open(os.path.join(repo, "ArmenianKeyboard/Localizable.xcstrings")))["strings"]
missing = sorted(used - set(catalog))
untranslated = sorted(k for k in used & set(catalog)
                      if catalog[k].get("localizations", {}).get("hy", {}).get("stringUnit", {}).get("state") != "translated")
unused = sorted(set(catalog) - used)
print(f"used: {len(used)}  missing: {missing}  untranslated(hy): {untranslated}  unused: {unused}")
sys.exit(1 if missing or untranslated or not used else 0)
