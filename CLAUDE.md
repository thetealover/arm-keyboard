# arm-keyboard

An iOS/iPadOS system keyboard with an Armenian phonetic layout, plus a SwiftUI companion app that walks through
enabling it. Owner's iPhone 15 Pro is the reference device. Read `docs/architecture.md` before changing structure.

## Layout of the repository

- `Packages/KeyboardCore/` — all logic, UIKit-free, tested with `swift test`
- `KeyboardExtension/` — the keyboard (UIKit): drawn keys, emoji page, controller, feedback
- `KeyboardExtensionTests/` — simulator tests: rendering at every size, touch re-entrancy
- `ArmenianKeyboardUITests/` — UI test that taps through the walkthrough to Home
- `ArmenianKeyboard/` — the app (SwiftUI): walkthrough, home, settings, `ArmenianKeyboard/Localizable.xcstrings`
- `Config/Identifiers.xcconfig` — bundle IDs, App Group, team, defined once (`scripts/check-bundle.py` keeps its
  own copy on purpose, to catch an accidental change)
- `Tools/emoji/`, `Tools/words/` — the emoji data and word list generators; `scripts/` — checks and helpers the
  Makefile runs
- `.claude/` — rules per folder, skills, and hooks that block edits to generated files and format Swift
- `project.yml` — XcodeGen spec; the Xcode project is generated from it
- `docs/decisions/` — why things are the way they are; `docs/superpowers/` — specs and plans

## Commands

Always use the Makefile (`make help` lists everything):

- `make test` — core tests, then simulator tests. Run after every change.
- `make build` — simulator build; fails on any warning from our sources.
- `make lint` — swift-format check (`make format` fixes it).
- `make l10n` — every app string has an Armenian translation.
- `make check-bundle` — the built app still carries the keyboard extension with today's identifiers.
- `make snapshots` — keyboard renders in `.build/snapshots/`; compare with `scripts/compare-images.py`.
- `make walkthrough-shots` — the app's UI test (`ArmenianKeyboardUITests/`, own `Walkthrough` scheme so Cmd-U
  skips it) on a fresh install, one screenshot per step plus Home in `.build/walkthrough-shots/`.
  `WALKTHROUGH_LANG=hy`, `APPEARANCE=dark`, `TEXT=accessibility-extra-extra-extra-large`, `SIM=…`.
- `make hooks-test` — tests for `.claude/` hooks, the scripts in `scripts/` and the word list generator.
- `make words` — regenerate the keyboard's word list (downloads Armenian Wikipedia once). Use the `regenerate-words`
  skill.
- `make device` — install on the owner's iPhone (cable or same Wi-Fi). Use the `device-install` skill.

## Hard rules

- No third-party dependencies in any target. No network code. No `print`, `os_log`, `Logger`.
- Nothing typed is stored, except the capped emoji memory and learned words
  (`docs/decisions/0007-emoji-memory-on-device-session-fallback.md`, `docs/decisions/0010-learned-words.md`).
- Public iOS APIs only. iOS 17 minimum. Swift 6 language mode, zero warnings.
- `KeyboardCore` imports Foundation and CoreGraphics only.
- Everything except haptics must work with Full Access off.
- Never hand-edit generated files: `ArmenianKeyboard.xcodeproj`, `*.entitlements` (both from `project.yml`),
  `Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift` (from `Tools/emoji/generate.py`),
  `KeyboardExtension/Words/words.txt` (from `Tools/words/generate.py` via `make words`).
- Never change identifiers in `Config/Identifiers.xcconfig` without the owner: it makes iOS treat the app as new.
- Don't capture or view the owner's screen yourself. If a screenshot would help, ask the owner to run
  `/device-screenshot` (it captures only the keyboard band).

## How work is done here

- Test first: write the failing test, watch it fail, then implement. Core logic gets `swift test` coverage;
  UIKit behaviour gets a simulator test when it can; feel is checked on the owner's device.
- Behaviour changes go into the relevant spec in `docs/superpowers/specs/` ("Changes from …" sections), and
  lasting decisions into `docs/decisions/`.
- Commit each finished step with a conventional-commit message. Push to `origin main` when a piece of work is done.
- Speed matters: no touch-path work over 8 ms on the iPhone 15 Pro. Measure with the `profile-keyboard` skill.

## The owner

A Java backend engineer; this is their first iOS project. Explain iOS/Swift choices briefly, with Java analogies
where they help, and let the owner decide product questions. They test on device and answer tersely.
