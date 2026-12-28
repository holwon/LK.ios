import XCTest

final class ReadAloudUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOpenReadAloudSheetShowsControls() throws {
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

        let readAloudButton = app.buttons["reader-read-aloud-button"]
        XCTAssertTrue(readAloudButton.waitForExistence(timeout: 5))
        readAloudButton.tap()

        let sheet = app.descendants(matching: .any)["read-aloud-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["read-aloud-play-pause"].exists)
        XCTAssertTrue(app.buttons["read-aloud-previous"].exists)
        XCTAssertTrue(app.buttons["read-aloud-next"].exists)
        XCTAssertTrue(app.buttons["read-aloud-stop"].exists)
        XCTAssertTrue(app.sliders["read-aloud-rate"].exists)
        XCTAssertTrue(app.buttons["read-aloud-timer-15 分钟"].exists)

        app.buttons["read-aloud-done"].tap()
        XCTAssertFalse(sheet.waitForExistence(timeout: 3))
    }
}
