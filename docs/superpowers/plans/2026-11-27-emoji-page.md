# Emoji Page Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The smiley key opens our own Apple-style emoji page inside the keyboard. It has the categories, sideways scrolling, skin tones, and a Frequently Used section remembered on the phone.

**Architecture:**
- `KeyboardCore` holds the emoji catalog, generated once from Unicode data into a compact string literal and parsed lazily. It also holds the version gate and `EmojiMemory`, the pure logic for Frequently Used and tones, persisted through `SharedSettings`.
- The extension adds `EmojiView`, a UIKit view with a horizontal `UICollectionView`. The controller swaps it in for `KeyboardView` when the engine's state says the emoji page is open.

**Tech Stack:** Swift 5.10+, UIKit, Swift Testing, Python 3 (generator only, run by hand).

**Spec:** `docs/superpowers/specs/2026-11-27-emoji-page-design.md`. It amends `2026-11-27-armenian-keyboard-design.md` and `2026-11-27-keyboard-revisions-design.md`.

**Run order:** Tasks 6–7 of `docs/superpowers/plans/2026-11-27-keyboard-revisions.md` first (app home, settings, walkthrough, amended there), then this plan, then that plan's Task 8 (acceptance).

## Global Constraints

- iOS 17.0 minimum. No network code. No third-party dependencies. Public APIs only.
- Nothing typed is stored or logged. The only exception is `EmojiMemory`: at most 30 base emoji with use counts, and at most 30 base emoji with a chosen tone. No timestamps; recency is an increasing counter.
- `KeyboardCore` imports Foundation and CoreGraphics only. The extension loads no images or fonts from disk. Emoji are text in the system font, and icons are SF Symbols.
- Everything except haptics works with Full Access off.
- Keyboard height and the bottom row are unchanged: 282 pt in iPhone portrait.
- Commands: `scripts/test-all.sh` (core and tracker tests). Build with `xcodegen generate && xcodebuild -project ArmenianKeyboard.xcodeproj -scheme ArmenianKeyboard -destination 'generic/platform=iOS Simulator' build-for-testing`. Device install as in the revisions plan.
- Commit after every task.

## Review Focus

1. **iOS 17.0 must never show an emoji it can't draw.** Emoji 15.1 and 16.0 must be absent at a 15.0 cap. Test in Task 1.
2. **A full store whose 30 emoji were all used more than once.** Expected: a brand-new emoji still enters Frequently Used, evicting the least recently used one. Test in Task 2.
3. **Switch off, then on.** Expected: the store is emptied when turned off, writes are ignored while off, and it starts empty when turned back on. Test in Task 2.
4. **Unreadable store** (no App Group in the build, or no write access with Full Access off). Expected: no crash. Frequently Used works for the session from memory. Test in Task 2 (`SharedSettings(defaults: nil)`), with session behaviour in Task 4.
5. **Keyboard dismissed while delete repeats or the tone strip is open.** Expected: nothing inserted, timers stopped, strip gone. This is a rule in Task 4, checked on the device in Task 5.

---

### Task 1: Emoji catalog, tones and version gate

