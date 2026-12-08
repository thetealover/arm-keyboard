# Architecture

An iOS/iPadOS app that installs a system-wide Armenian phonetic keyboard. Three parts, one rule: logic lives in
the pure Swift package; the two UI targets stay thin.

```
┌──────────────────────────┐        App Group (UserDefaults)        ┌──────────────────────────────┐
│ ArmenianKeyboard (app)   │  ◀── settings, recent emoji, "seen" ──▶ │ KeyboardExtension (keyboard) │
│ SwiftUI: walkthrough,    │                                          │ UIKit: drawn keys, emoji     │
│ home, settings           │                                          │ page, feedback               │
└────────────┬─────────────┘                                          └──────────────┬───────────────┘
             │                     both depend on                                     │
             └──────────────────────▶ KeyboardCore ◀──────────────────────────────────┘
                           (SwiftPM; Foundation + CoreGraphics only; all logic, all unit tests)
```

## Modules

| Folder | Kind | What it owns |
|---|---|---|
| `Packages/KeyboardCore/` | Swift package | Layout data, typing rules, geometry, touch state machine, emoji catalog and memory, shared settings, `KeyboardSession` |
| `KeyboardExtension/` | App extension (UIKit) | Drawing and touch surfaces, the controller, haptics and click, the adapter to iOS's text proxy |
| `KeyboardExtensionTests/` | Unit tests on the simulator | Rendering at every keyboard size, touch re-entrancy |
| `ArmenianKeyboard/` | App (SwiftUI) | Walkthrough, home, settings, localisation |
| `Config/Identifiers.xcconfig` | Build settings | Bundle IDs, App Group, team — defined once |
| `project.yml` | XcodeGen spec | The Xcode project is generated from it (`make generate`); never edit `ArmenianKeyboard.xcodeproj` |

Folders in `Packages/KeyboardCore/Sources/KeyboardCore/`: **Layout** (keys and pages as data: the `KeyboardLayout`
protocol, the 10- and 11-column letters layouts, their 123 pages, the shared #+= page), **Typing** (shift, caps lock,
auto-capitalisation, delete repeat), **Geometry** (metrics, key frames, nearest-key hit test, pop-up and menu
placement), **Touch** (`TouchTracker`), **Emoji** (catalog generated from Unicode data, memory, session),
**Suggestions** (`ArmenianWord`: the word at the cursor, folding and case; `WordList`: the built-in words;
`LearnedWords` and `LearnedWordsSession`: what the user has typed; `SuggestionBar`: slot order),
**Settings** (`SharedSettings`), **Session** (`KeyboardSession`, `TextProxy`). Tests mirror them.

## A keypress, end to end

1. `KeyboardView` (`KeyboardExtension/Keys/`) receives the touch and resolves the nearest key with `KeyGeometry`.
2. `TouchTracker` turns touches into outputs: highlight, commit (on lift, or at once for backspace and on
   rollover), long-press menus, digit holds, cursor drag.
3. The view tells its delegate, `KeyboardViewController`, which calls `KeyboardSession.perform`.
4. `KeyboardSession` runs the `TypingEngine` and applies the result to the host field through `TextProxy`
   (`SystemTextProxy` in the extension), learns a word the key finished, then re-reads the text to update
   auto-capitalisation and the three suggestions.
5. Requests only a controller can carry out (next keyboard, dismiss) come back as `SystemRequest`s; the
   controller then reconfigures the view, passing the suggestions in slot order.

Suggestions live in the 32 pt strip above the top row. `KeyboardView` draws them in its overlay (never in the
cached key caps) and owns touches that begin in the strip while it shows a word; a tap goes to
`KeyboardSession.pickSuggestion`. The built-in list (`KeyboardExtension/Words/words.txt`) is read off the main
thread once per keyboard process.

## Where state lives

- Typing state (page, shift, emoji page open): `TypingEngine`, inside `KeyboardSession`, for the life of the
  keyboard process.
- Settings (including the letters layout), recent emoji, "keyboard seen": `SharedSettings` in the App Group. The
  keyboard can only write there with Full Access on; without it, recent emoji last for the session (`EmojiSession`).
- Learned words: `LearnedWordsSession`, loaded when the keyboard appears and saved to the App Group after every 10
  finished words and when it disappears; session-only without Full Access.
- Nothing typed is stored, except up to 30 recent emoji and 30 tone choices while "Remember recent emoji" is on,
  and up to 5,000 learned words (plus 1,000 candidates) while "Word suggestions" and "Remember my words" are on.

## Performance budget

Key caps are rendered once into a cached image and re-rendered only when what they show changes; a light overlay
draws the pressed key, pop-up and menus. Measured on an iPhone 15 Pro: median main-thread burst per touch about
2 ms typing, 5 ms on the emoji page, none over 16 ms. Keep new work off the touch path or within that budget
(the project's profile-keyboard skill measures it).

## Decisions

Why it is built this way: `docs/decisions/`. The product specs and their change history: `docs/superpowers/specs/`.
