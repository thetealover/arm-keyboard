#!/usr/bin/env python3
"""Compare the strings the app's SwiftUI code uses (from the last build's .stringsdata) with
App/Localizable.xcstrings. Fails if a used string is missing or lacks an Armenian (hy) translation."""
import glob, json, os, sys

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
pattern = os.path.expanduser("~/Library/Developer/Xcode/DerivedData/ArmenianKeyboard-*/Build/Intermediates.noindex/"
                             "ArmenianKeyboard.build/*/ArmenianKeyboard.build/Objects-normal/*/*.stringsdata")
used = set()
for path in glob.glob(pattern):
    for entries in json.load(open(path)).get("tables", {}).values():
        used.update(e["key"] for e in entries)
catalog = json.load(open(os.path.join(repo, "App/Localizable.xcstrings")))["strings"]
missing = sorted(used - set(catalog))
untranslated = sorted(k for k in used & set(catalog)
                      if catalog[k].get("localizations", {}).get("hy", {}).get("stringUnit", {}).get("state") != "translated")
unused = sorted(set(catalog) - used)
print(f"used: {len(used)}  missing: {missing}  untranslated(hy): {untranslated}  unused: {unused}")
sys.exit(1 if missing or untranslated or not used else 0)
