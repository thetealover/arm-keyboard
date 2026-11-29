# Project Structure, Conventions and AI Setup — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring the repository to iOS/Swift conventions with no change in behaviour, then commit the project's rules for AI assistants: `CLAUDE.md`, path-scoped rules, skills and settings.

**Architecture:**
- `KeyboardCore` (SwiftPM) holds all logic, including touch tracking and a new `KeyboardSession` that drives the host text field through a `TextProxy` protocol.
- The extension (`KeyboardExtension/`) is UIKit views plus a thin controller. The app (`ArmenianKeyboard/`) is SwiftUI with an injected `AppSettings`.
- Identifiers come from one xcconfig. A Makefile is the single entry point.

**Tech Stack:** Swift 6 language mode, UIKit, SwiftUI, Swift Testing, XcodeGen 2.49, swift-format 6.4 (bundled with the toolchain), GNU make, Python 3 (scripts only).

**Spec:** `docs/superpowers/specs/2026-11-29-project-structure-design.md`

## Global Constraints

- **No behaviour change.** After every task, `make test` passes (it runs the core tests plus the simulator tests) and `make build` succeeds with no warnings from project sources.
- **Identifiers stay byte-identical:** app `dev.armphonetic.k1b9daa00`, extension `dev.armphonetic.k1b9daa00.keyboard`, App Group `group.dev.armphonetic.k1b9daa00`, team `6MHVYY8X2K`.
- Move files with `git mv` so their history is kept.
- **Existing rules all stand:** iOS 17 minimum; public APIs only; no network, `print`, `os_log` or `Logger`; nothing typed is stored except the capped emoji memory; `KeyboardCore` imports Foundation and CoreGraphics only; no third-party dependencies, including dev tools outside the Swift toolchain.
- Simulator for tests: `iPhone 18 Pro` (iOS 27.2). Device: the owner's connected iPhone 15 Pro.
- Commit after every task with a conventional-commit message ending in the Co-Authored-By line.

## Review Focus

1. **The extension silently missing from the app after the renames.** If `project.yml` paths break, the app can build while `PlugIns/KeyboardExtension.appex` or its `NSExtension` dictionary is gone, and the keyboard disappears from Settings. Test in Task 3.
2. **Identifiers drifting through xcconfig variable expansion.** The owner would have to re-add the keyboard and would lose settings and recent emoji. Test in Task 7, by inspecting the built products.
3. **The `KeyboardSession` extraction changing typing behaviour:**
   - auto-capitalisation after a commit;
   - return key labels;
   - emoji memory when Full Access is off;
   - the re-entrant page switch on rollover.

   Tests in Task 6 against a fake `TextProxy`.
4. **Swift 6 concurrency checking changing timer behaviour**, for hold, delete repeat and emoji delete repeat, if closures are rewritten to hop actors. Covered by the existing simulator tests plus the owner's device check in Task 14.
5. **Hooks blocking legitimate work** (editing `project.yml`, Swift sources) or failing open (letting an `.xcodeproj` edit through). Test in Task 13 by feeding sample hook JSON to the scripts.

---

### Task 1: Makefile

**Files:**
- Create: `Makefile`, `scripts/device-udid.py`
- Delete: none yet (`scripts/test-all.sh` and `scripts/test-tracker.sh` go in Task 2)

**Interfaces:**
- Produces targets:
  - `generate` → `xcodegen generate`
  - `test` → `swift test --package-path Packages/KeyboardCore`, then `xcodebuild test` on the simulator, with output kept in `.build/logs/` and a one-line summary
  - `build` → `build-for-testing` for the generic iOS Simulator
  - `device` → build for the connected iPhone, then `xcrun devicectl device install app`
  - `l10n` → `python3 -I scripts/check-localization.py`
  - `lint` and `format` → placeholders that print "added in Task 9"
