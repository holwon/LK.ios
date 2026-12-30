import XCTest

final class ReaderInteractionAuditUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-reader-audit"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )
    }

    @MainActor
    func testCurrentReaderStatesOnPhone() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-ui-testing-scope", "reader-audit-phone-\(UUID().uuidString)"
        ]
        app.launch()
        openBook1057(app)

        let pager = app.descendants(matching: .any)["reader-pager"]
        XCTAssertTrue(pager.waitForExistence(timeout: 20))
        waitForPageLabel(app)
        save("current-01-paged-chrome")

        let screen = app.windows.firstMatch.frame
        let pagerFrame = pager.frame
        let topButtons = [
            "reader-close-button",
            "reader-bookmark-button",
            "reader-contents-button",
            "reader-settings-button",
            "reader-read-aloud-button",
            "reader-search-book-button",
            "reader-volume-comments-button",
            "reader-annotations-button",
            "reader-mode-toggle",
            "reader-prev-button",
            "reader-next-button"
        ]
        let buttonFrames = topButtons.reduce(into: [String: String]()) { result, identifier in
            let element = app.buttons[identifier]
            if element.exists {
                result[identifier] = "\(Int(element.frame.width))x\(Int(element.frame.height))"
            }
        }
        let pageLabelFrame = app.staticTexts["reader-page-label"].frame
        let sliderFrame = app.sliders["reader-progress-slider"].frame
        let measurements: [String: Any] = [
            "screen": "\(Int(screen.width))x\(Int(screen.height))",
            "pager": "\(Int(pagerFrame.width))x\(Int(pagerFrame.height))",
            "leftZone": "\(Int(pagerFrame.width * 0.25))",
            "centerZone": "\(Int(pagerFrame.width * 0.5))",
            "rightZone": "\(Int(pagerFrame.width * 0.25))",
            "pageLabel": "\(Int(pageLabelFrame.width))x\(Int(pageLabelFrame.height))",
            "slider": "\(Int(sliderFrame.width))x\(Int(sliderFrame.height))",
            "buttons": buttonFrames
        ]
        writeJSON(measurements, name: "current-measurements")

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForNonExistence(timeout: 3))
        save("current-02-paged-chrome-hidden")

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForExistence(timeout: 3))
        save("current-03-paged-chrome-visible-again")

        let pageLabel = app.staticTexts["reader-page-label"]
        let before = pageLabel.value as? String ?? pageLabel.label
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        expectation(for: NSPredicate(format: "value != %@", before), evaluatedWith: pageLabel)
        waitForExpectations(timeout: 5)
        save("current-04-paged-next-page")

        let modeToggle = app.buttons["reader-mode-toggle"]
        modeToggle.tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForExistence(timeout: 5))
        sleep(1)
        save("current-05-scroll-mode")
        let scrollBottomBarExists = app.staticTexts["reader-page-label"].exists
        writeJSON(["scrollBottomBarExists": scrollBottomBarExists], name: "current-scroll-bottom-bar")

        app.buttons["reader-mode-toggle"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["reader-pager"].waitForExistence(timeout: 10))

        app.buttons["reader-contents-button"].tap()
        let contents = app.descendants(matching: .any)["reader-contents-sheet"]
        XCTAssertTrue(contents.waitForExistence(timeout: 5))
        _ = app.descendants(matching: .any)["reader-toc-progress"].waitForExistence(timeout: 30)
        sleep(1)
        save("current-06-contents")
        let bookmarksTab = app.segmentedControls.buttons["书签"]
        if bookmarksTab.waitForExistence(timeout: 3) {
            bookmarksTab.tap()
            save("current-07-contents-bookmarks")
            app.segmentedControls.buttons["目录"].tap()
        }
        app.buttons["reader-contents-done"].tap()
        XCTAssertTrue(contents.waitForNonExistence(timeout: 5))

        app.buttons["reader-settings-button"].tap()
        let settings = app.descendants(matching: .any)["reader-settings-panel"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        save("current-08-settings")
        app.buttons["reader-settings-done"].tap()
        XCTAssertTrue(settings.waitForNonExistence(timeout: 5))

        app.buttons["reader-read-aloud-button"].tap()
        let readAloud = app.descendants(matching: .any)["read-aloud-sheet"]
        XCTAssertTrue(readAloud.waitForExistence(timeout: 5))
        save("current-09-read-aloud")
        app.buttons["read-aloud-done"].tap()
        XCTAssertTrue(readAloud.waitForNonExistence(timeout: 5))

        let volumeComments = app.buttons["reader-volume-comments-button"]
        if volumeComments.exists, volumeComments.isEnabled {
            volumeComments.tap()
            let sheet = app.descendants(matching: .any)["volume-comments-sheet"]
            if sheet.waitForExistence(timeout: 5) {
                sleep(1)
                save("current-10-volume-comments")
                app.buttons["volume-comments-done"].tap()
                _ = sheet.waitForNonExistence(timeout: 3)
            }
        }

        let bookmark = app.buttons["reader-bookmark-button"]
        if bookmark.exists {
            bookmark.tap()
            sleep(1)
            save("current-11-bookmark-toast")
        }

        let textView = app.textViews.firstMatch
        if textView.waitForExistence(timeout: 5) {
            textView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).press(forDuration: 1.5)
            sleep(1)
            if app.menuItems.firstMatch.waitForExistence(timeout: 3) {
                save("current-12-text-selection-menu")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
            }
        }
    }

    @MainActor
    func testCurrentParagraphCommentsOnPhone() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-ui-testing-scope", "reader-audit-paragraph-\(UUID().uuidString)"
        ]
        app.launch()
        openBook15526(app)

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("无法打开含段评的书籍")
        }
        let slider = app.sliders["reader-progress-slider"]
        guard slider.waitForExistence(timeout: 10) else {
            throw XCTSkip("没有阅读进度滑杆")
        }

        let badgeQuery = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'paragraph-badge-'"))
        var found = false
        if badgeQuery.firstMatch.waitForExistence(timeout: 3) {
            found = true
        }
        if !found {
            for _ in 0..<12 {
                pager.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
                sleep(1)
                if badgeQuery.firstMatch.waitForExistence(timeout: 1) {
                    found = true
                    break
                }
            }
        }
        if !found {
            for position in [0.0, 0.002, 0.005, 0.01, 0.02, 0.03, 0.04, 0.06, 0.1, 0.15, 0.2, 0.3, 0.5] {
                slider.adjust(toNormalizedSliderPosition: position)
                sleep(1)
                if badgeQuery.firstMatch.waitForExistence(timeout: 1) {
                    found = true
                    break
                }
            }
        }
        guard found else {
            throw XCTSkip("未在可跳转页找到段评角标")
        }
        save("current-13-paragraph-badge")
        badgeQuery.firstMatch.tap()
        let sheet = app.descendants(matching: .any)["paragraph-comments-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 8))
        sleep(2)
        save("current-14-paragraph-comments")
        app.buttons["paragraph-comments-done"].tap()
        _ = sheet.waitForNonExistence(timeout: 5)
    }

    @MainActor
    func testCurrentIPadSpread() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-ui-testing-scope", "reader-audit-ipad-\(UUID().uuidString)"
        ]
        app.launch()
        openBook1057(app)
        let pager = app.descendants(matching: .any)["reader-pager"]
        XCTAssertTrue(pager.waitForExistence(timeout: 20))
        waitForPageLabel(app)
        save("current-15-ipad-spread")
    }

    @MainActor
    private func openBook1057(_ app: XCUIApplication) {
        openBookViaSearch(app, query: "重制人生", bookID: 1057)
    }

    @MainActor
    private func openBook15526(_ app: XCUIApplication) {
        openBookViaSearch(app, query: "隔壁的天使", bookID: 15526)
    }

    @MainActor
    private func openBookViaSearch(_ app: XCUIApplication, query: String, bookID: Int) {
        let searchButton = app.buttons["搜索"].firstMatch
        guard searchButton.waitForExistence(timeout: 20) else {
            return
        }
        searchButton.tap()
        let field = app.textFields["search-field"]
        guard field.waitForExistence(timeout: 10) else {
            return
        }
        field.tap()
        field.typeText(query)
        let book = app.descendants(matching: .any)["search-book-\(bookID)"]
        guard book.waitForExistence(timeout: 20) else {
            return
        }
        book.tap()
        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            return
        }
        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            return
        }
        start.tap()
    }

    @MainActor
    private func waitForPageLabel(_ app: XCUIApplication) {
        let label = app.staticTexts["reader-page-label"]
        XCTAssertTrue(label.waitForExistence(timeout: 15))
        sleep(1)
    }

    @MainActor
    private func save(_ name: String) {
        let url = URL(fileURLWithPath: "\(outputDirectory)/\(name).png")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
    }

    private func writeJSON(_ object: Any, name: String) {
        guard let data = try? JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted, .sortedKeys]
        ) else {
            return
        }
        try? data.write(to: URL(fileURLWithPath: "\(outputDirectory)/\(name).json"))
    }
}