**Files:**
- Create: `Tools/emoji/emoji-test.txt` (Unicode's latest `https://unicode.org/Public/emoji/latest/emoji-test.txt`, committed for reproducible regeneration), `Tools/emoji/generate.py`, `Packages/KeyboardCore/Sources/KeyboardCore/EmojiData.swift` (generated), `Packages/KeyboardCore/Sources/KeyboardCore/EmojiCatalog.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/EmojiCatalogTests.swift`

**Interfaces:**
- Produces:

```swift
public enum EmojiCategory: Int, CaseIterable, Sendable {
    case frequent, smileysPeople, animalsNature, foodDrink, activity, travelPlaces, objects, symbols, flags
    public var title: String          // Armenian, exact copy below
    public var symbolName: String     // SF Symbol for the bottom bar
}
public enum SkinTone: Int, CaseIterable, Codable, Sendable { case none, light, mediumLight, medium, mediumDark, dark }
public struct Emoji: Hashable, Sendable {
    public let base: String           // fully-qualified, default tone
    public let version: Double        // emoji version, e.g. 15.1
    public let tones: [String]?       // the five uniform-tone forms, light → dark; nil if no tones
    public func text(in tone: SkinTone) -> String   // base for .none or when tones == nil
}
public enum EmojiCatalog {
    public static func emoji(in category: EmojiCategory, maxVersion: Double) -> [Emoji]   // .frequent → []
    public static func maxEmojiVersion(iOS: OperatingSystemVersion) -> Double
}
```

- **Generator:**
  - Reads `emoji-test.txt` and keeps `fully-qualified` lines.
  - A line whose name ends in `: <tone> skin tone` (exactly one uniform tone) becomes a tone form of the base with the same name before the colon. Lines with two different tones are dropped.
  - Unicode groups map to categories: Smileys & Emotion and People & Body → smileysPeople; Component → dropped; the rest by name.
  - Apple-placement overrides, applied in the generator:
    - to symbols: Unicode subgroup `heart` (❤️ 💘 💔 …), plus `hundred points`, `anger symbol`, `speech balloon`, `eye in speech bubble`, `left speech bubble`, `right anger bubble`, `thought balloon`, `zzz`;
    - to animalsNature: Unicode subgroup `sky & weather`.
  - Output: `EmojiData.swift` with one `static let raw = """ … """` string, one line per base emoji: `category<TAB>version<TAB>base<TAB>tone1 tone2 tone3 tone4 tone5` (the tone field is empty if there are none), in Unicode order within each category. `EmojiCatalog` parses it once into a lazy static.
- **Version table** (`maxEmojiVersion`): iOS < 17.4 → 15.0; < 18.4 → 15.1; < 26.4 → 16.0; else 17.0. Before relying on the 26.4 → 17.0 row, confirm against Apple's iOS 26.4 release notes. If it can't be confirmed, use 16.0 for all of 26.x and ledger it.
- **Titles:** frequent `Հաճախ օգտագործվող`, smileysPeople `Սմայլիկներ և մարդիկ`, animalsNature `Կենդանիներ և բնություն`, foodDrink `Սնունդ և խմիչք`, activity `Զբաղմունքներ`, travelPlaces `Ճամփորդություն և վայրեր`, objects `Առարկաներ`, symbols `Նշաններ`, flags `Դրոշներ`.
- **Symbols:** `clock`, `face.smiling`, `pawprint`, `fork.knife`, `soccerball`, `car`, `lightbulb`, `heart`, `flag`.

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import KeyboardCore

private func bases(_ c: EmojiCategory, _ v: Double = 99) -> [String] { EmojiCatalog.emoji(in: c, maxVersion: v).map(\.base) }
private func find(_ s: String) -> Emoji { EmojiCategory.allCases.flatMap { EmojiCatalog.emoji(in: $0, maxVersion: 99) }.first { $0.base == s }! }

@Test func categoriesFollowApple() {
    #expect(bases(.smileysPeople).first == "😀"); #expect(bases(.frequent).isEmpty)
    #expect(bases(.symbols).contains("❤️") && bases(.symbols).contains("💯") && !bases(.smileysPeople).contains("❤️"))
    #expect(bases(.animalsNature).contains("☀️") && !bases(.travelPlaces).contains("☀️"))
    #expect(bases(.flags).contains("🇦🇲")); #expect(!bases(.smileysPeople).contains("👍🏽"))   // tones are not separate entries
}
@Test func tonesComeFromUnicode() {
    #expect(find("👍").text(in: .medium) == "👍🏽"); #expect(find("☝️").text(in: .dark) == "☝🏿")
    #expect(find("👩‍💻").text(in: .light) == "👩🏻‍💻"); #expect(find("😀").tones == nil)
    #expect(find("😀").text(in: .dark) == "😀")
}
@Test func newerEmojiAreHiddenOnOlderIOS() {                    // Review Focus 1
    let all15 = EmojiCategory.allCases.flatMap { EmojiCatalog.emoji(in: $0, maxVersion: 15.0) }
    #expect(all15.allSatisfy { $0.version <= 15.0 }); #expect(!all15.map(\.base).contains("🙂‍↔️"))   // 15.1
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 17, minorVersion: 0, patchVersion: 0)) == 15.0)
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 17, minorVersion: 4, patchVersion: 0)) == 15.1)
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 18, minorVersion: 4, patchVersion: 0)) == 16.0)
}
@Test func everyCategoryButFrequentHasEmojiAndTitles() {
    for c in EmojiCategory.allCases where c != .frequent { #expect(bases(c, 15.0).count > 50) }
    #expect(EmojiCategory.smileysPeople.title == "Սմայլիկներ և մարդիկ")
}
```

- [ ] **Step 2:** Run `scripts/test-all.sh`. Expected: compile failure (`EmojiCatalog` undefined).
- [ ] **Step 3:** Download `emoji-test.txt`, write the generator, generate `EmojiData.swift`, and implement `EmojiCatalog.swift`.
- [ ] **Step 4:** Run `scripts/test-all.sh`. Expected: all pass. Run the build command. Expected: `TEST BUILD SUCCEEDED`, with the core package's compile time not noticeably slower (a single string literal, not an array literal).
- [ ] **Step 5:** Commit: `feat(core): emoji catalog with Apple categories, tones and version gate`.

---

### Task 2: EmojiMemory and its storage

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/EmojiMemory.swift`
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/SharedSettings.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/EmojiMemoryTests.swift`

**Interfaces:**
- Produces:

```swift
public struct EmojiMemory: Codable, Equatable, Sendable {
    public static let capacity = 30
    public init()
    public mutating func recordUse(of base: String)
    public var frequent: [String] { get }                       // by count desc, ties → most recent
    public func tone(for base: String) -> SkinTone              // .none if unknown
    public mutating func setTone(_ tone: SkinTone, for base: String)
}
extension SharedSettings {
    public var rememberEmoji: Bool { get nonmutating set }      // default true; false deletes emojiMemory
    public var emojiMemory: EmojiMemory { get nonmutating set } // empty if absent; set ignored while rememberEmoji is false
    public func clearEmojiMemory()
}
```

- Rules:
  - Recency is an internal increasing `UInt64` counter.
  - When a new base arrives and the uses store is full, the entry with the lowest last-use counter goes.
  - The tones store is separate, also capped at 30, and evicts the least recently set.
  - `setTone(.none, …)` removes the entry.
  - Persisted as JSON `Data` under the key `emojiMemory`.

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import KeyboardCore

private func temp() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func frequentOrdersByCountThenRecency() {
    var m = EmojiMemory(); m.recordUse(of: "😀"); m.recordUse(of: "👍"); m.recordUse(of: "👍"); m.recordUse(of: "❤️")
    #expect(m.frequent == ["👍", "❤️", "😀"])
}
@Test func newEmojiAlwaysGetsIntoAFullStore() {                 // Review Focus 2
    var m = EmojiMemory()
    let thirty = (0..<30).map { String(UnicodeScalar(0x1F600 + $0)!) }
    for e in thirty { m.recordUse(of: e); m.recordUse(of: e) }
    m.recordUse(of: "🇦🇲")
    #expect(m.frequent.count == 30); #expect(m.frequent.contains("🇦🇲")); #expect(!m.frequent.contains(thirty[0]))
}
@Test func tonesAreRememberedAndCapped() {
    var m = EmojiMemory(); m.setTone(.medium, for: "👍"); #expect(m.tone(for: "👍") == .medium)
    for i in 0..<30 { m.setTone(.dark, for: String(UnicodeScalar(0x1F466 + i)!)) }
    #expect(m.tone(for: "👍") == .none)
}
@Test func switchOffDeletesAndBlocksWrites() {                   // Review Focus 3
    let s = SharedSettings(defaults: temp()); var m = EmojiMemory(); m.recordUse(of: "😀"); s.emojiMemory = m
    s.rememberEmoji = false; #expect(s.emojiMemory == EmojiMemory())
    s.emojiMemory = m; #expect(s.emojiMemory == EmojiMemory())
    s.rememberEmoji = true; #expect(s.emojiMemory == EmojiMemory())
    s.emojiMemory = m; #expect(s.emojiMemory.frequent == ["😀"])
    s.clearEmojiMemory(); #expect(s.emojiMemory == EmojiMemory()); #expect(s.rememberEmoji)
}
@Test func unreadableStoreGivesEmptyMemory() {                   // Review Focus 4
    let s = SharedSettings(defaults: nil); var m = EmojiMemory(); m.recordUse(of: "😀"); s.emojiMemory = m
    #expect(s.emojiMemory == EmojiMemory()); #expect(s.rememberEmoji)
}
```

- [ ] **Step 2:** Run `scripts/test-all.sh`. Expected: compile failure.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `scripts/test-all.sh`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): emoji memory capped at 30, stored only while remembering is on`.

---

### Task 3: Engine — the smiley key opens the emoji page

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Key.swift`, `TypingEngine.swift`, `KeyboardTests/TouchTrackerTests.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/TypingEngineTests.swift`

