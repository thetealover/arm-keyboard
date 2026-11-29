import XCTest

/// Taps through the first-launch walkthrough and saves a screenshot of every step (make walkthrough-shots).
/// The app must be freshly installed so the walkthrough shows; the Makefile target takes care of that.
@MainActor
final class WalkthroughUITests: XCTestCase {
    func testStepsInOrderWithTheRightButtons() {
        let app = XCUIApplication()
        if let language = ProcessInfo.processInfo.environment["WALKTHROUGH_LANG"], !language.isEmpty {
            app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        }
        app.launch()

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
    func testSwipeBackAndSkipStayInSync() {
        let app = XCUIApplication()
        app.launch()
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
    }

    private func assertOnStep(_ index: Int, _ app: XCUIApplication, line: UInt = #line) {
        let titles = ["walkthrough.welcome", "walkthrough.add", "walkthrough.access", "walkthrough.try"]
        let title = app.staticTexts[titles[index]]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "title of step \(index)", line: line)
        let onScreen = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: title)
        wait(for: [onScreen], timeout: 5)
        XCTAssertEqual(app.buttons["walkthrough.back"].exists, index > 0, "Back on step \(index)", line: line)
        XCTAssertEqual(app.buttons["walkthrough.skip"].exists, index == 2, "Skip on step \(index)", line: line)
        XCTAssertEqual(app.buttons["walkthrough.done"].exists, index == 3, "Done on step \(index)", line: line)
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
