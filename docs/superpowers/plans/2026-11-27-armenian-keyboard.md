# Armenian Phonetic Keyboard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An iOS/iPadOS app that installs a five-row Armenian phonetic keyboard with taller keys, forgiving touch targets and haptic feedback, plus a companion app that walks the user through enabling it.

**Architecture:** A UIKit-free Swift package (`KeyboardCore`) holds the layout as data, the typing rules as a pure state machine, and key geometry and hit-testing. A UIKit keyboard extension draws whatever layout it is given on a single touch surface and forwards key actions to the core. A SwiftUI app provides the walkthrough and settings, shared with the extension through an App Group.

**Tech Stack:** Swift 5.10+, UIKit (extension), SwiftUI (app), Swift Testing (`import Testing`), XcodeGen, Xcode 16+.

**Spec:** `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`

## Global Constraints

- Deployment target: iOS and iPadOS 17.0.
- No network code and no third-party dependencies in any target.
- Public APIs only. The `AppleKeyboards` user-defaults key and any KVC access to private properties are ruled out.
- Nothing typed is stored or logged anywhere, including `print` and `os_log`.
- Everything except haptics must work with Full Access off.
- `KeyboardCore` must not import UIKit or SwiftUI. Foundation and CoreGraphics only.
- The extension must not load images or fonts from disk; draw with system fonts and SF Symbols.
- Identifiers, defined once in `project.yml`: app `com.example.armkeyboard`, extension `com.example.armkeyboard.keyboard`, App Group `group.com.example.armkeyboard`, display name `Armenian Phonetic`.
- Unicode: `։` is U+0589, `և` is U+0587, `ու` is U+0578 U+0582, `֊` is U+058A, `֏` is U+058F, `․` is U+2024.
- Commit after every task. The repository is created in Task 1.

## Review Focus

1. **No text context.** The host field returns `nil` before the cursor (empty field, secure field, some web views). Expected: treated as the start of a field, no crash. Test in Task 4.
2. **Backspace with nothing to delete, and after ու.** Expected: no state corruption on empty; one press after `ու` leaves `ո`; shift is re-evaluated afterwards. Test in Task 4.
3. **Touch cancelled mid-press** (incoming call, system edge swipe, keyboard dismissed while a finger is down, or while delete is repeating). Expected: no character inserted, no key left highlighted, repeat timer stopped. Test in Task 7 (tracker) and manual check in Task 8.
4. **Touch outside any key** (top margin, gaps, screen edge) and **empty or zero-width layout** during rotation. Expected: nearest key wins; zero-size bounds produce no frames and no crash. Test in Task 5.
5. **Shared settings unreadable** (Full Access off, App Group missing in a free-signed build). Expected: defaults apply (haptics on, sound on), no crash, no haptic call without Full Access. Test in Task 6.

---

## File Structure

```
project.yml
.gitignore
App/
  ArmenianKeyboardApp.swift      app entry, picks walkthrough or home
  Onboarding/OnboardingView.swift  three-step walkthrough
  Onboarding/SetupStatus.swift   detection of keyboard-enabled and Full Access
  Home/HomeView.swift            status, try-it field, link to settings
  Home/SettingsView.swift        haptics and sound toggles
  Localizable.xcstrings          English and Armenian strings
  App.entitlements
Keyboard/
  KeyboardViewController.swift   proxy <-> engine <-> view wiring
  KeyboardView.swift             drawing of keys, pop-up, alternates menu
  TouchTracker.swift             touch state machine (UIKit-free logic, lives here because only the extension uses it)
  Feedback.swift                 haptics and click sound
  Info.plist
  Keyboard.entitlements
Packages/KeyboardCore/
  Package.swift
  Sources/KeyboardCore/
    Key.swift                    Letter, KeyAction, Key, KeyRow, Page
    ArmenianLayout.swift         the three pages as data
    TypingEngine.swift           state machine: actions -> effects
    AutoCapitalization.swift     shouldCapitalize(context)
    KeyGeometry.swift            metrics, frames, nearest-key hit test
    SharedSettings.swift         App Group settings
    ReturnKeyLabel.swift         Armenian return-key labels
    DeleteRepeat.swift           repeat schedule
  Tests/KeyboardCoreTests/       one test file per source file
```

Core tests run with `swift test --package-path Packages/KeyboardCore`.
App and extension build with:

```bash
xcodegen generate && xcodebuild -project ArmenianKeyboard.xcodeproj -scheme ArmenianKeyboard \
  -destination 'generic/platform=iOS Simulator' build
```

Both commands need full Xcode selected (`xcode-select -p` must not point at CommandLineTools).

---

### Task 1: Repository and project skeleton

**Files:**
- Create: `.gitignore`, `project.yml`, `Packages/KeyboardCore/Package.swift`, `Packages/KeyboardCore/Sources/KeyboardCore/Key.swift` (placeholder `public enum Page`), `Packages/KeyboardCore/Tests/KeyboardCoreTests/SmokeTests.swift`, `App/ArmenianKeyboardApp.swift`, `App/App.entitlements`, `Keyboard/KeyboardViewController.swift`, `Keyboard/Info.plist`, `Keyboard/Keyboard.entitlements`

**Interfaces:**
- Produces: Xcode project `ArmenianKeyboard.xcodeproj` (generated, git-ignored) with scheme `ArmenianKeyboard`; targets `ArmenianKeyboard` (app) and `KeyboardExtension` (app extension), both depending on local package `KeyboardCore`.

- [ ] **Step 1:** Confirm tooling: `xcode-select -p` shows an Xcode path and `xcodebuild -version` reports 16 or later. If not, stop and tell the owner. Install XcodeGen with `brew install xcodegen`.
- [ ] **Step 2:** `git init`; write `.gitignore` covering `*.xcodeproj`, `.build/`, `DerivedData/`, `.DS_Store`, `xcuserdata/`. Move the owner's `Screenshot 2026-11-27 at 5.33.27 PM.png` to `docs/reference/layout-reference.png`.
- [ ] **Step 3:** Write `Package.swift`: library `KeyboardCore`, platforms `.iOS(.v17)` and `.macOS(.v14)` (macOS so `swift test` runs on the host), test target `KeyboardCoreTests`.
- [ ] **Step 4:** Write `SmokeTests.swift` with one test `@Test func pagesExist() { #expect(Page.allCases.count == 3) }` and `public enum Page: CaseIterable, Sendable { case letters, numbers, symbols }`. Run `swift test --package-path Packages/KeyboardCore`. Expected: 1 test passes.
- [ ] **Step 5:** Write `project.yml` with the identifiers from Global Constraints as top-level settings (`PRODUCT_BUNDLE_IDENTIFIER` per target, `DEVELOPMENT_TEAM: ""`), deployment target 17.0, devices iPhone and iPad, App Group entitlement on both targets, extension embedded in the app. The extension `Info.plist` `NSExtension` dictionary:

