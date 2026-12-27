import XCTest

final class PublishDynamicUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestTappingPublishShowsLoginSheetAndStaysOnFeed() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        let publish = app.buttons["dynamic-feed-publish"]
        XCTAssertTrue(publish.waitForExistence(timeout: 5), "动态流应提供发布入口")
        publish.tap()

        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击发布应弹出登录 sheet")
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertTrue(app.buttons["login.submit"].exists)

        app.buttons["login.cancel"].tap()
        XCTAssertFalse(usernameField.waitForExistence(timeout: 2), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(publish.exists, "取消登录后应停留在动态流")
        XCTAssertTrue(app.buttons["dynamic-tab-mixed"].exists)
    }
}
