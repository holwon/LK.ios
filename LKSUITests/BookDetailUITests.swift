import XCTest

final class BookDetailUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDiscoverCardOpensDetailAndExpandsCatalog() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openFirstBookDetail(app)

        let volume = app.buttons["volume-row-0"]
        guard volume.waitForExistence(timeout: 15) else {
            throw XCTSkip("该书没有可展开的分卷")
        }
        volume.tap()

        let chapter = app.buttons["chapter-row-0-0"]
        XCTAssertTrue(chapter.waitForExistence(timeout: 15))
    }

    @MainActor
    func testDetailOpensReaderAndAdvancesChapter() throws {
        let app = XCUIApplication()
        app.launch()

        _ = try openFirstBookDetail(app)

        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let reader = app.descendants(matching: .any)["reader-screen"]
        guard reader.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }

        let title = app.staticTexts["reader-chapter-title"]
        let loaded = NSPredicate(format: "label != %@ AND label != %@", "加载中…", "")
        expectation(for: loaded, evaluatedWith: title)
        waitForExpectations(timeout: 20)

        let before = title.label
        let next = app.buttons["reader-next-button"]
        guard next.exists, next.isEnabled else {
            throw XCTSkip("当前章节没有下一章")
        }
        next.tap()

        let changed = NSPredicate(format: "label != %@", before)
        expectation(for: changed, evaluatedWith: title)
        waitForExpectations(timeout: 20)
    }

    @MainActor
    func testChapterRowOpensReader() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let result = try openRankBook(app, identifier: "rank-book-1338")

        let volume = app.buttons["volume-row-0"]
        guard volume.waitForExistence(timeout: 15) else {
            throw XCTSkip("该书没有可展开的分卷")
        }
        volume.tap()

        let chapter = app.buttons["chapter-row-0-0"]
        guard chapter.waitForExistence(timeout: 15) else {
            throw XCTSkip("该卷没有可打开章节")
        }
        chapter.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["reader-pager"].waitForExistence(timeout: 20),
            "点击章节应打开阅读器"
        )
    }

    @MainActor
    func testGuestResumesLastChapterAfterClosingReader() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()

        let row = app.descendants(matching: .any)["rank-book-1338"]
        guard row.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        row.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }

        let start = app.buttons["book-detail-start-reading"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }

        let title = app.staticTexts["reader-chapter-title"]
        let loaded = NSPredicate(format: "label != %@ AND label != %@", "加载中…", "")
        expectation(for: loaded, evaluatedWith: title)
        waitForExpectations(timeout: 20)

        let next = app.buttons["reader-next-button"]
        guard next.exists, next.isEnabled else {
            throw XCTSkip("当前章节没有下一章")
        }
        let firstTitle = title.label
        next.tap()

        let changed = NSPredicate(format: "label != %@", firstTitle)
        expectation(for: changed, evaluatedWith: title)
        waitForExpectations(timeout: 20)
        let advancedTitle = title.label
        Thread.sleep(forTimeInterval: 1.0)

        let close = app.buttons["reader-close-button"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 20))

        let resume = app.buttons["book-detail-start-reading"]
        expectation(for: NSPredicate(format: "label == %@", "继续阅读"), evaluatedWith: resume)
        waitForExpectations(timeout: 10)
        resume.tap()

        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        expectation(for: NSPredicate(format: "label == %@", advancedTitle), evaluatedWith: title)
        waitForExpectations(timeout: 20)
    }

    @MainActor
    func testTapCoverOpensFullScreenPreviewAndCloses() throws {
        let app = XCUIApplication()
        app.launch()

        let detail = try openFirstBookDetail(app)
        let cover = app.buttons["book-detail-cover"]
        guard cover.waitForExistence(timeout: 15), cover.isEnabled else {
            throw XCTSkip("该书没有可预览封面")
        }
        cover.tap()

        let viewerImage = app.descendants(matching: .any)["cover-viewer-image"]
        XCTAssertTrue(viewerImage.waitForExistence(timeout: 15), "点击封面应打开大图预览")

        let close = app.buttons["cover-viewer-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "关闭封面预览后应回到详情页")
    }

    @MainActor
    private func openRankBook(_ app: XCUIApplication, identifier: String) throws -> XCUIElement {
        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()

        let row = app.descendants(matching: .any)[identifier]
        guard row.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        row.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        return detail
    }

    @MainActor
    private func openFirstBookDetail(_ app: XCUIApplication) throws -> XCUIElement {
        let firstCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
        guard firstCard.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        firstCard.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        return detail
    }
}
