---
paths:
  - "ArmenianKeyboard/**"
---
# Companion app rules

- Every user-facing string goes in `ArmenianKeyboard/Localizable.xcstrings` with an Armenian (`hy`) translation in
  plain reformed orthography; run `make l10n`. iOS system names (Settings paths, "Allow Full Access") stay as iOS
  shows them.
- Settings go through `AppSettings` from the environment (`@Environment(AppSettings.self)`); no view creates
  `SharedSettings()`.
- SwiftUI system styles and colours; check light and dark. No image assets.
- Status shown to the user is only what the keyboard has recorded ("on when last used"), never a guess.
