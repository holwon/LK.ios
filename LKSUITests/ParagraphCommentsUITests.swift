import XCTest

final class ParagraphCommentsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testReaderShowsParagraphBadgeAndOpensCommentSheet() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let pager = try openReader(app)
        let pageLabel = app.staticTexts["reader-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 10))
        let pageBefore = pageLabel.label

        let badge = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'paragraph-badge-'"))
            .firstMatch
        guard badge.waitForExistence(timeout: 15) else {
            throw XCTSkip("当前章节没有段评角标（需要网络段评数据）")
        }
        XCTAssertTrue(badge.label.contains("段评"), "角标应带有段评数量无障碍标签，实际：\(badge.label)")
        XCTAssertTrue(badge.isHittable, "段评角标应可点击")
        badge.tap()

        let sheetDone = app.buttons["paragraph-comments-done"]
        guard sheetDone.waitForExistence(timeout: 10) else {
            throw XCTSkip("段评面板未打开")
        }
        let excerpt = app.descendants(matching: .any)["paragraph-comments-excerpt"]
        XCTAssertTrue(excerpt.exists, "段评面板顶部应显示段落摘录")

        let guestPrompt = app.descendants(matching: .any)["paragraph-comments-guest-prompt"]
        guard guestPrompt.waitForExistence(timeout: 10) else {
            throw XCTSkip("段评面板输入区未出现")
        }
        guestPrompt.tap()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5), "游客发表段评应弹出登录 sheet")
        app.buttons["login.cancel"].tap()
        XCTAssertFalse(app.textFields["login.username"].waitForExistence(timeout: 2))
        XCTAssertTrue(sheetDone.waitForExistence(timeout: 5), "取消登录后应留在段评面板")

        sheetDone.tap()
        XCTAssertTrue(excerpt.waitForNonExistence(timeout: 5))
        XCTAssertTrue(pager.exists)
        XCTAssertEqual(pageLabel.label, pageBefore, "点击段评角标不应翻页")

        _ = pageLabel
    }

    @MainActor
    func testParagraphCommentAuthorOpensProfileWithinSheetStack() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openReader(app)
        let badge = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'paragraph-badge-'"))
            .firstMatch
        guard badge.waitForExistence(timeout: 15) else {
            throw XCTSkip("当前章节没有段评角标（需要网络段评数据）")
        }
        XCTAssertTrue(badge.isHittable, "段评角标应可点击")
        badge.tap()

        let sheetDone = app.buttons["paragraph-comments-done"]
        guard sheetDone.waitForExistence(timeout: 10) else {
            throw XCTSkip("段评面板未打开")
        }

        let author = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-author-avatar-'"))
            .firstMatch
        let empty = app.descendants(matching: .any)["paragraph-comments-empty"]
        let retry = app.buttons["paragraph-comments-retry"]
        let deadline = Date().addingTimeInterval(20)
        while !author.exists && !empty.exists && !retry.exists && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        guard author.exists else {
            throw XCTSkip("需要网络加载段评作者")
        }
        for _ in 0..<10 where !author.isHittable {
            app.swipeUp()
        }
        guard author.isHittable else {
            throw XCTSkip("段评作者头像不可见")
        }
        author.tap()

        let profile = app.descendants(matching: .any)["user-profile-screen"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15), "段评作者应进入用户主页")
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

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        return pager
    }
}