```
NSExtensionPointIdentifier = com.apple.keyboard-service
NSExtensionPrincipalClass  = $(PRODUCT_MODULE_NAME).KeyboardViewController
NSExtensionAttributes:
  PrimaryLanguage = hy
  RequestsOpenAccess = true
  IsASCIICapable = false
  PrefersRightToLeft = false
```

- [ ] **Step 6:** Stub `ArmenianKeyboardApp` (a `Text("Armenian Phonetic")`) and `KeyboardViewController: UIInputViewController` (empty view, 270 pt height constraint).
- [ ] **Step 7:** Run the build command above. Expected: `BUILD SUCCEEDED`.
- [ ] **Step 8:** Commit: `chore: project skeleton with app, keyboard extension and core package`.

---

### Task 2: Layout as data

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Key.swift`
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/ArmenianLayout.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/ArmenianLayoutTests.swift` (delete `SmokeTests.swift`)

**Interfaces:**
- Produces:

```swift
public struct Letter: Equatable, Hashable, Sendable {
    public let lower: String, title: String, upper: String
    public init(lower: String, title: String, upper: String)
    public init(_ lower: String)            // title == upper == lower.uppercased()
}
public enum KeyAction: Equatable, Hashable, Sendable {
    case letter(Letter)                     // output depends on shift
    case symbol(String)                     // fixed output
    case shift, backspace, space, returnKey, nextKeyboard, dismissKeyboard
    case switchPage(Page)
}
public enum KeyWidth: Equatable, Hashable, Sendable { case unit, units(Double), flexible }
public struct Key: Equatable, Hashable, Identifiable, Sendable {
    public let id: String                   // unique within a page, e.g. "letter.ու", "shift"
    public let action: KeyAction
    public let width: KeyWidth
    public let alternates: [Letter]         // long-press menu; empty for most keys
}
public struct KeyRow: Equatable, Sendable {
    public let leading: [Key], center: [Key], trailing: [Key]
    public var keys: [Key] { leading + center + trailing }
}
public struct LayoutOptions: Equatable, Sendable {
    public var showsGlobe: Bool, showsDismiss: Bool
}
public struct PageLayout: Equatable, Sendable {
    public let columns: Int                 // 11 for letters, 10 for numbers and symbols
    public let rows: [KeyRow]
}
public enum ArmenianLayout {
    public static func layout(for page: Page, options: LayoutOptions) -> PageLayout
}
```

- Fixed content. Letters page, `columns = 11`, all letter rows in `center`:
  - Row 1: է թ փ ձ ջ և ր չ ճ ժ շ
  - Row 2: ք ո ե ռ տ ը ու ի օ պ խ
  - Row 3: ա ս դ ֆ գ հ յ կ լ then symbols `,` and `։`
  - Row 4: leading `shift` (`.units(1.4)`), center զ ղ ց վ բ ն մ ծ, trailing `backspace` (`.units(1.4)`)
  - Row 5: leading `switchPage(.numbers)` (`.units(1.5)`) then `nextKeyboard` (`.units(1.2)`, only if `showsGlobe`); center `space` (`.flexible`); trailing symbol `.` (`.units(1.2)`), `returnKey` (`.units(2)`), then `dismissKeyboard` (`.units(1.2)`, only if `showsDismiss`)
  - `և` is `Letter(lower: "և", title: "Եվ", upper: "ԵՎ")`. `ու` is `Letter(lower: "ու", title: "Ու", upper: "ՈՒ")` with `alternates: [Letter("ւ")]`.
- Numbers and symbols pages, `columns = 10`: rows exactly as in the spec's "Numbers and symbols pages" block. Row 3 has the page-switch key leading (`.units(1.4)`) and backspace trailing (`.units(1.4)`). Bottom row as on the letters page with the first key `switchPage(.letters)`.

- [ ] **Step 1: Write the failing tests**

```swift
let opts = LayoutOptions(showsGlobe: false, showsDismiss: false)

@Test func lettersPageMatchesReference() {
    let rows = ArmenianLayout.layout(for: .letters, options: opts).rows
    #expect(rows.count == 5)
    #expect(lowers(rows[0]) == ["է","թ","փ","ձ","ջ","և","ր","չ","ճ","ժ","շ"])
    #expect(lowers(rows[1]) == ["ք","ո","ե","ռ","տ","ը","ու","ի","օ","պ","խ"])
    #expect(outputs(rows[2]) == ["ա","ս","դ","ֆ","գ","հ","յ","կ","լ",",","։"])
    #expect(lowers(rows[3]) == ["զ","ղ","ց","վ","բ","ն","մ","ծ"])
}
@Test func everyArmenianLetterExceptBareYiwnHasAKey() {
    // U+0561...U+0586 is ա...ֆ; U+0582 (ւ) is reachable only via ու and its alternate
    let typed = Set(allLetterKeys(.letters).map(\.lower).joined().unicodeScalars)
    for v in 0x0561...0x0586 { #expect(typed.contains(Unicode.Scalar(v)!)) }
    #expect(allLetterKeys(.letters).filter { $0.lower == "ւ" }.isEmpty)
}
@Test func specialLetters() {
    #expect(key("letter.և").action == .letter(Letter(lower: "և", title: "Եվ", upper: "ԵՎ")))
    #expect(key("letter.ու").alternates == [Letter("ւ")])
    #expect(Letter("ւ").upper == "Ւ")
}
@Test func globeAndDismissAreOptional() {
    #expect(!ids(.letters, opts).contains("nextKeyboard"))
    #expect(Set(ids(.letters, LayoutOptions(showsGlobe: true, showsDismiss: true)))
        .isSuperset(of: ["nextKeyboard", "dismissKeyboard"]))
}
@Test func keyIDsAreUniquePerPage() {
    for page in Page.allCases { let i = ids(page, opts); #expect(Set(i).count == i.count) }
}
@Test func numbersPageHasArmenianMarks() {
    #expect(Set(outputs(.numbers)).isSuperset(of: ["՞","՜","՛","՝","«","»","֊"]))
    #expect(Set(outputs(.symbols)).isSuperset(of: ["֏","․"]))
}
```

Write the small helpers (`lowers`, `outputs`, `ids`, `key`, `allLetterKeys`) at the top of the test file.

