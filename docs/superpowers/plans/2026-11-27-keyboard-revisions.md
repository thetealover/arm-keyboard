# Keyboard Revisions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply the owner's first-use revisions (smaller keys, digit holds, `շ` and `.` menus, emoji key, a real companion app with a quick route to the keyboard settings) and finish the work left from the first plan.

**Architecture:** Long-press behaviour becomes per-key data in `KeyboardCore` (`LongPress`), so the touch tracker and view stay layout-agnostic. Menu geometry moves into `KeyGeometry` where it can be unit-tested. The companion app is SwiftUI on top of `SharedSettings`.

**Tech Stack:** Swift 5.10+, UIKit (extension), SwiftUI (app), Swift Testing, XcodeGen, Xcode 27.

**Spec:** `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md`, which amends `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md`.

**Supersedes:** Tasks 10–13 of `docs/superpowers/plans/2026-11-27-armenian-keyboard.md`. Tasks 1–9 of that plan are done (commits up to `2e29491`).

## Global Constraints

- Deployment target iOS and iPadOS 17.0. No network code, no third-party dependencies. Public APIs only.
- Nothing typed is stored or logged anywhere (`print`, `os_log`, `Logger`).
- Everything except haptics works with Full Access off.
- `KeyboardCore` imports Foundation and CoreGraphics only. The extension loads no images or fonts from disk; it uses system fonts and SF Symbols.
- Identifiers, defined in `project.yml` and `SharedSettings.appGroup`: app `dev.armphonetic.k1b9daa00`, extension `dev.armphonetic.k1b9daa00.keyboard`, App Group `group.dev.armphonetic.k1b9daa00`, team `6MHVYY8X2K`, display name `Armenian Phonetic`.
- Entitlements come from `properties:` in `project.yml`. XcodeGen overwrites the `.entitlements` files, so never hand-edit them.
- Digits are ASCII `0`–`9`. `-` is U+002D, `…` is U+2026, `՞ ՜ ՛ ՝` are U+055E U+055C U+055B U+055D.
- No iOS Simulator runtime is installed. Device: iPhone 15 Pro, UDID `00008130-000A64503621001C`. Downloading a simulator runtime needs the owner's go-ahead.
- Commit after every task.

## Commands

- Core tests: `swift test --package-path Packages/KeyboardCore`
- Tracker tests (host): `scripts/test-tracker.sh` (created in Task 1)
- All tests: `scripts/test-all.sh` (created in Task 1)
- Build: `xcodegen generate && xcodebuild -project ArmenianKeyboard.xcodeproj -scheme ArmenianKeyboard -destination 'generic/platform=iOS Simulator' build-for-testing`. Expected: `** TEST BUILD SUCCEEDED **` with no warnings from App/, Keyboard/ or Packages/.
- Device install: build with `-destination 'id=00008130-000A64503621001C' -allowProvisioningUpdates build`, then `xcrun devicectl device install app --device 00008130-000A64503621001C <DerivedData>/Build/Products/Debug-iphoneos/ArmenianKeyboard.app`.

## Review Focus

1. **Rollover over a held top-row key.** A second finger lands before the 0.4 s hold on `է`. Expected: `է` is typed as a letter and its hold timer then types no `1`. Test in Task 4.
2. **Lifting an older touch while a newer one is down** (backspace held, then `ա` pressed; or emoji key, then a letter). Expected: the newer key stays highlighted and still commits. Test in Task 4.
3. **The 11-item `.` menu on a narrow screen** (iPhone SE, 320 pt; key near the right edge; also Split View widths). Expected: the menu wraps into two rows, every cell stays inside the view, cells are at least 32 pt wide, nothing overlaps. Test in Task 5.
4. **Shift with menus and holds.** Shift is on or locked when a digit is held or `+` is picked from the `շ` menu. Expected: the symbol is typed and shift is unchanged. `ւ` from the `ու` menu with one-shot shift on types `Ւ` and releases shift. Test in Task 3.
5. **Emoji or globe key with no other keyboard to go to, or pressed during rollover.** Expected: never a double switch, never a commit by the tracker. The system handles the touch. Test in Task 4.

