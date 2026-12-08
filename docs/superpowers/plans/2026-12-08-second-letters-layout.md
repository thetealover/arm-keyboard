# Second Letters Layout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an 11-column letters layout beside today's 10-column one. The user picks between them in the app's
Settings, and the keyboard uses the one they picked.

**Architecture:** A `KeyboardLayout` protocol (owner's pick, approach 2). Each layout type builds its letters
page, and a protocol-extension default builds the shared 123 and #+= pages. `LetterLayout`, a string-backed enum,
is the stored choice in `SharedSettings`. The keyboard reads it in `viewWillAppear`, and the app writes it from a
new Settings section.

**Tech Stack:** Swift 6, Swift Testing (`@Test`, `#expect`), UIKit (extension), SwiftUI (app), XCTest (UI test).

**Spec:** `docs/superpowers/specs/2026-12-08-second-letters-layout-design.md`

## Global Constraints

- No third-party dependencies, no network code, no `print` / `os_log` / `Logger`.
- `KeyboardCore` imports Foundation and CoreGraphics only.
- iOS 17 minimum, Swift 6 language mode, zero warnings (`make build` fails on warnings).
- Must work with Full Access off: the keyboard only reads the setting.
- Default when nothing is stored, or the stored value is unknown: `.tenColumns` (today's layout).
- The 123 and #+= pages stay unchanged and are the same under both layouts.
- No extra work per touch: layouts are built only in `reload()`.
- Never hand-edit `ArmenianKeyboard.xcodeproj` (run `make generate`; new files under existing folders get picked
  up automatically).
- Every new app string has an Armenian translation (`make l10n`).
- Commit each task with a conventional-commit message ending in the session's attribution lines.

## Review Focus

1. **A stored value from a future or renamed case** (e.g. `"twelveColumns"`) must read as `.tenColumns`, not
   crash. Test: `unknownLetterLayoutFallsBackToTenColumns` (Task 3).
2. **The 11-column page must fit at every real width, including the 320 pt floating keyboard and iPad with the
   dismiss key.** Test: `everyPageFitsAtRealKeyboardWidths` runs over `LetterLayout.allCases` (Task 2).
3. **Switching layout in the app while the keyboard is on the 123 page** should show the new letters page on
   returning to letters, with nothing else changed. `reload()` reads the layout each time; there's no test, so
   check it on the device (Task 4).
4. **Walkthrough typing demo:** it highlights `letter.և`, which the 10-column layout doesn't have (և is held
   on ե), so step 4 highlights nothing today. Fix: highlight `letter.ե` when the layout has no `letter.և`
   (Task 5).
5. **Unreadable store (no App Group):** reading gives `.tenColumns`, and writing is a no-op. Test:
   `unreadableStoreFallsBackToDefaults` is extended (Task 3).

---

### Task 1: `KeyboardLayout` protocol, today's layout moved behind it (no behaviour change)

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/KeyboardLayout.swift`: the protocol, its extension,
  `LetterLayout` (one case for now)
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/KeyBuilders.swift`: the `letter`, `letters`,
  `symbol`, `symbols`, `fn`, `heldRow` and `bottomRow` builders and `fullStopMenu`, moved out of
  `ArmenianLayout` as `enum KeyBuilders` (internal, static)
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/SharedPages.swift`: `numbersPage`, `symbolsPage`,
  `numberLikePage` moved out of `ArmenianLayout` as `enum SharedPages` (internal)
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/TenColumnLayout.swift`: today's `lettersPage`, unchanged
- Delete: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/ArmenianLayout.swift`
- Modify: every `ArmenianLayout.layout(` call site. Core tests: `Layout/ArmenianLayoutTests.swift`,
  `Geometry/KeyGeometryTests.swift`. Extension and its tests: `KeyboardExtension/KeyboardViewController.swift:174`,
  `KeyboardExtensionTests/KeyboardRenderTests.swift:24`, `CursorDragViewTests.swift:28`,
  `KeyboardViewReentrancyTests.swift:27`. App: `ArmenianKeyboard/Onboarding/LayoutPreview.swift:6`.
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/PageLayout.swift:22`: comment now reads "10 or 11;
  the 123 and #+= pages always 10"

**Interfaces:**
- Produces:
  ```swift
  public protocol KeyboardLayout: Sendable {
      func lettersPage(_ options: LayoutOptions) -> PageLayout
  }
  extension KeyboardLayout {
      /// .letters from the layout; .numbers and .symbols from SharedPages.
      public func layout(for page: Page, options: LayoutOptions) -> PageLayout
  }
  public struct TenColumnLayout: KeyboardLayout { public init() }
  public enum LetterLayout: String, CaseIterable, Sendable {
      case tenColumns
      public var keyboardLayout: any KeyboardLayout
      public func layout(for page: Page, options: LayoutOptions) -> PageLayout  // forwards to keyboardLayout
  }
  enum KeyBuilders {
      // bottomRow's `right` becomes optional: nil leaves nothing between space and return.
      static func bottomRow(first: Key, left: Key, right: Key?, _ o: LayoutOptions) -> KeyRow
      static let fullStopMenu: [KeyAction]
      // letter, letters, symbol, symbols, fn, heldRow: same signatures as in ArmenianLayout today
  }
  enum SharedPages {
      static func numbersPage(_ o: LayoutOptions) -> PageLayout
      static func symbolsPage(_ o: LayoutOptions) -> PageLayout
  }
  ```
- Call sites use `LetterLayout.tenColumns.layout(for:options:)` (extension, app), or `TenColumnLayout()` (tests
  that mean today's layout specifically).

- [ ] **Step 1: Point the core tests at the new API.** In `ArmenianLayoutTests.swift` and `KeyGeometryTests.swift`,
  replace every `ArmenianLayout.layout(` with `TenColumnLayout().layout(`. Add:
  ```swift
  @Test func letterLayoutForwardsToItsKeyboardLayout() {
      for page in Page.allCases {
          #expect(LetterLayout.tenColumns.layout(for: page, options: opts) == TenColumnLayout().layout(for: page, options: opts))
      }
  }
  ```
- [ ] **Step 2: Run `make test-core`.** Expected: build failure, "cannot find 'TenColumnLayout' in scope".
- [ ] **Step 3: Create the four files above and delete `ArmenianLayout.swift`.** This moves code without changing
  it, except that `bottomRow`'s `right` becomes `Key?`. Keep the owner comments: "Owner, 2026-12-08: follows the
  Android …" stays on `TenColumnLayout`.
- [ ] **Step 4: Run `make test-core`.** Expected: all pass, with the same test count as before plus 1.
- [ ] **Step 5: Update the extension, extension tests and `LayoutPreview` call sites**, then run `make build`
  and `make test`. Expected: zero warnings, all pass.
- [ ] **Step 6: Commit** with `refactor(layout): KeyboardLayout protocol, today's letters page as TenColumnLayout`.

---

### Task 2: `ElevenColumnLayout`

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Layout/ElevenColumnLayout.swift`
- Modify: `KeyboardLayout.swift` to add `case elevenColumns` mapped to `ElevenColumnLayout()`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Layout/ElevenColumnLayoutTests.swift` (new), plus updates
  to `ArmenianLayoutTests.swift` and `KeyGeometryTests.swift`

**Interfaces:**
- Consumes: `KeyboardLayout`, `KeyBuilders`, `LetterLayout` (Task 1)
- Produces: `public struct ElevenColumnLayout: KeyboardLayout { public init() }` and `LetterLayout.elevenColumns`

Rows (from the spec; the code before `60a2b57` is the starting point:
`git show 60a2b57^:Packages/KeyboardCore/Sources/KeyboardCore/Layout/ArmenianLayout.swift`):

| Row | Keys | Holds |
|---|---|---|
| 1 | է թ փ ձ ջ և ր չ ճ ժ շ | first ten `.immediate(.symbol(d))`, hint `d`, for 1…0; շ none |
| 2 | ք ո ե ռ տ ը ու ի օ պ խ | ու `.menu([.letter(Letter("ւ"))])`, no hint; ե none |
| 3 | ա ս դ ֆ գ հ յ կ լ `,` `։` | `,` (id `comma`) none; `։` (id `fullStop`) `.menu(fullStopMenu)`, no hint |
| 4 | shift 1.4 · զ ղ ց վ բ ն մ ծ · backspace 1.4 | մ `.immediate(.symbol("?"))` hint `?`; ծ `.immediate(.symbol("!"))` hint `!` |
| 5 | 123 (1.5) · [globe 1.2] · emoji 1.2 · space · return 2 · [dismiss 1.2] | `right: nil` |

The և key is `Letter(lower: "և", title: "Եվ", upper: "ԵՎ")`, with id `letter.և`. `columns: 11`.

- [ ] **Step 1: Write the failing tests** in `ElevenColumnLayoutTests.swift` (with `let eleven = ElevenColumnLayout()`):
  ```swift
  @Test func elevenColumnLettersMatchTheScreenshot() {
      let rows = eleven.layout(for: .letters, options: opts).rows
      #expect(eleven.layout(for: .letters, options: opts).columns == 11)
      #expect(outputs(rows[0]) == ["է", "թ", "փ", "ձ", "ջ", "և", "ր", "չ", "ճ", "ժ", "շ"])
      #expect(outputs(rows[1]) == ["ք", "ո", "ե", "ռ", "տ", "ը", "ու", "ի", "օ", "պ", "խ"])
      #expect(outputs(rows[2]) == ["ա", "ս", "դ", "ֆ", "գ", "հ", "յ", "կ", "լ", ",", "։"])
      #expect(outputs(rows[3]) == ["զ", "ղ", "ց", "վ", "բ", "ն", "մ", "ծ"])
      #expect(rows[3].keys.first!.width == .units(1.4) && rows[3].keys.last!.width == .units(1.4))
  }
  @Test func elevenColumnHolds() {
      let rows = eleven.layout(for: .letters, options: opts).rows
      let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
      #expect(rows[0].keys.prefix(10).map(\.hint) == digits)
      #expect(rows[0].keys.prefix(10).map(\.longPress) == digits.map { .immediate(.symbol($0)) })
      #expect(rows[0].keys[10].longPress == .none && rows[0].keys[10].hint == nil)  // owner: շ holds nothing
      // ու → ւ menu; ե plain; ։ → marks; մ → ?, ծ → !
  }
  @Test func elevenColumnBottomRowHasNothingBesideReturn() {
      // with LayoutOptions(showsGlobe: true, showsDismiss: true):
      // [.switchPage(.numbers), .nextKeyboard, .emojiKeyboard, .space, .returnKey, .dismissKeyboard]
  }
  @Test func everyArmenianLetterHasAKeyInElevenColumns()  // ա…ֆ typed, plus և; no bare ւ key
  @Test func numberPagesAreTheSameUnderEveryLayout() {
      for page in [Page.numbers, .symbols] {
          #expect(LetterLayout.elevenColumns.layout(for: page, options: opts) == LetterLayout.tenColumns.layout(for: page, options: opts))
      }
  }
  ```
  In `ArmenianLayoutTests.swift`, make `keyIDsAreUniquePerPage` and `oneDashAndNoEllipsisAcrossTheKeyboard` loop
  over `LetterLayout.allCases` (the helpers `rows`, `ids`, `everything` gain a `LetterLayout` parameter
  defaulting to `.tenColumns`). In `KeyGeometryTests.swift`, make `everyPageFitsAtRealKeyboardWidths` loop over
  `LetterLayout.allCases`.
- [ ] **Step 2: Run `make test-core`.** Expected: build failure, "cannot find 'ElevenColumnLayout'".
- [ ] **Step 3: Implement `ElevenColumnLayout.lettersPage(_:)`** using `KeyBuilders`, and add the enum case.
- [ ] **Step 4: Run `make test-core`.** Expected: all pass.
- [ ] **Step 5: Commit** with `feat(layout): 11-column letters layout`.

---

### Task 3: `SharedSettings.letterLayout`

**Files:**
- Modify: `Packages/KeyboardCore/Sources/KeyboardCore/Settings/SharedSettings.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Settings/SharedSettingsTests.swift`

**Interfaces:**
- Consumes: `LetterLayout` (Tasks 1–2)
- Produces: `public var letterLayout: LetterLayout { get nonmutating set }`, stored as `rawValue` under
  `"letterLayout"`

- [ ] **Step 1: Write the failing tests.**
  ```swift
  @Test func letterLayoutDefaultsToTenColumns() { #expect(SharedSettings(defaults: temp()).letterLayout == .tenColumns) }
  @Test func letterLayoutRoundTrips() {
      let d = temp()
      SharedSettings(defaults: d).letterLayout = .elevenColumns
      #expect(SharedSettings(defaults: d).letterLayout == .elevenColumns)
  }
  @Test func unknownLetterLayoutFallsBackToTenColumns() {
      let d = temp(); d.set("twelveColumns", forKey: "letterLayout")
      #expect(SharedSettings(defaults: d).letterLayout == .tenColumns)
  }
  ```
  Extend `unreadableStoreFallsBackToDefaults`: set `s.letterLayout = .elevenColumns`, then expect `.tenColumns`.
- [ ] **Step 2: Run `make test-core`.** Expected: build failure, "value of type 'SharedSettings' has no member 'letterLayout'".
- [ ] **Step 3: Implement the property** next to `hapticsEnabled`, using a new `Key.letterLayout`.
- [ ] **Step 4: Run `make test-core`.** Expected: all pass.
- [ ] **Step 5: Commit** with `feat(settings): stored letter layout choice`.

---

### Task 4: The keyboard uses the chosen layout

**Files:**
- Modify: `KeyboardExtension/KeyboardViewController.swift` (`viewWillAppear`, `reload()`)
- Modify: `KeyboardExtensionTests/KeyboardRenderTests.swift`

**Interfaces:**
- Consumes: `SharedSettings.letterLayout` (Task 3), `LetterLayout.layout(for:options:)` (Task 1)

- [ ] **Step 1: Extend the render test.** It passes at once, because Task 2 built the page; the controller's
  wiring is checked on the device. In `keyboardDrawsAtRealSizes`, draw every page under `.tenColumns`, and draw `.letters` under
  `.elevenColumns` too (the other pages are identical; Task 2 tests that). Snapshot names:
  `\(name)-\(page)` for ten columns, unchanged so earlier snapshots still compare, and
  `\(name)-letters-11col` for eleven.
- [ ] **Step 2: Run `make test-sim`.** Expected: pass. Run `make snapshots` and look at
  `.build/snapshots/phone-portrait-letters-11col.png`, `phone-floating-letters-11col.png` and
  `ipad13-landscape-letters-11col.png`. Expected: 11 even columns, hints on the top row, `,` and `։` at the end of
  row 3, nothing between space and return.
- [ ] **Step 3: Implement.** Add `private var letterLayout = LetterLayout.tenColumns` to the controller. In
  `viewWillAppear`, before `reload()`, set `letterLayout = settings.letterLayout`. In `reload()`, use
  `letterLayout.layout(for: session.state.page, options: options)`. Update the comment in `viewWillAppear` to
  mention the layout.
- [ ] **Step 4: Run `make build test`.** Expected: zero warnings, all pass.
- [ ] **Step 5: Commit** with `feat(keyboard): use the letter layout chosen in the app`.

---

### Task 5: Layout choice in the app's Settings

**Files:**
- Modify: `ArmenianKeyboard/Settings/AppSettings.swift`
- Modify: `ArmenianKeyboard/Onboarding/LayoutPreview.swift` (takes the layout)
- Modify: `ArmenianKeyboard/Onboarding/Components/TypingDemo.swift` (saved layout; և-or-ե highlight)
- Modify: `ArmenianKeyboard/Home/SettingsView.swift` (new first section)
- Modify: `ArmenianKeyboard/Localizable.xcstrings`
- Test: `ArmenianKeyboardUITests/WalkthroughUITests.swift`

**Interfaces:**
- Consumes: `SharedSettings.letterLayout`, `LetterLayout`, `LetterLayout.layout(for:options:)`
- Produces:
  - `AppSettings.letterLayout: LetterLayout`, with `didSet` writing to the store like the toggles.
  - `LayoutPreview(layout: LetterLayout, highlighted: String? = nil)`.

- [ ] **Step 1: Write the failing UI test.** At the end of `testSwipeBackAndSkipStayInSync`, after the Home
  screenshot: tap `Settings`. Wait for the button with identifier `settings.layout.elevenColumns`, tap it, and
  assert it's selected: `XCTAssertTrue(button.isSelected)`. Then assert that `settings.layout.tenColumns` is not
  selected, and attach a screenshot named `step5-settings`. Tap `settings.layout.tenColumns` before the test ends,
  so a rerun starts from the default.
- [ ] **Step 2: Run `make walkthrough-shots`.** Expected: FAIL, because `settings.layout.elevenColumns` is never
  found.
- [ ] **Step 3: Implement.**
  - `LayoutPreview`: the stored `layout` property becomes `let layout: LetterLayout`, drawn with
    `layout.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))`.
  - `TypingDemo`: reads `@Environment(AppSettings.self)`, passes `settings.letterLayout`, and highlights
    `letter.ե` instead of `letter.և` when that layout's letters page has no `letter.և` key.
  - `SettingsView`: a new first section headed "Layout". It holds one `Button` per `LetterLayout.allCases`, each
    showing a `VStack` of the name and a `LayoutPreview(layout:)`, with a trailing `checkmark` on the selected
    one. Each button sets `.accessibilityIdentifier("settings.layout.\(case.rawValue)")` and adds
    `.accessibilityAddTraits(.isSelected)` when selected. `LayoutPreview` stays `accessibilityHidden`, so
    VoiceOver reads the name.
  - Names: `.tenColumns` → "10 columns", `.elevenColumns` → "11 columns". They live in the app, as a
    `LocalizedStringKey` switch in `SettingsView`, not in KeyboardCore.
  - `Localizable.xcstrings`: "Layout" → «Դասավորություն», "10 columns" → «10 սյունակ», "11 columns" → «11 սյունակ».
- [ ] **Step 4: Run `make walkthrough-shots`, `make l10n` and `make build`.** Expected: the UI test passes;
  `.build/walkthrough-shots/` has `step5-settings` with both previews and the 11-column one checked; l10n
  reports no missing translations; zero warnings. Repeat with `WALKTHROUGH_LANG=hy APPEARANCE=dark` and check
  the Armenian names.
- [ ] **Step 5: Commit** with `feat(app): choose the letter layout in Settings`.

---

### Task 6: Records, lint, device

**Files:**
- Modify: `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md`: append "## Changes from the second
  layout (owner, 2026-12-08)". It records: the 11-column layout from the owner's screenshot, chosen in Settings,
  default 10 columns; holds 1…0, ու → ւ, մ → ?, ծ → !, ։ → marks; շ holds nothing (owner); the 123 and #+= pages
  are shared.
- Create: `docs/decisions/0009-letter-layouts-behind-a-protocol.md`, in the same format as 0008. It records
  approach 2 over the option switch and JSON, the owner's choice after hearing that both perform the same.
- Modify: `docs/architecture.md`: the Layout folder line names `KeyboardLayout`, the two layouts and
  `SharedPages`; "Where state lives" adds the letter layout to settings.
- Modify: `.claude/skills/change-layout/SKILL.md`: point to the new files. Shared-page changes go to
  `SharedPages.swift`; letters changes go to the layout's own file; tests now loop over `LetterLayout.allCases`.

- [ ] **Step 1: Write the four documents.**
- [ ] **Step 2: Run `make lint test`.** Expected: clean, all pass.
- [ ] **Step 3: Commit** with `docs: second letters layout records`, then push to `origin main`.
- [ ] **Step 4: Run the `device-install` skill.** Ask the owner to switch to 11 columns in Settings, open the
  keyboard, and check the rows and holds. Also have them switch while the keyboard is on the 123 page (Review
  Focus 3).
