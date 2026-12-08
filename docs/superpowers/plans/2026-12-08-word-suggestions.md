# Word Suggestions (step 1: bar, engine, learning) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Three word suggestions in the strip above the top row. Tapping one finishes the word. Suggestions come
from words the user has typed, then from a small placeholder list that step 2 replaces.

**Architecture:** All logic lives in a new `Suggestions` folder in `KeyboardCore`:
- `ArmenianWord`: what counts as a word, folding, case.
- `WordList`: the built-in list.
- `LearnedWords` and `LearnedWordsSession`: the store, persisted like `EmojiMemory` / `EmojiSession`.
- `SuggestionBar`: the slot order.

`KeyboardSession` computes the ranked suggestions after every change, performs a tap and does the learning.
`KeyboardView` draws the bar in its overlay, never in the cached key caps, and owns the touches that begin in the
strip while the bar shows words. The controller loads the list file off the main thread and wires the view to the
session.

**Tech Stack:** Swift 6, Swift Testing, UIKit (extension), SwiftUI (app).

**Spec:** `docs/superpowers/specs/2026-12-08-word-suggestions-design.md`. Step 2 of its build order (the
generator and the real list) gets its own plan.

## Global Constraints

- No third-party code, no network, no `print` / `os_log` / `Logger`. `KeyboardCore` imports Foundation and
  CoreGraphics only. iOS 17, Swift 6, zero warnings (`make build`).
- No touch-path burst over 8 ms on the iPhone 15 Pro. The bar never invalidates the cached key caps (`CapsState`).
- Full Access off: suggestions and the list work. Learned words last only for the session.
- No timestamps. Recency is a counter.
- Values from the spec:
  - 3 slots, best in the middle, second on the left, third on the right.
  - Learned capacity 5,000. Candidate capacity 1,000. Threshold 3 uses for words not in the list.
  - Only words of 2+ letters are learned. Save after every 10 finished words and when the keyboard disappears.
  - Defaults: "Word suggestions" on, "Remember my words" on.
  - Space-removal punctuation: `։ ՝ , . : ; ? !`.
  - Ignored marks: `՛ ՜ ՞ ՚` (U+055B, U+055C, U+055E, U+055A).
  - Armenian letters: U+0531–U+0556 and U+0561–U+0587.
  - Strip: 32 pt (top margin 40).
- Bar empty when:
  - no letters are being typed;
  - the cursor is inside a word;
  - the field has `autocorrectionType == .no`;
  - "Word suggestions" is off;
  - the host gives no context.
- No learning when the field has `autocorrectionType == .no` or `spellCheckingType == .no`, or while either
  switch is off.
- Every new app string has an Armenian translation (`make l10n`). Run `make test` after every task. Commit each
  task with a conventional-commit message ending in the session's attribution lines.

## Review Focus

1. **The host gives no context** (`documentContextBeforeInput == nil`, as some web views do): the bar is empty,
   nothing is learned, nothing crashes. Test `nilContextShowsNothingAndLearnsNothing` (Task 5).
2. **A host that reports each edit back synchronously while a tap replaces the word**: the tap must delete
   exactly the typed characters, once. Test `pickSurvivesHostReportingEachEdit` (Task 5).
3. **Marks inside the typed word** (`ինչո՞`): matching ignores the mark, and a tap deletes it along with the
   letters. Test `pickDeletesMarksInsideTheTypedWord` (Task 5).
4. **The cursor inside a word** (letters right after the cursor): no suggestions, so a tap can never leave half a
   word behind. Test `cursorInsideAWordHasNoCurrentWord` (Task 1).
5. **A store that keeps nothing (Full Access off), and a fresh session**: learning works for the session, and a
   new session never writes an empty store over saved words before it has loaded them. Tests
   `unwritableStoreKeepsWordsForTheSession` and `freshSessionNeverOverwritesStoredWords` (Task 4).

---

