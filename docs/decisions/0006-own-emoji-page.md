# 0006. Our own emoji page instead of handing over to Apple's

Date: 2026-11-27 · Status: accepted

## Context

A third-party keyboard cannot open Apple's emoji panel. Handing over to Apple's Emoji keyboard through the keyboard list was built and rejected by the owner in use. Source: `docs/superpowers/specs/2026-11-27-emoji-page-design.md`.

## Decision

The smiley key opens an emoji page drawn by the extension: Apple's categories and order, emoji from Unicode's `emoji-test.txt` (generated into `Packages/KeyboardCore/Sources/KeyboardCore/Emoji/EmojiData.swift`), skin tones, Frequently Used. Emoji the running iOS cannot draw are hidden by a version table.

## Consequences

No emoji search. The data must be regenerated, and the version table extended, when Apple ships a new emoji release (project skill `regenerate-emoji`).
