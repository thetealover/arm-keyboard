#!/usr/bin/env python3
"""Check that every repository path a document names in backticks exists.

Usage: check-doc-paths.py <file.md> [...]
A backtick span counts as a path when it has no spaces, globs or variables and either contains a "/" or ends in a
known source extension. URLs and `make` targets are ignored. Exits 1 listing missing paths.
"""
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXTENSIONS = (".swift", ".md", ".yml", ".py", ".sh", ".xcconfig", ".plist", ".json", ".xcstrings", ".entitlements")
SPAN = re.compile(r"`([^`\n]+)`")

missing = []
for doc in sys.argv[1:]:
    text = open(doc, encoding="utf-8").read()
    for span in SPAN.findall(text):
        candidate = span.strip()
        if any(ch in candidate for ch in " *$<>{}|()") or "://" in candidate:
            continue
        if "/" not in candidate and (not candidate.endswith(EXTENSIONS) or candidate.startswith(".")):
            continue  # not a path, or a bare extension such as `.entitlements`
        if candidate.startswith(("/", "~")):
            continue
        if not os.path.exists(os.path.join(REPO, candidate.rstrip("/"))):
            missing.append(f"{doc}: `{candidate}`")

if missing:
    print("missing paths:\n  " + "\n  ".join(missing))
    sys.exit(1)
print(f"doc paths ok ({len(sys.argv) - 1} files)")
