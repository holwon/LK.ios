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

        let dmButton = app.buttons["profile-dm-button"]
        XCTAssertTrue(dmButton.waitForExistence(timeout: 5), "非本人用户主页应显示私信按钮")
        dmButton.tap()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5), "游客点击私信应弹出登录页")
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(profileScreen.waitForExistence(timeout: 5))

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

    @MainActor
    func testLoggedInProfileShowsDMButtonAndOpensConversationWhenAllowed() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let username = environment["LKS_UI_TEST_USERNAME"], !username.isEmpty,
              let password = environment["LKS_UI_TEST_PASSWORD"], !password.isEmpty
        else {
            throw XCTSkip("需要登录测试账号环境变量与网络")
        }

        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()
        let loginButton = app.buttons["account.login"]
        XCTAssertTrue(loginButton.waitForExistence(timeout: 10))
        loginButton.tap()
        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5))
        usernameField.tap()
        usernameField.typeText(username)
        let passwordField = app.secureTextFields["login.password"]
        passwordField.tap()
        passwordField.typeText(password)
        app.buttons["login.submit"].tap()
        guard app.buttons["account.logout"].waitForExistence(timeout: 15) else {
            throw XCTSkip("测试账号登录失败")
        }

        app.tabBars.buttons["发现"].tap()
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
        XCTAssertTrue(profileScreen.waitForExistence(timeout: 10))
        guard app.staticTexts["profile-nickname"].waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载用户主页数据")
        }

        let dmButton = app.buttons["profile-dm-button"]
        guard dmButton.waitForExistence(timeout: 5) else {
            throw XCTSkip("无法确认非本人主页的私信按钮（可能为本人主页）")
        }
        if app.staticTexts["profile-dm-disabled-reason"].exists {
            XCTAssertTrue(dmButton.exists)
        } else {
            dmButton.tap()
            let conversation = app.descendants(matching: .any)["dm-conversation-screen"]
            XCTAssertTrue(conversation.waitForExistence(timeout: 10), "私信按钮应进入会话页")
        }
    }
}
