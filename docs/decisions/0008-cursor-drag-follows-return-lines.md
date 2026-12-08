# 0008. Vertical cursor drag follows lines ended by Return

Date: 2026-12-08 · Status: accepted

## Context

The owner asked why dragging on space moves the cursor only sideways. A third-party keyboard has one way to
move the cursor, `adjustTextPosition(byCharacterOffset:)`. It also can't see the app's text layout, so it can't
tell where a paragraph wraps on screen. Apple's own keyboard has private access to that layout. The keyboard
can read part of the text before and after the cursor (`documentContextBeforeInput` / `AfterInput`), and how
much it gets depends on the app.

## Decision

Up and down move across lines ended by Return, found in the text shared when the drag began, and keep the
column (`CursorDrag` in `KeyboardCore`). The drag keeps its own copy and cursor position, because hosts update
the shared text a moment after each move. Wrapped lines are not guessed: an estimate from the screen width would
land in the wrong place.

## Consequences

Vertical drag does nothing inside a single wrapped paragraph, or past the text iOS shared. The text is held only
for the length of the drag. It is never stored, and Full Access isn't needed.