### Task 1: `ArmenianWord`: the word at the cursor, folding and case

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/ArmenianWord.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Suggestions/ArmenianWordTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public struct TypedWord: Equatable, Sendable {
      public let text: String     // as it stands in the field, marks included; text.count characters to delete
      public let letters: String  // marks removed
  }
  public enum ArmenianWord {
      public static func isLetter(_ c: Character) -> Bool
      public static func isIgnoredMark(_ c: Character) -> Bool
      /// The run of letters and marks ending at the cursor; nil when `before` is nil, the run has no letter, or
      /// `after` starts with a letter (cursor inside a word).
      public static func current(before: String?, after: String?) -> TypedWord?
      /// Lowercased, every `և` as `եվ`: the key both sources are matched and stored by.
      public static func folded(_ word: String) -> String
      /// First letter capital, using the keyboard's forms (`և` → `Եվ`, `ու` → `Ու`).
      public static func capitalizedFirst(_ word: String) -> String
      /// All capitals (`և` → `ԵՎ`).
      public static func allCapitals(_ word: String) -> String
      /// `word` in the case of `typed` (marks removed): all capitals when `capsLock` or 2+ typed letters are all
      /// capitals; first capital when typed starts with one; otherwise `word` unchanged (keeps a stored capital).
      public static func matchCase(_ word: String, typed: String, capsLock: Bool) -> String
  }
  ```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func currentWordIsTheRunOfLettersBeforeTheCursor() {
    #expect(ArmenianWord.current(before: "Բարև բար", after: "") == TypedWord(text: "բար", letters: "բար"))
    #expect(ArmenianWord.current(before: "ok ինչո՞", after: nil) == TypedWord(text: "ինչո՞", letters: "ինչո"))
    #expect(ArmenianWord.current(before: "բարև ", after: "") == nil)
    #expect(ArmenianWord.current(before: "abc", after: "") == nil)
    #expect(ArmenianWord.current(before: nil, after: nil) == nil)
    #expect(ArmenianWord.current(before: "x-բար", after: "") == TypedWord(text: "բար", letters: "բար"))
}
@Test func cursorInsideAWordHasNoCurrentWord() {
    #expect(ArmenianWord.current(before: "բար", after: "և") == nil)
    #expect(ArmenianWord.current(before: "բար", after: " ընկեր") != nil)
}
@Test func foldingLowercasesAndSpellsOutEv() {
    #expect(ArmenianWord.folded("Երևան") == "երեվան")
    #expect(ArmenianWord.folded("ԵՎ") == "եվ")
}
@Test func caseUsesTheKeyboardsForms() {
    #expect(ArmenianWord.capitalizedFirst("և") == "Եվ")
    #expect(ArmenianWord.capitalizedFirst("ուր") == "Ուր")
    #expect(ArmenianWord.allCapitals("արև") == "ԱՐԵՎ")
    #expect(ArmenianWord.matchCase("բարև", typed: "Բա", capsLock: false) == "Բարև")
    #expect(ArmenianWord.matchCase("բարև", typed: "ԲԱ", capsLock: false) == "ԲԱՐԵՎ")
    #expect(ArmenianWord.matchCase("բարև", typed: "Բ", capsLock: true) == "ԲԱՐԵՎ")
    #expect(ArmenianWord.matchCase("Երևան", typed: "եր", capsLock: false) == "Երևան")
}
```

- [ ] **Step 2: Run `make test-core`.** Expected: FAIL, `ArmenianWord` not defined.
- [ ] **Step 3: Implement `ArmenianWord.swift`.** Walk `before` backwards over letters and marks. Use the
  Unicode ranges from Global Constraints. `uppercased()` turns `և` into `ԵՒ`, so replace `և` with `եվ` before
  upper-casing.
