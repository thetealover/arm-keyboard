# Acceptance Checklist

Covers every behaviour in `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`, `…-keyboard-revisions-design.md` and `…-emoji-page-design.md`, plus the Review Focus items of all three plans.

Columns: **T** automated tests (`scripts/test-all.sh`, and Xcode tests on the iOS simulator), **S** simulator render or screen check, **D-off** iPhone 15 Pro with Full Access off, **D-on** with Full Access on. `✓` = passed, `·` = not applicable, blank = to run, `✗` = failed.

## Layout

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Letters page rows match the reference, key for key (է … շ / ք … խ / ա … լ , ։ / ⇧ զ … ծ ⌫ / 123 ☺ space . ⏎) | ✓ | ✓ | | |
| ՈՒ types ու / Ու / ՈՒ; և types և / Եվ / ԵՎ | ✓ | · | | |
| Every Armenian letter reachable; no bare ւ key; ւ via holding ու | ✓ | · | | |
| `,` `։` `.` unaffected by shift | ✓ | · | | |
| Top row holds 1…0, `շ` holds `- +`, `մ` holds `?`, `ծ` holds `!`, hints drawn | ✓ | ✓ | | |
| `.` holds ՞ ՜ ՛ ՝ « » ? ! : ; … | ✓ | · | | |
| 123 page: digits under their letters, `-` under շ; one dash and one … keyboard-wide; ₽ £ ֏ $ € present | ✓ | ✓ | | |
| 123 / #+= keys same size as letter keys; bottom row does not move between pages | ✓ | ✓ | | |
| Globe key only when the system requires it (home-button iPhones) | ✓ | · (no iPhone SE simulator in iOS 27) | | |
| iPad: dismiss key present and works | ✓ | ✓ | · | · |

## Behaviour

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Shift: tap one capital, double-tap caps lock, tap again releases; tap at sentence start is not undone | ✓ | · | | |
| Auto-capitalisation: empty field, after new line, after `։ `; none in username/URL fields | ✓ | · | | |
| Pop-up above the pressed key on iPhone; top-row pop-ups/menus in the header strip, clear of the finger; none on iPad | ✓ | · | | |
| Rollover: fast two-thumb typing drops nothing | ✓ | · | | |
| No dead zones: gaps and edges go to the nearest key; edge keys (է, շ) respond on time and hold reliably | ✓ | · | | |
| Delete: hold repeats and accelerates; stops on lift; stops when the keyboard is dismissed mid-hold | ✓ | · | | |
| Space: hold and drag moves the cursor, no space inserted | ✓ | · | | |
| Return key: symbol by default; Armenian label for search / go / send / done / next / join | ✓ | · | | |
| Haptics on every press only with Full Access on and the setting on | · | · | none expected | |
| Key click follows system Keyboard Clicks and the app setting | · | · | ✓ (owner) | ✓ (owner) |
| Light and dark appearance | · | ✓ light | | |
| No visible lag (median main-thread burst ≤ 2 ms typing, ≤ 5 ms on emoji page; Time Profiler) | · | · | | ✓ |

## Emoji page

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| Smiley opens the page inside the keyboard; ABC returns with correct auto-capitalisation | ✓ | · | | ✓ (owner) |
| Apple's categories and order; hearts and 💯 under Symbols, weather under Animals & Nature | ✓ | · | | ✓ (owner) |
| No emoji the iOS version cannot draw (version gate incl. newer tones of older emoji) | ✓ | not run: iOS 17.0 runtime unavailable for Xcode 27 | | |
| Long press → tones; choice inserted and remembered | ✓ | · | | ✓ (owner) |
| Frequently Used: ≤ 30, new emoji always enter, survives closing the keyboard | ✓ | · | | ✓ (owner) |
| Switch off: Frequently Used and clock gone; back on starts empty; Clear empties | ✓ | · | | ✓ (owner) |
| Delete on the emoji page repeats; dismiss mid-hold or with tone strip open inserts nothing | · | · | | |
| No top-edge fade over the first row | · | · | | ✓ (owner) |

## Size

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| iPhone portrait 42 pt keys, 282 pt keyboard with 32 pt header strip; landscape 217 pt | ✓ | ✓ | | ✓ (owner) |
| iPad 11" and 13", both orientations, and the 320 pt floating keyboard lay out without overlap or clipping | ✓ | ✓ | · | · |

## Companion app

| Check | T | S | D-off | D-on |
|---|---|---|---|---|
| First launch shows the walkthrough once; Back / Continue; Skip on Full Access; Done goes to Home; relaunch goes to Home | · | welcome ✓ | | |
| "Open Settings" / "Keyboard settings" lands on the app's Settings page with a Keyboards row | · | · | | ✓ (owner) |
| Home status: "Keyboard added" ticks after the keyboard is used; Full Access "on when last used" | · | · | | |
| Settings toggles persist across relaunch | · | · | | ✓ (owner) |
| Every string Armenian with the system language set to Armenian | ✓ (`scripts/check-localization.py`) | ✓ welcome | | |
| "Show setup guide" reopens the walkthrough | · | · | | ✓ (owner) |

## Anti-goals

| Check | Result |
|---|---|
| `grep -rn "URLSession\|import Network\|print(\|os_log\|Logger(" App Keyboard Packages/KeyboardCore/Sources` returns nothing | ✓ (2026-11-27) |
| Nothing typed is stored except ≤ 30 recent emoji and ≤ 30 tone choices, only while "Remember recent emoji" is on | ✓ (tests) |
| Everything except haptics works with Full Access off | ✓ (owner, 2026-11-27); recent emoji last only for the session |

## Open device questions (record answers in the original spec)

| Question | Answer |
|---|---|
| With Full Access off, does `keyboardLastSeen` update (App Group write)? | No: App Group writes do not persist without Full Access |
| With Full Access off, does the key click play? | Yes |
| With Full Access off, does Frequently Used persist (App Group write)? | No; kept for the session only (`EmojiSession`) |
