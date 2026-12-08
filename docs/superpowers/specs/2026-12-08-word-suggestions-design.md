# Word suggestions above the top row

Date: 2026-12-08 · Status: approved by the owner on 2026-12-08

Decided with the owner in conversation on 2026-12-08. Items marked **(call)** are the designer's proposals, made
in the open; the owner can overturn any of them.

## Intent

While you type a word, three suggestions appear in the strip above the top row; tapping one finishes the word.
The keyboard learns the words its user types, so names, slang and personal vocabulary come up too. This is
roadmap item 3 of `2026-11-27-armenian-keyboard-design.md`, minus autocorrect (owner: "only with a tap").

iOS gives a third-party keyboard no Armenian word data: Apple's predictions are not exposed, and
`UITextChecker.availableLanguages` has no Armenian (checked on the iOS 27.2 simulator, 2026-12-08). So the words
come from a list we ship and from what the user types.

## Goals

- A suggestion bar in the existing 32 pt strip (`docs/decisions/0005-header-strip-for-popups.md`): three slots,
  best match in the middle, second-best on the left, third on the right, as on Apple's keyboard **(call)**.
- Suggestions complete the word being typed, from its first letter. Tapping one replaces the typed part of the
  word with the suggestion and adds a space.
- Two sources, learned words first (owner):
  1. **Learned words**: words the user has typed.
  2. **Built-in list**: common Armenian words shipped with the keyboard.
- Learning (owner): a word not in the built-in list is learned after it has been finished **3 times** (owner
  proposed 5, agreed 3 after discussion). A word in the built-in list counts from its first use.
- Settings in the app (**call**, mirroring the emoji pair): "Word suggestions" on/off, "Remember my words"
  on/off, and "Forget learned words" with a confirmation.

## Non-goals

- **Autocorrect.** The keyboard never changes a word without a tap (owner).
- **Next-word prediction** after a space. Wanted, and the next feature after this one (owner). See "Next".
- Suggestions on the emoji page, or for emoji.
- Contact names and iOS text replacements (`UILexicon`). Possible later; not part of this feature.
- Learning from text the keyboard did not type (paste, dictation, text already in the field).

## Anti-goals

- Any network access. The built-in list is generated on the developer's Mac and shipped inside the app.
- Storing anything typed beyond the learned-word store described below: no sentences, no word order, no
  timestamps, no learning from fields that switch suggestions off.
- Lag. Suggestions must not push a keypress over the 8 ms touch budget on the iPhone 15 Pro.
- A worse keyboard with Full Access off. Suggestions and the built-in list work without it; only keeping learned
  words between sessions needs it (as with recent emoji, `docs/decisions/0007-emoji-memory-on-device-session-fallback.md`).

## Constraints

- No third-party code, no network, no logging (`docs/decisions/0004-no-dependencies-no-network.md`).
- `KeyboardCore` imports Foundation and CoreGraphics only.
- Without Full Access, App Group writes do not persist (found on device, 2026-11-27).
- The keyboard extension has a tight memory limit; the built-in list must stay small in memory (target: under
  10 MB resident for the list and its index).
- Recency is a counter, never a timestamp (`.claude/rules/keyboard-core.md`).

## Approaches

Ruled out before comparing: Apple's `UITextChecker` (no Armenian) and third-party libraries (project rule;
KeyboardKit's autocomplete is also paid).

- **A. The bar is drawn by `KeyboardView` in the strip it already owns. Chosen by the owner.** A new
  `Suggestions` folder in `KeyboardCore` holds the built-in list (a sorted word file, prefix lookup by binary
  search) and the learned store (shaped like `EmojiMemory`). `KeyboardSession` asks for three words after each
  change; `KeyboardView` draws them and resolves taps on its single touch surface. Costs more drawing and touch
  code in `KeyboardView`; keeps pop-ups over the bar, slides from keys and rollover in one place
  (`docs/decisions/0001-uikit-single-touch-surface.md`).
- **B. A separate UIKit view of three buttons above the keys.** Quicker to get on screen, but the strip belongs
  to `KeyboardView` (top-row pop-ups draw there); two stacked views would compete for touches near their edge,
  losing the forgiving touch areas, and pop-up drawing would have to move.

Format of the built-in list **(call)**: a data file bundled as a SwiftPM resource of `KeyboardCore`, not generated
Swift source like `EmojiData.swift`. 30–50 thousand string literals would slow every build and the keyboard's
start-up.

## Behaviour

### What counts as a word