- `scripts/device-udid.py` prints the UDID of the first connected iPhone, parsed from `xcrun devicectl list devices --json-output -`, and exits 1 with a clear message if there is none.

- [ ] **Step 1:** Write the Makefile and the script. `make device` accepts `DEVICE=<udid>` to override the lookup.
- [ ] **Step 2:** Run `make test`. Expected: core `78 tests … passed`, and the simulator run reports `** TEST SUCCEEDED **` (21 tests: 19 tracker, plus the render and re-entrancy tests). Run `make build`. Expected: `TEST BUILD SUCCEEDED`. Run `make l10n`. Expected: `missing: []  untranslated(hy): []`.
- [ ] **Step 3:** Commit: `build: Makefile as the single entry point`.

---

### Task 2: TouchTracker into KeyboardCore

**Files:**
- Move: `Keyboard/TouchTracker.swift` → `Packages/KeyboardCore/Sources/KeyboardCore/Touch/TouchTracker.swift`; `KeyboardTests/TouchTrackerTests.swift` → `Packages/KeyboardCore/Tests/KeyboardCoreTests/Touch/TouchTrackerTests.swift`
- Delete: `KeyboardTests/` (now empty), `scripts/test-tracker.sh`, `scripts/test-all.sh`
- Modify: `project.yml` (drop the tracker sources from the test target), `Makefile`

**Interfaces:**
- `public struct TouchTracker` with `public init()`. `Output`, `began`, `moved`, `heldLongEnough`, `movedOverAlternate`, `ended`, `cancelled`, `cancelAll` and `activeKey` all become `public`, unchanged otherwise.
- Tests use `@testable import KeyboardCore`. The globals `ka`, `kb` and so on must not clash with existing core test globals; rename them with a `tracker` prefix if they do.

- [ ] **Step 1:** Move the files and make the API public.
- [ ] **Step 2:** Run `swift test --package-path Packages/KeyboardCore`. Expected: **97 tests** pass (78 core + 19 tracker).
- [ ] **Step 3:** Run `make test` and `make build`. Expected: pass. Core reports 97 tests, and the simulator target drops from 21 to the render and re-entrancy tests only, because the tracker tests now run in core.
- [ ] **Step 4:** Commit: `refactor: move TouchTracker into KeyboardCore; one test command`.

---

### Task 3: Folder name = target name

**Files:**
- Move with `git mv`:
  - `App/` → `ArmenianKeyboard/`
  - `Keyboard/` → `KeyboardExtension/`
  - `KeyboardRenderTests/` → `KeyboardExtensionTests/`
- Modify: `project.yml` (sources, entitlements and Info.plist paths), `scripts/check-localization.py` (catalog path), `Makefile`

- [ ] **Step 1: Write the failing check.** Add `scripts/check-bundle.py`. It takes the built `.app` path and checks:
  - `PlugIns/KeyboardExtension.appex/Info.plist` exists;
  - its `NSExtension.NSExtensionPointIdentifier` is `com.apple.keyboard-service`;
  - its `NSExtensionPrincipalClass` ends in `.KeyboardViewController`;
  - its `PrimaryLanguage` is `hy`;
  - its `CFBundleIdentifier` equals the extension ID in Global Constraints;
  - the app's `CFBundleIdentifier` is correct.

  It exits 1 on any mismatch. Add a `make check-bundle` target that runs it on the simulator build product. Run it on a deliberately broken `project.yml` (comment out the extension dependency), confirm it fails, then restore the file.
- [ ] **Step 2:** Do the moves and update the paths.
- [ ] **Step 3:** Run `make generate test build check-bundle l10n`. Expected: all pass (Review Focus 1).
- [ ] **Step 4:** Commit: `refactor: folders named after their targets`.

---

### Task 4: Feature folders and smaller files in KeyboardCore

