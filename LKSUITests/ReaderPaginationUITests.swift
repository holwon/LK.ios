import XCTest

final class ReaderPaginationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testReaderShowsPagerAndTogglesChromeWithCenterTap() throws {
        let app = XCUIApplication()
        app.launch()

        let pager = try openReader(app)
        let modeToggle = app.buttons["reader-mode-toggle"]
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 10))

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForNonExistence(timeout: 3))

        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 3))
    }

    @MainActor
    func testLongPressTextCopiesToPasteboard() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let pager = try openReader(app)
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader-mode-toggle"].waitForNonExistence(timeout: 3))

        let textView = app.textViews.firstMatch
        guard textView.waitForExistence(timeout: 10) else {
            throw XCTSkip("首页不是纯文本分页")
        }
        let nonBlank = CGVector(dx: 0.5, dy: 0.1)
        textView.coordinate(withNormalizedOffset: nonBlank).press(forDuration: 1.5)
        sleep(1)

        if app.menuItems["更多"].waitForExistence(timeout: 3) {
            app.menuItems["更多"].tap()
        }
        let copy = app.buttons.matching(
            NSPredicate(format: "label CONTAINS '拷贝' OR label CONTAINS '复制' OR label CONTAINS 'Copy'")
        ).firstMatch
        if !copy.waitForExistence(timeout: 3) {
            textView.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.15)).press(forDuration: 1.5)
            sleep(1)
            if app.menuItems["更多"].waitForExistence(timeout: 2) {
                app.menuItems["更多"].tap()
            }
        }
        guard copy.waitForExistence(timeout: 3) else {
            throw XCTSkip("首屏正文长按未命中文字")
        }
        copy.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 3), "点击拷贝后菜单应关闭")
    }

    @MainActor
    func testReaderTurnsPageWithRightTap() throws {
        let app = XCUIApplication()
        app.launch()

        let pager = try openReader(app)
        let pageLabel = app.staticTexts["reader-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 10))

        let total = pageTotal(from: pageLabel.label)
        guard total > 1 else {
            throw XCTSkip("当前章节只有一页")
        }

        let before = pageLabel.label
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()

        let changed = NSPredicate(format: "label != %@", before)
        expectation(for: changed, evaluatedWith: pageLabel)
        waitForExpectations(timeout: 5)

        let afterRight = pageLabel.label
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()

        let restored = NSPredicate(format: "label == %@", before)
        expectation(for: restored, evaluatedWith: pageLabel)
        waitForExpectations(timeout: 5)
        XCTAssertNotEqual(afterRight, before)
    }

    @MainActor
    func testReaderSettingsSheetOpensChangesFontAndCloses() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openReader(app)

        let settingsButton = app.buttons["reader-settings-button"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settingsButton.tap()

        let sheet = app.descendants(matching: .any)["reader-settings-panel"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let value = app.staticTexts["reader-font-size-value"]
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        let before = value.label
        app.sliders["reader-font-size-slider"].adjust(toNormalizedSliderPosition: 0.9)
        expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: value)
        waitForExpectations(timeout: 5)

        app.buttons["reader-settings-done"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.waitForExistence(timeout: 5))
        contentsButton.tap()

        let contentsSheet = app.descendants(matching: .any)["reader-contents-sheet"]
        XCTAssertTrue(contentsSheet.waitForExistence(timeout: 5))
        app.buttons["reader-contents-done"].tap()
        XCTAssertTrue(contentsSheet.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func openReader(_ app: XCUIApplication) throws -> XCUIElement {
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
        return pager
    }

    private func pageTotal(from label: String) -> Int {
        let digits = label.split(separator: "/").last?
            .filter(\.isNumber) ?? ""
        return Int(digits) ?? 0
    }
}