- [ ] **Step 2:** Run `swift test --package-path Packages/KeyboardCore`. Expected: compile failure, `ArmenianLayout` undefined.
- [ ] **Step 3:** Implement the types in `Key.swift` and the three pages in `ArmenianLayout.swift`.
- [ ] **Step 4:** Run the tests. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): Armenian phonetic layout as data`.

---

### Task 3: Typing engine — shift, letters, pages

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/TypingEngine.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/TypingEngineTests.swift`

**Interfaces:**
- Consumes: `Letter`, `KeyAction`, `Page` from Task 2.
- Produces:

```swift
public enum ShiftState: Equatable, Sendable { case off, on, locked }
public struct KeyboardState: Equatable, Sendable { public var page: Page; public var shift: ShiftState }
public enum Effect: Equatable, Sendable {
    case insert(String), deleteBackward, advanceToNextKeyboard, dismissKeyboard
}
public struct TypingEngine: Sendable {
    public static let doubleTapInterval: TimeInterval = 0.3
    public private(set) var state: KeyboardState      // starts .letters, .off
    public init()
    public mutating func handle(_ action: KeyAction, at time: TimeInterval) -> [Effect]
    public func output(for letter: Letter) -> String  // lower / title / upper by shift
    public func label(for key: Key) -> String?        // text to draw; nil for icon keys
}
```

- Rules:
  - `.letter`: insert `output(for:)`; if shift was `.on` it becomes `.off`; `.locked` stays.
  - `.symbol`: insert the string; shift unchanged.
  - `.shift`: `.locked` → `.off`. Otherwise, if the previous `.shift` was less than `doubleTapInterval` ago → `.locked`; else toggle `.off` ↔ `.on`. Any other action in between resets the double-tap window.
  - `.space`: insert `" "`; on `.numbers` or `.symbols`, page returns to `.letters`.
  - `.returnKey`: insert `"\n"`. `.backspace`: `[.deleteBackward]`. `.nextKeyboard`, `.dismissKeyboard`: the matching effect.
  - `.switchPage(p)`: page becomes `p`; shift unchanged; no effects.
  - `label(for:)`: letters use `output(for:)`; symbols use their string; `.switchPage(.numbers)` → `"123"`, `.switchPage(.symbols)` → `"#+="`, `.switchPage(.letters)` → `"ԱԲԳ"`; others `nil`.

- [ ] **Step 1: Write the failing tests**

```swift
let a = Letter("ա"); let u = Letter(lower: "ու", title: "Ու", upper: "ՈՒ")
let ev = Letter(lower: "և", title: "Եվ", upper: "ԵՎ")

@Test func lowercaseByDefault() {
    var e = TypingEngine(); #expect(e.handle(.letter(a), at: 0) == [.insert("ա")])
}
@Test func shiftCapitalisesOneLetterThenReleases() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.letter(u), at: 1) == [.insert("Ու")])
    #expect(e.state.shift == .off)
    #expect(e.handle(.letter(u), at: 2) == [.insert("ու")])
}
@Test func doubleTapLocksAndThirdTapReleases() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.2)
    #expect(e.state.shift == .locked)
    #expect(e.handle(.letter(ev), at: 1) == [.insert("ԵՎ")])
    #expect(e.handle(.letter(u), at: 2) == [.insert("ՈՒ")])
    #expect(e.state.shift == .locked)
    _ = e.handle(.shift, at: 3); #expect(e.state.shift == .off)
}
@Test func slowSecondTapTogglesOff() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.5)
    #expect(e.state.shift == .off)
}
@Test func letterBetweenShiftTapsResetsDoubleTap() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.letter(a), at: 0.1)
    _ = e.handle(.shift, at: 0.2); #expect(e.state.shift == .on)
}
@Test func symbolsIgnoreShift() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.symbol("։"), at: 1) == [.insert("։")]); #expect(e.state.shift == .on)
}
@Test func pageSwitchingAndSpaceReturn() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.1)
    _ = e.handle(.switchPage(.numbers), at: 1); #expect(e.state.page == .numbers)
    #expect(e.handle(.space, at: 2) == [.insert(" ")])
    #expect(e.state == KeyboardState(page: .letters, shift: .locked))
}
@Test func passThroughActions() {
    var e = TypingEngine()
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
    #expect(e.handle(.returnKey, at: 0) == [.insert("\n")])
    #expect(e.handle(.nextKeyboard, at: 0) == [.advanceToNextKeyboard])
    #expect(e.handle(.dismissKeyboard, at: 0) == [.dismissKeyboard])
}
@Test func labelsFollowShift() {
    var e = TypingEngine(); let k = Key(id: "letter.ու", action: .letter(u), width: .unit, alternates: [])
    #expect(e.label(for: k) == "ու"); _ = e.handle(.shift, at: 0); #expect(e.label(for: k) == "Ու")
}
```

- [ ] **Step 2:** Run the tests. Expected: compile failure, `TypingEngine` undefined.
- [ ] **Step 3:** Implement `TypingEngine` per the rules above.
- [ ] **Step 4:** Run the tests. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): typing engine with shift, caps lock and pages`.

---

### Task 4: Auto-capitalisation and text context

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/AutoCapitalization.swift`
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/TypingEngine.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/AutoCapitalizationTests.swift`

**Interfaces:**
- Produces:

```swift
public enum CapitalizationMode: Sendable { case none, words, sentences, allCharacters }
public struct TextContext: Equatable, Sendable {
    public var before: String?              // text before the cursor; nil when the host gives none
    public var mode: CapitalizationMode
}
public enum AutoCapitalization {
    public static func shouldCapitalize(_ context: TextContext) -> Bool
}
extension TypingEngine {
    /// Call after every applied edit and whenever the host reports a text or selection change.
    public mutating func contextDidChange(_ context: TextContext)
}
```

- Rules for `shouldCapitalize`:
  - `.none` → false. `.allCharacters` → true.
  - `before` nil, empty, or whitespace only → true (for `.words` and `.sentences`).
  - `.words` → true when `before` ends in whitespace.
  - `.sentences` → true when `before` ends in a newline, or ends in `։` followed by one or more spaces. `։` with no space after it → false. `.`, `?`, `!` do not trigger.
- Rules for `contextDidChange`: `.locked` is never changed. If `shouldCapitalize` → shift `.on`, remembered as automatic. Otherwise, if shift is `.on` and was set automatically → `.off`. A shift the user tapped on stays on. A user tap on shift clears the automatic flag.

- [ ] **Step 1: Write the failing tests**

```swift
func ctx(_ s: String?, _ m: CapitalizationMode = .sentences) -> TextContext { .init(before: s, mode: m) }

