import XCTest

final class AnnotationsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGlobalAnnotationsEntryShowsEmptyState() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()
        let entry = app.buttons["account.annotations"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()

        XCTAssertTrue(app.navigationBars["全部笔记与书摘"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["还没有笔记"].waitForExistence(timeout: 5))
    }
}