**Interfaces:**
- Produces:
  - `KeyboardState` gains `public var showsEmoji: Bool` (default false; the memberwise init gets a defaulted parameter).
  - `handle(.emojiKeyboard)` sets `showsEmoji = true` and returns `[]`.
  - `handle(.switchPage(p))` sets `page = p` and `showsEmoji = false`.
  - `KeyAction.isSystemKeyboardSwitch` is true for `.nextKeyboard` only.
  - Emoji are inserted with `handle(.symbol(text))`, which leaves shift alone.
- Tracker tests that used the emoji key as a system switch now use a globe key: `Key(id: "nextKeyboard", action: .nextKeyboard, width: .units(1.2))`.

- [ ] **Step 1: Write the failing test.** Replace `emojiKeyAdvancesAndIsASystemSwitch` with:

```swift
@Test func smileyOpensEmojiPageAndABCClosesIt() {
    var e = TypingEngine(); #expect(e.handle(.emojiKeyboard, at: 0) == []); #expect(e.state.showsEmoji)
    #expect(e.handle(.symbol("😀"), at: 1) == [.insert("😀")])
    _ = e.handle(.switchPage(.letters), at: 2); #expect(!e.state.showsEmoji)
    #expect(!KeyAction.emojiKeyboard.isSystemKeyboardSwitch && KeyAction.nextKeyboard.isSystemKeyboardSwitch)
}
```