**Files:**
- Move inside `Packages/KeyboardCore/Sources/KeyboardCore/`:
  - `Layout/`: `Key.swift`, `ArmenianLayout.swift`, `ReturnKeyLabel.swift`
  - `Typing/`: `TypingEngine.swift`, `AutoCapitalization.swift`, `DeleteRepeat.swift`
  - `Geometry/`: `KeyGeometry.swift`
  - `Touch/`: already done in Task 2
  - `Emoji/`: `EmojiCatalog.swift`, `EmojiData.swift`, `EmojiMemory.swift`, `EmojiSession.swift`
  - `Settings/`: `SharedSettings.swift`
- Split:
  - `Key.swift` → `Key.swift` (`Letter`, `KeyAction`, `LongPress`, `KeyWidth`, `Key`) and `PageLayout.swift` (`Page`, `KeyRow`, `LayoutOptions`, `PageLayout`);
  - `KeyGeometry.swift` → `KeyboardMetrics.swift`, `KeyGeometry.swift` (frames, nearest) and `KeyGeometry+Overlays.swift` (`popupFrame`, `menuCells`, private placement helpers).
- Tests mirror these folders.
- Modify: `Tools/emoji/generate.py` (new output path)

- [ ] **Step 1:** Moves and splits. Nothing but `git mv`, cutting and pasting, and access levels where a helper is shared across the new files (`private` → `internal`).
- [ ] **Step 2:** Run `python3 -I Tools/emoji/generate.py`. Expected: `git diff --stat` shows no change to `EmojiData.swift`'s content. Run `make test build`. Expected: pass, with the same test counts as Task 3.
- [ ] **Step 3:** Commit: `refactor(core): feature folders, one responsibility per file`.

---

### Task 5: Split KeyboardView and EmojiView; shared KeyboardStyle

**Files:**
- Create in `KeyboardExtension/`:
  - `Style/KeyboardStyle.swift`: colours (letter, function, shadow, text by `isDark`), fonts (letter 22/26, function 16, hint 10, pop-up 30), corner radii (key 5, pop-up and menu 8);
  - `Keys/KeyboardView+Touches.swift`: touch overrides, `began(touchID:at:)`, hold and delete timers, cursor drag, alternates hit-testing;
  - `Keys/KeyboardView+Drawing.swift`: cap and overlay drawing, text and hint and symbol helpers;
  - `Keys/OverlayView.swift`;
  - `Emoji/EmojiBottomBar.swift`, `Emoji/ToneStripView.swift`, `Emoji/EmojiCell.swift`.
- Move: `KeyboardView.swift` → `Keys/`, `EmojiView.swift` → `Emoji/`.
- Modify: `KeyboardView.swift` and `EmojiView.swift`, which keep state, configuration, layout and the cap cache, plus the grid data source for emoji.

**Interfaces:**
- `struct KeyboardStyle { let isDark: Bool; let isPad: Bool }` with computed colours and fonts. Both views take their colours from it, and no colour literal remains elsewhere in `KeyboardExtension/`.
- Stored properties shared across the extension files lose `private` and become `internal`, as Swift requires.

- [ ] **Step 1:** Split. No logic changes.
- [ ] **Step 2:** Run `grep -rn "UIColor(white\|UIColor(red" KeyboardExtension --include=*.swift | grep -v Style/`. Expected: nothing.
- [ ] **Step 3:** Run `make test build`. Expected: pass. Then run the render test with `SNAPSHOT_DIR` set (`make snapshots`, a new target writing to `.build/snapshots/`). Compare against images rendered at the start of this task: they must be pixel-identical. Add `scripts/compare-images.py`, which compares PNGs byte for byte after decoding.
- [ ] **Step 4:** Commit: `refactor(keyboard): split views by responsibility; KeyboardStyle`.

---

### Task 6: KeyboardSession and TextProxy in KeyboardCore

