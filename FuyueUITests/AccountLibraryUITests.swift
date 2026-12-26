import XCTest

final class AccountLibraryUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestOpensAndClosesLoginSheet() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let loginButton = app.buttons["account.login"]
        XCTAssertTrue(loginButton.waitForExistence(timeout: 10))
        loginButton.tap()

        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertFalse(app.buttons["login.submit"].isEnabled)

        app.buttons["login.cancel"].tap()

        XCTAssertFalse(app.textFields["login.username"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["account.login"].exists)
    }

    @MainActor
    func testLibraryShowsGuestShelfAndHistoryEmptyStates() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["书架"].tap()

        XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["library.login"].exists)

        app.segmentedControls.buttons["历史"].tap()

        XCTAssertTrue(app.staticTexts["还没有阅读记录"].waitForExistence(timeout: 5))
    }
}
