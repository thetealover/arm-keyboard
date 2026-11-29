# 0003. All logic in a UIKit-free Swift package

Date: 2026-11-27 · Status: accepted

## Context

Keyboard extensions are hard to test: they run inside other apps, and the simulator cannot select a custom keyboard without the Settings UI. Logic that can be tested on the Mac with `swift test` is fast to change safely.

## Decision

`Packages/KeyboardCore` holds the layout, typing rules, geometry, touch state machine, emoji catalog and memory, settings, and `KeyboardSession`. It imports Foundation and CoreGraphics only. The extension and app are thin layers over it.

## Consequences

Most behaviour is covered by fast unit tests (`make test-core`). UIKit-specific behaviour (drawing, re-entrancy) is tested on the simulator, and feel on the owner's device.
