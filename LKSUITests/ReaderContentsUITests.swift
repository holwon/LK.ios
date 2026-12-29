import XCTest

final class ReaderContentsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testContentsShowsProgressContinueAndCurrentChapter() throws {
        let app = launchReaderOnLongBook()
        let chapterTitle = app.staticTexts["reader-chapter-title"]
        XCTAssertTrue(chapterTitle.waitForExistence(timeout: 15))
        let titleBefore = chapterTitle.label

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.waitForExistence(timeout: 10))
        contentsButton.tap()

        let sheet = app.descendants(matching: .any)["reader-contents-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let currentRow = app.buttons["reader-toc-row-300282"]
        XCTAssertTrue(currentRow.waitForExistence(timeout: 30))
        XCTAssertTrue(currentRow.isHittable)
        XCTAssertEqual(currentRow.value as? String, "在读")

        let readRow = app.buttons["reader-toc-row-300280"]
        if readRow.exists {
            XCTAssertEqual(readRow.value as? String, "已读")
        }

        let progress = app.descendants(matching: .any)["reader-toc-progress"]
        XCTAssertTrue(progress.exists)
        XCTAssertTrue(progress.label.contains("已读 58 / 103 章"), progress.label)

        let continueButton = app.buttons["reader-toc-continue"]
        XCTAssertTrue(continueButton.exists)
        XCTAssertTrue(continueButton.isHittable)
        XCTAssertTrue(continueButton.label.contains(titleBefore), continueButton.label)

        let screenshot = XCUIScreen.main.screenshot()
        try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/toc-final.png"))

        continueButton.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertEqual(chapterTitle.label, titleBefore)
    }

    @MainActor
    func testCollapsedVolumeExpandsToShowLockedChapters() throws {
        let app = launchReaderOnLongBook(
            progress: "1057:310092:45854:0",
            expectedTitle: nil
        )

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.waitForExistence(timeout: 10))
        contentsButton.tap()

        let header = app.buttons["reader-toc-volume-43499"]
        XCTAssertTrue(header.waitForExistence(timeout: 30))
        XCTAssertTrue((header.value as? String)?.contains("已折叠") == true)

        let lockedRow = app.buttons["reader-toc-row-300244"]
        XCTAssertFalse(lockedRow.exists)

        header.tap()
        expectation(
            for: NSPredicate(format: "value CONTAINS %@", "已展开"),
            evaluatedWith: header
        )
        waitForExpectations(timeout: 5)
        XCTAssertTrue(lockedRow.waitForExistence(timeout: 5))
        XCTAssertEqual(lockedRow.value as? String, "已锁定，2 轻币")

        header.tap()
        expectation(
            for: NSPredicate(format: "value CONTAINS %@", "已折叠"),
            evaluatedWith: header
        )
        waitForExpectations(timeout: 5)
        XCTAssertTrue(lockedRow.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSingleVolumeBookPositionsCurrentChapter() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-ui-testing-scope", "toc-single-volume-ui-\(UUID().uuidString)",
            "-ui-testing-seed-progress", "1351:312626:44447:14"
        ]
        app.launch()

        let searchButton = app.buttons["搜索"].firstMatch
        guard searchButton.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页")
        }
        searchButton.tap()
        let field = app.textFields["search-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("轉生後就是皇帝了")
        let book = app.descendants(matching: .any)["search-book-1351"]
        guard book.waitForExistence(timeout: 20) else {
            throw XCTSkip("搜索未返回目标书籍")
        }
        book.tap()
        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let contentsButton = app.buttons["reader-contents-button"]
        XCTAssertTrue(contentsButton.waitForExistence(timeout: 20))
        contentsButton.tap()

        let currentRow = app.buttons["reader-toc-row-312626"]
        XCTAssertTrue(currentRow.waitForExistence(timeout: 30))
        XCTAssertTrue(currentRow.isHittable)
        XCTAssertEqual(currentRow.value as? String, "在读")

        let progress = app.descendants(matching: .any)["reader-toc-progress"]
        XCTAssertTrue(progress.exists)
        XCTAssertTrue(progress.label.contains("已读 86 / 101 章"), progress.label)

        let previousRow = app.buttons["reader-toc-row-312625"]
        XCTAssertTrue(previousRow.exists)
        XCTAssertEqual(previousRow.value as? String, "已读")

        try? XCUIScreen.main.screenshot().pngRepresentation.write(
            to: URL(fileURLWithPath: "/tmp/toc-inferred.png")
        )
    }

    @MainActor
    private func launchReaderOnLongBook(
        progress: String = "1057:300282:43504:35",
        expectedTitle: String? = "第3章 我想做的事"
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-ui-testing-scope", "toc-final-ui-\(UUID().uuidString)",
            "-ui-testing-seed-progress", progress,
            "-ui-testing-seed-completed", Self.completedChaptersUpToCurrent
        ]
        app.launch()
        openBook1057(app, expectedTitle: expectedTitle)
        return app
    }

    private static let completedChaptersUpToCurrent = [
        "287855", "287857", "287859", "287862", "287866", "287868", "287870", "287874",
        "287882", "287885", "287888", "287890", "287893", "287896", "287899", "287901",
        "287908", "287910", "287912", "287914", "287916", "287919", "287920", "310088",
        "287926", "287928", "287931", "287934", "287937", "287940", "287943", "287946",
        "310089", "300220", "300221", "300222", "300223", "300224", "300225", "300226",
        "300227", "310090", "310091", "300236", "300237", "300238", "300239", "300240",
        "300241", "300242", "300243", "310092", "300244", "300245", "300246", "300247",
        "300248", "300249", "300250", "300251", "310093", "300228", "300229", "300230",
        "300231", "300232", "300233", "300234", "300235", "310094", "300260", "300279",
        "300280", "300281"
    ].map { "1057:\($0)" }.joined(separator: ",")

    @MainActor
    private func openBook1057(_ app: XCUIApplication, expectedTitle: String?) {
        let searchButton = app.buttons["搜索"].firstMatch
        guard searchButton.waitForExistence(timeout: 20) else {
            return
        }
        searchButton.tap()
        let field = app.textFields["search-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("重制人生")
        let book = app.descendants(matching: .any)["search-book-1057"]
        XCTAssertTrue(book.waitForExistence(timeout: 20))
        book.tap()
        let detail = app.descendants(matching: .any)["book-detail-screen"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20))
        let start = app.buttons["book-detail-start-reading"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let chapterTitle = app.staticTexts["reader-chapter-title"]
        if let expectedTitle {
            expectation(
                for: NSPredicate(format: "label == %@", expectedTitle),
                evaluatedWith: chapterTitle
            )
            waitForExpectations(timeout: 20)
        } else {
            XCTAssertTrue(chapterTitle.waitForExistence(timeout: 20))
        }
    }
}
