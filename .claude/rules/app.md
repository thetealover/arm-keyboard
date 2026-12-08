---
paths:
  - "ArmenianKeyboard/**"
  - "ArmenianKeyboardUITests/**"
---
# Companion app rules

- Every user-facing string goes in `ArmenianKeyboard/Localizable.xcstrings` with an Armenian (`hy`) translation in
  plain reformed orthography; run `make l10n`. iOS system names (Settings paths, "Allow Full Access") stay as iOS
  shows them; `make l10n` fails on a translated Settings path.
- Settings go through `AppSettings` from the environment (`@Environment(AppSettings.self)`); no view creates
  `SharedSettings()`.
- SwiftUI system styles and semantic colours; check light and dark. The accent is the system tint (blue, adapts to
  dark mode and Increase Contrast): use `Color.accentColor` or `.tint`, never a custom colour (owner, 2026-12-08).
  No image assets.
- Status shown to the user is only what the keyboard has recorded ("on when last used"), never a guess.
- Large text and VoiceOver: content scrolls rather than clips; single words (buttons, links, titles) shrink with
  `minimumScaleFactor` rather than split or truncate; decorative views are `accessibilityHidden`.
- Walkthrough controls and titles carry `walkthrough.*` / `home.*` accessibility identifiers for
  `ArmenianKeyboardUITests/WalkthroughUITests.swift`; keep them when changing views.
- After a visual change: `make walkthrough-shots` (also `WALKTHROUGH_LANG=hy`, `APPEARANCE=dark`, and
  `TEXT=accessibility-extra-extra-extra-large SIM="iPhone 17e"`), look at `.build/walkthrough-shots/`, then
  check on device (`device-install` skill).