**Files:**
- Create: `Packages/KeyboardCore/Sources/KeyboardCore/Session/TextProxy.swift`, `Session/KeyboardSession.swift`, `KeyboardExtension/SystemTextProxy.swift`
- Test: `Packages/KeyboardCore/Tests/KeyboardCoreTests/Session/KeyboardSessionTests.swift` (with a `FakeTextProxy` in the same folder)
- Modify: `KeyboardExtension/KeyboardViewController.swift`

**Interfaces:**

```swift
public protocol TextProxy: AnyObject {
    var textBeforeCursor: String? { get }
    var capitalization: CapitalizationMode { get }
    var returnKind: ReturnKeyKind { get }
    func insert(_ text: String)
    func deleteBackward()
    func moveCursor(by offset: Int)
}
public enum SystemRequest: Equatable, Sendable { case advanceToNextKeyboard, dismissKeyboard }
public struct KeyboardSession {
    public init(proxy: TextProxy, settings: SharedSettings)
    public var state: KeyboardState { get }
    public var returnLabel: String? { get }          // ReturnKeyLabel.text(for: proxy.returnKind)
    public func label(for key: Key) -> String?
    /// Applies the action to the proxy, then re-reads the context. Returns what only the controller can do.
    public mutating func perform(_ action: KeyAction, at time: TimeInterval) -> [SystemRequest]
    public mutating func moveCursor(by offset: Int)
    public mutating func textDidChange()              // re-reads proxy context into the engine
    public mutating func openEmojiPage() -> EmojiMemory
    public mutating func pickEmoji(_ text: String, base: String) -> EmojiMemory
    public mutating func chooseTone(_ tone: SkinTone, for base: String) -> EmojiMemory
}
```

