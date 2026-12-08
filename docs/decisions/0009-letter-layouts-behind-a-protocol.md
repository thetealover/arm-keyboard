# 0009. Letters layouts are types behind one protocol

Date: 2026-12-08 · Status: accepted

## Context

The owner wanted a second letters layout (11 columns) beside the Android one (10 columns), chosen in the app.
The 123 and #+= pages stay shared. Three ways were weighed:

1. A layout option that switches between two letters pages in one file.
2. One type per layout, behind a common protocol.
3. Layouts as JSON files loaded when the keyboard opens.

Options 1 and 2 cost the same at runtime: the keyboard rebuilds the current page from code after each committed
key, as it did before, and picking the layout is one switch. Option 3 parses a file every time the keyboard
opens.

## Decision

Option 2, the owner's choice. `KeyboardLayout` (in `KeyboardCore`) asks each layout for its letters page, and
its protocol extension builds the shared 123 and #+= pages (`SharedPages`). `TenColumnLayout` and
`ElevenColumnLayout` share their key builders (`KeyBuilders`). The bottom row's widths are tenths of the page
width whatever its column count, so it doesn't move between the letters page and the 123 and #+= pages. `LetterLayout` is the stored choice: its raw
value is kept in `SharedSettings`, and a missing or unknown value reads as `.tenColumns`.

## Consequences

A new layout is a new type and a new `LetterLayout` case. The layout tests that apply to every page (they fit at
every width, unique key IDs, a single dash) run over `LetterLayout.allCases`, so the new layout is covered
automatically. The keyboard only reads the choice, which works with Full Access off.

Update (owner, 2026-12-08): the 11-column layout now has its own 123 page. `KeyboardLayout` has a
`numbersPage` requirement whose default is the shared one, and `ElevenColumnLayout` overrides it; #+= stays
shared.
