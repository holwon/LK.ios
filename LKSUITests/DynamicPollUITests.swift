import XCTest

final class DynamicPollUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestPublishShowsLoginGate() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
        let publish = app.buttons["dynamic-feed-publish"]
        XCTAssertTrue(publish.waitForExistence(timeout: 5))
        publish.tap()
        XCTAssertTrue(app.buttons["login.submit"].waitForExistence(timeout: 5))
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(app.buttons["dynamic-feed-publish"].waitForExistence(timeout: 3))
    }
}