- `SystemTextProxy` (in the extension) wraps `UITextDocumentProxy`. It maps `autocapitalizationType` (nil → `.sentences`) and `returnKeyType` (`.search/.google/.yahoo` → search; `.next/.continue` → next; and so on, exactly as in the controller today).
- The controller keeps only views, feedback, metrics, appearance and the system calls: `advanceToNextInputMode`, `dismissKeyboard`, `handleInputModeList`.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func capitalisesAtFieldStartAndAfterArmenianFullStop() {
    let proxy = FakeTextProxy(); var s = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
    s.textDidChange(); _ = s.perform(.letter(Letter("բ")), at: 0); #expect(proxy.text == "Բ")
    _ = s.perform(.letter(Letter("ա")), at: 1); #expect(proxy.text == "Բա")
    _ = s.perform(.symbol("։"), at: 2); _ = s.perform(.space, at: 3); _ = s.perform(.letter(Letter("ո")), at: 4)
    #expect(proxy.text == "Բա։ Ո")
}
@Test func systemKeysReachTheControllerAndTypeNothing() {
    let proxy = FakeTextProxy(); var s = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
    #expect(s.perform(.nextKeyboard, at: 0) == [.advanceToNextKeyboard]); #expect(s.perform(.dismissKeyboard, at: 0) == [.dismissKeyboard])
    #expect(proxy.text.isEmpty)
}
@Test func returnLabelFollowsTheField() {
    let proxy = FakeTextProxy(); proxy.returnKind = .send
    #expect(KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil)).returnLabel == "Ուղարկել")
}
@Test func noAutoCapitalInUsernameFields() {
    let proxy = FakeTextProxy(); proxy.capitalization = .none
    var s = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
    s.textDidChange(); _ = s.perform(.letter(Letter("ա")), at: 0); #expect(proxy.text == "ա")
}
@Test func emojiPickInsertsAndIsRememberedForTheSession() {
    let proxy = FakeTextProxy(); var s = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
    _ = s.perform(.emojiKeyboard, at: 0); _ = s.openEmojiPage()
    #expect(s.pickEmoji("🦒", base: "🦒").frequent == ["🦒"]); #expect(proxy.text == "🦒")
    _ = s.perform(.switchPage(.letters), at: 1); #expect(!s.state.showsEmoji)
}
@Test func deleteAndCursorReachTheProxy() {
    let proxy = FakeTextProxy(); proxy.text = "աբ"; var s = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
    _ = s.perform(.backspace, at: 0); #expect(proxy.text == "ա"); s.moveCursor(by: -1); #expect(proxy.cursorMoves == [-1])
}
```

  `FakeTextProxy` keeps `text` (with `textBeforeCursor` returning it), `capitalization` (default `.sentences`), `returnKind` (default `.default`) and `cursorMoves: [Int]`. `deleteBackward` removes the last `Character`.
- [ ] **Step 2:** Run `make test`. Expected: compile failure (`KeyboardSession` undefined).
- [ ] **Step 3:** Implement `TextProxy`, `KeyboardSession` and `SystemTextProxy`, then slim the controller.
- [ ] **Step 4:** Run `make test build`. Expected: all pass, including the simulator re-entrancy test (Review Focus 3).
- [ ] **Step 5:** Commit: `refactor: KeyboardSession drives the host field through TextProxy`.

---

### Task 7: Identifiers in one xcconfig

**Files:**
- Create: `Config/Identifiers.xcconfig`

```
BUNDLE_ID_PREFIX = dev.armphonetic.k1b9daa00
APP_GROUP_ID = group.$(BUNDLE_ID_PREFIX)
DEVELOPMENT_TEAM = 6MHVYY8X2K
```

- Modify:
  - `project.yml`:
    - `configFiles` for Debug and Release, pointing at the xcconfig;
    - `PRODUCT_BUNDLE_IDENTIFIER` becomes `$(BUNDLE_ID_PREFIX)`, `$(BUNDLE_ID_PREFIX).keyboard` and `$(BUNDLE_ID_PREFIX).keyboardtests`;
    - the entitlement properties use `$(APP_GROUP_ID)`;
    - the app's info properties gain `AppGroupIdentifier: $(APP_GROUP_ID)`.
  - `KeyboardExtension/Info.plist`: add the `AppGroupIdentifier` key with `$(APP_GROUP_ID)`.
  - `Settings/SharedSettings.swift`: `appGroup` becomes `static let appGroup: String? = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String`. The default `init` uses `appGroup.flatMap(UserDefaults.init(suiteName:))`.
- Test: a core test asserting that `SharedSettings.appGroup` is nil in the test bundle, which has no Info.plist key, and that `SharedSettings()` then is not `isAvailable`.

- [ ] **Step 1:** Write the core test. Run it. Expected: compile failure (`appGroup` is a non-optional `String` today).
- [ ] **Step 2:** Implement the xcconfig and the changes above.
- [ ] **Step 3: Extend `scripts/check-bundle.py`** (Review Focus 2) to verify the built products:
  - the app and extension `CFBundleIdentifier` values;
  - `AppGroupIdentifier` in both Info.plists equals `group.dev.armphonetic.k1b9daa00`;
  - the entitlements, read with `codesign -d --entitlements :- <bundle>` on the simulator build, contain exactly that group.

  Run `make generate test build check-bundle`. Expected: pass.
- [ ] **Step 4:** Commit: `build: identifiers defined once in Config/Identifiers.xcconfig`.

---

### Task 8: AppSettings injected through the environment

**Files:**
- Create: `ArmenianKeyboard/Settings/AppSettings.swift`
- Modify: `ArmenianKeyboard/ArmenianKeyboardApp.swift`, `Home/HomeView.swift`, `Home/SettingsView.swift`, `Onboarding/OnboardingView.swift`, `Onboarding/SetupStatus.swift`

**Interfaces:**

```swift
@Observable @MainActor final class AppSettings {
    init(store: SharedSettings = SharedSettings())
    var hapticsEnabled: Bool      // didSet writes through
    var soundEnabled: Bool
    var rememberEmoji: Bool
    var onboardingCompleted: Bool
    func clearRecentEmoji()
    let status: SetupStatus       // shares the same store
}
```

- The app creates one `AppSettings` in `ArmenianKeyboardApp` and injects it with `.environment(appSettings)`. Views read it with `@Environment(AppSettings.self)` and bind toggles directly (`@Bindable`).
- `grep -rn "SharedSettings()" ArmenianKeyboard` matches only `AppSettings.swift`.

- [ ] **Step 1:** Implement.
- [ ] **Step 2:** Run the `grep` check. Expected: one match. Run `make build l10n`. Expected: pass. Launch on the simulator (`make sim-run`, a new target: boot, install, launch). Take a screenshot of the Settings screen with `xcrun simctl io` and confirm the toggles appear.
- [ ] **Step 3:** Commit: `refactor(app): one AppSettings injected through the environment`.

---

### Task 9: swift-format

**Files:**
- Create: `.swift-format`
  - `"version": 1`
  - `"indentation": {"spaces": 4}`
  - `"lineLength": 120`
  - `"respectsExistingLineBreaks": true`
  - `"lineBreakBeforeEachArgument": false`
  - rules at their defaults, except `"AlwaysUseLowerCamelCase": false` and `"NeverForceUnwrap": false` (tests force-unwrap)
- Modify: `Makefile` (real `lint` and `format`, with every `*.swift` under `ArmenianKeyboard`, `KeyboardExtension`, `KeyboardExtensionTests` and `Packages`, excluding `EmojiData.swift`)

- [ ] **Step 1:** Run `make lint`. Expected: findings, so RED.
- [ ] **Step 2:** Run `make format`, then `make lint`. Expected: no findings. Run `make test build`. Expected: pass.
- [ ] **Step 3:** Commit, formatting only: `style: adopt swift-format`.

---

### Task 10: Swift 6 language mode

**Files:**
- Modify:
  - `Packages/KeyboardCore/Package.swift`: `// swift-tools-version: 6.0`, with `swiftLanguageModes: [.v6]` (the default for tools 6);
  - `project.yml`: `SWIFT_VERSION: "6.0"`;
  - whatever the compiler flags.