- [ ] **Step 4: Run `make test-core`.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(core): the Armenian word at the cursor, folding and case`

### Task 2: `WordList` and the placeholder list

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/WordList.swift`
- Create: `KeyboardExtension/Words/words.txt`. This is the placeholder: UTF-8, one word per line, most frequent
  first. Exactly these 50 words, in this order:
  `է ես որ եմ մի և ու իմ ինձ նա ոչ դու թե են այդ այս էլ քեզ եք ինչ այն համար էր բայց հետ մեր ինչպես լավ այո շատ հիմա կարող պետք բարև բարի շնորհակալ ուզում գիտեմ եթե նրան նրանք դա սա մենք դուք տուն մայր հայր Երևան արև`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Suggestions/WordListTests.swift`

**Interfaces:**
- Consumes: `ArmenianWord.folded`
- Produces:
  ```swift
  public struct WordList: Sendable {
      public static let empty: WordList
      public init(words: [String])               // most frequent first; a later word with the same folded form is dropped
      public init?(contentsOf url: URL)          // the file format above; blank lines skipped; nil if unreadable
      public var count: Int { get }
      public func contains(folded: String) -> Bool
      /// Words whose folded form starts with `prefix` (already folded), most frequent first, never one whose
      /// folded form equals `prefix`.
      public func completions(ofFolded prefix: String, limit: Int) -> [String]
  }
  ```

- [ ] **Step 1: Write the failing tests**

```swift
private let list = WordList(words: ["բարև", "բարի", "Երևան", "բարձր", "բար", "երեվան"])
@Test func completionsAreByFrequencyAndSkipTheTypedWord() {
    #expect(list.completions(ofFolded: "բար", limit: 3) == ["բարև", "բարի", "բարձր"])
    #expect(list.completions(ofFolded: "բարև", limit: 3) == [])
}
@Test func evAndEVMatchEachOtherAndDuplicatesKeepTheFirstSpelling() {
    #expect(list.completions(ofFolded: ArmenianWord.folded("Երեվ"), limit: 3) == ["Երևան"])
    #expect(list.count == 5)
    #expect(list.contains(folded: "երեվան"))
}
@Test func readsTheFileFormat() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).txt")
    try "բարև\n\nբարի\n".write(to: url, atomically: true, encoding: .utf8)
    #expect(WordList(contentsOf: url)?.completions(ofFolded: "բա", limit: 3) == ["բարև", "բարի"])
}
```

- [ ] **Step 2: Run `make test-core`.** Expected: FAIL.
- [ ] **Step 3: Implement.** Keep the entries sorted by folded form, each with its rank. Binary-search the prefix
  range, then take the `limit` best ranks in that range. The range is a few thousand entries at most with the
  real list, so a scan inside it is fine. Write the placeholder `words.txt`.
- [ ] **Step 4: Run `make test-core`.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(core): the built-in word list and a placeholder file`

### Task 3: `LearnedWords`: threshold, capacities, spellings, names

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/LearnedWords.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Suggestions/LearnedWordsTests.swift`

**Interfaces:**
- Consumes: `ArmenianWord.folded`, `ArmenianWord.capitalizedFirst`
- Produces:
  ```swift
  public struct LearnedWords: Codable, Equatable, Sendable {
      public static let capacity = 5_000
      public static let candidateCapacity = 1_000
      public static let threshold = 3
      public init()
      /// `word`: letters as typed (marks removed). `isKnown`: in the built-in list. `startsCapitalised`: nil when
      /// auto-capitalisation would have capitalised it anyway (no information about names).
      public mutating func recordUse(of word: String, isKnown: Bool, startsCapitalised: Bool?)
      /// Learned words whose folded form starts with `prefix` and isn't equal to it: by use count, ties to the
      /// most recent. Each word is spelled as the user has spelled it most, lowercased, with a capital first
      /// letter when it is a name.
      public func completions(ofFolded prefix: String, limit: Int) -> [String]
      public func contains(folded: String) -> Bool
      public var learnedCount: Int { get }
      public var candidateCount: Int { get }
  }
  ```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func unknownWordIsLearnedOnItsThirdUse() {
    var w = LearnedWords()
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    #expect(w.completions(ofFolded: "արա", limit: 3) == [])
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    #expect(w.completions(ofFolded: "արա", limit: 3) == ["Արամիկ"])
    #expect(w.candidateCount == 0 && w.learnedCount == 1)
}
@Test func knownWordIsLearnedOnFirstUse() {
    var w = LearnedWords()
    w.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(w.completions(ofFolded: "բա", limit: 3) == ["բարև"])
}
@Test func rankedByCountThenRecency() {
    var w = LearnedWords()
    for word in ["բարի", "բարև", "բարև", "բարձր"] { w.recordUse(of: word, isKnown: true, startsCapitalised: nil) }
    #expect(w.completions(ofFolded: "բար", limit: 3) == ["բարև", "բարձր", "բարի"])
}
@Test func aLowercaseUseClearsTheNameFlagAndSentenceStartsDoNotCount() {
    var w = LearnedWords()
    w.recordUse(of: "Գարուն", isKnown: true, startsCapitalised: nil)  // at a sentence start: no information
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["գարուն"])
    w.recordUse(of: "Գարուն", isKnown: true, startsCapitalised: true)
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["Գարուն"])
    w.recordUse(of: "գարուն", isKnown: true, startsCapitalised: false)
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["գարուն"])
}
@Test func theMostUsedSpellingWins() {
    var w = LearnedWords()
    w.recordUse(of: "Երեվան", isKnown: true, startsCapitalised: true)
    w.recordUse(of: "Երևան", isKnown: true, startsCapitalised: true)
    w.recordUse(of: "Երևան", isKnown: true, startsCapitalised: true)
    #expect(w.completions(ofFolded: "երե", limit: 3) == ["Երևան"])
}
@Test func fullStoresDropTheLeastRecentAndCandidatesNeverPushOutLearnedWords() {
    var w = LearnedWords()
    for i in 0..<LearnedWords.capacity + 1 { w.recordUse(of: "բառ\(i)", isKnown: true, startsCapitalised: nil) }
    #expect(w.learnedCount == LearnedWords.capacity && !w.contains(folded: "բառ0"))
    for i in 0..<LearnedWords.candidateCapacity + 1 { w.recordUse(of: "նոր\(i)", isKnown: false, startsCapitalised: nil) }
    #expect(w.candidateCount == LearnedWords.candidateCapacity && w.learnedCount == LearnedWords.capacity)
}
@Test func survivesARoundTripThroughJSON() throws {
    var w = LearnedWords()
    w.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(try JSONDecoder().decode(LearnedWords.self, from: JSONEncoder().encode(w)) == w)
}
```

