import XCTest

final class PantrySmokeTests: XCTestCase {
    private let app = XCUIApplication()

    private func matchingLabel(_ label: String) -> NSPredicate {
        // Flutter merges a tile's title and description into one iOS accessibility label.
        NSPredicate(format: "label == %@ OR label BEGINSWITH %@ OR label ENDSWITH %@ OR label CONTAINS %@",
                    label, label + "\n", "\n" + label, "\n" + label + "\n")
    }

    private func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(matchingLabel(label)).firstMatch
    }

    private func reveal(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let control = element(label)
        _ = control.waitForExistence(timeout: 5)
        for _ in 0..<8 {
            if control.exists && control.isHittable { return }
            app.swipeUp()
        }
        XCTFail("Cannot reach \(label)\n\(app.debugDescription)", file: file, line: line)
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        reveal(label, file: file, line: line)
        let button = app.buttons.matching(matchingLabel(label)).firstMatch
        (button.exists ? button : element(label)).tap()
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
        field.typeText("Milk\n")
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
        reveal("Milk ×1")
        XCTAssertGreaterThan(app.buttons["Pantry"].frame.height, normalNavigationHeight,
                             "Accessibility text size did not reach the Flutter navigation layout")
        for (label, content) in [("Recipes", "Use it up"), ("Shopping", "Your list is empty."),
                                 ("Pantry", "Milk ×1"), ("Settings", "App language")] {
            tap(label)
            reveal(content)
            screenshot("large-text-\(label)")
        }
        XCTAssertTrue(element("App language").waitForExistence(timeout: 10))
    }
}
