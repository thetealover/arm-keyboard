# Armenian Phonetic Keyboard for iPhone and iPad — Design

Date: 2026-11-27
Status: approved by the owner on 2026-11-27

Items marked **(call)** were proposed by the designer and accepted by the owner in review.

## Intent

An iOS/iPadOS app that installs a system-wide Armenian keyboard with a phonetic layout: Armenian letters sit on the QWERTY positions of the Latin letters they sound like (Ք Ո Ե Ռ Տ Ը …).

Keyboards like this already exist, including the one the layout is taken from. The reason to build another is feel: slightly taller keys, forgiving touch targets, and vibration feedback. The layout itself is deliberately not novel.

## Goals

- The exact five-row layout below, usable in any app.
- Keys taller than the reference keyboard, with touch areas that extend past the visible key.
- Haptic feedback on key press.
- A first-launch walkthrough in the app that gets the user through enabling the keyboard and Full Access.
- Works on iPhone and iPad, light and dark appearance, portrait and landscape.

## Non-goals (first version)

- English or Russian layouts, or language switching on the spacebar. The system globe key covers switching.
- Autocorrect and word suggestions. This is the last item on the roadmap, after everything here ships. The architecture must leave room for a suggestions bar above the top row.
- The extra keys of the Windows "Armenian Phonetic" layout (KBDARMPH). It was the source of the letter mapping only.
- Swipe typing, themes, emoji page, double-space shortcut.

## Anti-goals

- Any network access or collection of typed text. The keyboard asks for Full Access only for haptics; it must never send or store what is typed.
- A keyboard that is broken or degraded without Full Access. Everything except haptics must work with it off.
- Visible lag between touch and key response.

## Constraints

- iOS and iPadOS 17 minimum. May be widened later if needed.
- iOS only fires haptics from a third-party keyboard when the user has enabled Allow Full Access. iOS shows its own privacy warning when they do.
- An app cannot prompt for keyboard permissions. The user must add the keyboard and enable Full Access in Settings by hand.
- A keyboard extension cannot draw outside its own view, so nothing can appear above the top edge of the keyboard.
- Keyboard extensions have a tight memory limit. No large assets or heavy frameworks in the extension.
- Devices with a Home button (iPhone SE) do not show a system globe key; the keyboard must draw its own when `needsInputModeSwitchKey` is true.
- Eleven keys across on iPhone: key width is fixed by the screen, so extra size comes from height.

## Approaches

**A. Native Swift; keyboard drawn in UIKit, companion app in SwiftUI — chosen by the owner.**
One touch surface resolves which key a finger is on, which is what makes extended touch areas, two-thumb rollover and key pop-ups work well. Layout is data in a shared package, separate from drawing. More code up front.

**B. Native Swift with the keyboard in SwiftUI.**
Fastest to get on screen. Rejected because SwiftUI gestures work against oversized touch areas, rollover and pop-ups, and feel is the point of the project.

**C. Build on the KeyboardKit library.**
Pop-ups, haptics and shift logic come ready-made. Rejected because the feel becomes the library's, a five-row layout works against its defaults, its autocomplete is paid, and it is a large dependency for a focused product.

Cross-platform toolkits were not considered viable for a keyboard extension.

## The layout

Letters page (shown shifted; unshifted shows lowercase labels **(call)**):

```
 Է  Թ  Փ  Ձ  Ջ  և  Ր  Չ  Ճ  Ժ  Շ
 Ք  Ո  Ե  Ռ  Տ  Ը  ՈՒ Ի  Օ  Պ  Խ
 Ա  Ս  Դ  Ֆ  Գ  Հ  Յ  Կ  Լ  ,  ։
 ⇧   Զ  Ղ  Ց  Վ  Բ  Ն  Մ  Ծ    ⌫
 123 [🌐] [      space      ]  .  ⏎
```

This is the owner's reference screenshot, key for key. The globe key appears only when the system requires it.

Decided by the owner:

- The ՈՒ key types the digraph. There is no bare Ւ key.
- `,` and `։` (Armenian full stop, U+0589) sit at the end of the home row; `.` sits beside the spacebar.

Details **(call)**:

| Key | Unshifted | Shift (one letter) | Caps lock |
|-----|-----------|--------------------|-----------|
| ՈՒ | ու (U+0578 U+0582) | Ու | ՈՒ |
| և | և (U+0587) | Եվ | ԵՎ |
| all other letters | lowercase | uppercase | uppercase |