@Test(arguments: [nil, "", "   ", "Բարև։ ", "Բարև։  ", "տող\n"] as [String?])
func capitalisesAtSentenceStart(before: String?) { #expect(AutoCapitalization.shouldCapitalize(ctx(before))) }

@Test(arguments: ["Բարև", "Բարև ", "Բարև։", "end. ", "what? ", "wow! "])
func doesNotCapitaliseMidSentence(before: String) { #expect(!AutoCapitalization.shouldCapitalize(ctx(before))) }

@Test func modes() {
    #expect(!AutoCapitalization.shouldCapitalize(ctx(nil, .none)))
    #expect(AutoCapitalization.shouldCapitalize(ctx("աբ", .allCharacters)))
    #expect(AutoCapitalization.shouldCapitalize(ctx("աբ ", .words)))
    #expect(!AutoCapitalization.shouldCapitalize(ctx("աբ", .words)))
}
@Test func engineShiftsAtStartAndReleasesAfterOneLetter() {
    var e = TypingEngine(); e.contextDidChange(ctx(nil)); #expect(e.state.shift == .on)
    #expect(e.handle(.letter(Letter("բ")), at: 0) == [.insert("Բ")])
    e.contextDidChange(ctx("Բ")); #expect(e.state.shift == .off)
}
@Test func automaticShiftDropsWhenCursorMovesMidWord() {
    var e = TypingEngine(); e.contextDidChange(ctx("")); e.contextDidChange(ctx("Բար"))
    #expect(e.state.shift == .off)
}
@Test func manualShiftSurvivesContextChange() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); e.contextDidChange(ctx("Բար"))
    #expect(e.state.shift == .on)
}
@Test func capsLockSurvivesContextChange() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.1)
    e.contextDidChange(ctx("Բար")); #expect(e.state.shift == .locked)
}
@Test func backspaceOnEmptyFieldKeepsEngineConsistent() {     // Review Focus 2
    var e = TypingEngine(); e.contextDidChange(ctx(nil))
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
    e.contextDidChange(ctx(nil)); #expect(e.state == KeyboardState(page: .letters, shift: .on))
}
@Test func backspaceAfterDigraphLeavesFirstLetter() {          // Review Focus 2
    // The engine emits one deleteBackward; the host removes one character, leaving "ո".
    var e = TypingEngine(); _ = e.handle(.letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")), at: 0)
    #expect(e.handle(.backspace, at: 1) == [.deleteBackward])
    #expect("ու".dropLast() == "ո")
}
@Test func noAutoShiftInNoneMode() {                           // Review Focus 1
    var e = TypingEngine(); e.contextDidChange(ctx(nil, .none)); #expect(e.state.shift == .off)
}
```

- [ ] **Step 2:** Run the tests. Expected: compile failure.
- [ ] **Step 3:** Implement `AutoCapitalization` and `contextDidChange`.
- [ ] **Step 4:** Run all core tests. Expected: all pass, including Task 3's.
- [ ] **Step 5:** Commit: `feat(core): auto-capitalisation from text context`.

---

### Task 5: Key geometry and hit-testing

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/KeyGeometry.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/KeyGeometryTests.swift`

**Interfaces:**
- Consumes: `PageLayout`, `KeyRow`, `Key`, `KeyWidth`.
- Produces:

```swift
public enum DeviceClass: Sendable { case phone, pad }
public struct KeyboardMetrics: Equatable, Sendable {
    public var rowPitch: CGFloat      // key height + vertical gap
    public var gap: CGFloat           // gap between keys, both axes
    public var topMargin: CGFloat
    public var bottomMargin: CGFloat
    public func height(rows: Int) -> CGFloat   // topMargin + rows * rowPitch + bottomMargin
    public static func standard(device: DeviceClass, isLandscape: Bool) -> KeyboardMetrics
}
public struct KeyFrame: Equatable, Sendable {
    public let key: Key
    public let frame: CGRect          // the visible key cap
    public let row: Int
}
public enum KeyGeometry {
    public static func frames(for layout: PageLayout, in size: CGSize, metrics: KeyboardMetrics) -> [KeyFrame]
    public static func nearest(to point: CGPoint, in frames: [KeyFrame]) -> KeyFrame?
}
```

- Metric values: gap 6, topMargin 8, bottomMargin 2 everywhere. `rowPitch`: phone portrait 52, phone landscape 38, pad portrait 62, pad landscape 74. Phone portrait total for five rows: 8 + 260 + 2 = 270.
- Frame rules: `unit = size.width / columns`. A key's slot is `unit × factor` wide and `rowPitch` tall; its visible frame is the slot inset by `gap / 2` on every side. `leading` keys are laid out from x = 0, `trailing` keys end at `size.width`, `center` keys are centred in the space between them. A `.flexible` key takes all remaining width in its row. `size.width <= 0` returns `[]`.
- `nearest`: the frame with the smallest distance from the point to the rectangle (0 when inside); ties go to the earlier frame; `nil` only when `frames` is empty.

- [ ] **Step 1: Write the failing tests**

```swift
let m = KeyboardMetrics.standard(device: .phone, isLandscape: false)
let letters = ArmenianLayout.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))
let size = CGSize(width: 393, height: m.height(rows: 5))
var frames: [KeyFrame] { KeyGeometry.frames(for: letters, in: size, metrics: m) }

@Test func phonePortraitHeightIs270() { #expect(m.height(rows: 5) == 270); #expect(m.rowPitch - m.gap == 46) }
@Test func everyKeyGetsAFrameInsideBounds() {
    #expect(frames.count == letters.rows.flatMap(\.keys).count)
    for f in frames { #expect(CGRect(origin: .zero, size: size).contains(f.frame)) }
}
@Test func framesDoNotOverlap() {
    for (i, a) in frames.enumerated() { for b in frames.dropFirst(i + 1) { #expect(!a.frame.intersects(b.frame)) } }
}
@Test func topRowHasElevenEqualKeys() {
    let row = frames.filter { $0.row == 0 }; #expect(row.count == 11)
    #expect(Set(row.map { ($0.frame.width * 100).rounded() }).count == 1)
    #expect(abs(row[0].frame.width - (393.0 / 11 - 6)) < 0.01)
}
@Test func fourthRowLettersAreCentredAndUnitWidth() {
    let row = frames.filter { $0.row == 3 }
    #expect(row.first!.key.id == "shift" && row.first!.frame.minX == 3)
    #expect(row.last!.key.id == "backspace" && abs(row.last!.frame.maxX - 390) < 0.01)
    let lettersMid = (row[1].frame.minX + row[8].frame.maxX) / 2
    #expect(abs(lettersMid - 393.0 / 2) < 0.01)
}
@Test func spaceFillsRemainingWidth() {
    let row = frames.filter { $0.row == 4 }
    let total = row.reduce(0) { $0 + $1.frame.width + 6 }
    #expect(abs(total - 393) < 0.01)
}
@Test func touchInGapOrMarginGoesToNearestKey() {              // Review Focus 4
    let first = frames[0]
    #expect(KeyGeometry.nearest(to: CGPoint(x: 0, y: 0), in: frames) == first)
    let betweenRows = CGPoint(x: first.frame.midX, y: first.frame.maxY + 1)
    #expect(KeyGeometry.nearest(to: betweenRows, in: frames) == first)
    #expect(KeyGeometry.nearest(to: CGPoint(x: 9999, y: 9999), in: frames)?.key.action == .returnKey)
}
@Test func degenerateSizesProduceNoFrames() {                  // Review Focus 4
    #expect(KeyGeometry.frames(for: letters, in: .zero, metrics: m).isEmpty)
    #expect(KeyGeometry.nearest(to: .zero, in: []) == nil)
}
@Test func allPagesAndOptionsLayOut() {
    for page in Page.allCases { for g in [false, true] { for d in [false, true] {
        let l = ArmenianLayout.layout(for: page, options: .init(showsGlobe: g, showsDismiss: d))
        let f = KeyGeometry.frames(for: l, in: CGSize(width: 320, height: 270), metrics: m)
        #expect(f.allSatisfy { $0.frame.width > 10 })
    } } }
}
```

- [ ] **Step 2:** Run the tests. Expected: compile failure.
- [ ] **Step 3:** Implement `KeyboardMetrics` and `KeyGeometry`.
- [ ] **Step 4:** Run all core tests. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): key frames and nearest-key hit testing`.

---

### Task 6: Shared settings, return-key labels, delete repeat

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/SharedSettings.swift`, `ReturnKeyLabel.swift`, `DeleteRepeat.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/SharedSettingsTests.swift`, `ReturnKeyLabelTests.swift`, `DeleteRepeatTests.swift`

