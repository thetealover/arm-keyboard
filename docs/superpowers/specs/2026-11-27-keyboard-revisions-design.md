# Keyboard revisions after first device use — Design

Date: 2026-11-27
Amends: `2026-11-27-armenian-keyboard-design.md`

## Intent

The owner installed the keyboard on an iPhone 15 Pro. Typing and haptics work. From that first use:

1. The keys look unnecessarily big. Make them 15% smaller.
2. The app opens on a developer screen. Give it a real interface.
3. Put the digits on the top letter row; holding a key types its digit.
4. Make the keyboard's permission settings reachable quickly from the app.
5. Put more symbols behind the `.` key, chosen by holding and sliding.
6. Add an emoji key left of the space bar that reaches Apple's emoji keyboard.

## Decided by the owner

- Key size: 15% smaller, because the keys look too big (appearance, not accuracy).
- Top row holds: `է թ փ ձ ջ և ր չ ճ ժ` hold `1 2 3 4 5 6 7 8 9 0`. `շ` holds a menu with `-` and `+`.
- `.` hold menu: `՞ ՜ ՛ ՝ « » ? ! : ; …`, Armenian marks first.

## Approaches

- **A. One long-press rule per key — chosen (builder's call; the owner handed over the how).** Each key has `none`, `immediate(action)` (typed as soon as the hold registers) or `menu([actions])`. Menu items are `KeyAction`s, so letters follow shift and symbols do not touch it.
- B. Keep `alternates: [Letter]` and add a `holdDigit` field. Rejected: two fields that can conflict, and the `-`/`+` and `.` menus still need symbol items.
- C. A single alternate means "type immediately". Rejected: `ու` has a single alternate and must show a menu.

## Design

**Size (builder's call on the numbers).** Key height shrinks 15%, gaps stay 6 pt, margins unchanged:

| | key | row pitch | 5-row height |
|---|---|---|---|
| iPhone portrait | 46 → 39 | 52 → 45 | 270 → 235 |
| iPhone landscape | 32 → 27 | 38 → 33 | 200 → 175 |
| iPad portrait | 56 → 48 | 62 → 54 | 320 → 280 |
| iPad landscape | 68 → 58 | 74 → 64 | 380 → 330 |

Width stays set by the screen. Touch targets still reach the neighbouring keys, so they shrink with the row pitch; a key-height setting remains out of scope.

**Long press (replaces `Key.alternates`).**

```swift
public enum LongPress: Equatable, Hashable, Sendable {
    case none
    case immediate(KeyAction)   // typed when the hold registers; lifting adds nothing
    case menu([KeyAction])      // hold-and-slide strip
}
```

- `ու`: `.menu([.letter(Letter("ւ"))])` — unchanged behaviour.
- `է`…`ժ`: `.immediate(.symbol("1"))` … `.immediate(.symbol("0"))`.
- `շ`: `.menu([.symbol("-"), .symbol("+")])`.
- `.` (bottom row, all pages): `.menu` of `՞ ՜ ՛ ՝ « » ? ! : ; …`.
- Hold delay stays 0.4 s. An immediate hold fires a haptic tap and, on iPhone, the pop-up switches to show the digit until the finger lifts.
- Menu items are committed with `TypingEngine.handle(_:at:)`, so a symbol from a menu never releases shift. `handle(letter:at:)` is removed.
- Menus wrap onto a second row when one row would not fit the view width at a minimum cell width of 32 pt. They are clamped to the view's bounds.

**Digit hints (builder's call).** Each top-row key draws its digit small (about 11 pt, secondary colour) in its top-right corner. `շ` draws `-+` there.

**Companion app.** Plan Tasks 11–12 as written (home, settings, walkthrough, English and Armenian), with these changes:

- Home always shows a prominent "Keyboard settings" button, not only when something is missing. Under it, one line gives the path: Settings › Armenian Phonetic › Keyboards › Allow Full Access. It opens `UIApplication.openSettingsURLString`; iOS allows no deeper link with public APIs. The Settings screen has the same button.
- Detection (closes Task 10 Step 5, builder's call): "Keyboard added" ticks when `keyboardLastSeen != nil`. If it is not ticked, the row reads "Open the keyboard once in the field below". `activeInputModes` cannot tell this keyboard from the system Armenian one, since both report `hy`. Full Access shows "on when last used" from `fullAccessLastSeen`. Nothing claims a status it has not seen.

**Emoji key (owner's request; trial of the cheap option).** A third-party keyboard cannot open Apple's emoji panel, so the owner chose to try handing over to the system Emoji keyboard first:

- A key with the SF Symbol `face.smiling` sits immediately left of the space bar on every page (`.units(1.2)`). Bottom row: `123`, globe (only when the system requires it), emoji, space, `.`, return, and dismiss on iPad.
- Touches on it are forwarded to `UIInputViewController.handleInputModeList(from:with:)`, the public API made for this. A tap switches to the next keyboard, and a hold shows the system list of keyboards. The globe key, when present, uses the same path. The tracker never commits these keys itself, so no switch happens twice.
- For a tap to land on Emoji, Emoji must come right after Armenian Phonetic in Settings › General › Keyboard › Keyboards (Edit to reorder). The app's setup text says so. Apple's emoji keyboard returns with its ABC key.
- If this does not feel right in use, the fallback is our own emoji page drawn with the system emoji font (approach A from the conversation): a separate design.

## Changes from the second device check (owner feedback, 2026-11-27)

- **Top strip (owner's choice):** the top margin grows from 8 to 40 pt, a 32 pt strip above the top row. Pop-ups and menus on the top row now appear straight above their key, as on the system keyboard. Five-row heights: iPhone portrait 267, landscape 207, iPad 312 / 362 pt. The strip is where word suggestions go later. Pop-ups may overlap the upper half of their key. A key with no room above still gets its pop-up beside it, toward the centre, pinned to the top.
- **Letter size:** 22 pt on iPhone and 26 pt on iPad (was 24 / 28). Any label shrinks to keep 3 pt clear of its key's sides, so shifted `Եվ` fits.
- **Held digits:** the pop-up shows the digit that was typed, on iPad too.
- **Speed:** the resting key caps are rendered once into a cached image. A light overlay redraws only the pressed key, the pop-up and any menu. Measured on the iPhone 15 Pro, the median main-thread stall per touch went from 20 ms to 2 ms.
- **Shift:** auto-capitalisation reacts only to changes in the text. A shift tap at the start of a sentence is no longer undone straight away.
- **Edge keys:** the extension turns off the window's delayed touch delivery, so holds and taps on keys at the screen edges (`է`, `շ`) arrive on time.

## Changes from the third device check (owner, 2026-11-27)

- **Key size:** keys are 42 pt on iPhone in portrait (pitch 48; landscape 35, iPad 58 / 68), up from 39, so the digit hints clear the letters. Keys with a hint draw their letter 2 pt lower and the hint at 10 pt. The keyboard is 282 pt in portrait.
- `մ` holds `?` and `ծ` holds `!`, typed immediately, each with a hint (owner; `?` first sat on `ծ`).
- **Numbers and symbols pages, same keys (owner: "don't rearrange"):** the keys and their order are unchanged. The pages use the letters page's 11-column grid, and every key is capped at the letter key height. The extra height becomes space between rows, with each key at the bottom of its row, so the bottom row sits exactly where it does on the letters page.
- **Digits and dashes (owner):** the `123` page's top row lines up with the letters: each digit sits under the letter that holds it (1 under `է` … 0 under `ժ`), and a `-` sits under `շ`. Its old place in row 3 is now `+`. Owner: one dash and one ellipsis across the keyboard, so `֊ – —` and `․` are gone, and `…` is only in the `.` hold menu. The places `֊` and `—` used to take now hold `₽` and `£`.
- **Emoji:** the system hand-over (option B) was rejected in use. Approach A, our own emoji page, gets a design of its own.

## Changes from the Android reference (owner, 2026-12-08)

The owner supplied screenshots of the Android Armenian phonetic keyboard and asked for the layout to follow them.
This replaces the 11-column layout above. Every page now uses a **10-column** grid.

- **Letters**, each letter holding the symbol in its corner hint (typed straight away):
  - row 1: `է1 թ2 փ3 ձ4 ջ5 ր6 չ7 ճ8 ժ9 ծ0`
  - row 2: `ք@ ո# ե(և) ռ֏ տ_ ը& ու ի+ օ( պ)`
  - row 3: ``ա` ս\ դ% ֆ* գ" հ' յ: կ; լ! խ?``
  - row 4: `⇧ զ/ ղ~ ց[ վ] բ{ ն} մ< շ> ⌫`. Shift and backspace are letter-width.
- **և and ու (owner):** `ու` keeps its own key, in the place Android gives `ւ`, and holding it still offers `ւ`.
  The `և` key goes. Holding `ե` types `և`, and with shift on it types `Եվ`/`ԵՎ`.
- **Bottom row:** letters `?123 · emoji · space · ։ · return`. The `123` page has `ԱԲԳ · , · space · . · return`.
  The symbols page has `ԱԲԳ · < · space · > · return`. The emoji key is on the letters page only, and `,` is on
  the `123` page only (owner: no comma on the letters page). The space bar reads «Հայերեն». Page switches read
  `?123`, `=\<` and `ԱԲԳ`.
- **Hold menu:** `։` on the letters page and `.` on the `123` page hold `՞ ՜ ՛ ՝ « » ? ! : ;`. Owner: drop `…`.
  The keyboard now has no ellipsis and still has one dash: `-`, on the `123` page.
- **123 page:** `1 2 3 4 5 6 7 8 9 0` / `@ # ֏ _ & - + ( ) /` / `=\<  * " ' : ; ! ?  ⌫`. Digits still sit under
  the letters that hold them.
- **Symbols page:** `` ~ ` | • √ π ÷ × ¶ Δ `` / `£ € $ ¢ ^ ° = { } \` / `?123  % © ® ™ ✓ [ ]  ⌫`.
- **Comma beside return (owner, after the first device install):** the letters page's bottom row is
  `?123 · emoji · space · , · return`. Holding `,` offers `։` first, then `՞ ՜ ՛ ՝ « » ? ! : ;`.
- **Dropped:** `₽`, `…`, the separate `,` and `։` keys in row 3, the `-`/`+` menu on `շ`, and Android's `12 34`
  number-pad key (owner: leave it out).

## Changes from Apple's colours (owner, 2026-12-08)

The owner asked for the colours of Apple's keyboard and supplied a dark-mode screenshot (iOS 26).

- **Dark:** every key, letter or function, is `#444444` with white text and no shadow. Apple draws the
  keyboard background around them at `#202020`. A pressed key turns `#6B6B6B` (our call: the screenshot shows
  no pressed key). With shift on, the key stays grey and the arrow fills in, instead of the key turning white.
- **Corners:** 8.5 pt in both modes, up from 5.
- **Light:** unchanged until there is a light-mode screenshot to sample.
- The snapshot test now renders each page in dark mode too (`*-dark.png`).

## Changes from the owner's cursor question (2026-12-08)

- **Cursor drag in two directions:** holding space and dragging moves the cursor sideways one character per 9 pt
  as before, and now also one line per 20 pt up or down. Diagonal drags do both.
- Up and down follow only lines ended by Return, and keep the column, the way a text editor does. A short line
  in between doesn't reset it. A paragraph that wraps on screen counts as one line, and a drag past the text iOS
  shared with the keyboard stops moving vertically. See `docs/decisions/0008-cursor-drag-follows-return-lines.md`.
- Columns count characters. Offsets sent to iOS count UTF-16 units, so an emoji counts as 2. To check on device
  across a line with an emoji.

## Changes from the second layout (owner, 2026-12-08)

- **Two letters layouts, chosen in the app.** Settings has a Layout section with a picture of each: "10
  columns" (the Android layout above, the default) and "11 columns", from the owner's screenshot of an
  iPhone Armenian keyboard. The keyboard switches the next time it opens. Design:
  `docs/superpowers/specs/2026-12-08-second-letters-layout-design.md`.
- **11 columns:** է թ փ ձ ջ և ր չ ճ ժ շ / ք ո ե ռ տ ը ու ի օ պ խ / ա ս դ ֆ գ հ յ կ լ , ։ / զ ղ ց վ բ ն մ ծ.
  The first ten top-row letters hold 1…0 with corner hints, and շ holds nothing (owner). ու holds ւ, մ holds
  ?, ծ holds !. ։ holds the Armenian marks ՞ ՜ ՛ ՝ « » and ? ! : ;. Nothing sits between space and return.
- The 123 and #+= pages are the same under both layouts (owner), so on the 11-column layout the letter keys are
  slightly narrower than the number keys. The bottom row's 123 key, the key after it and return stay where they
  are on the 123 page (owner's earlier rule), so the 11-column bottom-row keys are sized in tenths of the width.


## Changes from the owner's Try it report (2026-12-08)

- On Home, a tap anywhere outside "Try it here" closes the keyboard, and so does dragging the list down. While
  the keyboard is open, the first tap on a row (e.g. Settings) closes the keyboard; the next one opens the row.

## Changes from the owner's auto-capitalisation request (2026-12-08)

- A sentence now ends with `։`, `:`, `?`, `!` or `.` followed by a space; the next letter is a capital.
  (Before, only `։` counted: the first design's call.) `:` counts because it is often typed for `։`. No space,
  no capital: «3.5», «what?» mid-word stay as typed.
- Settings has an "Auto-capitalization" switch, on by default. Off, the keyboard never adds a capital by itself;
  shift and caps lock work as usual. Fields that ask for no capitals (usernames, URLs) still get none.

## Changes from the owner's 11-column 123 page (2026-12-08)

- The 11-column layout gets its own 123 page, from the owner's screenshot (10 columns):
  1 2 3 4 5 6 7 8 9 0 / ՝ ՞ ՜ ՛ ( ) « » @ " / #+= . , ? ! - ։ ⌫ / ԱԲԳ [🌐] ☺ space return. The last key is the
  Armenian full stop ։ (owner). No holds on this page. The #+= page stays shared by both layouts; the
  10-column layout's 123 page is unchanged. The bottom row lines up with the 11-column letters page.

## Left to confirm on device

- With Full Access off, does `keyboardLastSeen` still update? If not, "Keyboard added" ticks only once Full Access is on, and the row's wording still holds.

## Out of scope

- A key-height setting. Long-press menus on other keys. Digit hints on the numbers and symbols pages.
