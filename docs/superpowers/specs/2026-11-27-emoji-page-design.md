# Emoji Page — Design

Date: 2026-11-27
Amends: `2026-11-27-armenian-keyboard-design.md` (which listed an emoji page as a non-goal) and `2026-11-27-keyboard-revisions-design.md` (emoji key, option B).

## Intent

The owner wants emoji inside the Armenian keyboard, the way Apple's English keyboard offers them. The first try, handing over to Apple's Emoji keyboard, was rejected in use as "a no go": it takes two hops, depends on keyboard order, and leaves our keyboard. A third-party keyboard cannot open Apple's emoji panel, so we draw our own page that looks and behaves like Apple's.

## Goals

- The smiley key left of the space bar opens an emoji page inside our keyboard, with no switch to another keyboard.
- It looks and works like Apple's emoji keyboard: the same emoji images (the system emoji font), the same categories in the same order, horizontal scrolling, a category bar at the bottom, ABC to return, and delete.
- Skin tones by long press, remembered per emoji.
- A "Frequently Used" section, remembered on the phone.
- It feels as fast as the letters page.

## Non-goals

- Emoji search (Apple's search field needs a typing field inside the keyboard; a separate project).
- Emoji suggestions while typing, Memoji, stickers, GIFs.
- The two-tone picker for multi-person emoji (👫, 🧑‍🤝‍🧑). Those emoji offer the uniform tones only.

## Anti-goals

- Any network access.
- Storing anything beyond the emoji used and the chosen tones. No letters, no text, no timestamps of typing sessions.
- Showing an emoji the device cannot draw (a blank box or a split sequence).
- A page that stalls when opened or scrolled.

## Decided by the owner

- Approach A: our own emoji page (option B, the system hand-over, was tried and rejected).
- Recents option 2: remembered on the phone, emoji only, about 30 items. Skin tones are remembered under the same rule. The app gets a **"Remember recent emoji"** switch (on by default) and a **"Clear"** button. The privacy note becomes: *"Never connects to the internet. Never stores what you type, except your recent emoji, kept only on this phone."*

## Constraints

- Keyboard extensions have a tight memory limit (tens of MB). The emoji grid must reuse cells and draw on demand, never pre-render all emoji.
- No images or fonts loaded from disk. Emoji are text drawn with the system font; category icons are SF Symbols.
- iOS 17 minimum. Newer emoji exist only on newer iOS versions.
- Whether the extension can write to the App Group with Full Access off is still unverified (see "To verify").

## Approaches

- **A. Our own page — chosen.** Full control and stays inside the keyboard. Costs the emoji data, a grid view and storage for recents.
- B. Hand over to Apple's Emoji keyboard (`handleInputModeList`). Built, tried on the device, rejected by the owner.
- C. A short fixed strip of popular emoji in the header strip. Rejected: it is not the native experience the owner asked for.

## Design

**Entry and exit.**
- The smiley key (`emojiKeyboard`) stops being a system switch. A tap opens the emoji page. No long-press behaviour.
- ABC on the emoji page returns to the letters page. Auto-capitalisation re-evaluates from the text on return.
- The globe key, when the system requires it, keeps its system behaviour on every page, the emoji page included.

**Layout** (iPhone portrait: same 282 pt height as the letters page, so nothing jumps):
- **Header strip (40 pt):** the name of the category on screen, left-aligned, in secondary text, as Apple does. Names are in Armenian, like every other label on the keyboard. This is the builder's call; the keyboard has no localisation, and English is a one-line change if the owner prefers it.
- **Grid:** emoji in columns that scroll horizontally, category after category without gaps. Cells are about 40 pt with emoji at about 30 pt. 5 rows fit in portrait (40 + 5 × 40 + 40 ≈ 282 pt) and 3 in landscape on iPhone. iPad gets more rows and columns at the same cell size. The header name follows the category under the leftmost visible column.
- **Bottom bar (about 40 pt):** ABC (plus the globe when the system requires it, plus dismiss on iPad), then one SF Symbol per category, then delete. Tapping a category scrolls to its start. The current category's symbol is highlighted.

**Categories** (Apple's order and grouping; the owner asked for "the same emojis menu used in the native English keyboard"):
1. Frequently Used
2. Smileys & People (Unicode "Smileys & Emotion" + "People & Body")
3. Animals & Nature
4. Food & Drink
5. Activity
6. Travel & Places
7. Objects
8. Symbols
9. Flags

The symbol for each category is the builder's call, close to Apple's.

**Matching Apple's placement (builder's call).** Within each category, Unicode's order. Where Apple visibly moves emoji between categories, follow Apple, using a small override table in the generator:
- hearts, 💯, 💢, 💬, 💭 and 💤 go to Symbols;
- weather and sky (☀️ 🌙 ⭐ 🌈 ☁️ ❄️ 🔥 💧 🌊 and the like) go to Animals & Nature.

The table is reviewed with each new emoji release.

**Emoji data.**
- Generated once from Unicode's `emoji-test.txt` and committed as Swift source in `KeyboardCore`. No runtime file loading.
- Only fully-qualified emoji, in Unicode's order within each group.
- Each base emoji records its emoji version and whether it accepts skin tones.
- Tone variants are not listed separately; they are produced by applying a modifier.

**Which emoji show.** Never show an emoji the running iOS cannot draw. The method is a table from iOS version to the newest supported emoji version, taken from Apple's release notes (for example iOS 17.0 → Emoji 15.0, 17.4 → 15.1, 18.4 → 16.0). This was chosen over a font check because it can be unit-tested without an iOS 17 device. It is checked on the owner's iPhone for the current iOS, and on an iOS 17.0 simulator if the owner allows the runtime download.

**Tapping and holding.**
- **Tap:** inserts the emoji in its remembered tone, plays the key click and haptic (gated like every key), and records it in Frequently Used.
- **Long press** (0.4 s, as on keys) on an emoji that accepts tones: shows a strip with the default and the five tones above the finger, positioned like key menus. Slide and lift inserts that tone and remembers it for that emoji.
- **Delete:** deletes one character per press and repeats when held, as on the letters page. iOS removes a whole emoji as one character.
- **Rollover and cancel:** the same touch rules as keys. A cancelled touch inserts nothing.

**Frequently Used and tone memory** (pure logic in `KeyboardCore`, storage injected; the caps are the builder's call, to keep "about 30" literally true):
- The store holds at most 30 base emoji, each with a use count and a last-use order.
- Each use adds 1 to that emoji's count.
- An emoji not yet in a full store evicts the least recently used one, so new favourites always get in.
- Frequently Used shows the stored emoji by count, with ties going to the most recent.
- Remembered tones are a separate store of at most 30 base emoji. The least recently toned one is evicted when it is full.
- Emoji are shown in their remembered tone.
- Turning "Remember recent emoji" off deletes both stores at once, stops recording, and hides the section. Turning it back on starts empty. Off means gone, as a person would expect.
- "Clear" deletes both stores and leaves the switch as it is.
- Fresh install: Frequently Used is empty. The section shows a one-line hint in the header ("Ձեր հաճախ օգտագործվող էմոջիները") and the page opens on Smileys & People. Once it has content, the page opens on Frequently Used, as Apple's does.
- The keyboard re-reads the stores each time the page opens, so a Clear done in the app applies the next time the page is shown.

**Storage.**
- Stored in `SharedSettings` (App Group), next to the existing settings: `rememberEmoji: Bool` (default true), the recents counts, and the tone choices.
- Without a readable store, it falls back to in-memory for the session, then to defaults, the same rule as the other settings.

**Speed.** On the iPhone 15 Pro, opening the page, a tap and scrolling stay under 16 ms of main-thread work per frame, checked with Time Profiler as was done for the letters page.

## Left to the builder

- Exact cell size, spacing, header and bar styling, close to Apple's.
- Category symbols.
- The emoji-availability method (see "Which emoji show").
- The internal storage format for counts and tones.

## Changes from the device check (owner, 2026-11-27)

- **No category title:** the header text is removed. The grid starts 10 pt from the top and its rows share the freed height. The highlighted bar symbol alone shows the current category.
- **No edge fade:** iOS 26's default scroll-edge fade covered the top row, so it is turned off on every edge.
- **The clock symbol** appears only when Frequently Used has emoji, so it is never shown while "Remember recent emoji" is off.

## Where the app parts go

The companion app's home and settings screens (revisions plan, Tasks 6–7) are not built yet. They are built first, unchanged except as noted here.
- Settings gains the "Remember recent emoji" switch, the "Clear" button and the new privacy note.
- The walkthrough's emoji step (written for the rejected option B: "put Emoji right after Armenian Phonetic") is dropped. The smiley key needs no setup.

## Verified on device (2026-11-27)

- With Full Access off, App Group writes do not persist. Frequently Used and tones are kept in memory for the keyboard session (`EmojiSession`: it writes, reads back, and stops trusting a store that kept nothing). They are gone after the keyboard closes. With Full Access on, they persist.

## To verify on device (original note)

- App Group writes with Full Access off. If they fail, recents and tones last only for the session when Full Access is off. The switch and Clear in the app still work, because the app can write.
