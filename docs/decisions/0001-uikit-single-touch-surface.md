# 0001. UIKit keyboard drawn on one touch surface

Date: 2026-11-27 · Status: accepted

## Context

The keyboard's reason to exist is feel: forgiving touch targets, two-thumb rollover, key pop-ups. SwiftUI gestures work against oversized touch areas and rollover; a library (KeyboardKit) would make the feel the library's. Source: `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`, Approaches.

## Decision

The keyboard is UIKit. One view (`KeyboardView`) draws every key itself and resolves each touch to the nearest key; there are no per-key subviews or gesture recognisers. The companion app is SwiftUI.

## Consequences

Full control of touch handling, at the cost of writing drawing and touch code ourselves. Drawing must stay cheap: see `docs/architecture.md`, Performance budget.
