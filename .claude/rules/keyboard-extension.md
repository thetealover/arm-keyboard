---
paths:
  - "KeyboardExtension/**"
  - "KeyboardExtensionTests/**"
---
# Keyboard extension rules

- **Memory:** extensions run under a tight memory limit. No images or fonts from disk; draw with system fonts and
  SF Symbols. Never pre-render all emoji; the grid reuses cells.
- **Timers:** every timer is invalidated on touch end, cancel, `cancelInteraction()`, and when the view leaves its
  window or the keyboard disappears. Timer bodies run on `RunLoop.main` and wrap their work in
  `MainActor.assumeIsolated`.
- **Re-entrancy:** a delegate call can switch pages and cancel the whole interaction mid-touch (the controller does
  this on a rollover commit). Compare `interactionGeneration` before and after delegate calls before starting
  timers or tracking state; see `rolloverThatSwitchesPagesLeavesNoDeleteRepeating` in `KeyboardExtensionTests/`.
- **Speed:** key caps are a cached image re-rendered only when `CapsState` changes; touch-time drawing goes in the
  overlay. No touch-path burst over 8 ms on the iPhone 15 Pro — measure with the `profile-keyboard` skill.
- **Logic belongs in `Packages/KeyboardCore`.** The controller only wires views to `KeyboardSession` and performs
  `SystemRequest`s; `SystemTextProxy` is the only code that edits the host field through `UITextDocumentProxy` (the
  controller only reads its `keyboardAppearance`).
- **Full Access:** everything except haptics works with it off. App Group writes do not persist without it.
- **Edge keys:** `delaysTouchesBegan = false` on the window's recognizers keeps edge keys (է, շ) responsive; keep it.
- After any visual change: `make snapshots`, look at the images, then check on device (`device-install` skill).
