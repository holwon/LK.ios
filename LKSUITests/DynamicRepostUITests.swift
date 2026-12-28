import XCTest

final class DynamicRepostUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestRepostButtonShowsLoginGate() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        let repost = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-repost'")).firstMatch
        guard repost.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载动态流")
        }
        repost.tap()
        XCTAssertTrue(app.buttons["login.submit"].waitForExistence(timeout: 5))
    }
}