---

### Task 1: Close out the device check and add test scripts

**Files:**
- Create: `scripts/test-tracker.sh`, `scripts/test-all.sh`
- Delete: `App/Debug/DebugView.swift`, `App/Onboarding/SetupStatus.swift` (the probe; Task 6 recreates the real one)
- Modify: `App/ArmenianKeyboardApp.swift` (back to the `Text("Armenian Phonetic")` placeholder), `docs/superpowers/specs/2026-11-27-armenian-keyboard-design.md` ("To verify early": record results)
- Commit the identifier, team and entitlements changes already in the working tree.

- [ ] **Step 1:** Write `scripts/test-tracker.sh`. It creates a SwiftPM package in `$(mktemp -d)` with one test target that symlinks `Keyboard/TouchTracker.swift` and every file in `KeyboardTests/`, depends on `Packages/KeyboardCore` by absolute path, runs `swift test`, and exits with its status. `scripts/test-all.sh` runs the core tests, then `scripts/test-tracker.sh`, and stops at the first failure. Both use `set -euo pipefail`.
- [ ] **Step 2:** Run `scripts/test-all.sh`. Expected: core `41 tests … passed`, tracker `14 tests … passed`.
- [ ] **Step 3:** Delete the debug screen and the probe, then restore the placeholder app body. Run the build command. Expected: `TEST BUILD SUCCEEDED`.
- [ ] **Step 4:** In the original spec's "To verify early" section, record:
  - A free Personal Team build signs and installs with the App Group entitlement.
  - Haptics fire with Full Access on.
  - Detection is decided in the revisions spec.
  - Still open: App Group writes and the key click with Full Access off.
- [ ] **Step 5:** Commit: `chore: real identifiers, App Group entitlements via project.yml, test scripts`.

---

### Task 2: Keys 15% shorter

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/KeyGeometry.swift` (`KeyboardMetrics.standard`), `Packages/KeyboardCore/Tests/KeyboardCoreTests/KeyGeometryTests.swift`

**Interfaces:**
- Produces: `KeyboardMetrics.standard` row pitch: phone portrait 45, phone landscape 33, pad portrait 54, pad landscape 64. Gap 6, top margin 8 and bottom margin 2 are unchanged.

- [ ] **Step 1: Write the failing test.** Replace `phonePortraitHeightIs270` with:

```swift
@Test func keysAreFifteenPercentShorter() {
    #expect(m.height(rows: 5) == 235); #expect(m.rowPitch - m.gap == 39)
    #expect(KeyboardMetrics.standard(device: .phone, isLandscape: true).height(rows: 5) == 175)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: false).height(rows: 5) == 280)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: true).height(rows: 5) == 330)
}
```

- [ ] **Step 2:** Run the core tests. Expected: `keysAreFifteenPercentShorter` fails (`270 == 235`).
- [ ] **Step 3:** Change the four row-pitch values.
- [ ] **Step 4:** Run `scripts/test-all.sh`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat(core): keys 15% shorter`.

---