(The capacity test uses digits in words only as distinct test keys. `LearnedWords` does not filter; the session
does.)

- [ ] **Step 2: Run `make test-core`.** Expected: FAIL.
- [ ] **Step 3: Implement.** Two dictionaries keyed by folded form, and a `UInt64` clock as in `EmojiMemory`.
  A learned entry holds: count, last use, spellings (a small map from lowercased spelling to count) and an
  `isName` flag. The first informative use sets `isName`; any `false` clears it for good. Evicting the
  least-recent entry is O(n) at 5,000, which is fine: it runs once per finished word, not per key.
- [ ] **Step 4: Run `make test-core`.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(core): learned words with a threshold for unknown words`

### Task 4: Settings and `LearnedWordsSession`

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/LearnedWordsSession.swift`
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/LearnedWords.swift`. Add an extension on
  `SharedSettings`, as `EmojiMemory.swift` does.
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Suggestions/LearnedWordsSessionTests.swift`

**Interfaces:**
- Produces:
  ```swift
  extension SharedSettings {
      public var wordSuggestions: Bool { get nonmutating set }   // default true
      public var rememberWords: Bool { get nonmutating set }     // default true; setting false clears the store
      public var learnedWords: LearnedWords { get nonmutating set }  // empty if unreadable; writes ignored while rememberWords or wordSuggestions is off
      public func clearLearnedWords()
  }
  public struct LearnedWordsSession {
      public static let saveEvery = 10
      public init(settings: SharedSettings)
      public var current: LearnedWords { get }   // loads from the store on first use
      /// No-op while `rememberWords` or `wordSuggestions` is off.
      public mutating func recordUse(of word: String, isKnown: Bool, startsCapitalised: Bool?)
      /// Saves now if anything changed since the last save.
      public mutating func flush()
  }
  ```

- [ ] **Step 1: Write the failing tests.** Copy the `UnwritableDefaults` and `writable()` helpers from
  `EmojiSessionTests.swift`.

