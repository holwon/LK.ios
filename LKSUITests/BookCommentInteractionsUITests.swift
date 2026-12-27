import XCTest

final class BookCommentInteractionsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestTappingCommentEntryShowsLoginAndStaysOnBookDetail() throws {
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

        let guestPrompt = app.buttons["comments-guest-login-prompt"]
        guard guestPrompt.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评论区")
        }
        for _ in 0..<12 where !guestPrompt.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(guestPrompt.isHittable, "评论区登录引导应滚动到可见位置")
        guestPrompt.tap()

        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击评论入口应弹出登录 sheet")
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertTrue(app.buttons["login.submit"].exists)

        app.buttons["login.cancel"].tap()
        XCTAssertFalse(usernameField.waitForExistence(timeout: 2), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(detail.exists, "取消登录后应停留在书籍详情页")
        XCTAssertTrue(guestPrompt.exists, "登录引导应保留在评论区")
    }

    @MainActor
    func testGuestTappingLikeShowsLogin() throws {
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

        let likeButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-like-'"))
            .firstMatch
        guard likeButton.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载作品评论")
        }
        for _ in 0..<12 where !likeButton.isHittable {
            app.swipeUp()
        }
        guard likeButton.isHittable else {
            throw XCTSkip("评论点赞按钮不可见")
        }
        likeButton.tap()

        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点赞应弹出登录 sheet")
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(detail.exists, "取消登录后应停留在书籍详情页")
    }
}
