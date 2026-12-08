---
paths:
  - "Packages/KeyboardCore/**"
---
# KeyboardCore rules

- Foundation and CoreGraphics only — no UIKit, SwiftUI or Observation. `@MainActor` is allowed where the host
  text field is involved (`TextProxy`, `KeyboardSession`).
- Test first with Swift Testing (`import Testing`, `@Test`, `#expect`); tests mirror the source folders. Run
  `make test-core`.
- Public API changes are deliberate: the extension and app depend on them. Note them in the plan's Interfaces block.
- `Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift` is generated; change `Tools/emoji/generate.py` and regenerate (`regenerate-emoji` skill).
- The layout is data (`Packages/KeyboardCore/Sources/KeyboardCore/Layout/`: two letters layouts behind `KeyboardLayout`,
  123 pages, the shared #+= page); for key changes follow the `change-layout` skill.
- No timestamps of typing; recency is a counter (`Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiMemory.swift`,
  `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/LearnedWords.swift`).
  The only stored date is when the keyboard last appeared (`SharedSettings.recordKeyboardSeen`, for the app's
  Setup status).
