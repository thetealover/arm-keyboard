import XCTest

/// Taps through the first-launch walkthrough and saves a screenshot of every step (make walkthrough-shots).
/// The app must be freshly installed so the walkthrough shows; the Makefile target takes care of that.
@MainActor
final class WalkthroughUITests: XCTestCase {
    func testStepsInOrderWithTheRightButtons() {
        let app = launchedApp()

        let titles = ["walkthrough.welcome", "walkthrough.add", "walkthrough.access", "walkthrough.try"]
        for (index, id) in titles.enumerated() {
            XCTAssertTrue(app.staticTexts[id].waitForExistence(timeout: 5), "step \(index) title")
            XCTAssertEqual(app.buttons["walkthrough.back"].exists, index > 0, "Back on step \(index)")
            XCTAssertEqual(app.buttons["walkthrough.skip"].exists, index == 2, "Skip on step \(index)")
            XCTAssertEqual(app.buttons["walkthrough.done"].exists, index == 3, "Done on step \(index)")
            attachScreenshot(of: app, named: "step\(index)")
            if index < 3 { app.buttons["walkthrough.continue"].tap() }
        }
    }

    /// Swipes, Back and Skip move the same step as Continue: buttons and the visible title always agree.
    /// Ends with Done → Home. Done completes onboarding for good, so this stays the last test alphabetically.
    func testSwipeBackAndSkipStayInSync() {
        let app = launchedApp()
        assertOnStep(0, app)
        app.swipeLeft()
        assertOnStep(1, app)
        app.swipeRight()
        assertOnStep(0, app)
        app.buttons["walkthrough.continue"].tap()
        app.buttons["walkthrough.continue"].tap()
        assertOnStep(2, app)
        app.buttons["walkthrough.skip"].tap()
        assertOnStep(3, app)
        app.buttons["walkthrough.back"].tap()
        assertOnStep(2, app)

        app.buttons["walkthrough.continue"].tap()
        assertOnStep(3, app)
        app.buttons["walkthrough.done"].tap()
        // The title, not a button: at accessibility sizes Home's buttons start below the screen.
        XCTAssertTrue(app.staticTexts["home.title"].waitForExistence(timeout: 5), "Home after Done")
        attachScreenshot(of: app, named: "step4-home")

        // Owner: after typing in Try it here, a tap outside the field closes the keyboard.
        let field = app.descendants(matching: .any)["home.tryField"].firstMatch
        for _ in 0..<8 where !field.isHittable { app.swipeUp() }  // below the screen at accessibility sizes
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "keyboard opens for Try it here")
        field.typeText("a")
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -0.6)).tap()  // just above it, in the list
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        wait(for: [closed], timeout: 5)

        // Settings: pick the 11-column layout, then put the default back so a rerun starts from it.
        // At accessibility text sizes the link starts below the screen, and the list creates it only once near.
        let settingsLink = app.buttons["home.settings"]
        for _ in 0..<8 where !settingsLink.isHittable { app.swipeUp() }
        settingsLink.tap()
        let eleven = app.buttons["settings.layout.elevenColumns"]
        let ten = app.buttons["settings.layout.tenColumns"]
        XCTAssertTrue(eleven.waitForExistence(timeout: 5), "11-column choice in Settings")
        XCTAssertTrue(ten.isSelected, "10 columns is the default")
        eleven.tap()
        XCTAssertTrue(eleven.isSelected, "11 columns selected after the tap")
        XCTAssertFalse(ten.isSelected, "only one layout selected")
        attachScreenshot(of: app, named: "step5-settings")
        // Owner: auto-capitalisation can be turned off in the app, and is on by default.
        let autoCaps = app.switches["settings.autoCapitalization"]
        for _ in 0..<8 where !autoCaps.isHittable { app.swipeUp() }
        XCTAssertEqual(autoCaps.value as? String, "1", "auto-capitalisation on by default")
        for _ in 0..<8 where !ten.isHittable { app.swipeDown() }
        ten.tap()
        XCTAssertTrue(ten.isSelected, "back to the default")
    }

    private func launchedApp() -> XCUIApplication {
        let app = XCUIApplication()
        if let language = ProcessInfo.processInfo.environment["WALKTHROUGH_LANG"], !language.isEmpty {
            app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        }
        app.launch()
        return app
    }

    private func assertOnStep(_ index: Int, _ app: XCUIApplication, line: UInt = #line) {
        let titles = ["walkthrough.welcome", "walkthrough.add", "walkthrough.access", "walkthrough.try"]
        let title = app.staticTexts[titles[index]]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "title of step \(index)", line: line)
        // On Try it the focused field and the keyboard can push the title off a small screen at large text sizes.
        let visible = index == 3 ? app.descendants(matching: .any)["walkthrough.field"].firstMatch : title
        let onScreen = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: visible)
        wait(for: [onScreen], timeout: 5)
        XCTAssertEqual(app.buttons["walkthrough.back"].exists, index > 0, "Back on step \(index)", line: line)
        XCTAssertEqual(app.buttons["walkthrough.skip"].exists, index == 2, "Skip on step \(index)", line: line)
        XCTAssertEqual(app.buttons["walkthrough.done"].exists, index == 3, "Done on step \(index)", line: line)
        // VoiceOver reads the dots as "Step 2 of 4".
        let progress = app.descendants(matching: .any)["walkthrough.progress"]
        XCTAssertTrue(progress.exists, "progress on step \(index)", line: line)
        XCTAssertTrue(
            progress.label.contains("\(index + 1)") && progress.label.contains("4"),
            "progress reads \"\(progress.label)\" on step \(index)", line: line)
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
