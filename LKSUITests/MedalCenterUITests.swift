import XCTest

final class MedalCenterUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestMedalCenterShowsLoginGuide() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()
        let entry = app.buttons["account.medalCenter"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()

        XCTAssertTrue(app.navigationBars["勋章中心"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["登录后查看勋章"].waitForExistence(timeout: 5))
    }
}