- A run of Armenian letters (U+0531–U+0556, U+0561–U+0587, including `և`). The digraph key `ու` inserts two
  letters and needs no special case.
- The stress and question marks that sit inside Armenian words (`՛ ՜ ՞`, U+055B, U+055C, U+055E) and the
  apostrophe `՚` (U+055A) are ignored for matching and learning: `ինչո՞ւ` is the word `ինչու`.
- Anything else ends a word: space, newline, digits, Latin letters, punctuation, emoji, hyphen.
- **`և` and `եվ` match each other (call).** The 10-column layout has `և` only as a hold on `ե`, so many people
  type `ե`+`վ`. Matching compares words with every `և` treated as `եվ`, so typing `Երեվ` offers `Երևան`. A tap
  inserts the suggestion as it is spelled in the bar; that is the user's visible choice, not autocorrect. The
  learned store and the list are keyed by this folded form, so `Երևան` and `Երեվան` are one word; the bar shows
  the spelling the user has used most, else the list's.
- The word being typed is the run of letters immediately before the cursor, read from the field's
  `documentContextBeforeInput`. When the character just after the cursor is an Armenian letter (the cursor is
  inside a word), or the host gives no context, the bar is empty.

### What the bar shows

- Empty when: no letters are being typed (no next-word prediction yet); the emoji page is open; the field has
  `autocorrectionType == .no` **(call)**; "Word suggestions" is off; nothing matches.
- Otherwise up to three words that start with the typed letters, never the typed text itself. Fewer than three
  matches leave slots empty.
- Ranking: learned words before built-in words; within learned, by use count, ties to the most recently used;
  within built-in, by corpus frequency. A word in both sources ranks as learned **(call)**.
- Case follows the typed word **(call)**: lowercase typed → the word as stored; first letter capital typed →
  first letter capitalised; caps lock or more than one capital typed → all capitals. Capitalising uses the
  layout's own forms (`Letter.title` / `.upper`), because Unicode title-cases `և` to `Եւ` where the keyboard
  types `Եվ`. Words stored with a capital (proper nouns, see below) keep it.
- Updates after every keystroke and whenever the host reports a text or selection change (`textDidChange`).

### Tapping a suggestion

- Deletes the typed letters (and any ignored marks among them) with `deleteBackward`, inserts the suggestion
  and one space, as one action from the user's point of view. Feedback (haptic, click) as for a key.
- Counts as a use of that word for learning.
- **Space before punctuation (call, as Apple does):** if the very next key is one of `։ ՝ , . : ; ? !`, the
  space added by the tap is removed before the punctuation is typed. Any other key, a cursor move, or a host
  text change ends this.
- Auto-capitalisation re-reads the field afterwards, as after any key.

### The strip, touches and pop-ups

- Today a touch anywhere in the strip goes to the nearest top-row key. While the bar shows at least one word,
  a touch that **begins** in the strip belongs to the bar; when the bar is empty, the strip stays with the top
  row as today **(call)**. Whether the top row keeps a few points of the strip's bottom edge is tuned on device.
- A tap selects the slot it lands in; the slot highlights while pressed. Sliding out of the bar before lifting
  cancels **(call)**. A touch that begins on a key and slides up into the bar stays with the key.
- A top-row pop-up or menu draws over the bar; the bar is visible again once it closes.
- Thin separators between slots, text in the key label colour, a word too long for its slot is shrunk, then
  truncated in the middle. Exact styling close to the system keyboard is the builder's.
- The bar is drawn on its own layer: a change of suggestions must not re-render the cached key-cap image
  (`docs/architecture.md`, Performance budget).

### Learning

- A word is **finished** when the keyboard types a word-ending character (space, return, punctuation) right
  after it, or when the user taps a suggestion. Only words of 2 or more letters are learned.
- **The last word of a message (call).** In chat apps the last word is ended by the app's Send button, which
  clears the field. So the session keeps the word the keyboard has just typed as "pending"; if the host then
  empties the field (context before and after the cursor both empty) without the keyboard deleting it, the
  pending word is finished. A cursor move, a backspace into the word, or the keyboard closing drops it unlearned.
- Not learned: words in fields with `autocorrectionType == .no` or `spellCheckingType == .no`, and anything while
  "Remember my words" or "Word suggestions" is off **(call: suggestions off means the keyboard neither shows nor
  learns; the app greys out the two learning rows while it is off)**. iOS never shows third-party keyboards in
  password fields.
