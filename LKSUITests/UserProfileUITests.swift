import XCTest

final class UserProfileUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestDoesNotSeeMyProfileRowOnAccountTab() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        XCTAssertTrue(app.buttons["account.login"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["account.myProfile"].exists)
    }

    @MainActor
    func testCommentAuthorOpensProfileAndGuestFollowShowsLogin() throws {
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

        var avatarButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-author-avatar-'"))
            .firstMatch
        for _ in 0..<20 where !avatarButton.exists {
            app.swipeUp()
        }
        avatarButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-author-avatar-'"))
            .firstMatch
        guard avatarButton.waitForExistence(timeout: 5) else {
            throw XCTSkip("需要网络加载作品评论作者")
        }
        for _ in 0..<15 where !avatarButton.isHittable {
            app.swipeUp()
        }
        guard avatarButton.isHittable else {
            throw XCTSkip("评论作者头像不可点击")
        }
        avatarButton.tap()

        let profileScreen = app.descendants(matching: .any)["user-profile-screen"]
        XCTAssertTrue(profileScreen.waitForExistence(timeout: 10), "点击评论作者应进入用户主页")

        let nickname = app.staticTexts["profile-nickname"]
        let headerError = app.descendants(matching: .any)["profile-header-error"]
        guard nickname.waitForExistence(timeout: 15) else {
            if headerError.exists {
                throw XCTSkip("需要网络加载用户主页数据")
            }
            XCTFail("用户主页应显示昵称")
            return
        }

        XCTAssertTrue(app.buttons["profile-following-count"].exists || app.descendants(matching: .any)["profile-following-count"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["profile-followers-count"].exists)
        XCTAssertTrue(app.buttons["profile-segment-books"].exists)
        XCTAssertTrue(app.buttons["profile-segment-dynamics"].exists)
        XCTAssertTrue(app.buttons["profile-segment-bookshelf"].exists)

        let followButton = app.buttons["profile-follow-button"]
        if followButton.waitForExistence(timeout: 5) {
            followButton.tap()
            XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5), "游客点击关注应弹出登录页")
            app.buttons["login.cancel"].tap()
            XCTAssertTrue(profileScreen.waitForExistence(timeout: 5))
        }

        app.buttons["profile-segment-dynamics"].tap()
        app.buttons["profile-segment-bookshelf"].tap()
        app.buttons["profile-segment-books"].tap()
        XCTAssertTrue(profileScreen.exists)

        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "user-profile-light"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCommentAuthorNicknameOpensProfile() throws {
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

        var nicknameButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-row-'"))
            .firstMatch
        for _ in 0..<20 where !nicknameButton.exists {
            app.swipeUp()
        }
        nicknameButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-row-'"))
            .firstMatch
        guard nicknameButton.waitForExistence(timeout: 5) else {
            throw XCTSkip("需要网络加载评论昵称")
        }
        for _ in 0..<15 where !nicknameButton.isHittable {
            app.swipeUp()
        }
        guard nicknameButton.isHittable else {
            throw XCTSkip("评论昵称按钮不可见")
        }
        nicknameButton.tap()

        let profileScreen = app.descendants(matching: .any)["user-profile-screen"]
        XCTAssertTrue(profileScreen.waitForExistence(timeout: 10), "点击评论昵称应进入用户主页")
    }
}