### Task 3: Long-press as per-key data, digits, `շ` and `.` menus, emoji key

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Key.swift`, `ArmenianLayout.swift`, `TypingEngine.swift`
- Modify (mechanical, to keep the build green): `Keyboard/TouchTracker.swift`, `Keyboard/KeyboardView.swift`, `Keyboard/KeyboardViewController.swift`, `KeyboardTests/TouchTrackerTests.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/ArmenianLayoutTests.swift`, `TypingEngineTests.swift`

**Interfaces:**
- Produces:

```swift
public enum LongPress: Equatable, Hashable, Sendable {
    case none
    case immediate(KeyAction)   // typed when the hold registers; lifting adds nothing
    case menu([KeyAction])      // hold-and-slide strip
}
// KeyAction gains:  case emojiKeyboard
extension KeyAction { public var isSystemKeyboardSwitch: Bool }   // true for .nextKeyboard and .emojiKeyboard
public struct Key {                    // `alternates` is removed
    public let longPress: LongPress
    public let hint: String?           // small corner text, e.g. "1", "-+"
    public init(id: String, action: KeyAction, width: KeyWidth = .unit,
                longPress: LongPress = .none, hint: String? = nil)
}
// TypingEngine: handle(.emojiKeyboard, at:) == [.advanceToNextKeyboard]; label(for:) is nil for it.
// TypingEngine.handle(letter:at:) is removed.
```

- Layout data:
  - Top row: `է`…`ժ` get `.immediate(.symbol(d))` with hint `d`, for `d` in `1 2 3 4 5 6 7 8 9 0`. `շ` gets `.menu([.symbol("-"), .symbol("+")])` with hint `-+`.
  - `ու` gets `.menu([.letter(Letter("ւ"))])` and no hint.
  - The bottom-row `period` key on every page gets `.menu` of `՞ ՜ ՛ ՝ « » ? ! : ; …` as `.symbol`s, and no hint.
  - The bottom row on every page is leading `switchPage`, `nextKeyboard` (only if `showsGlobe`), then `emojiKeyboard` (id `emojiKeyboard`, `.units(1.2)`); center `space`; trailing as before.
- Mechanical updates elsewhere:
  - Tracker: `showAlternates(Key, [KeyAction])`, and `commitLetter(Letter)` is renamed `commitAlternate(KeyAction)`. A menu opens for `.menu` only.
  - Delegate: `didCommit letter: Letter` becomes `keyboardView(_:didCommitAlternate action: KeyAction)`. The controller performs `engine.handle(action, at:)`.
  - Menu labels in the view come from `labels(Key(id:action:))`.
  - Existing tracker tests drop `alternates:` and use `longPress: .menu([.letter(Letter("ւ"))])` and `.commitAlternate(.letter(Letter("ւ")))`.

- [ ] **Step 1: Write the failing tests.** In `ArmenianLayoutTests.swift`, replace the `alternates` line in `specialLetters` with `#expect(key("letter.ու").longPress == .menu([.letter(Letter("ւ"))]))` and add:

```swift
@Test func topRowHoldsDigitsAndShaHoldsMinusPlus() {
    let row = ArmenianLayout.layout(for: .letters, options: opts).rows[0].keys
    for (k, d) in zip(row.prefix(10), ["1","2","3","4","5","6","7","8","9","0"]) {
        #expect(k.longPress == .immediate(.symbol(d))); #expect(k.hint == d)
    }
    #expect(row[10].longPress == .menu([.symbol("-"), .symbol("+")])); #expect(row[10].hint == "-+")
}
@Test func periodMenuOnEveryPage() {
    let marks = ["՞","՜","՛","՝","«","»","?","!",":",";","…"].map(KeyAction.symbol)
    for page in Page.allCases { #expect(key("period", page).longPress == .menu(marks)) }
}
@Test func emojiKeySitsLeftOfSpace() {
    let globe = LayoutOptions(showsGlobe: true, showsDismiss: false)
    for page in Page.allCases {
        let bottom = ArmenianLayout.layout(for: page, options: globe).rows.last!.keys.map(\.id)
        #expect(Array(bottom.dropFirst()) == ["nextKeyboard", "emojiKeyboard", "space", "period", "return"])
    }
}
```

In `TypingEngineTests.swift`, replace `handleLetterBehavesLikeLetterAction` with:

```swift
@Test func menuAndHoldSymbolsLeaveShiftAlone() {                  // Review Focus 4
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.symbol("+"), at: 1) == [.insert("+")]); #expect(e.state.shift == .on)
    var l = TypingEngine(); _ = l.handle(.shift, at: 0); _ = l.handle(.shift, at: 0.1)        // locked
    #expect(l.handle(.symbol("1"), at: 1) == [.insert("1")]); #expect(l.state.shift == .locked)
}
@Test func menuLetterFollowsAndReleasesOneShotShift() {          // Review Focus 4
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.letter(Letter("ւ")), at: 1) == [.insert("Ւ")]); #expect(e.state.shift == .off)
}
@Test func emojiKeyAdvancesAndIsASystemSwitch() {
    var e = TypingEngine(); #expect(e.handle(.emojiKeyboard, at: 0) == [.advanceToNextKeyboard])
    #expect(KeyAction.emojiKeyboard.isSystemKeyboardSwitch && KeyAction.nextKeyboard.isSystemKeyboardSwitch)
    #expect(!KeyAction.space.isSystemKeyboardSwitch)
}
```
- [ ] **Step 2:** Run the core tests. Expected: compile failure (`LongPress`, `emojiKeyboard` undefined).
- [ ] **Step 3:** Implement the core changes. Then make the mechanical Keyboard/ and tracker-test updates.
- [ ] **Step 4:** Run `scripts/test-all.sh` and the build command. Expected: all pass, `TEST BUILD SUCCEEDED`.
- [ ] **Step 5:** Commit: `feat(core): per-key long press, digit holds, minus/plus and period menus, emoji key`.

---

### Task 4: Tracker — immediate holds, system-switch keys, highlight ownership

**Files:**
- Modify: `Keyboard/TouchTracker.swift`
- Test: `KeyboardTests/TouchTrackerTests.swift`

**Interfaces:**
- Consumes: `LongPress`, `KeyAction.isSystemKeyboardSwitch` (Task 3).
- Produces: `TouchTracker.Output` gains `showHeldOutput(KeyAction)` (the view shows it in the pop-up until the highlight clears).
- Rules:
  - `heldLongEnough` on `.immediate(a)` emits `[.commitAlternate(a), .showHeldOutput(a)]`. The touch is then spent: moves emit nothing and lifting emits only `.highlight(nil)`.
  - A system-switch key highlights on touch-down and never commits, on lift or by rollover. The view forwards its touches to the system (Task 5).
  - Only the touch that owns the highlight clears it. Lifting or cancelling another touch emits no `.highlight(nil)`.

- [ ] **Step 1: Write the failing tests**

```swift
let k1 = Key(id: "letter.է", action: .letter(Letter("է")), longPress: .immediate(.symbol("1")), hint: "1")
let kSha = Key(id: "letter.շ", action: .letter(Letter("շ")), longPress: .menu([.symbol("-"), .symbol("+")]), hint: "-+")
let emoji = Key(id: "emojiKeyboard", action: .emojiKeyboard, width: .units(1.2))

@Test func holdTypesDigitAndLiftAddsNothing() {
    var t = TouchTracker(); _ = t.began(1, on: k1)
    #expect(t.heldLongEnough(1) == [.commitAlternate(.symbol("1")), .showHeldOutput(.symbol("1"))])
    #expect(t.moved(1, to: ka) == []); #expect(t.ended(1) == [.highlight(nil)])
}
@Test func rolloverBeforeHoldTypesLetterNotDigit() {              // Review Focus 1
    var t = TouchTracker(); _ = t.began(1, on: k1)
    #expect(t.began(2, on: ka) == [.commit(k1), .highlight(ka)])
    #expect(t.heldLongEnough(1) == [])
}
@Test func shaMenuCommitsChosenSymbol() {
    var t = TouchTracker(); _ = t.began(1, on: kSha)
    #expect(t.heldLongEnough(1) == [.showAlternates(kSha, [.symbol("-"), .symbol("+")])])
    _ = t.movedOverAlternate(1, index: 1)
    #expect(t.ended(1) == [.commitAlternate(.symbol("+")), .hideAlternates, .highlight(nil)])
}
@Test func systemSwitchKeysNeverCommit() {                        // Review Focus 5
    var t = TouchTracker(); #expect(t.began(1, on: emoji) == [.highlight(emoji)])
    #expect(t.heldLongEnough(1) == []); #expect(t.ended(1) == [.highlight(nil)])
    _ = t.began(1, on: emoji)
    #expect(t.began(2, on: ka) == [.highlight(ka)])
    #expect(t.ended(1) == []); #expect(t.ended(2) == [.commit(ka), .highlight(nil)])
}
@Test func liftingOlderTouchKeepsNewerHighlight() {               // Review Focus 2
    var t = TouchTracker(); _ = t.began(1, on: backspace); _ = t.began(2, on: ka)
    #expect(t.ended(1) == []); #expect(t.activeKey == ka)
    #expect(t.ended(2) == [.commit(ka), .highlight(nil)])
}
```