**Interfaces:**
- Produces:

```swift
public struct SharedSettings: @unchecked Sendable {
    public static let appGroup = "group.com.example.armkeyboard"
    public init(defaults: UserDefaults? = UserDefaults(suiteName: SharedSettings.appGroup))
    public var hapticsEnabled: Bool { get nonmutating set }       // default true
    public var soundEnabled: Bool { get nonmutating set }         // default true
    public var onboardingCompleted: Bool { get nonmutating set }  // default false
    public var keyboardLastSeen: Date? { get }                    // nil until recorded
    public var fullAccessLastSeen: Date? { get }
    public func recordKeyboardSeen(hasFullAccess: Bool, at date: Date)
}
public enum ReturnKeyKind: Sendable { case `default`, search, go, send, done, next, join }
public enum ReturnKeyLabel {
    public static func text(for kind: ReturnKeyKind) -> String?   // nil means draw the return symbol
}
public enum DeleteRepeat {
    public static let initialDelay: TimeInterval = 0.4
    public static func interval(heldFor: TimeInterval) -> TimeInterval
}
```

- `SharedSettings` with `defaults == nil`: getters return the defaults above, setters and `recordKeyboardSeen` do nothing. `recordKeyboardSeen` always sets `keyboardLastSeen`; it sets `fullAccessLastSeen` only when `hasFullAccess` is true.
- Return labels: search `Որոնել`, go `Գնալ`, send `Ուղարկել`, done `Պատրաստ`, next `Հաջորդ`, join `Միանալ`, default `nil`.
- `DeleteRepeat.interval`: 0.1 while `heldFor < 2.0`, then 0.04.

- [ ] **Step 1: Write the failing tests**

```swift
func temp() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func defaultsWhenNothingStored() {
    let s = SharedSettings(defaults: temp())
    #expect(s.hapticsEnabled && s.soundEnabled && !s.onboardingCompleted)
    #expect(s.keyboardLastSeen == nil && s.fullAccessLastSeen == nil)
}
@Test func valuesRoundTripBetweenInstances() {
    let d = temp(); SharedSettings(defaults: d).hapticsEnabled = false
    #expect(SharedSettings(defaults: d).hapticsEnabled == false)
}
@Test func unreadableStoreFallsBackToDefaults() {              // Review Focus 5
    let s = SharedSettings(defaults: nil); s.hapticsEnabled = false
    s.recordKeyboardSeen(hasFullAccess: true, at: .now)
    #expect(s.hapticsEnabled && s.soundEnabled && s.fullAccessLastSeen == nil)
}
@Test func fullAccessRecordedOnlyWhenOn() {
    let d = temp(); let s = SharedSettings(defaults: d); let t = Date(timeIntervalSince1970: 1000)
    s.recordKeyboardSeen(hasFullAccess: false, at: t)
    #expect(s.keyboardLastSeen == t && s.fullAccessLastSeen == nil)
    s.recordKeyboardSeen(hasFullAccess: true, at: t); #expect(s.fullAccessLastSeen == t)
}
@Test func returnLabels() {
    #expect(ReturnKeyLabel.text(for: .default) == nil)
    #expect(ReturnKeyLabel.text(for: .search) == "Որոնել")
    #expect(ReturnKeyLabel.text(for: .send) == "Ուղարկել")
}
@Test func deleteAccelerates() {
    #expect(DeleteRepeat.interval(heldFor: 0.5) == 0.1); #expect(DeleteRepeat.interval(heldFor: 2.5) == 0.04)
}
```