```swift
@Test func savesAfterEveryTenFinishedWordsAndOnFlush() {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    for _ in 0..<9 { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }
    #expect(settings.learnedWords == LearnedWords())
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(settings.learnedWords.contains(folded: "բարեվ"))
    s.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    s.flush()
    #expect(settings.learnedWords.contains(folded: "բարի"))
}
@Test func unwritableStoreKeepsWordsForTheSession() {
    var s = LearnedWordsSession(settings: SharedSettings(defaults: UnwritableDefaults(suiteName: "test.\(UUID())")!))
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    #expect(s.current.contains(folded: "բարեվ"))
}
@Test func freshSessionNeverOverwritesStoredWords() {
    let settings = SharedSettings(defaults: writable())
    var first = LearnedWordsSession(settings: settings)
    first.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    first.flush()
    var second = LearnedWordsSession(settings: settings)
    second.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    second.flush()
    #expect(settings.learnedWords.contains(folded: "բարեվ") && settings.learnedWords.contains(folded: "բարի"))
}
@Test func eitherSwitchOffLearnsNothingAndRememberOffClears() {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    settings.rememberWords = false
    #expect(settings.learnedWords == LearnedWords())
    settings.rememberWords = true
    settings.wordSuggestions = false
    var off = LearnedWordsSession(settings: settings)
    off.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    off.flush()
    #expect(off.current == LearnedWords() && settings.learnedWords == LearnedWords())
}
@Test func defaultsAreOn() {
    let settings = SharedSettings(defaults: writable())
    #expect(settings.wordSuggestions && settings.rememberWords)
}
```

- [ ] **Step 2: Run `make test-core`.** Expected: FAIL.
- [ ] **Step 3: Implement.** Follow `EmojiSession`: write, then read back, and stop trusting the store for the
  session if it kept nothing. Keys `wordSuggestions`, `rememberWords`, `learnedWords`.
- [ ] **Step 4: Run `make test-core`.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(core): learned words persisted in the App Group, session-only without it`

### Task 5: `KeyboardSession`: suggestions, tapping, learning

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Suggestions/SuggestionBar.swift`
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Session/TextProxy.swift`
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Session/KeyboardSession.swift`
- Modify: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Session/FakeTextProxy.swift`. Add the two flags,
  defaulting to `false`.
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Suggestions/SuggestionSessionTests.swift` and
  `SuggestionBarTests.swift`

**Interfaces:**
- Consumes: Tasks 1–4.
- Produces:
  ```swift
  // TextProxy gains:
  var autocorrectionDisabled: Bool { get }   // autocorrectionType == .no
  var spellCheckingDisabled: Bool { get }    // spellCheckingType == .no
  public enum SuggestionBar {
      /// Ranked words (best first) to the three slots left to right: [second, best, third]; nil where empty.
      public static func slots(_ ranked: [String]) -> [String?]
  }
  // KeyboardSession gains:
  public private(set) var suggestions: [String]   // best first, at most 3, case matched
  public func setWordList(_ list: WordList)       // then recomputes suggestions
  public func pickSuggestion(_ word: String)
  public func keyboardWillDisappear()             // flushes learned words, drops the pending word and the tap's space
  ```
