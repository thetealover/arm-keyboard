---
name: change-layout
description: Checklist for adding, moving or changing keys, hold actions, hints or menus on the letters, 123 or #+= pages of the Armenian keyboard.
---
# Change the keyboard layout

The layout is data in `Packages/KeyboardCore/Sources/KeyboardCore/Layout/`; views draw whatever it says. The user picks one of two
letters layouts in the app's Settings; ask the owner which one a letters change is for.

- `Packages/KeyboardCore/Sources/KeyboardCore/Layout/TenColumnLayout.swift`: the default (Android).
- `Packages/KeyboardCore/Sources/KeyboardCore/Layout/ElevenColumnLayout.swift`: the 11-column one.
- `Packages/KeyboardCore/Sources/KeyboardCore/Layout/SharedPages.swift`: the #+= page (shared by both) and the
  10-column 123 page; the 11-column layout has its own 123 page in its file.
- `Packages/KeyboardCore/Sources/KeyboardCore/Layout/KeyBuilders.swift`: the key builders both use.

Work test-first:

1. Write the failing test in
   `Packages/KeyboardCore/Tests/KeyboardCoreTests/Layout/ArmenianLayoutTests.swift` (10 columns, shared pages) or
   `Packages/KeyboardCore/Tests/KeyboardCoreTests/Layout/ElevenColumnLayoutTests.swift`: the row's outputs, the
   key's `longPress` (`.immediate` types at once on hold, `.menu` opens a slide-to-choose strip) and its `hint`.
   Keep key IDs unique per page (`keyIDsAreUniquePerPage`). Tests that apply to every page run over
   `LetterLayout.allCases`.
2. `make test-core` — watch it fail; change the layout file; watch it pass.
3. Width: every page must still fit at every real keyboard width — `everyPageFitsAtRealKeyboardWidths` in
   `Packages/KeyboardCore/Tests/KeyboardCoreTests/Geometry/KeyGeometryTests.swift` covers it; extend it if a row
   gains keys.
4. Owner rules from past changes: one dash and no ellipsis keyboard-wide (`oneDashAndNoEllipsisAcrossTheKeyboard`);
   digits on the 123 page sit under the 10-column letters that hold them; number/symbol keys are the size of
   10-column letter keys.
5. `make snapshots` and look at a few images in `.build/snapshots/` (letters, `letters-11col`, numbers, symbols; phone and
   iPad).
6. Record the change in `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md` (a "Changes from …"
   section) — the spec is the record of what the owner decided.
7. `make lint test`, commit, then the `device-install` skill and ask the owner to check the keys.