- [ ] **Step 2:** Run `scripts/test-all.sh`. Expected: compile failure (`showsEmoji`).
- [ ] **Step 3:** Implement and update the tracker tests.
- [ ] **Step 4:** Run `scripts/test-all.sh` and the build command. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): smiley key opens the emoji page`.

---

### Task 4: EmojiView and controller wiring

**Files:**
- Create: `Keyboard/EmojiView.swift`
- Modify: `Keyboard/KeyboardViewController.swift`

**Interfaces:**
- Consumes: Tasks 1–3, `KeyGeometry.menuCells`, `DeleteRepeat`, `Feedback`.
- Produces:

```swift
protocol EmojiViewDelegate: AnyObject {
    func emojiView(_ view: EmojiView, didPick text: String, base: String)
    func emojiView(_ view: EmojiView, didChooseTone tone: SkinTone, for base: String)
    func emojiViewDidPress(_ view: EmojiView)             // touch-down, for feedback
    func emojiViewDidTapABC(_ view: EmojiView)
    func emojiViewDidDelete(_ view: EmojiView)            // once on touch-down, then on each repeat
    func emojiView(_ view: EmojiView, forwardSystemSwitchTouch event: UIEvent)   // the globe, when shown
}
final class EmojiView: UIView {
    weak var delegate: EmojiViewDelegate?
    func configure(memory: EmojiMemory, maxVersion: Double, showsGlobe: Bool, showsDismiss: Bool, isDark: Bool, metrics: KeyboardMetrics)
    func cancelInteraction()                               // hides the tone strip, stops delete repeat
}
```

- **Layout:**
  - Header label in the 40 pt top strip: the current category's `title`, 13 pt, secondary colour, 12 pt from the left.
  - A horizontally scrolling `UICollectionView` (compositional layout, one section per non-empty category, columns of `rows` cells).
  - `rows` = `max(1, floor(gridHeight / 40))`, where gridHeight = height − 40 strip − bottom bar.
  - Cells are 40 pt with the emoji at 30 pt, drawn by a reused `UILabel`.
  - Bottom bar, the height of one key row from `metrics`: ABC (`ԱԲԳ`), the globe if `showsGlobe`, the 9 category symbols (the current one tinted), delete, and dismiss if `showsDismiss`.
- **Behaviour:**
  - Frequently Used is the first section when it isn't empty. The view opens on it, or on Smileys & People when it is empty.
  - Tap inserts `emoji.text(in: memory.tone(for: base))`.
  - Long press (0.4 s) on a toned emoji shows the six forms in a strip placed with `KeyGeometry.menuCells(count: 6, above: cellFrame, in: bounds)`. Slide to choose. Lift on a form calls `didChooseTone`, then `didPick` with that form. Lift outside picks nothing.
  - Delete fires once on touch-down, then repeats using `DeleteRepeat` while held.
  - `cancelInteraction` runs on `willMove(toWindow: nil)` and from the controller's `viewWillDisappear`.
- **Controller:**
  - It owns `emojiView` next to `keyboardView` and shows exactly one, based on `engine.state.showsEmoji`.
  - It keeps `var emojiMemory`, loaded from `SharedSettings` on `viewWillAppear` and each time the page opens. On `didPick`, if `settings.rememberEmoji`: `recordUse` in RAM, then save. The RAM copy is the session fallback (Review Focus 4).
  - `didPick` performs `engine.handle(.symbol(text))`.
  - `ABC` performs `engine.handle(.switchPage(.letters))` and then `syncContext()`.
  - Delete uses `engine.handle(.backspace)`.
  - Feedback is `feedback.keyPressed()` on press, picks and delete repeats.

- [ ] **Step 1:** Implement `EmojiView` and the wiring.
- [ ] **Step 2:** Run `scripts/test-all.sh` and the build command. Expected: all pass, `TEST BUILD SUCCEEDED`, no warnings from Keyboard/.
- [ ] **Step 3:** Commit: `feat(keyboard): emoji page with categories, tones, frequently used`.

---

### Task 5: Device and simulator check, speed

- [ ] **Step 1:** Install on the iPhone 15 Pro. With the owner, check:
  - The smiley opens the page, and ABC returns with correct auto-capitalisation.
  - Categories, their order and the header names. Tapping a bar symbol jumps to its category.
  - Long press 👍 → tones → 👍🏽 is inserted, and 👍 then shows as 👍🏽.
  - Frequently Used fills after use and survives closing the keyboard.
  - Delete repeats, and dismissing the keyboard while holding delete or with the tone strip open inserts nothing.
  - Light and dark.
- [ ] **Step 2:** Time Profiler while the owner scrolls and taps for 30 s. Use the burst analysis from the revisions work: the median main-thread burst is under 4 ms and none is over 16 ms except the first page open. Fix and re-measure if not.
- [ ] **Step 3:** If the iOS 17.0 simulator runtime is installed: install, open the emoji page, and scroll every category. Expected: no blank boxes and no split sequences. If it isn't installed, ledger that it wasn't run.
- [ ] **Step 4:** Commit any fixes: `fix(keyboard): emoji page device findings`.

---

### Task 6: App — emoji memory settings

**Files:**
- Modify: `App/Home/SettingsView.swift`, `App/Localizable.xcstrings`

- Settings gains a section:
  - "Remember recent emoji" toggle, bound to `SharedSettings().rememberEmoji`, with the footnote "Kept only on this phone."
  - "Clear recent emoji" button, which calls `clearEmojiMemory()`, is disabled while the switch is off, and shows a confirmation alert.
- The privacy note becomes "This keyboard never connects to the internet and never stores what you type, except your recent emoji, kept only on this phone."
- English and Armenian strings for all three.

- [ ] **Step 1:** Implement.
- [ ] **Step 2:** Run the build command. Expected: `TEST BUILD SUCCEEDED`, no missing-localisation warnings.
- [ ] **Step 3:** On the device: turn the switch off → Frequently Used is gone on the next page open. Turn it on → it starts empty. Clear empties it.
- [ ] **Step 4:** Commit: `feat(app): recent emoji setting and clear`.
