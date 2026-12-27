import XCTest

final class NavigationFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testRankRowOpensBookDetailAndBackReturnsToRank() throws {
        let app = launchApp()
        openRank(app)

        let row = firstRankRow(app)
        guard row.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        row.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["book-detail-screen"].waitForExistence(timeout: 15),
            "点击排行榜条目后应进入书籍详情"
        )

        tapBack(app)
        XCTAssertTrue(app.navigationBars["排行榜"].waitForExistence(timeout: 5))
        XCTAssertTrue(firstRankRow(app).waitForExistence(timeout: 10))
    }

    @MainActor
    func testRankDailySceneLoadsAndOpensBookDetail() throws {
        let app = launchApp()
        openRank(app)

        let row = firstRankRow(app)
        guard row.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        let weeklyLabel = row.label

        let daily = app.buttons["日榜"]
        XCTAssertTrue(daily.exists)
        daily.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: daily)
        waitForExpectations(timeout: 5)

        let changed = NSPredicate(format: "label != %@", weeklyLabel)
        expectation(for: changed, evaluatedWith: firstRankRow(app))
        waitForExpectations(timeout: 20)

        firstRankRow(app).tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["book-detail-screen"].waitForExistence(timeout: 15),
            "点击日榜条目后应进入书籍详情"
        )
    }

    @MainActor
    func testSearchResultOpensBookDetailAndBackReturnsToSearch() throws {
        let app = launchApp()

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
        result.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["book-detail-screen"].waitForExistence(timeout: 15),
            "点击搜索结果后应进入书籍详情"
        )

        tapBack(app)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
    }

    @MainActor
    func testDetailAlternateVersionOpensAnotherDetail() throws {
        let app = launchApp()
        openRank(app)

        let second = app.descendants(matching: .any)["rank-book-2481"]
        guard second.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        second.tap()
        XCTAssertTrue(app.descendants(matching: .any)["book-detail-screen"].waitForExistence(timeout: 15))

        let version = app.descendants(matching: .any)["alternate-version-31352"]
        guard version.waitForExistence(timeout: 15) else {
            throw XCTSkip("该书没有其他版本")
        }
        scrollToHittable(version, in: app)
        version.tap()

        let back = app.navigationBars.buttons.element(boundBy: 0)
        expectation(for: NSPredicate(format: "label == %@", "书籍详情"), evaluatedWith: back)
        waitForExpectations(timeout: 10)
    }

    @MainActor
    func testShelfRefreshesAfterAddingFromDetailAndOpensBook() throws {
        let app = launchApp()

        app.tabBars.buttons["书架"].tap()
        XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 10))

        app.tabBars.buttons["发现"].tap()
        let card = firstDiscoverCard(app)
        guard card.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        card.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }

        let shelfButton = app.buttons["book-detail-shelf"]
        XCTAssertTrue(shelfButton.waitForExistence(timeout: 10))
        shelfButton.tap()
        expectation(for: NSPredicate(format: "label == %@", "移出书架"), evaluatedWith: shelfButton)
        waitForExpectations(timeout: 10)

        tapBack(app)
        app.tabBars.buttons["书架"].tap()

        let shelfBook = firstLibraryBook(app)
        XCTAssertTrue(
            shelfBook.waitForExistence(timeout: 10),
            "从详情页加入书架后，书架页应刷新并显示该书"
        )
        shelfBook.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 15))
    }

    @MainActor
    func testReadingCreatesHistoryEntryThatOpensDetail() throws {
        let app = launchApp()

        let card = firstDiscoverCard(app)
        guard card.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        card.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }

        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }

        let close = app.buttons["reader-close-button"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()

        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        tapBack(app)

        app.tabBars.buttons["书架"].tap()
        let historySegment = app.buttons["library-segment-history"]
        XCTAssertTrue(historySegment.waitForExistence(timeout: 10))
        historySegment.tap()

        let historyRow = firstHistoryRow(app)
        XCTAssertTrue(
            historyRow.waitForExistence(timeout: 10),
            "阅读后历史页应出现阅读记录"
        )
        scrollToHittable(historyRow, in: app)
        historyRow.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 15), "点击历史记录中心应直接进入书籍详情")
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
        return app
    }

    private func openRank(_ app: XCUIApplication) {
        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()
        XCTAssertTrue(app.navigationBars["排行榜"].waitForExistence(timeout: 5))
    }

    private func firstRankRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'rank-book-'"))
            .firstMatch
    }

    private func firstDiscoverCard(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
    }

    private func firstLibraryBook(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'library-book-'"))
            .firstMatch
    }

    private func firstHistoryRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'library-history-'"))
            .firstMatch
    }

    private func tapBack(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private func scrollToHittable(_ element: XCUIElement, in app: XCUIApplication) {
        var attempts = 0
        while !element.isHittable && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(element.isHittable, "目标元素滚动后仍不可点击")
    }
}
