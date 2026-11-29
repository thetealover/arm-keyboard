---
name: regenerate-emoji
description: Update the emoji page's data when Unicode publishes a new emoji release or Apple ships new emoji in iOS — regenerates EmojiData.swift and extends the iOS-version table.
---
# Regenerate the emoji data

1. Download the release's `emoji-test.txt` from https://unicode.org/Public/emoji/latest/emoji-test.txt into
   `Tools/emoji/emoji-test.txt` (check the `# Version:` line; use a final release, not a draft).
2. `python3 -I Tools/emoji/generate.py` — rewrites
   `Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift`. Never edit that file by hand.
3. Only when Apple has shipped the new emoji: add a row to `EmojiCatalog.maxEmojiVersion` in
   `Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiCatalog.swift`, from Apple's release notes or
   Emojipedia's Apple changelog for that iOS version (Apple ships emoji in x.4 releases). Add the matching
   assertion to `newerEmojiAreHiddenOnOlderIOS`.
4. Look at placement: new emoji in Unicode's "heart" or "sky & weather" subgroups move with the overrides in
   `Tools/emoji/generate.py`; adjust the override table if Apple places something elsewhere.
5. `make test`, then the `device-install` skill and a look at the new emoji on the device.