- [ ] **Step 2:** Run the tests. Expected: compile failure.
- [ ] **Step 3:** Implement the three files.
- [ ] **Step 4:** Run all core tests. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): shared settings, return labels, delete repeat schedule`.

---

### Task 7: The keyboard types — view, touch tracking, controller

**Files:**
- Create: `Keyboard/KeyboardView.swift`, `Keyboard/TouchTracker.swift`
- Modify: `Keyboard/KeyboardViewController.swift`, `project.yml` (add a `KeyboardExtensionTests` unit-test target containing `Keyboard/TouchTracker.swift`)
- Test: `KeyboardTests/TouchTrackerTests.swift`

**Interfaces:**
- Consumes: everything from Tasks 2–6.
- Produces:

```swift
/// Pure touch state machine. One instance per keyboard view. Touch IDs are opaque.
struct TouchTracker {
    enum Output: Equatable { case highlight(Key?), commit(Key) }
    mutating func began(_ id: Int, on key: Key) -> [Output]
    mutating func moved(_ id: Int, to key: Key) -> [Output]
    mutating func ended(_ id: Int) -> [Output]
    mutating func cancelled(_ id: Int) -> [Output]
    mutating func cancelAll() -> [Output]
    var activeKey: Key? { get }
}

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didCommit key: Key)
    func keyboardView(_ view: KeyboardView, didPress key: Key)    // touch-down, for feedback
}
final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?
    func configure(layout: PageLayout, metrics: KeyboardMetrics, labels: (Key) -> String?,
                   shift: ShiftState, returnLabel: String?, isDark: Bool)
}
```

- Tracker rules: a touch landing on a key highlights it. A second touch landing while the first is still down commits the first key immediately, then highlights the second (rollover). Moving a touch to another key moves the highlight without committing. Lifting the active touch commits its key and clears the highlight. Lifting a touch that was already committed by rollover does nothing. Cancelling never commits and clears the highlight.
- View: one `UIView` that draws all keys itself (no per-key subviews or gesture recognisers), `isMultipleTouchEnabled = true`, resolves touches with `KeyGeometry.nearest`, recomputes frames in `layoutSubviews`, calls `cancelAll()` when bounds change or the view leaves its window.
- Drawing: key caps as rounded rectangles (radius 5) with a 1 pt shadow line underneath; letter keys light on dark / dark on light following `isDark`; function keys (shift, backspace, page switch, globe, return, dismiss) in the darker system-keyboard grey. SF Symbols: `shift`, `shift.fill`, `capslock.fill`, `delete.left`, `globe`, `return`, `keyboard.chevron.compact.down`. Shift key is drawn white-filled when `.on` or `.locked`, as in the reference screenshot. Letter font: system, 24 pt on phone, 28 pt on pad.
- Controller: owns `TypingEngine`; sets its view height from `KeyboardMetrics.standard(...).height(rows: 5)` using `traitCollection.userInterfaceIdiom` and the view's aspect; builds `LayoutOptions(showsGlobe: needsInputModeSwitchKey, showsDismiss: idiom == .pad)`; on commit calls `engine.handle(key.action, at: CACurrentMediaTime())`, applies each `Effect` to `textDocumentProxy` (`insertText`, `deleteBackward`, `advanceToNextInputMode`, `dismissKeyboard`), then calls `engine.contextDidChange` and reconfigures the view; calls `contextDidChange` from `textDidChange(_:)` and `viewWillAppear`. Maps `textDocumentProxy.autocapitalizationType` to `CapitalizationMode` (absent → `.sentences`), `returnKeyType` to `ReturnKeyKind`, and `keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark` to `isDark`.

- [ ] **Step 1: Write the failing tracker tests**

```swift
let ka = Key(id: "a", action: .symbol("a"), width: .unit, alternates: [])
let kb = Key(id: "b", action: .symbol("b"), width: .unit, alternates: [])

