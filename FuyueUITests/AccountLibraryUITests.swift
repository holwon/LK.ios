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
    func testGuestOpensAboutAndReturns() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let about = app.buttons["account.about"]
        XCTAssertTrue(about.waitForExistence(timeout: 10))
        about.tap()

        XCTAssertTrue(app.navigationBars["关于浮页"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["about.version"].waitForExistence(timeout: 5))

        app.navigationBars["关于浮页"].buttons.element(boundBy: 0).tap()

        XCTAssertTrue(app.buttons["account.about"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testGuestSeesCacheManagementEntry() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let cache = app.buttons["account.cache"]
        XCTAssertTrue(cache.waitForExistence(timeout: 10))
        cache.tap()

        XCTAssertTrue(app.navigationBars["缓存管理"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["章节数"].exists)
        XCTAssertTrue(app.staticTexts["合计占用"].exists)
    }

    @MainActor
    func testLibraryShowsGuestShelfAndHistoryEmptyStates() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["书架"].tap()

        XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["library.login"].exists)

        app.buttons["library-segment-history"].tap()

        XCTAssertTrue(app.staticTexts["还没有阅读记录"].waitForExistence(timeout: 5))
    }
}
