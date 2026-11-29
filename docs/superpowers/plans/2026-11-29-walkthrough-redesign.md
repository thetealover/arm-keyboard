# Walkthrough Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the approved walkthrough look (spike on branch `spike/walkthrough`) properly: componentised, translated, accessible, checked in light/dark, English/Armenian and on a small iPhone.

**Architecture:** SwiftUI views in `ArmenianKeyboard/Onboarding/` built from small components; the accent in `ArmenianKeyboard/Style/`. A new UI-test target drives the real app through every step and saves screenshots, so the look is reviewable without hacks in the app.

**Tech Stack:** SwiftUI, XCTest UI testing (`XCUIApplication`), XcodeGen, `xcrun xcresulttool`.

**Spec:** `docs/superpowers/specs/2026-11-29-walkthrough-redesign-design.md`

## Global Constraints

- Every rule in `CLAUDE.md` and `.claude/rules/app.md`: strings in `ArmenianKeyboard/Localizable.xcstrings` with `hy`; settings only through `AppSettings`; no image assets; SwiftUI system styles; Swift 6, zero warnings.
- Flow and logic unchanged: four steps; Skip only on Full Access; Done sets `onboardingCompleted`; the same view serves "Show setup guide".
- No test-only switches in app code (the spike's `-WalkthroughStep` goes); the UI test reaches each step by tapping Continue.
- Reference look: `git show spike/walkthrough:ArmenianKeyboard/Onboarding/OnboardingView.swift` and `.build/walkthrough-spike/step0–3.png`.
- Gates after every task: `make lint test build l10n`. Commit after every task.

## Review Focus

1. **Armenian strings are longer** — titles wrapping to three lines, feature rows pushing content under the bottom bar. Covered by Task 4 screenshots (hy on iPhone 17e).
2. **Accessibility text sizes** — content must scroll, never clip or overlap the fixed bottom bar. Task 4 runs one pass at `accessibility-extra-large`.
3. **Status refresh** — ticks update after returning from Settings and while typing in Try it (unchanged logic, but moved code). Task 3 keeps the `scenePhase` and `onChange(tryText)` refreshes; owner device check in Task 5.
4. **Swipe vs Continue/Back** — the page index stays in sync whichever way the user moves; Back never shows on step 0; Done only on the last step. Task 4 UI test asserts the buttons per step.

---

### Task 1: Accent and components

**Files:**
- Create: `ArmenianKeyboard/Style/Brand.swift` (`extension Color { static let apricot }`, sRGB 0.95/0.53/0.18), `ArmenianKeyboard/Onboarding/Components/OnboardingPage.swift`, `Hero.swift`, `FeatureRow.swift`, `StepCard.swift`, `StatusPill.swift`, `TypingDemo.swift`
- Modify: `ArmenianKeyboard/Onboarding/LayoutPreview.swift` (`var highlighted: String?` drawn in apricot), `ArmenianKeyboard/ArmenianKeyboardApp.swift` (`.tint(.apricot)` on the root view)

**Interfaces:** components as in the spike: `OnboardingPage(hero:title:subtitle:content:)`, `Hero(symbol:)`, `FeatureRow(symbol:title:detail:)`, `StepCard(number:text:)`, `StatusPill(isDone:doneText:todoText:)`, `TypingDemo()`. Titles get `.accessibilityAddTraits(.isHeader)`; `TypingDemo` is `.accessibilityHidden(true)`.

- [ ] **Step 1:** Implement from the spike, one type per file. `make lint build`. Expected: pass, no warnings.
- [ ] **Step 2:** Commit: `feat(app): walkthrough components and apricot accent`.

### Task 2: UI-test target for the walkthrough (failing first)

**Files:**
- Create: `ArmenianKeyboardUITests/WalkthroughUITests.swift`
- Modify: `project.yml` (target `ArmenianKeyboardUITests`, type `bundle.ui-testing`, test target of the scheme), `Makefile` (`walkthrough-shots`: uninstall the app from the simulator so onboarding shows, run the UI tests on `SIM` with `-resultBundlePath .build/walkthrough.xcresult`, export attachments to `.build/walkthrough-shots/` with `xcrun xcresulttool export attachments`)

**Interfaces:** the test reads the language and appearance from `launchEnvironment`/arguments set by the Makefile run (`-AppleLanguages (hy)`); appearance via `XCUIDevice.shared.appearance`.

- [ ] **Step 1: Write the failing test**

```swift
@MainActor final class WalkthroughUITests: XCTestCase {
    func testStepsInOrderWithTheRightButtons() {
        let app = XCUIApplication(); app.launch()
        let titles = ["walkthrough.welcome", "walkthrough.add", "walkthrough.access", "walkthrough.try"]
        for (index, id) in titles.enumerated() {
            XCTAssertTrue(app.staticTexts[id].waitForExistence(timeout: 3), "step \(index) title")
            XCTAssertEqual(app.buttons["walkthrough.back"].exists, index > 0)
            XCTAssertEqual(app.buttons["walkthrough.skip"].exists, index == 2)
            attach(app, "step\(index)")
            if index < 3 { app.buttons["walkthrough.continue"].tap() }
        }
        XCTAssertTrue(app.buttons["walkthrough.done"].exists)
    }
    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
}
```

  Accessibility identifiers (not user-visible): `walkthrough.welcome|add|access|try` on each step's title; `walkthrough.continue|done|back|skip` on the buttons.
- [ ] **Step 2:** `make walkthrough-shots`. Expected: the test fails (the current walkthrough has no identifiers / different buttons).

### Task 3: The new walkthrough

**Files:**
- Modify: `ArmenianKeyboard/Onboarding/OnboardingView.swift` (rebuilt from the components; identifiers from Task 2; no launch-argument step override)

- [ ] **Step 1:** Implement: `TabView(.page, indexDisplayMode: .never)` bound to `step`; custom dots; fixed bottom bar (dots, primary button, text links); light apricot wash at the top; `scenePhase` and `tryText` refreshes kept; field focuses on the last step.
- [ ] **Step 2:** `make walkthrough-shots`. Expected: the test passes; 4 screenshots in `.build/walkthrough-shots/`.
- [ ] **Step 3:** Commit: `feat(app): redesigned walkthrough; UI test with screenshots`.

### Task 4: Strings, Armenian, sizes, appearance

**Files:**
- Modify: `ArmenianKeyboard/Localizable.xcstrings` (new strings with `hy`; remove strings no longer used), `Makefile` (`walkthrough-shots` takes `LANG=hy`, `APPEARANCE=dark`, `SIM=…`, `TEXT=accessibility-extra-large` via `xcrun simctl ui <sim> appearance|content_size`)

- [ ] **Step 1:** Add every new string with an Armenian translation. `make l10n`. Expected: `missing: [] untranslated(hy): [] unused: []`.
- [ ] **Step 2:** Screenshot matrix: {en, hy} × {light, dark} on `iPhone 18 Pro`; {hy} × {light} on `iPhone 17e`; {hy} at `accessibility-extra-large` on `iPhone 17e`. Look at every image: nothing clipped, nothing under the bottom bar, text readable in dark. Fix and re-run until clean.
- [ ] **Step 3:** Commit: `feat(app): walkthrough in Armenian, dark mode and large text`.

### Task 5: Device check and push

- [ ] **Step 1:** `make device`; owner opens the app → Show setup guide; checks: swipe and buttons, Open Settings lands on the app's page, ticks after returning, Try it field focuses, Done returns to Home; Home and Settings buttons in apricot.
- [ ] **Step 2:** Delete the spike branch (`git branch -D spike/walkthrough`) once the owner confirms — it was a throwaway. Push `main`.