- [ ] **Step 1:** Switch the mode. Run `make build test`. Expected: concurrency diagnostics, so RED. Record them in the ledger.
- [ ] **Step 2:** Fix each with the narrowest correct annotation:
  - `@MainActor` on UI-owning types and on closures run from `RunLoop.main` timers;
  - `Sendable` where values cross actors;
  - `SharedSettings` stays `@unchecked Sendable` only if `UserDefaults` is still not `Sendable` in the SDK, with a comment saying why.

  Don't rewrite timers to use tasks (Review Focus 4).
- [ ] **Step 3:** Run `make build test lint`. Expected: pass, with no warnings from project sources (`grep "warning:"` in the build log, filtered to project paths, is empty).
- [ ] **Step 4:** Commit: `build: Swift 6 language mode`.

---

### Task 11: Architecture doc, decision records, README

**Files:**
- Create:
  - `docs/architecture.md`: a module map (app, extension and core, plus the App Group between app and extension), the data flow for a keypress (touch → `KeyboardView` → `TouchTracker` → controller → `KeyboardSession` → `TextProxy`), where state lives, and the speed budget;
  - `docs/decisions/0001-uikit-single-touch-surface.md`, `0002-xcodegen-generated-project.md`, `0003-pure-core-package.md`, `0004-no-dependencies-no-network.md`, `0005-header-strip-for-popups.md`, `0006-own-emoji-page.md`, `0007-emoji-memory-on-device-session-fallback.md`. Each one has Context, Decision and Consequences sections, about 15 lines, and cites the spec section it comes from.
- Modify: `README.md`, which covers what the app is, its requirements (Xcode 27, XcodeGen), the `make` commands, and where the docs and decisions live.

- [ ] **Step 1:** Write them.
- [ ] **Step 2:** Check that every file path named in `docs/architecture.md` exists (a short Python check in `scripts/check-doc-paths.py`, also used in Task 12). Expected: pass.
- [ ] **Step 3:** Commit: `docs: architecture overview and decision records`.

