import XCTest

final class BookDetailUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDiscoverCardOpensDetailAndExpandsCatalog() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openFirstBookDetail(app)

        let volume = app.buttons["volume-row-0"]
        guard volume.waitForExistence(timeout: 15) else {
            throw XCTSkip("该书没有可展开的分卷")
        }
        volume.tap()

        let chapter = app.buttons["chapter-row-0-0"]
        XCTAssertTrue(chapter.waitForExistence(timeout: 15))
    }

    @MainActor
    func testDetailOpensReaderAndAdvancesChapter() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openFirstBookDetail(app)

        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let reader = app.descendants(matching: .any)["reader-screen"]
        guard reader.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }

        let title = app.staticTexts["reader-chapter-title"]
        let loaded = NSPredicate(format: "label != %@ AND label != %@", "加载中…", "")
        expectation(for: loaded, evaluatedWith: title)
        waitForExpectations(timeout: 20)

        let before = title.label
        let next = app.buttons["reader-next-button"]
        guard next.exists, next.isEnabled else {
            throw XCTSkip("当前章节没有下一章")
        }
        next.tap()

        let changed = NSPredicate(format: "label != %@", before)
        expectation(for: changed, evaluatedWith: title)
        waitForExpectations(timeout: 20)
    }

    @MainActor
    private func openFirstBookDetail(_ app: XCUIApplication) throws -> XCUIElement {
        let firstCard = app.scrollViews.buttons.firstMatch
        guard firstCard.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        firstCard.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        return detail
    }
}