- [ ] **Step 2:** Run `scripts/test-tracker.sh`. Expected: compile failure (`showHeldOutput` undefined).
- [ ] **Step 3:** Implement the rules. Track the highlight owner as `private var highlightOwner: Int?`.
- [ ] **Step 4:** Run `scripts/test-all.sh`. Expected: all pass, including every existing tracker test.
- [ ] **Step 5:** Commit: `feat(keyboard): digit holds, system-switch keys, highlight ownership in tracker`.

---

### Task 5: Menu geometry, view and controller

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/KeyGeometry.swift`, `Keyboard/KeyboardView.swift`, `Keyboard/KeyboardViewController.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/KeyGeometryTests.swift`

**Interfaces:**
- Consumes: Tasks 3–4.
- Produces:

```swift
extension KeyGeometry {
    /// Cells for a long-press menu above `key`, wrapped into as few rows as fit `bounds`, clamped inside it.
    public static func menuCells(count: Int, above key: CGRect, in bounds: CGRect,
                                 minCellWidth: CGFloat = 32) -> [CGRect]
}
protocol KeyboardViewDelegate {   // adds:
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent)
}
```

- Menu rules:
  - Cell width is `max(key.width, minCellWidth)` and cell height is `key.height`.
  - Rows = the fewest that make `ceil(count / rows) * cellWidth <= bounds.width`. Fill rows evenly, with the first row the longest.
  - The bottom menu row sits 4 pt above the key, and further rows stack upward.
  - The strip is centred on `key.midX`, then shifted to fit horizontally, then shifted down until `minY >= bounds.minY`. Item order reads left to right, top row first.
- View:
  - Hints are drawn in the top-right of the cap at 11 pt, in the secondary colour (60% of the text colour).
  - `showHeldOutput(a)` makes the iPhone pop-up show `labels(Key(id: "held", action: a))` until `.highlight(nil)`, and fires `didPress` so the haptic plays.
  - The menu uses `menuCells`.
  - The emoji key draws SF Symbol `face.smiling`.
  - Touches whose key `isSystemKeyboardSwitch` are still given to the tracker (for the highlight), and every `touchesBegan`/`Moved`/`Ended` event for them is forwarded through `forwardSystemSwitchTouch`.
- Controller:
  - `forwardSystemSwitchTouch` calls `handleInputModeList(from: keyboardView, with: event)`.
  - The `.advanceToNextKeyboard` effect stays as it is, for completeness.

- [ ] **Step 1: Write the failing tests**

```swift
private func noOverlaps(_ c: [CGRect]) -> Bool {
    c.indices.allSatisfy { i in c.indices.allSatisfy { j in i == j || !c[i].intersects(c[j]) } }
}
@Test func elevenItemMenuWrapsOnNarrowPhone() {                   // Review Focus 3
    let bounds = CGRect(x: 0, y: 0, width: 320, height: 235)
    let cells = KeyGeometry.menuCells(count: 11, above: CGRect(x: 250, y: 190, width: 30, height: 39), in: bounds)
    #expect(cells.count == 11); #expect(Set(cells.map(\.minY)).count == 2)
    #expect(cells.allSatisfy { bounds.contains($0) && $0.width >= 32 }); #expect(noOverlaps(cells))
}
@Test func shortMenuIsOneRowCentredOnKey() {
    let key = CGRect(x: 180, y: 100, width: 30, height: 39)
    let cells = KeyGeometry.menuCells(count: 2, above: key, in: CGRect(x: 0, y: 0, width: 393, height: 235))
    #expect(Set(cells.map(\.minY)).count == 1)
    #expect(abs(cells[0].union(cells[1]).midX - key.midX) < 0.01); #expect(cells[0].maxY <= key.minY)
}
@Test func topRowMenuStaysInsideBounds() {
    let bounds = CGRect(x: 0, y: 0, width: 393, height: 235)
    let cells = KeyGeometry.menuCells(count: 2, above: CGRect(x: 360, y: 11, width: 30, height: 39), in: bounds)
    #expect(cells.allSatisfy { bounds.contains($0) })
}
@Test func emptyMenuHasNoCells() { #expect(KeyGeometry.menuCells(count: 0, above: .zero, in: .zero).isEmpty) }
```

- [ ] **Step 2:** Run the core tests. Expected: compile failure (`menuCells` undefined).
- [ ] **Step 3:** Implement `menuCells`. Run the core tests. Expected: pass.
- [ ] **Step 4:** Implement the view and controller changes. Run `scripts/test-all.sh` and the build command. Expected: all pass, `TEST BUILD SUCCEEDED`.
- [ ] **Step 5:** Device check with the owner on the iPhone 15 Pro:
  - Keys are visibly shorter.
  - Digits show on the top row, and holding `է` types `1` with a tap felt.
  - Holding `շ` offers `-` and `+`.
  - Holding `.` offers the 11 marks.
  - The emoji key reaches the Emoji keyboard when Emoji is next in the keyboard order, and its ABC key returns.
  - Holding the emoji key shows the keyboard list.
- [ ] **Step 6:** Commit: `feat(keyboard): digit hints, wrapped menus, emoji key via system input-mode list`.

---

### Task 6: Companion app — home, settings, setup status, localisation

**Files:**
- Create: `App/Onboarding/SetupStatus.swift`, `App/Home/HomeView.swift`, `App/Home/SettingsView.swift`, `App/Localizable.xcstrings`
- Modify: `App/ArmenianKeyboardApp.swift`, `project.yml` (`knownRegions: [en, hy]`, development language `en`)

**Interfaces:**
- Consumes: `SharedSettings`.
- Produces:

```swift
@Observable final class SetupStatus {
    init(settings: SharedSettings = SharedSettings())
    private(set) var keyboardEnabled: Bool     // settings.keyboardLastSeen != nil
    private(set) var fullAccessSeen: Bool      // settings.fullAccessLastSeen != nil
    func refresh()                             // on scenePhase == .active and as try-it text changes
    func openSettings()                        // UIApplication.openSettingsURLString
}
struct HomeView: View
struct SettingsView: View
struct OnboardingView: View   // stub until Task 7: a "Done" button that sets onboardingCompleted
```

- Home, top to bottom:
  - A title with one line saying what the keyboard is.
  - A status card with two rows: "Keyboard added" or "Open the keyboard once in the field below"; and "Full Access — on when last used" or "Full Access — not seen yet".
  - A prominent "Keyboard settings" button, always shown, with the caption "Settings › Armenian Phonetic › Keyboards › Allow Full Access".
  - A multi-line "Try it here" field.
  - A navigation link to Settings, and a "Show setup guide" button that opens the walkthrough.
- Settings:
  - "Vibration" toggle, footnote "Needs Allow Full Access".
  - "Key sound" toggle, footnote "Follows the system Keyboard Clicks setting".
  - The same "Keyboard settings" button.
  - Privacy note: "This keyboard never connects to the internet and never stores what you type."
- The app shows `OnboardingView` until `onboardingCompleted`, then `HomeView`.
- Every user-facing string goes in `Localizable.xcstrings` with `en` and `hy`. Armenian wording is the builder's call, in plain reformed orthography.
- The look is the builder's call. Use SwiftUI `Form` or `List` sections with SF Symbols (`checkmark.circle.fill` green, `exclamationmark.circle.fill` orange), system colours, and support for light and dark.

- [ ] **Step 1:** Implement `SetupStatus`, the views and the string catalog.
- [ ] **Step 2:** Run the build command. Expected: `TEST BUILD SUCCEEDED`, and no "missing localization" warnings in the log (`grep -i "locali" <log>` is empty).
- [ ] **Step 3:** Install on the device. With the owner, check:
  - The toggles persist across relaunch.
  - "Keyboard settings" lands on the app's Settings page, which has a Keyboards row.
  - The status rows update after returning.
  - With the iPhone language set to Armenian, every string is Armenian.
- [ ] **Step 4:** Commit: `feat(app): home, settings and Armenian/English localisation`.

---

### Task 7: Companion app — walkthrough

**Files:**
- Create: `App/Onboarding/OnboardingView.swift` (replaces the stub), `App/Onboarding/LayoutPreview.swift`
- Modify: `App/Localizable.xcstrings`, `App/Home/HomeView.swift` ("Show setup guide" presents it)

**Interfaces:**
- Consumes: `SetupStatus`, `SharedSettings.onboardingCompleted`, `ArmenianLayout`, `KeyGeometry`.

- Screens, paged, with Back and Continue:
  1. **Welcome:** one sentence, and `LayoutPreview`, a SwiftUI `Canvas` drawing the letters page from `KeyGeometry.frames` with no image asset.
  2. **Add the keyboard:** numbered steps (Settings › Keyboards › turn on "Armenian Phonetic") and an "Open Settings" button. A tick appears when `keyboardEnabled` is true. Continue is always available.
  3. **Allow Full Access:**
     - It is only for vibration, and nothing typed leaves the device.
     - iOS shows a warning that applies to all keyboards.
     - The step is optional.
     - "Open Settings" and "Skip" buttons.
  4. **Emoji:**
     - The smiley key switches to Apple's Emoji keyboard when Emoji comes right after Armenian Phonetic (Settings › General › Keyboard › Keyboards › Edit).
     - Holding the smiley key lists all keyboards.
     - The Emoji keyboard's ABC key comes back.
  5. **Try it:** "hold the globe key and choose Armenian Phonetic", and a field that takes focus. `refresh()` runs as the text changes. "Done" sets `onboardingCompleted` and shows Home.

- [ ] **Step 1:** Implement the screens and their strings in both languages.
- [ ] **Step 2:** Run the build command. Expected: `TEST BUILD SUCCEEDED`, no localisation warnings.
- [ ] **Step 3:** On the device, after deleting the app and reinstalling:
  - The walkthrough appears once.
  - "Open Settings" lands on the app's Settings page.
  - "Skip" still lets you finish.
  - After "Done", a relaunch goes to Home.
  - "Show setup guide" reopens the walkthrough.
- [ ] **Step 4:** Commit: `feat(app): first-launch walkthrough`.

---

### Task 8: Acceptance run

**Files:**
- Create: `docs/acceptance-checklist.md`
- Modify: whatever the checks turn up.

- [ ] **Step 1:** Write `docs/acceptance-checklist.md` with one checkbox per behaviour in both specs (Layout, Behaviour, Size, Companion app, Revisions), plus the Review Focus items of both plans.
- [ ] **Step 2:** Run it on the iPhone 15 Pro with the owner, once with Full Access off and once with it on. With it off, record the two open device questions in the original spec: whether `keyboardLastSeen` updates and whether the key click plays. Fix what fails.
- [ ] **Step 3:** iPad and iPhone SE checks need the iOS Simulator runtime. Ask the owner whether to run `xcodebuild -downloadPlatform iOS`. If they agree, run the checklist on iPad 11-inch and 13-inch in both orientations, including Split View and Slide Over, and on an iPhone SE (globe key shown, `.` menu wraps). If they decline, list those items as not run.
- [ ] **Step 4:** `grep -rn "URLSession\|import Network\|print(\|os_log\|Logger(" App Keyboard Packages/KeyboardCore/Sources` returns nothing.
- [ ] **Step 5:** Run `scripts/test-all.sh` and the build command. Expected: all pass. Commit: `test: acceptance checklist and fixes`.
