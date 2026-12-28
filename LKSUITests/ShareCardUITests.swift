import XCTest

final class ShareCardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testBookDetailShareOpensPreview() throws {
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
        let share = app.buttons["book-detail-share"]
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()

        let preview = app.descendants(matching: .any)["share-card-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["share-card-share"].exists)
        XCTAssertTrue(app.buttons["share-card-copy-link"].exists)
        app.buttons["share-card-done"].tap()
        XCTAssertFalse(preview.waitForExistence(timeout: 3))
    }
}