- Store (`LearnedWords`, in `KeyboardCore`, shaped like `EmojiMemory`):
  - **Learned**: up to 5,000 words with a use count and a recency counter. When full, the least recently used
    word is dropped **(call)**.
  - **Candidates**: words not in the built-in list, seen fewer than 3 times; up to 1,000, least recent dropped
    when full. A candidate's third use moves it to Learned. Candidates are never suggested. Keeping them apart
    stops pending words from pushing learned ones out **(call)**.
  - Words are stored in lowercase, plus a "capitalised" flag that stays set while every use started with a
    capital letter at a position where auto-capitalisation would not have capitalised it (proper nouns such as
    names) **(call)**.
  - No timestamps; recency is a counter.
- Persisted as JSON in the App Group through `SharedSettings`, like the emoji memory. Saved when the keyboard
  disappears and after every 10 finished words **(call)**, never on every keystroke. Without Full Access the
  store keeps a session-only copy, as `EmojiSession` does.
- "Forget learned words" in the app deletes the store; turning "Remember my words" off also deletes it (as the
  emoji switch does). The keyboard picks up changes when it next appears.
- Defaults: "Word suggestions" on, "Remember my words" on **(call, same as recent emoji)**.

### The built-in list

- Generated by `Tools/words/generate.py` (Python standard library only), committed output, never hand-edited
  (add it to the generated-file hook alongside `EmojiData.swift`).
- Sources:
  - **FrequencyWords**, `content/2018/hy/hy_full.txt` (OpenSubtitles 2018; MIT for code, CC BY-SA 4.0 for
    content): 6,874 words of everyday, spoken Armenian. Small and noisy (e.g. `նչ`, `եվ` for `և`).
  - **Armenian Wikipedia** article text (CC BY-SA), counted by the generator: tens of millions of words of
    written, formal Armenian.
  - Ruled out for now: Leipzig corpora (their site states both CC BY and CC BY-NC), the Eastern Armenian National
    Corpus (no download licence found).
- The generator normalises (ignored marks removed, `եվ` → `և` when it stands alone, words merged by the folded
  `և`/`եվ` form keeping the more frequent spelling), drops words with non-Armenian
  letters, merges the two sources so everyday words are not drowned out by encyclopedic ones, keeps a word's
  capital only when most of its occurrences are capitalised, and keeps the top 30,000–50,000 words. Exact
  weighting, filtering and size are the builder's, judged by the owner trying it.
- The source files are downloaded on the developer's Mac when regenerating; only the FrequencyWords file (114 KB)
  and the generated list are committed. Not the Wikipedia dump.
- Licence: the generated list is CC BY-SA 4.0. A `LICENSE` next to it names both sources, and the app credits
  them (a line under Settings → Privacy, or an "About" row) **(call)**. Our code is unaffected.
- Loading: the list is read when the keyboard appears, off the main thread; until it has loaded, the bar shows
  learned words only. Opening the keyboard must not wait on it.

## Build order (owner)

1. **Bar, engine and learning**, with a tiny placeholder list for tests. Ships on its own: useful once a few
   words have been learned.
2. **Built-in list**: generator, licence, credits. If its quality disappoints, step 1 already stands.

## App changes

- Settings: a "Word suggestions" section with the switch, "Remember my words", and "Forget learned words" (with
  an alert, as "Clear recent emoji" has). Armenian translations for every string (`make l10n`).
- The privacy note changes from "…never stores what you type, except your recent emoji…" to name learned words
  too, kept only on this phone. Exact wording is the builder's, in both languages.

## Records to update when built

- `docs/decisions/0010-learned-words.md`: the second exception to "nothing typed is stored", its limits and the
  Full Access fallback; amend the consequences of 0004.
- `docs/architecture.md`: the `Suggestions` folder, where the bar lives, where learned words live.
- `CLAUDE.md` hard rule "Nothing typed is stored, except the capped emoji memory": add learned words.
- `2026-11-27-armenian-keyboard-design.md` roadmap: item 3 split; autocorrect dropped by the owner.

## Testing

- Core (`swift test`): word extraction from context (marks, digraphs, cursor inside a word, nil context);
  prefix lookup and ranking; case following; learning threshold, both capacities and eviction; capital flag;
  persistence and the session-only fallback; tap replacement and the space-before-punctuation rule through
  `KeyboardSession` with a fake `TextProxy`, including a host that reports changes back synchronously.
- Simulator: the bar renders at every keyboard size, light and dark (`make snapshots`); a touch in the strip
  goes to the bar when it has words and to the top row when it is empty.
