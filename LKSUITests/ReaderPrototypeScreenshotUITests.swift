import XCTest

final class ReaderPrototypeScreenshotUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-reader-lab/shots"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )
    }

    @MainActor
    func testRecommendedPrototypeScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-reader-prototype",
            "-prototype-tap", "25",
            "-prototype-chrome", "compactTopBottom",
            "-prototype-jump", "slider",
            "-prototype-chapter", "bottomPanel",
            "-prototype-settings", "bottomPanel",
            "-prototype-mode", "paged"
        ]
        app.launch()
        let contents = app.buttons["prototype-contents"]
        XCTAssertTrue(contents.waitForExistence(timeout: 8))
        let pageLabel = app.staticTexts["prototype-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 5))
        sleep(1)
        save("prototype-01-paged-compact")

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(1)
        save("prototype-02-chrome-hidden")

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(contents.waitForExistence(timeout: 3))
        let slider = app.sliders["prototype-jump-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        slider.adjust(toNormalizedSliderPosition: 8.0 / 11.0)
        XCTAssertTrue(waitUntil { (pageLabel.value as? String) == "第 9 / 12 页" })
        sleep(1)
        save("prototype-03-slider-jump")

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(contents.waitForNonExistence(timeout: 3))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 1.0)
        XCTAssertTrue(app.staticTexts["prototype-selection-menu"].waitForExistence(timeout: 3))
        sleep(1)
        save("prototype-04-selection-menu")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(contents.waitForExistence(timeout: 3))
        contents.tap()
        let contentsSheet = app.descendants(matching: .any)["prototype-sheet-contents"]
        XCTAssertTrue(contentsSheet.waitForExistence(timeout: 3))
        sleep(1)
        save("prototype-05-contents")
        app.buttons["prototype-sheet-done"].tap()
        _ = contentsSheet.waitForNonExistence(timeout: 3)

        app.buttons["prototype-settings"].tap()
        let settings = app.descendants(matching: .any)["prototype-sheet-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        sleep(1)
        save("prototype-06-settings")
        app.buttons["prototype-sheet-done"].tap()
        _ = settings.waitForNonExistence(timeout: 3)

        app.buttons["prototype-mode-toggle"].tap()
        XCTAssertTrue(app.scrollViews["prototype-scroll-view"].waitForExistence(timeout: 3))
        sleep(1)
        save("prototype-07-scroll")
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(4)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return condition()
    }

    @MainActor
    private func save(_ name: String) {
        let url = URL(fileURLWithPath: "\(outputDirectory)/\(name).png")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
    }
}