- և has no capital form; Եվ / ԵՎ is the standard substitute in reformed (Eastern) orthography, which is what this keyboard targets: the owner stated that a bare Ւ is not needed.
- Long-pressing ՈՒ opens a small menu above the key offering a bare ւ (or Ւ when shifted), for classical-orthography words. Confirmed by the owner. It is the only long-press menu in the first version, shown on both iPhone and iPad; the mechanism should be general enough to add alternates to other keys later.
- Delete removes one character at a time, so one press after ու leaves ո.
- `,` `։` and `.` are unaffected by shift.

Numbers and symbols pages **(call)** — a starting point; the builder may adjust placement:

```
123:   1  2  3  4  5  6  7  8  9  0
       ՞  ՜  ՛  ՝  «  »  (  )  ֊  —
       #+=   .  ,  :  ;  ?  !  -   ⌫

#+=:   [  ]  {  }  #  %  ^  *  +  =
       _  \  |  ~  <  >  ֏  $  €  @
       123   &  /  '  "  …  •  ․   ⌫
```

Bottom row on these pages: `ԱԲԳ` (back to letters), globe if required, space, `.`, return.

## Behaviour

- **Shift:** tap for one capital, double-tap for caps lock, tap again to release.
- **Auto-capitalisation (call):** shift turns on at the start of an empty field, after a new line, and after `։` followed by a space. It respects the host field's capitalisation setting (off in fields that ask for none, such as usernames and URLs).
- **Key pop-up:** the pressed letter is shown enlarged above the finger on iPhone. For the top row, where there is no room above, the pop-up is drawn within the keyboard's bounds; the keyboard has a small top margin to help **(call)**. No pop-ups on iPad, matching the system keyboard **(call)**.
- **Rollover:** a second finger landing commits the first key, so fast two-thumb typing never drops letters.
- **Touch areas:** every point on the letters area belongs to the nearest key; there are no dead gaps between keys or at the screen edges.
- **Delete:** hold to repeat, accelerating after a moment.
- **Spacebar:** hold and drag sideways to move the cursor.
- **Return key:** shows a return symbol by default and an Armenian label when the field asks for a specific action (search, go, send, done, next) **(call)**.
- **Haptics:** a light tap on every key press, only when Full Access is on and the app's haptics setting is on.
- **Sound:** the standard system key click, following the system's Keyboard Clicks setting and the app's sound setting.
- **Appearance:** follows the host app's light or dark keyboard appearance, styled close to the system keyboard.

## Size

**(call)** Starting numbers, to be tuned on a real device:

- iPhone portrait: 52 pt row pitch (46 pt key, 6 pt gap), five rows, about 270 pt total. The system keyboard uses a 42 pt key.
- iPhone landscape: about 38 pt row pitch so the text field stays visible.
- iPad: same five rows, keys scaled to the width, with a dismiss-keyboard key in the bottom row.

A key-height setting is not in the first version; the tuned default should be right.

## The companion app

SwiftUI. Interface in Armenian and English, following the system language **(call)**.

1. **Walkthrough (first launch):**
   - What the keyboard is, in one screen.
   - Step 1: add the keyboard. A button opens the app's page in Settings; the step ticks itself when the app returns and sees the keyboard enabled.
   - Step 2: Allow Full Access, with a plain explanation that it is needed only for vibration, that nothing typed leaves the device, and that the step can be skipped.
   - Step 3: a text field to try the keyboard. The extension only runs while the keyboard is on screen, so this is where Full Access is actually detected: the Full Access step ticks once the keyboard has been used here with it on **(call)**.
2. **Home (after the walkthrough):** setup status with the same Settings button if anything is off, the try-it field, and settings.
3. **Settings:** haptics on/off, key sound on/off.

## Structure

```
project.yml                 XcodeGen config; the .xcodeproj is generated from it
App/                        companion app (SwiftUI): walkthrough, home, settings
Keyboard/                   keyboard extension (UIKit)
  KeyboardViewController    wires the system text proxy to the core and the view
  KeyboardView              single touch surface: hit-testing, drawing, pop-ups
  Feedback                  haptics and click sound
Packages/KeyboardCore/      Swift package, no UIKit
  Layout                    key and row models; the Armenian layout as data
  TypingEngine              pure logic: key action + text context -> text edits and new state
  SharedSettings            settings shared between app and extension
```