- Behaviour to build. Every rule below has a test:
  - Suggestions are recomputed at the end of every `perform`, `pickSuggestion`, `textDidChange` and
    `setWordList`:
    1. learned completions first;
    2. then list completions not already shown (compared by folded form);
    3. three at most, case matched via `matchCase`, with caps lock = `state.shift == .locked`.
  - Suggestions are empty when the emoji page shows, when `autocorrectionDisabled` is set, or when
    `settings.wordSuggestions` is off.
  - `pickSuggestion`: `deleteBackward` once per character of `TypedWord.text`, captured before any edit. Then
    insert `word + " "`. Then record a use. Then remember the text before the cursor as it now stands.
  - The next `perform(.symbol(p))`, with `p` in the space-removal set, while the text before the cursor still
    equals that remembered text: `deleteBackward`, then insert `p`. Any other action or change forgets the
    remembered text.
  - A word is finished when `perform` of `.space`, `.returnKey` or `.symbol(s)` (where `s` isn't an ignored mark)
    has a current word before the edit. Record it if it has ≥ 2 letters and learning is allowed.
    `startsCapitalised` is nil when `AutoCapitalization.shouldCapitalize` is true for the text before the word.
    Otherwise it is whether the word's first letter is upper case.
  - Pending word (for the last word of a chat message):
    - Set after every `.letter` perform to the current word.
    - Cleared by `.backspace`, by a finished word, by a tap, and by `keyboardWillDisappear`.
    - On `textDidChange` (the host path): if the text before and after the cursor are both empty, the pending
      word is finished. Otherwise, if the current word's letters differ from the pending word's, it's dropped.
  - `perform` must not call the public `textDidChange`. Use a private refresh, so the host path stays separate.

- [ ] **Step 1: Write the failing tests.** Use a session built with `SharedSettings(defaults: writable())`, and
  `setWordList(WordList(words: ["բարև", "բարի", "բարձր", "ինչու"]))`.

```swift
@Test func slotsPutTheBestInTheMiddle() {
    #expect(SuggestionBar.slots(["ա", "բ", "գ"]) == ["բ", "ա", "գ"])
    #expect(SuggestionBar.slots(["ա"]) == [nil, "ա", nil])
    #expect(SuggestionBar.slots([]) == [nil, nil, nil])
}
// type(_:) is a helper that performs .letter(Letter(String(c))) for each character
@MainActor @Test func typingShowsCompletionsInTheTypedCase()          // "Բար" (auto-cap at field start) → ["Բարև","Բարի","Բարձր"]
@MainActor @Test func pickReplacesTheTypedLettersAndAddsASpace()       // "բար" + pick "բարև" → proxy.text == "x բարև "
@MainActor @Test func punctuationAfterAPickTakesTheSpace()             // pick, then .symbol("։") → "x բարև։"; pick, then .letter → space kept
@MainActor @Test func pickDeletesMarksInsideTheTypedWord()             // proxy.text = "ինչո՞", pick "ինչու" → "ինչու "
@MainActor @Test func pickSurvivesHostReportingEachEdit()              // proxy.onEdit = { s.textDidChange() }; same result as without
@MainActor @Test func nilContextShowsNothingAndLearnsNothing()         // proxy returning nil before → suggestions == [], space learns nothing
@MainActor @Test func noSuggestionsOrLearningWhereTheFieldSaysNo()     // autocorrectionDisabled → []; spellCheckingDisabled → shown but not learned
@MainActor @Test func aFinishedWordIsLearnedAndRanksFirst()            // type "բարձր" + space; type "բար" → suggestions.first == "բարձր"
@MainActor @Test func theLastWordOfAMessageIsLearnedWhenTheHostClearsTheField() // type "բարձր", host sets text = "" and calls textDidChange → learned
@MainActor @Test func aBackspacedOrMovedAwayWordIsNotLearned()         // type "բարձր", backspace, host clears → not learned; type, host moves cursor (text changes), host clears → not learned
@MainActor @Test func suggestionsOffShowsNothing()                     // settings.wordSuggestions = false before settingsDidChange → []
```

"Learned" is checked by typing the prefix again and seeing the word ranked first, ahead of the list's own order.
Use a word that ranks below others in the list.

- [ ] **Step 2: Run `make test-core`.** Expected: FAIL.
- [ ] **Step 3: Implement** `SuggestionBar`, the two `TextProxy` members (`SystemTextProxy` comes in Task 7, so
  the extension won't compile until then; `make test-core` still runs), and the `KeyboardSession` additions.
  `settingsDidChange` also replaces the `LearnedWordsSession`, flushing the old one first.
- [ ] **Step 4: Run `make test-core`.** Expected: PASS, including every existing `KeyboardSessionTests` test.
- [ ] **Step 5: Commit** `feat(core): suggestions, tapping and learning in the keyboard session`

### Task 6: The bar in `KeyboardView`

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Geometry/KeyGeometry+Overlays.swift`. Add slot geometry
  (test in `KeyGeometryTests.swift`).
- Modify: `KeyboardExtension/Keys/KeyboardView.swift`: `suggestions`, the `configure` parameter, the delegate
  method.
- Modify: `KeyboardExtension/Keys/KeyboardView+Touches.swift`: bar touches.
- Modify: `KeyboardExtension/Keys/KeyboardView+Drawing.swift`: `drawSuggestions()`, called first in
  `drawOverlay()` so pop-ups draw over it.
- Modify: `KeyboardExtension/Style/KeyboardStyle.swift`: separator colour, suggestion font size.
- Modify: `KeyboardExtensionTests/KeyboardViewReentrancyTests.swift` and `CursorDragViewTests.swift`. Their fake
  delegates add the new method.
- Test: `KeyboardExtensionTests/SuggestionBarViewTests.swift`; `KeyboardRenderTests.swift` renders one size with
  three words.

**Interfaces:**
- Consumes: `SuggestionBar.slots`
- Produces:
  ```swift
  // KeyGeometry
  public static func suggestionSlots(width: CGFloat, metrics: KeyboardMetrics) -> [CGRect]  // 3 equal, y 0, height metrics.topMargin - 8
  // KeyboardViewDelegate
  func keyboardView(_ view: KeyboardView, didPickSuggestion word: String)
  // KeyboardView.configure gains a trailing parameter
  suggestions: [String?] = [nil, nil, nil]   // already in slot order
  // KeyboardView, for tests
  func ended(touchID id: Int, at point: CGPoint)
  ```
- Touch rules:
  - A touch whose `began` point is inside the slots' union, while at least one slot has a word, belongs to the
    bar. It does not go to the tracker, and `began` returns nil.
  - Its slot highlights in the overlay while the finger stays in it.
  - On lift inside the same slot, if that slot has a word, the view calls `didPickSuggestion`.
  - Moving out of the slot cancels.
  - With every slot empty, the strip behaves as today (nearest key).
  - `cancelInteraction()` clears a bar touch.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func threeEqualSlotsFillTheStrip() {  // core, KeyGeometryTests
    let slots = KeyGeometry.suggestionSlots(width: 402, metrics: .standard(device: .phone, isLandscape: false))
    #expect(slots.count == 3 && slots[1].minX == 134 && slots[2].maxX == 402 && slots[0].height == 32)
}
@MainActor @Test func aTapInTheStripPicksTheWordWhenTheBarHasWords()       // configure with [nil, "բարև", nil]; began+ended at slot 1 centre → delegate got "բարև", no key committed
@MainActor @Test func aTapInTheStripGoesToTheTopRowWhenTheBarIsEmpty()     // [nil, nil, nil]; began at slot 1 centre returns a top-row key
@MainActor @Test func slidingOutOfTheSlotCancelsThePick()                  // began in slot 1, ended at slot 2 centre → nothing picked
@MainActor @Test func aTapOnAnEmptySlotPicksNothing()                      // [nil, "բարև", nil], tap slot 0 → nothing
@MainActor @Test func changingSuggestionsKeepsTheCachedCaps()              // renderedCaps identical before and after configure with new suggestions
```

- [ ] **Step 2: Run `make test-core`, then `make test-sim`.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - Text in `style.text`, system font about 16 pt. A word too wide for its slot shrinks to 75 %, then is
    truncated in the middle.
  - Thin separators between slots that hold words.
  - The pressed slot gets a rounded fill in the pressed-key colour.
  - Drawing happens only in the overlay. `configure` sets `overlay.setNeedsDisplay()` and never touches
    `CapsState`.
- [ ] **Step 4: Run `make test`, then `make snapshots`, and look at the rendered bar in `.build/snapshots/`.**
  Expected: PASS, and three words centred in the strip in light and dark.
- [ ] **Step 5: Commit** `feat(keyboard): suggestion bar drawn in the strip, with its own touches`

### Task 7: Controller wiring and loading the list

**Files:**
- Modify: `KeyboardExtension/SystemTextProxy.swift`. Add `autocorrectionDisabled`, `spellCheckingDisabled` from
  `autocorrectionType` / `spellCheckingType == .no`.
- Modify: `KeyboardExtension/KeyboardViewController.swift`

**Interfaces:**
- Consumes: `KeyboardSession.suggestions`, `setWordList`, `pickSuggestion`, `keyboardWillDisappear`;
  `SuggestionBar.slots`; `didPickSuggestion`.
- Behaviour:
  - `viewDidLoad` starts `Task.detached(priority: .userInitiated) { WordList(contentsOf: url) ?? .empty }`. The URL
    is `Bundle.main.url(forResource: "words", withExtension: "txt")`. Hop back to the main actor, call
    `session.setWordList`, then `reload()`. Load once per process.
  - `reload()` passes `SuggestionBar.slots(session.suggestions)`.
  - `didPickSuggestion`: `feedback.keyPressed()`, `session.pickSuggestion(word)`, `reload()`.
  - `viewWillDisappear` calls `session.keyboardWillDisappear()`.

- [ ] **Step 1: Wire it.** UIKit wiring like this has no unit test of its own here. The session behaviour it calls
  is tested in Task 5.
- [ ] **Step 2: Run `make build`, then `make check-bundle`.** Expected: no warnings, and
  `find .build -path '*KeyboardExtension.appex/words.txt'` prints one path. If XcodeGen didn't pick the file up
  as a resource, add it under the target's `sources` in `project.yml` with `buildPhase: resources`, then
  `make generate`.
- [ ] **Step 3: Check it in the simulator (`make sim-run`).** In "Try it here", type `բար`: `բարև բարի` appear.
  Tap one: the word is finished with a space. Type `։`: the space goes.
- [ ] **Step 4: Run `make test`.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(keyboard): wire suggestions into the controller and load the word list`

### Task 8: App settings and privacy note

**Files:**
- Modify: `ArmenianKeyboard/Settings/AppSettings.swift`. Add `wordSuggestions`, `rememberWords` (`didSet` writes
  through), and `clearLearnedWords()`.
- Modify: `ArmenianKeyboard/Home/SettingsView.swift`
- Modify: `ArmenianKeyboard/Localizable.xcstrings`

**Interfaces:**
- Consumes: Task 4's `SharedSettings` members.
- UI:
  - A new section after the emoji section.
  - `Toggle("Word suggestions")`, with id `settings.wordSuggestions`.
  - `Toggle("Remember my words")` and `Button("Forget learned words", role: .destructive)`. Both are disabled
    while suggestions are off. The button is also disabled while remembering is off.
  - An alert, "Forget learned words?", with "Forget" and "Cancel".
  - Footer: "Learned words are kept only on this phone."
  - The privacy label becomes: "This keyboard never connects to the internet and never stores what you type,
    except your recent emoji and the words it has learned, kept only on this phone."
  - Armenian for every new string. Builder's wording; the owner checks it on the device.

- [ ] **Step 1: Implement and translate.**
- [ ] **Step 2: Run `make l10n`, `make build`, then `make walkthrough-shots`.** Expected: all pass. The
  walkthrough is unaffected, and its Home shot still renders.
- [ ] **Step 3: Commit** `feat(app): word suggestion settings and the privacy note`

### Task 9: Records, device check, push

**Files:**
- Create: `docs/decisions/0010-learned-words.md`, in the format of 0007. Cover the exception, the caps, the
  threshold, the session fallback, and the switches.
- Modify: `docs/decisions/0004-no-dependencies-no-network.md`. Its consequences point to 0010.
- Modify: `docs/architecture.md`. Add the `Suggestions` folder; the bar in `KeyboardView`'s overlay; learned
  words under "Where state lives".
- Modify: `CLAUDE.md`. The hard rule becomes "Nothing typed is stored, except the capped emoji memory and
  learned words (`docs/decisions/0007-…`, `docs/decisions/0010-learned-words.md`)."
- Modify: `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`. Roadmap item 3 points to the
  suggestions spec; autocorrect was dropped by the owner.
- Modify: `.claude/rules/keyboard-core.md`. Add a line that `LearnedWords` follows the same no-timestamp rule.

- [ ] **Step 1: Write the records.** Run `make lint`, then `make test`.
- [ ] **Step 2: Install on the device with the `device-install` skill**, then ask the owner to check:
  - typing feel with the bar;
  - a word learned after three uses;
  - the last word of an iMessage learned;
  - Full Access off: suggestions still show.
- [ ] **Step 3: Run the `profile-keyboard` skill.** Expected: no touch over 8 ms. Also note how long
  `viewWillAppear` takes with a full learned store. Seed one with 5,000 words in a debug build. If it takes over
  16 ms, move the load off the main thread like the list.
- [ ] **Step 4: Commit** `docs: learned words decision and architecture`, **then push** `origin main`.
