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

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
