---
name: change-layout
description: Checklist for adding, moving or changing keys, hold actions, hints or menus on the letters, 123 or #+= pages of the Armenian keyboard.
---
# Change the keyboard layout

The layout is data in `Packages/KeyboardCore/Sources/KeyboardCore/Layout/ArmenianLayout.swift`; views draw
whatever it says. Work test-first:

1. Write the failing test in
   `Packages/KeyboardCore/Tests/KeyboardCoreTests/Layout/ArmenianLayoutTests.swift`: the row's outputs, the key's
   `longPress` (`.immediate` types at once on hold, `.menu` opens a slide-to-choose strip) and its `hint`.
   Keep key IDs unique per page (`keyIDsAreUniquePerPage`).
2. `make test-core` — watch it fail; change the layout file; watch it pass.
3. Width: every page must still fit at every real keyboard width — `everyPageFitsAtRealKeyboardWidths` in
   `Packages/KeyboardCore/Tests/KeyboardCoreTests/Geometry/KeyGeometryTests.swift` covers it; extend it if a row
   gains keys.
4. Owner rules from past changes: one dash and one ellipsis keyboard-wide (`oneDashAndOneEllipsisAcrossTheKeyboard`);
   digits on the 123 page sit under the letters that hold them; number/symbol keys are letter-sized.
5. `make snapshots` and look at a few images in `.build/snapshots/` (letters, numbers, symbols; phone and iPad).
6. Record the change in `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md` (a "Changes from …"
   section) — the spec is the record of what the owner decided.
7. `make lint test`, commit, then the `device-install` skill and ask the owner to check the keys.
