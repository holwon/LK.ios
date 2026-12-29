import XCTest

final class ReaderBookmarkUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAddBookmarkFromReaderAndDeleteFromContents() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openReader(app)

        let bookmarkButton = app.buttons["reader-bookmark-button"]
        XCTAssertTrue(bookmarkButton.waitForExistence(timeout: 10))

        if bookmarkButton.label == "取消书签" {
            bookmarkButton.tap()
            expectation(
                for: NSPredicate(format: "label == %@", "添加书签"),
                evaluatedWith: bookmarkButton
            )
            waitForExpectations(timeout: 5)
        }

        bookmarkButton.tap()
        expectation(
            for: NSPredicate(format: "label == %@", "取消书签"),
            evaluatedWith: bookmarkButton
        )
        waitForExpectations(timeout: 5)

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.exists)
        contentsButton.tap()

        let sheet = app.descendants(matching: .any)["reader-contents-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let bookmarksTab = app.segmentedControls.buttons["书签"]
        if bookmarksTab.waitForExistence(timeout: 3) {
            bookmarksTab.tap()
        } else {
            let fallbackTab = app.buttons["书签"]
            XCTAssertTrue(fallbackTab.waitForExistence(timeout: 3))
            fallbackTab.tap()
        }

        let rows = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'reader-bookmark-row-'")
        )
        XCTAssertGreaterThan(rows.count, 0)

        let row = rows.firstMatch
        row.swipeLeft()
        let delete = app.buttons["删除"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.tap()

        XCTAssertTrue(sheet.waitForExistence(timeout: 3))
    }

    @MainActor
    func testJumpToChapterFromContentsCatalog() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openReader(app)

        let chapterTitle = app.staticTexts["reader-chapter-title"]
        XCTAssertTrue(chapterTitle.waitForExistence(timeout: 10))
        let currentTitle = chapterTitle.label

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.waitForExistence(timeout: 5))
        contentsButton.tap()

        let sheet = app.descendants(matching: .any)["reader-contents-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let rows = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'reader-toc-row-'")
        )
        guard rows.firstMatch.waitForExistence(timeout: 15) else {
            throw XCTSkip("目录未加载出章节")
        }

        var targetRow: XCUIElement?
        for index in 0..<rows.count {
            let row = rows.element(boundBy: index)
            if row.label != currentTitle {
                targetRow = row
                break
            }
        }
        guard let targetRow else {
            throw XCTSkip("目录只有当前章节")
        }
        let targetTitle = targetRow.label
        targetRow.tap()

        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        expectation(
            for: NSPredicate(format: "label == %@", targetTitle),
            evaluatedWith: chapterTitle
        )
        waitForExpectations(timeout: 20)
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
}
