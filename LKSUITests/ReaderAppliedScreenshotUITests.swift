import XCTest

final class ReaderAppliedScreenshotUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-reader-applied"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )
    }

    @MainActor
    func testCaptureAppliedReaderStates() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let firstCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
        guard firstCard.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        firstCard.tap()
        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        XCTAssertTrue(app.staticTexts["reader-page-label"].waitForExistence(timeout: 10))
        sleep(1)
        save("applied-01-paged-chrome")

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForNonExistence(timeout: 3))
        sleep(1)
        save("applied-02-chrome-hidden")

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForExistence(timeout: 3))

        let slider = app.sliders["reader-progress-slider"]
        if slider.exists {
            slider.adjust(toNormalizedSliderPosition: 0.5)
            sleep(1)
        }
        save("applied-03-slider-jump")

        let textView = app.textViews.firstMatch
        if textView.waitForExistence(timeout: 5) {
            textView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).press(forDuration: 1.5)
            if app.menuItems["写笔记"].waitForExistence(timeout: 3) {
                sleep(1)
                save("applied-03b-selection-menu")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                sleep(1)
                if !app.buttons["reader-settings-button"].exists {
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                    _ = app.buttons["reader-settings-button"].waitForExistence(timeout: 3)
                }
            }
        }

        app.buttons["reader-settings-button"].tap()
        let settings = app.descendants(matching: .any)["reader-settings-panel"]
        if settings.waitForExistence(timeout: 5) {
            sleep(1)
            save("applied-04-settings")
            app.buttons["reader-settings-done"].tap()
            _ = settings.waitForNonExistence(timeout: 5)
        }

        app.buttons["reader-contents-button"].tap()
        let contents = app.descendants(matching: .any)["reader-contents-sheet"]
        if contents.waitForExistence(timeout: 5) {
            _ = app.descendants(matching: .any)["reader-toc-progress"].waitForExistence(timeout: 20)
            sleep(1)
            save("applied-05-contents")
            app.buttons["reader-contents-done"].tap()
            _ = contents.waitForNonExistence(timeout: 5)
        }

        app.buttons["reader-annotations-button"].tap()
        let annotations = app.descendants(matching: .any)["annotations-screen"]
        if annotations.waitForExistence(timeout: 5) {
            sleep(1)
            save("applied-06-annotations")
            app.buttons["关闭"].tap()
            _ = annotations.waitForNonExistence(timeout: 5)
        }

        app.buttons["reader-mode-toggle"].tap()
        let scrollView = app.scrollViews["reader-scroll-view"]
        if scrollView.waitForExistence(timeout: 5) {
            sleep(1)
            save("applied-07-scroll")
            scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = app.buttons["reader-mode-toggle"].waitForNonExistence(timeout: 3)
            sleep(1)
            save("applied-08-scroll-chrome-hidden")
        }
    }

    @MainActor
    private func save(_ name: String) {
        let url = URL(fileURLWithPath: "\(outputDirectory)/\(name).png")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
    }
}
