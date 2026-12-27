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

    @MainActor
    func testSwitchingChannelLoadsDifferentBooks() throws {
        let app = launchTestApp()

        let firstCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
        guard firstCard.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        let hotIdentifier = firstCard.identifier

        let fanfic = app.buttons["channel-fanfic"]
        fanfic.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: fanfic)
        waitForExpectations(timeout: 5)

        let changed = NSPredicate(format: "identifier != %@", hotIdentifier)
        expectation(for: changed, evaluatedWith: firstCard)
        waitForExpectations(timeout: 20)
    }

    @MainActor
    func testSearchHistoryPersistsAndReplaysQuery() throws {
        let app = launchTestApp()

        let searchButton = app.buttons["搜索"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 10))
        searchButton.tap()

        let field = app.textFields["search-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("86\n")

        let result = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'search-book-'"))
            .firstMatch
        guard result.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载搜索结果")
        }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()

        let historyTerm = app.buttons["搜索 86"]
        XCTAssertTrue(historyTerm.waitForExistence(timeout: 5), "重新进入搜索页应显示搜索历史")
        historyTerm.tap()

        XCTAssertTrue(result.waitForExistence(timeout: 20), "点击搜索历史应重新发起搜索")
    }

    private func launchTestApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
        return app
    }
}