- Generator: a test with a small fixture input (`make hooks-test` runs the script tests).
- Device: typing feel with the bar; `profile-keyboard` shows no touch over 8 ms with the full list loaded;
  memory with the list loaded.

## Left to the builder

- Data structures for lookup (sorted array and binary search is enough at this size) and the file format.
- Bar styling, separators, press highlight, how long words are fitted.
- Exact ranking formula inside each source, and the generator's weighting, filtering and list size.
- How many points of the strip the top row keeps while the bar shows words, tuned on device.

## Next

- **Next-word prediction** (owner, 2026-12-08: "handle that feature next"). Needs word-pair counts for the
  built-in side (from Wikipedia text; the lists found carry no pairs) and, to learn, storing pairs of words the
  user typed, which is more revealing than single words and needs its own privacy decision.
- Contact names and text replacements from `UILexicon`.

## Changes from the final review (2026-12-08)

- Learned words are stored as tab-separated lines, not JSON (a full store took about 20 ms each way as JSON).
  Saves run on a background queue, so the key press that finishes a word never waits for one. Loads read through
  the same queue, so a keyboard that reappears never reads a store older than its last save.
- A keyboard left open while the app turns a switch on, or forgets the words (iPad multitasking), no longer
  overwrites the store or writes forgotten words back. `clearLearnedWords` bumps a generation counter that open
  keyboards check.
- Only words the keyboard typed are learned, as the Non-goals say. Text that was pasted, dictated or already in
  the field is not learned when a space follows it.
- A tap on the bar while another finger holds a key commits that key first, as a second key would. The tap then
  picks the word that was shown when the finger landed.
- Smaller fixes (owner: "proceed with the smaller issues"):
  - A mark right after the cursor (`ինչո|՞ւ`) counts as inside a word: no suggestions.
  - The bar is empty while text is selected.
  - Words in all capitals, and capitals at a sentence start (whatever the auto-capitalisation switch says), say
    nothing about names; all-capital uses don't vote for a spelling.
  - A mark typed after the last word (`բարձր՜`) keeps it for learning when the message is sent.
  - Punctuation typed on the 123 page right after a tap still takes the tap's space.
  - A stored value the keyboard can't read is left alone; learning lasts for the session.
  - The word list loads once per process even if two keyboards ask at the same time.
  - The bar is drawn on its own layer, so key presses don't redraw it.

## Changes from step 2, the built-in list (2026-12-09)

- `make words` generates `KeyboardExtension/Words/words.txt` (50,000 words, about 0.9 MB, about 270 KB compressed)
  with `Tools/words/generate.py`. Wikipedia is read from the markup dump: the plain-text CirrusSearch dumps stopped
  in December 2025. The list and its licence file (`words-LICENSE.txt`) live in `KeyboardExtension/Words/`, not
  in `KeyboardCore`; Settings › Privacy credits both sources.
- Values: Wikipedia minimum 5 uses; score = Wikipedia per-million + 3 × subtitles per-million, the subtitle part
  capped at 100 × the Wikipedia part (the subtitle corpus is only 24,458 words, so one film's words would crowd
  in); subtitle counts below 3 ignored, and only words with 50+ Wikipedia uses that are not names or acronyms get
  the boost; at most 3 uses of a word counted per article; articles under 150 words (mostly bot-written stubs) not
  counted; folded length ≥ 2.
- Case: a capital says nothing about names at a sentence start, after an opening quote or list marker, right
  after another capitalised word (Միացյալ Նահանգներ), or in an all-capitals word. A word is written as a name when
  90 % of the remaining uses have a capital, and all in capitals when 90 % of all uses are (ԱՄՆ, ԽՍՀՄ).
- Not counted as running text: headings, reference sections (Ծանոթագրություններ, Աղբյուրներ, Գրականություն,
  Արտաքին հղումներ, Տես նաև), abbreviations (a word of up to 3 letters before `.`), and endings hyphenated to a
  non-letter (`ԱՊՀ-ին`, `20֊րդ`, `1990-ական`). Look-alike marks between letters (`˜ ’ ´ ˚ °`, and `՝` after a
  single letter) and Armenian ligatures are read as part of the word; classical `եւ` is read as `և`.
- `make words` caches the dump's counts in `.build/words/counts.pickle` and prints what the bar would offer after
  about 50 common prefixes; Settings › Privacy links the licence.
- Measured on a Mac (M2, optimised build): the list loads in about 160 ms off the main thread; a lookup takes
  0.7 ms after one letter and 0.1 ms after three.