- `TypingEngine` knows nothing about views. It takes a key action and the text around the cursor, and returns what to insert or delete and the new shift/page state. Shift, caps lock, auto-capitalisation, ՈՒ and և rules all live here and are unit-tested.
- `KeyboardView` knows nothing about Armenian. It draws whatever layout it is given and reports key actions.
- A future suggestions bar is a new view above the rows fed by a new core component; neither existing piece changes shape.
- Settings travel from the app to the extension through an App Group. The extension falls back to defaults (haptics on, sound on) if it cannot read them.

## Testing

- Unit tests on `KeyboardCore`: every Armenian letter except bare Ւ is reachable from a key (Ւ only through ՈՒ, or the long-press if confirmed); shift, caps lock and auto-capitalisation transitions; ՈՒ and և output in each state; delete behaviour.
- Manual checks in the simulator for layout, rotation, appearance and iPad.
- Manual checks on a real iPhone for haptics, typing feel and key size. Haptics cannot be tested in the simulator.

## To verify early in the build

These rest on iOS behaviour that should be confirmed on a device before much is built on them:

- Whether the extension can read App Group settings with Full Access off. If not, settings apply only with Full Access on, and defaults apply otherwise.
- How the app detects that the keyboard is enabled. The app is headed for the App Store, so only public APIs are allowed; the undocumented `AppleKeyboards` defaults key is ruled out. Try the public input-modes API first. If it cannot identify our keyboard, the step is ticked by the user and confirmed when the keyboard is first seen in the try-it field.
- Full Access detection. The extension records "seen with Full Access on" and a timestamp in the shared container whenever it appears. It probably cannot record "off" (no write access without Full Access), so the app shows Full Access as "on when last used" rather than a live status **(call)**.
- That the system key click plays from the extension with Full Access off.

Results so far (iPhone 15 Pro, 2026-11-27):

- A free Personal Team build signs and installs with the App Group entitlement.
- Haptics fire from the extension with Full Access on.
- Detection is decided in `2026-11-27-keyboard-revisions-design.md`: "Keyboard added" from `keyboardLastSeen`, Full Access as "on when last used" from `fullAccessLastSeen`.
- With Full Access off (acceptance run, 2026-11-27): the key click plays, and typing, holds, pages and the emoji page all work. App Group writes do not persist: recent emoji typed with Full Access off were gone after the keyboard closed. So `keyboardLastSeen` is only recorded with Full Access on, and the app's "Keyboard added" tick appears once the keyboard has been used with Full Access on. The row's wording ("Open the keyboard once in the field below") still holds for users who keep Full Access off; the tick simply never appears for them.

## Left to the builder

- Exact colours, corner radii, fonts and pop-up shape, staying close to the system keyboard.
- Exact placement on the symbols pages.
- Final key heights after device testing.
- Wording of the walkthrough, in both languages.

## Distribution

Decided by the owner:

- The target is the App Store. Until then, builds are tested on the owner's iPhone.
- There is no paid Apple developer account yet; it will be created at the publishing stage.

Consequences:

- Device testing uses free signing with the owner's Apple ID in Xcode. Builds expire after 7 days and need reinstalling.
- Public APIs only, and no network code anywhere, so nothing has to be reworked for review.
- App name, bundle identifier and team are single values in `project.yml`. Placeholders (`Armenian Phonetic`, `com.example.armkeyboard`) stand in until the owner chooses; the bundle identifier must be changed to something unique before the first device build.
- App Store materials (icon, screenshots, privacy declaration, Full Access justification, privacy manifest) are a separate publishing stage after the first version works on device. Not part of this build.

## Changes from the owner's rename (2026-12-08)

- The app and the keyboard are named **ABoard**: under the icon, in iOS Settings, in the keyboard list, and as
  the Home and walkthrough title, in both languages. Home's description reads "An Armenian keyboard for iPhone
  and iPad." The walkthrough and Home instructions name ABoard. Bundle identifiers are unchanged, so iOS keeps
  it as the same app. `scripts/check-bundle.py` checks both display names.

## Roadmap after the first version

1. Tuning from real use (sizes, timings, haptic strength); revisit the symbols pages.
2. App Store publishing: developer account, icon, screenshots, privacy materials.
3. Word suggestions and autocorrect. Suggestions: `2026-12-08-word-suggestions-design.md`. Autocorrect was
   dropped by the owner (2026-12-08: a word changes only with a tap). Next-word prediction comes after.

## Changes from the owner's device check (2026-12-08, ու and backspace)

- One backspace deletes `ու` (`Ու`, `ՈՒ`) whole when it stands right before the cursor, since it is one letter on
  one key; before, it left `ո`. This applies to any `ու` before the cursor, not only one just typed. With text
  selected, backspace deletes only the selection.