---

### Task 12: CLAUDE.md and path-scoped rules

**Files:**
- Create:
  - `CLAUDE.md` (root, at most 100 lines): what the project is; the module map with links to `docs/architecture.md`; the `make` commands; the hard rules from Global Constraints; the test-first expectation (core logic tested with `swift test`, UI behaviour with the simulator tests, device checks with the owner); "never edit `*.xcodeproj`, `*.entitlements`, `EmojiData.swift`, which are generated"; "decisions go into the spec and `docs/decisions/`"; "the owner is a Java backend engineer new to iOS: explain iOS choices briefly, owner decides".
  - `.claude/rules/keyboard-extension.md`, with `paths: ["KeyboardExtension/**"]`:
    - **Limits:** the memory limit; no images or fonts from disk.
    - **Timers:** every timer is invalidated on cancel, dismiss and window removal.
    - **Re-entrancy:** compare `interactionGeneration` around delegate calls.
    - **Speed:** no touch-path burst over 8 ms; cached caps are re-rendered only on state change.
    - **Full Access:** everything but haptics works with it off.
    - **Device checks:** use the `device-install` and `profile-keyboard` skills.
  - `.claude/rules/keyboard-core.md`, with `paths: ["Packages/KeyboardCore/**"]`: Foundation and CoreGraphics only; test-first with Swift Testing; public API changes are listed in the plan's Interfaces block; `EmojiData.swift` is regenerated only through the `regenerate-emoji` skill.
  - `.claude/rules/app.md`, with `paths: ["ArmenianKeyboard/**"]`:
    - **Strings:** every user-facing string goes in `Localizable.xcstrings` with `hy`; run `make l10n`.
    - **Settings:** only through `AppSettings`.
    - **Style:** SwiftUI system styles; light and dark.

- [ ] **Step 1:** Write them.
- [ ] **Step 2:** Run `scripts/check-doc-paths.py` on `CLAUDE.md` and the rules. Expected: every referenced path exists. Check the frontmatter parses as YAML with a `paths` list (`python3 -I -c` with a minimal parser; no PyYAML needed for this shape).
- [ ] **Step 3:** Commit: `docs: CLAUDE.md and path-scoped rules for AI assistants`.

---

### Task 13: Project skills

