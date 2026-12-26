import XCTest

final class DiscoverSearchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDiscoverChannelButtonsExistAndSwitchSelection() throws {
        let app = XCUIApplication()
        app.launch()

        let hot = app.buttons["channel-hot"]
        XCTAssertTrue(hot.waitForExistence(timeout: 10))

        for identifier in [
            "channel-recentUpdates",
            "channel-original",
            "channel-fanfic",
            "channel-epub",
            "channel-lightnovel"
        ] {
            XCTAssertTrue(app.buttons[identifier].exists)
        }
        XCTAssertTrue(hot.isSelected)

        let fanfic = app.buttons["channel-fanfic"]
        fanfic.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: fanfic)
        waitForExpectations(timeout: 5)

        XCTAssertFalse(hot.isSelected)
    }

    @MainActor
    func testSearchEntryOpensSearchField() throws {
        let app = XCUIApplication()
        app.launch()

        let searchButton = app.buttons["搜索"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 10))
        searchButton.tap()

        XCTAssertTrue(app.textFields["search-field"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRankEntryOpensRankViewWithBothScenes() throws {
        let app = XCUIApplication()
        app.launch()

        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()

        XCTAssertTrue(app.buttons["周榜"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["日榜"].exists)
    }
}
