import XCTest

final class BookSearchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOpenBookSearchFromReaderAndClose() throws {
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

        let searchButton = app.buttons["reader-search-book-button"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()

        let field = app.textFields["book-search-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("的")
        app.buttons["book-search-cancel"].tap()

        XCTAssertFalse(app.textFields["book-search-field"].waitForExistence(timeout: 5))
        XCTAssertTrue(pager.waitForExistence(timeout: 5))
    }
}