**Files:**
- Create one folder per skill, each with `SKILL.md` (frontmatter `name`, `description`, and `disable-model-invocation: true` for the skills that act on the owner's device):
  - **`.claude/skills/device-install/`**
    - Steps: `make device`; "switch keyboards with the globe to load the new build"; handling "unavailable" (ask the owner to unlock and connect) and keychain prompts (stop and ask, never work around).
    - Wireless: installs work over Wi-Fi once the phone is paired (verified 2026-11-29: `devicectl` reached the phone with state "available (paired)", no cable), provided the phone and Mac share a Wi-Fi network and the phone is unlocked. Otherwise ask for the cable once. Free signing expires after 7 days; a re-install renews it.
  - **`.claude/skills/profile-keyboard/`**
    - Includes `scripts/analyze.py`, `scripts/bursts.py`, `scripts/ours.py` (moved from the session scratchpad into the repo and made path-independent).
    - Steps: ask the owner to reply "ready" → `xctrace record --all-processes --time-limit 30s` → export `time-profile` → `bursts.py` and `ours.py`.
    - Budget: median burst ≤ 2 ms typing, ≤ 5 ms emoji, none over 16 ms.
  - **`.claude/skills/device-screenshot/`**
    - Includes `scripts/capture.sh`.
    - Flow: capture, crop to the keyboard with `sips --cropOffset … -c …`, verify the cropped height before viewing, delete the full image immediately, delete the crop after use.
    - The skill states the privacy reason.
  - **`.claude/skills/regenerate-emoji/`**
    - Steps: download the new `emoji-test.txt`, run the generator, update `EmojiCatalog.maxEmojiVersion` only from Apple's release notes, run the tests.
  - **`.claude/skills/change-layout/`**
    - The checklist: layout test first, hint and long press data, geometry test at real widths, `make snapshots` and a look at the images, the spec note, a device check.
- Move: the profiling scripts from the session scratchpad into `.claude/skills/profile-keyboard/scripts/`. Recreate them from the spec in the skill if the scratchpad has been cleared.

- [ ] **Step 1:** Write them.
- [ ] **Step 2:** Run the profiling scripts against a small sample of exported XML. Keep one: `tests/fixtures/time-profile-sample.xml` under the skill, about 50 rows trimmed from a real trace, with no user data, since profiles contain only function names. Expected: `bursts.py` prints a summary line. Run `scripts/check-doc-paths.py` on every `SKILL.md`. Expected: pass.
- [ ] **Step 3:** Commit: `docs: project skills for device install, profiling, screenshots, emoji data, layout changes`.

---

### Task 14: Claude settings, hooks, and the device check

**Files:**
- Create:
  - `.claude/settings.json`:
    - `permissions.allow`: `Bash(make *)`, `Bash(swift test *)`, `Bash(swift build *)`, `Bash(xcodegen generate *)`, `Bash(xcodebuild *)`, `Bash(xcrun simctl *)`, `Bash(xcrun devicectl *)`, `Bash(xcrun xctrace *)`, `Bash(python3 -I scripts/*)`;
    - `permissions.deny`: `Edit(**/*.xcodeproj/**)`, `Edit(**/*.entitlements)`, `Edit(**/EmojiData.swift)`;
    - `hooks.PreToolUse`: on `Edit|Write`, run `"$CLAUDE_PROJECT_DIR"/.claude/hooks/block-generated.py`;
    - `hooks.PostToolUse`: on `Edit|Write`, run `"$CLAUDE_PROJECT_DIR"/.claude/hooks/format-swift.py`.
  - `.claude/hooks/block-generated.py`: reads `tool_input.file_path` from stdin JSON. It exits 2 with a stderr reason for `*.xcodeproj/*`, `*.entitlements` or `*/EmojiData.swift`. The generator itself writes `EmojiData.swift` through Python, not the Edit tool, so it isn't blocked. Otherwise it exits 0.
  - `.claude/hooks/format-swift.py`: for `*.swift` paths, other than `EmojiData.swift`, it runs `swift format format -i <path>`. It always exits 0 and prints any formatter error to stderr.
- Modify: `.gitignore`, adding `.claude/settings.local.json`.

- [ ] **Step 1: Write the failing hook test.** `scripts/test-hooks.py` feeds sample JSON to both scripts and asserts:
  - an `.xcodeproj/project.pbxproj` edit → exit 2;
  - a `Keyboard.entitlements` edit → exit 2;
  - an `EmojiData.swift` edit → exit 2;
  - a `project.yml` edit → exit 0;
  - a Swift source edit → exit 0;
  - malformed JSON → exit 0 (never block on hook failure);
  - the formatter, on a badly indented copy in a temp dir, reformats it.

  Run it before the scripts exist. Expected: fail.
- [ ] **Step 2:** Write the settings and scripts. Run `scripts/test-hooks.py`. Expected: all assertions pass (Review Focus 5). Add a `make hooks-test` target.
- [ ] **Step 3:** Run `make generate test build lint l10n check-bundle`. Expected: all pass. Run `make device` and ask the owner to check, with Full Access on:
  - typing, shift, holds, menus, delete repeat;
  - the emoji page;
  - the app's Settings.

  It should all be the same as before, since nothing visible was meant to change.
- [ ] **Step 4:** Commit: `chore: Claude Code settings, guard hooks and formatter hook`. Push to `origin main`. The owner asked for the GitHub remote, and pushing completed work there is the agreed practice.
