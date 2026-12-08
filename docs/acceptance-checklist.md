# Acceptance Checklist

Covers every behaviour in `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`, `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md`, `docs/superpowers/specs/2026-11-27-emoji-page-design.md` and `docs/superpowers/specs/2026-11-29-walkthrough-redesign-design.md`, plus the Review Focus items of their plans.

Columns: **T** automated tests (`make test`: core package and simulator tests), **S** simulator render or screen check, **D-off** iPhone 15 Pro with Full Access off, **D-on** with Full Access on. `✓` = passed, `·` = not applicable, blank = to run, `✗` = failed.

## Layout

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Letters page rows match the reference, key for key (է … շ / ք … խ / ա … լ , ։ / ⇧ զ … ծ ⌫ / 123 ☺ space . ⏎) | ✓ | ✓ | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| ՈՒ types ու / Ու / ՈՒ; և types և / Եվ / ԵՎ | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Every Armenian letter reachable; no bare ւ key; ւ via holding ու | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| `,` `։` `.` unaffected by shift | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Top row holds 1…0, `շ` holds `- +`, `մ` holds `?`, `ծ` holds `!`, hints drawn | ✓ | ✓ | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| `.` holds ՞ ՜ ՛ ՝ « » ? ! : ; … | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| 123 page: digits under their letters, `-` under շ; one dash and one … keyboard-wide; ₽ £ ֏ $ € present | ✓ | ✓ | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| 123 / #+= keys same size as letter keys; bottom row does not move between pages | ✓ | ✓ | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Globe key only when the system requires it (home-button iPhones) | ✓ | · (no iPhone SE simulator in iOS 27) | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| iPad: dismiss key present and works | ✓ | ✓ | · | · |

## Behaviour

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Shift: tap one capital, double-tap caps lock, tap again releases; tap at sentence start is not undone | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Auto-capitalisation: empty field, after new line, after `։ ` `: ` `. ` `? ` `! `; none in username/URL fields; off with the app's switch | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Pop-up above the pressed key on iPhone; top-row pop-ups/menus in the header strip, clear of the finger; none on iPad | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Rollover: fast two-thumb typing drops nothing | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| No dead zones: gaps and edges go to the nearest key; edge keys (է, շ) respond on time and hold reliably | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Delete: hold repeats and accelerates; stops on lift; stops when the keyboard is dismissed mid-hold | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Space: hold and drag moves the cursor, no space inserted | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Return key: symbol by default; Armenian label for search / go / send / done / next / join | ✓ | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Haptics on every press only with Full Access on and the setting on | · | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Key click follows system Keyboard Clicks and the app setting | · | · | ✓ (owner) | ✓ (owner) |
| Light and dark appearance | · | ✓ light | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| No visible lag (median main-thread burst ≤ 2 ms typing, ≤ 5 ms on emoji page; Time Profiler) | · | · | ✓ (owner, 2026-11-30) | ✓ |

## Emoji page

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Smiley opens the page inside the keyboard; ABC returns with correct auto-capitalisation | ✓ | · | | ✓ (owner) |
| Apple's categories and order; hearts and 💯 under Symbols, weather under Animals & Nature | ✓ | · | | ✓ (owner) |
| No emoji the iOS version cannot draw (version gate incl. newer tones of older emoji) | ✓ | not run: iOS 17.0 runtime unavailable for Xcode 27 | | |
| Long press → tones; choice inserted and remembered | ✓ | · | | ✓ (owner) |
| Frequently Used: ≤ 30, new emoji always enter, survives closing the keyboard | ✓ | · | | ✓ (owner) |
| Switch off: Frequently Used and clock gone; back on starts empty; Clear empties | ✓ | · | | ✓ (owner) |
| Delete on the emoji page repeats; dismiss mid-hold or with tone strip open inserts nothing | · | · | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| No top-edge fade over the first row | · | · | | ✓ (owner) |

## Size

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| iPhone portrait 42 pt keys, 282 pt keyboard with 32 pt header strip; landscape 217 pt | ✓ | ✓ | | ✓ (owner) |
| iPad 11" and 13", both orientations, and the 320 pt floating keyboard lay out without overlap or clipping | ✓ | ✓ | · | · |

## Companion app

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| First launch shows the walkthrough once; Back / Continue; Skip on Full Access; Done goes to Home; relaunch goes to Home | ✓ (`make walkthrough-shots`: steps, buttons, swipe / Back / Skip in sync, Done → Home) | ✓ en/hy, light/dark, iPhone 18 Pro and 17e | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| Walkthrough at the largest text size (AX5): nothing split mid-word or cut short; pages scroll | · | ✓ en/hy, iPhone 17e | | |
| VoiceOver: dots read "Step 2 of 4"; focus moves to the new step's title; links read Back, Open Settings, Skip | ✓ (step label, UI test) | · | | |
| "Open Settings" / "Keyboard settings" lands on the app's Settings page with a Keyboards row | · | · | | ✓ (owner) |
| Home status: "Keyboard added" ticks after the keyboard is used; Full Access "on when last used" | · | · | · (needs Full Access: see the open questions below) | ✓ (owner, 2026-11-30) |
| Settings toggles persist across relaunch | · | · | | ✓ (owner) |
| Every string Armenian with the system language set to Armenian; Settings paths stay as iOS shows them; wording reviewed by the owner | ✓ (`make l10n`) | ✓ every step | ✓ (owner, 2026-11-30) | ✓ (owner, 2026-11-30) |
| "Show setup guide" reopens the walkthrough | · | · | | ✓ (owner) |

## Anti-goals

| Check | Result |
|---|---|
| `grep -rn "URLSession\|import Network\|print(\|os_log\|Logger(" ArmenianKeyboard KeyboardExtension Packages/KeyboardCore/Sources` returns nothing | ✓ (2026-11-30) |
| Nothing typed is stored except ≤ 30 recent emoji and ≤ 30 tone choices, only while "Remember recent emoji" is on | ✓ (tests) |
| Everything except haptics works with Full Access off | ✓ (owner, 2026-11-27); recent emoji last only for the session |

## Open device questions (record answers in the original spec)

| Question | Answer |
|---|---|
| With Full Access off, does `keyboardLastSeen` update (App Group write)? | No: App Group writes do not persist without Full Access |
| With Full Access off, does the key click play? | Yes |
| With Full Access off, does Frequently Used persist (App Group write)? | No; kept for the session only (`EmojiSession`) |
