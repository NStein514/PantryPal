import XCTest

final class PantrySmokeTests: XCTestCase {
    private let app = XCUIApplication()

    private func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        let control = button.exists ? button : element(label)
        XCTAssertTrue(control.waitForExistence(timeout: 20), "Missing \(label)\n\(app.debugDescription)", file: file, line: line)
        for _ in 0..<6 where !control.isHittable { app.swipeUp() }
        XCTAssertTrue(control.isHittable, "Cannot reach \(label)", file: file, line: line)
        control.tap()
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testFirstLaunchEntryRestartAndLargeText() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deny = springboard.buttons["Don’t Allow"]
        if deny.waitForExistence(timeout: 15) { deny.tap() }
        tap("Skip")
        tap("Scan")
        tap("Type it in")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Milk")
        // Scroll the form until its save action is reachable.
        app.swipeUp()
        tap("Save to pantry")
        XCTAssertTrue(element("Milk ×1").waitForExistence(timeout: 15), app.debugDescription)
        screenshot("pantry-saved")
        tap("Recipes")
        XCTAssertTrue(element("Use it up").waitForExistence(timeout: 10))
        screenshot("recipes")
        tap("Shopping")
        XCTAssertTrue(element("Your list is empty.").waitForExistence(timeout: 10))
        screenshot("shopping")
        tap("Pantry")
        app.terminate()
        app.launch()
        XCTAssertTrue(element("Milk ×1").waitForExistence(timeout: 20), "Saved pantry missing after restart\n\(app.debugDescription)")
        XCTAssertFalse(element("Skip").exists, "Onboarding repeated")
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "Permission prompt repeated")
        let normalNavigationHeight = app.buttons["Pantry"].frame.height
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(element("Milk ×1").waitForExistence(timeout: 20))
        XCTAssertGreaterThan(app.buttons["Pantry"].frame.height, normalNavigationHeight,
                             "Accessibility text size did not reach the Flutter navigation layout")
        for (label, content) in [("Recipes", "Use it up"), ("Shopping", "Your list is empty."),
                                 ("Pantry", "Milk ×1"), ("Settings", "App language")] {
            tap(label)
            XCTAssertTrue(element(content).waitForExistence(timeout: 10), app.debugDescription)
            screenshot("large-text-\(label)")
        }
        XCTAssertTrue(element("App language").waitForExistence(timeout: 10))
    }
}
