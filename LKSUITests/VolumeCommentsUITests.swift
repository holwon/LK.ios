import XCTest

final class VolumeCommentsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testReaderOpensVolumeCommentsSheet() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let reader = try openReader(app)
        let button = app.buttons["reader-volume-comments-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        expectation(
            for: NSPredicate(format: "isEnabled == true"),
            evaluatedWith: button
        )
        waitForExpectations(timeout: 10)
        XCTAssertEqual(button.label, "本卷评论")
        XCTAssertGreaterThanOrEqual(button.frame.width, 44)
        XCTAssertGreaterThanOrEqual(button.frame.height, 44)

        button.tap()

        let sheet = app.descendants(matching: .any)["volume-comments-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let guestPrompt = app.buttons["comments-guest-login-prompt"]
        XCTAssertTrue(guestPrompt.waitForExistence(timeout: 10))

        guestPrompt.tap()
        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击评论入口应弹出登录 sheet")
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(usernameField.waitForNonExistence(timeout: 5), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(sheet.exists, "取消登录后应回到本卷评论")
        XCTAssertTrue(guestPrompt.exists)

        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-row-'"))
            .firstMatch
        let empty = app.descendants(matching: .any)["comments-empty"]
        let retry = app.buttons["comments-retry"]
        guard waitForAny([row, empty, retry], timeout: 20) else {
            throw XCTSkip("需要网络加载本卷评论")
        }

        app.buttons["volume-comments-done"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertTrue(reader.exists)

        button.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        app.buttons["volume-comments-done"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testVolumeCommentAuthorOpensProfileWithinSheetStack() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openReader(app)
        let button = app.buttons["reader-volume-comments-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        expectation(
            for: NSPredicate(format: "isEnabled == true"),
            evaluatedWith: button
        )
        waitForExpectations(timeout: 10)
        button.tap()

        let sheet = app.descendants(matching: .any)["volume-comments-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))

        let author = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-author-avatar-'"))
            .firstMatch
        let empty = app.descendants(matching: .any)["comments-empty"]
        let retry = app.buttons["comments-retry"]
        guard waitForAny([author, empty, retry], timeout: 20), author.exists else {
            throw XCTSkip("需要网络加载本卷评论作者")
        }
        for _ in 0..<12 where !author.isHittable {
            app.swipeUp()
        }
        guard author.isHittable else {
            throw XCTSkip("本卷评论作者头像不可见")
        }
        author.tap()

        let profile = app.descendants(matching: .any)["user-profile-screen"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15), "本卷评论作者应进入用户主页")
    }

    @MainActor
    func testAccessibilitySizeReachesVolumeCommentsInCompactMenu() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-ui-testing",
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityL"
        ]
        app.launch()

        _ = try openReader(app)
        let moreMenu = app.buttons["reader-more-menu"]
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 10))
        moreMenu.tap()

        let item = app.buttons["本卷评论"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()

        let sheet = app.descendants(matching: .any)["volume-comments-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        app.buttons["volume-comments-done"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func waitForAny(_ elements: [XCUIElement], timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if elements.contains(where: \.exists) {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return elements.contains(where: \.exists)
    }

    @MainActor
    private func openReader(_ app: XCUIApplication) throws -> XCUIElement {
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

        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let reader = app.descendants(matching: .any)["reader-screen"]
        guard reader.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        let pager = app.descendants(matching: .any)["reader-pager"]
        let unlock = app.buttons["reader-unlock-button"]
        guard waitForAny([pager, unlock], timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        return reader
    }
}