@Test func tapCommitsOnLift() {
    var t = TouchTracker()
    #expect(t.began(1, on: ka) == [.highlight(ka)])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func secondFingerCommitsFirstKey() {
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.began(2, on: kb) == [.commit(ka), .highlight(kb)])
    #expect(t.ended(1) == [])
    #expect(t.ended(2) == [.commit(kb), .highlight(nil)])
}
@Test func slidingChangesKeyWithoutCommitting() {
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.moved(1, to: kb) == [.highlight(kb)])
    #expect(t.ended(1) == [.commit(kb), .highlight(nil)])
}
@Test func cancelNeverCommits() {                               // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.cancelled(1) == [.highlight(nil)]); #expect(t.activeKey == nil)
    _ = t.began(1, on: ka); _ = t.began(2, on: kb)
    #expect(t.cancelAll() == [.highlight(nil)]); #expect(t.ended(2) == [])
}
@Test func unknownTouchIsIgnored() { var t = TouchTracker(); #expect(t.ended(7) == []); #expect(t.moved(7, to: ka) == []) }
```

- [ ] **Step 2:** Run `xcodegen generate && xcodebuild test -project ArmenianKeyboard.xcodeproj -scheme ArmenianKeyboard -destination 'platform=iOS Simulator,name=iPhone 16'` (substitute any installed iOS 17+ simulator). Expected: compile failure, `TouchTracker` undefined.
- [ ] **Step 3:** Implement `TouchTracker`. Run the tests. Expected: pass.
- [ ] **Step 4:** Implement `KeyboardView` and the controller per the rules above.
- [ ] **Step 5:** Build, install on a simulator, add the keyboard in Settings > General > Keyboard > Keyboards, and check in Notes: all five rows match `docs/reference/layout-reference.png`; typing `բարև։ ` then a letter gives a capital; shift, caps lock, `123`, `#+=`, `ԱԲԳ`, delete and return work; rotating to landscape re-lays out; light and dark both render; an iPhone SE simulator shows the globe key.
- [ ] **Step 6:** Commit: `feat(keyboard): drawn keyboard view with rollover touch tracking`.

---

### Task 8: Pop-up, long-press menu, delete repeat, cursor drag

**Files:**
- Modify: `Keyboard/TouchTracker.swift`, `Keyboard/KeyboardView.swift`, `Keyboard/KeyboardViewController.swift`
- Test: `KeyboardTests/TouchTrackerTests.swift`

**Interfaces:**
- Produces (additions):

```swift
extension TouchTracker {
    enum Output { /* adds: */ case showAlternates(Key, [Letter]), selectAlternate(Int?), commitLetter(Letter),
                              hideAlternates, beginCursorDrag, endCursorDrag }
    /// Called by the view 0.4 s after a touch lands, if that touch is still the active one on the same key.
    mutating func heldLongEnough(_ id: Int) -> [Output]
    /// While alternates are shown, moves report the index under the finger (nil when outside the menu).
    mutating func movedOverAlternate(_ id: Int, index: Int?) -> [Output]
}
protocol KeyboardViewDelegate {  // adds:
    func keyboardView(_ view: KeyboardView, didCommit letter: Letter)
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int)
    func keyboardViewDidRepeatDelete(_ view: KeyboardView)
}
extension TypingEngine { public mutating func handle(letter: Letter, at time: TimeInterval) -> [Effect] }
```

- Rules:
  - **Pop-up (phone only):** while a letter or symbol key is highlighted, draw it enlarged (about 1.3× key width, 1.6× key height, 32 pt font) directly above the key. For row 0, where it would cross the top edge, clamp it to the view's bounds so it overlaps the key's upper part. Clamp horizontally at the screen edges. No pop-up for function keys or space.
  - **Long press:** `heldLongEnough` on a key with non-empty `alternates` emits `showAlternates`; the menu shows the alternates (cased by `engine.output(for:)`) in a strip above the key, on phone and pad. Sliding selects; lifting on a selection emits `commitLetter` then `hideAlternates`; lifting outside the menu emits `hideAlternates` and commits nothing. On a key without alternates `heldLongEnough` does nothing, except:
  - **Space:** `heldLongEnough` on space emits `beginCursorDrag`. From then, every 9 pt of horizontal movement calls `didMoveCursorBy(±1)` (controller: `textDocumentProxy.adjustTextPosition(byCharacterOffset:)`). Lifting emits `endCursorDrag` and does not insert a space. Space is drawn dimmed during the drag.
  - **Backspace:** commits once on touch-down rather than on lift. If still held after `DeleteRepeat.initialDelay`, the view fires `keyboardViewDidRepeatDelete` on a timer at `DeleteRepeat.interval(heldFor:)` until the touch ends or is cancelled.
  - `handle(letter:)` behaves exactly like `handle(.letter(letter), at:)`.
  - Every timer is invalidated in `ended`, `cancelled`, `cancelAll`, and when the view leaves its window.

- [ ] **Step 1: Write the failing tracker tests**

```swift
let ku = Key(id: "letter.ու", action: .letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")),
             width: .unit, alternates: [Letter("ւ")])
let space = Key(id: "space", action: .space, width: .flexible, alternates: [])

@Test func longPressShowsAlternatesAndCommitsSelection() {
    var t = TouchTracker(); _ = t.began(1, on: ku)
    #expect(t.heldLongEnough(1) == [.showAlternates(ku, [Letter("ւ")])])
    #expect(t.movedOverAlternate(1, index: 0) == [.selectAlternate(0)])
    #expect(t.ended(1) == [.commitLetter(Letter("ւ")), .hideAlternates, .highlight(nil)])
}
@Test func liftingOutsideMenuCommitsNothing() {
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.heldLongEnough(1)
    _ = t.movedOverAlternate(1, index: nil)
    #expect(t.ended(1) == [.hideAlternates, .highlight(nil)])
}
@Test func longPressOnPlainKeyDoesNothing() {
    var t = TouchTracker(); _ = t.began(1, on: ka); #expect(t.heldLongEnough(1) == [])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func spaceLongPressStartsCursorDragAndInsertsNoSpace() {
    var t = TouchTracker(); _ = t.began(1, on: space)
    #expect(t.heldLongEnough(1) == [.beginCursorDrag])
    #expect(t.ended(1) == [.endCursorDrag, .highlight(nil)])
}
@Test func staleLongPressTimerIsIgnored() {                     // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.ended(1)
    #expect(t.heldLongEnough(1) == [])
    _ = t.began(2, on: ku); _ = t.cancelled(2); #expect(t.heldLongEnough(2) == [])
}
@Test func cancelDuringAlternatesHidesMenu() {                  // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.heldLongEnough(1)
    #expect(t.cancelAll() == [.hideAlternates, .highlight(nil)])
}
```

- [ ] **Step 2:** Run the test command from Task 7. Expected: compile failure.
- [ ] **Step 3:** Extend `TouchTracker`; run the tests. Expected: pass, including Task 7's.
- [ ] **Step 4:** Implement the pop-up, alternates menu, delete repeat and cursor drag in the view and controller.
- [ ] **Step 5:** Simulator check: pop-up appears on every letter row and stays on screen for `է`, `շ` and the top row; holding `ու` offers `ւ` (and `Ւ` with shift on); holding delete erases with acceleration and stops on lift; holding space then dragging moves the cursor and inserts no space; dismissing the keyboard while holding delete stops the repeat (Review Focus 3); no pop-up on an iPad simulator but the `ու` menu still appears.
- [ ] **Step 6:** Commit: `feat(keyboard): key pop-up, alternates menu, delete repeat, cursor drag`.

---

### Task 9: Haptics, sound, and recording Full Access

**Files:**
- Create: `Keyboard/Feedback.swift`
- Modify: `Keyboard/KeyboardViewController.swift`, `Keyboard/KeyboardView.swift`

**Interfaces:**
- Consumes: `SharedSettings`.
- Produces:

```swift
final class Feedback {
    init(settings: SharedSettings, hasFullAccess: @escaping () -> Bool)
    func prepare()          // call on viewWillAppear
    func keyPressed()       // call from keyboardView(_:didPress:), delete repeats, and alternate selection
}
```

- Rules:
  - Haptic: `UIImpactFeedbackGenerator(style: .light)`, fired only when `hasFullAccess()` and `settings.hapticsEnabled`. The generator is created lazily and never touched when Full Access is off (Review Focus 5).
  - Sound: `UIDevice.current.playInputClick()` when `settings.soundEnabled`. `KeyboardView` adopts `UIInputViewAudioFeedback` with `enableInputClicksWhenVisible == true`; the controller's root view must be a `UIInputView` for this to take effect.
  - In `viewWillAppear`, call `settings.recordKeyboardSeen(hasFullAccess: self.hasFullAccess, at: .now)` and `feedback.prepare()`.
  - Settings are re-read on every `viewWillAppear`, so toggles in the app apply the next time the keyboard opens.

- [ ] **Step 1:** Implement `Feedback` and wire it in.
- [ ] **Step 2:** Build. Expected: `BUILD SUCCEEDED`. Run the core and tracker tests. Expected: all pass.
- [ ] **Step 3:** Simulator check: typing still works with the keyboard's Full Access off and on; no crash either way. (Haptics themselves are verified on device in Task 10.)
- [ ] **Step 4:** Commit: `feat(keyboard): haptic and sound feedback gated on Full Access and settings`.

---

### Task 10: Device check with the owner

This task needs the owner's iPhone and Apple ID. It settles the spec's "To verify early" items, which Tasks 11–12 depend on.

**Files:**
- Modify: `project.yml` (bundle identifier prefix and `DEVELOPMENT_TEAM`), `Packages/KeyboardCore/Sources/KeyboardCore/SharedSettings.swift` (`appGroup`), `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md` (record results)
- Create: `App/Onboarding/SetupStatus.swift` (probe only, finished in Task 12)

- [ ] **Step 1:** Ask the owner for a unique bundle identifier prefix and to sign into Xcode with their Apple ID. Replace `com.example.armkeyboard` everywhere it is defined (`project.yml`, `SharedSettings.appGroup`, both entitlements files). Run all tests. Expected: pass.
- [ ] **Step 2:** Add a temporary debug screen to the app that shows: `UITextInputMode.activeInputModes` (count, each `primaryLanguage`), `SharedSettings().keyboardLastSeen`, `fullAccessLastSeen`, and toggles for haptics and sound.
- [ ] **Step 3:** Install on the owner's iPhone. With the owner, record the answer to each of these in the spec's "To verify early" section:
  1. With Full Access **off**: does the keyboard pick up a haptics/sound toggle changed in the app (App Group read)? Does `keyboardLastSeen` update (App Group write)?
  2. With Full Access **off**: does the key click play?
  3. With Full Access **on**: do haptics fire, and does `fullAccessLastSeen` update?
  4. Does `activeInputModes` change in a way that identifies our keyboard when it is added or removed (count, or an entry with `primaryLanguage == "hy"`)? Note that the system Armenian keyboard also reports `hy`.
  5. Does `UIApplication.openSettingsURLString` land on a page with a "Keyboards" row?
- [ ] **Step 4:** Ask the owner how the key height and touch accuracy feel in portrait and landscape. Adjust `KeyboardMetrics.standard` and its test if they ask for a change.
- [ ] **Step 5:** Decide `SetupStatus` from the results and write the decision into the spec:
  - Keyboard enabled: use `activeInputModes` if result 4 identifies our keyboard reliably; otherwise use `keyboardLastSeen != nil` if result 1 shows writes work without Full Access; otherwise the user ticks the step by hand.
  - Full Access: `fullAccessLastSeen != nil`, shown as "on when last used".
- [ ] **Step 6:** Remove the debug screen. Commit: `chore: real identifiers and device-verified detection strategy`.

---

### Task 11: Companion app — home, settings, localisation

**Files:**
- Create: `App/Home/HomeView.swift`, `App/Home/SettingsView.swift`, `App/Localizable.xcstrings`
- Modify: `App/ArmenianKeyboardApp.swift`, `App/Onboarding/SetupStatus.swift`

**Interfaces:**
- Consumes: `SharedSettings`; the detection strategy chosen in Task 10.
- Produces:

```swift
@Observable final class SetupStatus {
    private(set) var keyboardEnabled: Bool
    private(set) var fullAccessSeen: Bool
    func refresh()                              // call on scenePhase == .active and after try-it typing
    func openSettings()                         // UIApplication.openSettingsURLString
}
struct HomeView: View      // status rows, try-it field, navigation to SettingsView
struct SettingsView: View  // two toggles bound to SharedSettings
```

- Home content, top to bottom: setup status (two rows with a tick or a warning: "Keyboard added", "Full Access — on when last used" / "not seen yet"), an "Open Settings" button shown when either is missing, a multi-line "Try it here" text field, a link to Settings.
- Settings: "Vibration" toggle with footnote "Needs Allow Full Access", "Key sound" toggle with footnote "Follows the system Keyboard Clicks setting", and a privacy note: "This keyboard never connects to the internet and never stores what you type."
- `ArmenianKeyboardApp` shows `OnboardingView` until `SharedSettings().onboardingCompleted`, then `HomeView`. Until Task 12, `OnboardingView` is a stub with a "Done" button that sets the flag.
- All user-facing strings live in `Localizable.xcstrings` with English and Armenian (`hy`) translations; `project.yml` lists `en` and `hy` as known regions with `en` as the development language.

- [ ] **Step 1:** Implement `SetupStatus` per the Task 10 decision, then the two views and the string catalog.
- [ ] **Step 2:** Build. Expected: `BUILD SUCCEEDED` with no "missing localization" warnings for `hy`.
- [ ] **Step 3:** Simulator check: toggles persist across app relaunch; with the simulator language set to Armenian every string is Armenian; status rows update after returning from Settings; the try-it field brings up the keyboard.
- [ ] **Step 4:** Commit: `feat(app): home, settings and Armenian/English localisation`.

---

### Task 12: Companion app — walkthrough

**Files:**
- Create: `App/Onboarding/OnboardingView.swift` (replaces the stub)
- Modify: `App/Localizable.xcstrings`

**Interfaces:**
- Consumes: `SetupStatus`, `SharedSettings.onboardingCompleted`.

- Screens, as a paged flow with Back and Continue:
  1. **Welcome.** One sentence on what the keyboard is, with a static picture of the layout drawn by reusing `KeyGeometry` frames in a SwiftUI `Canvas` (no image asset).
  2. **Add the keyboard.** Numbered instructions: Open Settings › Keyboards › turn on "Armenian Phonetic". "Open Settings" button. The step shows a tick when `SetupStatus.keyboardEnabled` becomes true on return; Continue is always available.
  3. **Allow Full Access.** Text: it is needed only for vibration; nothing typed leaves the device; iOS will show a warning that applies to all keyboards; this step is optional. "Open Settings" button and a "Skip" button.
  4. **Try it.** Instruction to hold the globe key and choose Armenian Phonetic; a text field that takes focus automatically. `SetupStatus.refresh()` runs as the text changes; the keyboard and Full Access ticks update here. "Done" sets `onboardingCompleted` and shows `HomeView`.
- The walkthrough can be reopened from `HomeView` ("Show setup guide").

- [ ] **Step 1:** Implement the four screens and add their strings in both languages.
- [ ] **Step 2:** Build. Expected: `BUILD SUCCEEDED`.
- [ ] **Step 3:** Simulator check from a fresh install: the walkthrough appears once; each "Open Settings" lands on the app's settings page; ticks appear after enabling; "Skip" on step 3 still lets the user finish; after "Done", relaunching goes to Home; "Show setup guide" reopens it.
- [ ] **Step 4:** Commit: `feat(app): first-launch walkthrough`.

---

### Task 13: iPad pass and acceptance run

**Files:**
- Modify: whatever the checks below turn up.
- Create: `docs/acceptance-checklist.md`

- [ ] **Step 1:** On iPad simulators (11-inch and 13-inch, both orientations) check: five rows fill the width with larger keys; the dismiss key is present and works; no letter pop-up; the `ու` menu works; Split View and Slide Over widths lay out without overlap or clipped keys; the floating keyboard does not crash (it may look plain).
- [ ] **Step 2:** Write `docs/acceptance-checklist.md` listing every behaviour in the spec's Layout, Behaviour, Size and Companion app sections as a checkbox, and run it on an iPhone simulator, an iPhone SE simulator and an iPad simulator. Fix what fails.
- [ ] **Step 3:** Check the anti-goals directly: `grep -rn "URLSession\|import Network\|print(\|os_log\|Logger(" App Keyboard Packages` returns nothing; with Full Access off, every item on the checklist except haptics still passes.
- [ ] **Step 4:** Run all tests. Expected: all pass. Commit: `test: iPad fixes and acceptance checklist`.
- [ ] **Step 5:** Hand the build to the owner for the device run of the same checklist, including haptics.
