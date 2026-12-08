# Second letters layout, chosen in the app

Owner, 2026-12-08. A small change: one new letters page, one setting, one Settings section.

## Intent

The owner wants a second letters layout, from a screenshot of an 11-column iPhone Armenian keyboard. In the app's
Settings, the user picks between it and today's 10-column (Android) layout, and the keyboard then uses the one
they picked. The 11-column layout is very close to the one this keyboard had before `60a2b57`, so most of it
comes back from git.

## Goals

- A second letters page, 11 columns:

  ```
  է թ փ ձ ջ և ր չ ճ ժ շ      first ten hold 1…0 at once, with corner hints; շ holds nothing
  ք ո ե ռ տ ը ու ի օ պ խ      ու holds ւ (slide-to-choose menu); ե holds nothing (և has its own key)
  ա ս դ ֆ գ հ յ կ լ , ։       ։ holds ՞ ՜ ՛ ՝ « » ? ! : ;   (`,` holds nothing)
  ⇧  զ ղ ց վ բ ն մ ծ  ⌫       մ holds ?, ծ holds ! (at once, with hints)
  123 [🌐] ☺  [ space ]  return [dismiss]
  ```

  Bottom row: no key between space and return. The globe and dismiss keys appear when iOS asks for them, as on
  today's layout. The space bar reads «Հայերեն», as today.
- A "Layout" setting in the app with the two choices, each shown as a small picture drawn from the same layout
  data the keyboard uses (`LayoutPreview`, which already exists for the walkthrough).
- The keyboard uses the chosen layout the next time it appears.

## Non-goals

- The 123 and #+= pages don't change, and both layouts share them (owner).
- The walkthrough gets no layout question. Its typing demo shows the chosen layout, which on a fresh install
  is the default.
- No third layout and no user-defined layouts.

## Anti-goals

- Anything that needs Full Access. The keyboard only reads the setting, and reading the App Group works
  without Full Access, as it already does for vibration and sound.
- Users who never open Settings see a change. Default: today's 10-column layout.
- Any extra work per touch. The choice is read only when the keyboard appears; building the page after each
  committed key costs what it did before.

## Approaches

1. **One layout file with a "which letters page" option.** It's the least code, but every new layout grows one
   switch.
2. **One type per layout, behind a common interface. Owner's pick.** Each layout is its own type. A Swift
   protocol works like a Java interface, and a protocol extension provides a default method (like a Java
   `default` method) that builds the shared 123 and #+= pages. It costs a little more structure than 1, the
   runtime cost is the same, and each layout stays readable on its own.
3. **Layouts as JSON data files.** Rejected: it parses a file every time the keyboard opens, for a flexibility
   no one asked for.

When asked, the owner confirmed that 1 and 2 perform the same and chose 2.

## Design

- **KeyboardCore / Layout**
  - `protocol KeyboardLayout: Sendable`: each layout provides its letters page. An extension provides
    `layout(for: Page, options: LayoutOptions) -> PageLayout`. That method sends `.letters` to the type, and
    `.numbers` and `.symbols` to the shared pages that `ArmenianLayout` builds today.
  - Two types: the 10-column layout (today's letters page, unchanged) and the 11-column layout (above).
  - The shared key builders (`letter`, `fn`, `bottomRow`, the full-stop menu) move to one internal place so
    both layouts use them. `bottomRow` must allow an empty slot beside return.
  - `public enum LetterLayout: String, CaseIterable, Sendable { case tenColumns, elevenColumns }`, which maps to
    its `KeyboardLayout`.
- **KeyboardCore / Settings**: `SharedSettings.letterLayout`, stored as the raw string under `"letterLayout"`.
  A missing or unknown value reads as `.tenColumns`.
- **Keyboard**: `KeyboardViewController.viewWillAppear` reads `letterLayout` with the other settings, and
  `reload()` builds pages from that layout instead of calling `ArmenianLayout` directly.
- **App**: `AppSettings.letterLayout` (written straight to the App Group, like the toggles). At the top of
  `SettingsView`, a "Layout" section shows two choices, each with its `LayoutPreview` and a checkmark on the
  selected one. `LayoutPreview` takes the layout to draw. The walkthrough passes the saved one.
- **Names in Settings**: working names "10 columns" and "11 columns". The owner may rename them. Both need
  Armenian translations (`make l10n`).

## Tests

- Core (`swift test`): the 11-column page's rows, holds and hints; the default value, round trip and
  unknown-value fallback of `letterLayout`; both layouts in `keyIDsAreUniquePerPage`,
  `everyPageFitsAtRealKeyboardWidths` and `oneDashAndOneEllipsisAcrossTheKeyboard`; the 123 and #+= pages
  identical under both layouts.
- Simulator: render tests at every size for both layouts.
- `make snapshots` for both layouts; then the owner checks the result on the device.

## Left to the builder

- Type and file names. Whether `ArmenianLayout` stays as the shared-pages namespace or is renamed.
- Exact widths: shift and backspace 1.4 units on the 11-column page, as before `60a2b57`. Bottom-row widths as
  today.
- Records: a "Changes from …" section in `2026-11-27-keyboard-revisions-design.md`, a decision record for the
  layout protocol, and updates to `docs/architecture.md` and the `change-layout` skill so they cover two
  layouts.

## Known trade-off

On the 11-column layout, letter keys are slightly narrower than the 10-column 123-page keys. The owner kept those
pages as they are.

## Changes from the owner's 123 screenshot (2026-12-08)

- Superseding "the 123 and #+= pages don't change": the 11-column layout now has its own 123 page (see the
  revisions spec). Only #+= is shared.
