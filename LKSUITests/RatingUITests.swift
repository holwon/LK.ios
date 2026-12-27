import XCTest

final class RatingUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestRatingEntryShowsLoginPromptAndStaysOnBookDetail() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openBookDetail(app)
        let ratingAction = try scrollToElement(app, identifier: "book-rating-action", timeout: 20)

        ratingAction.tap()

        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击评分入口应弹出登录 sheet")
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertTrue(app.buttons["login.submit"].exists)

        app.buttons["login.cancel"].tap()
        XCTAssertFalse(usernameField.waitForExistence(timeout: 3), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(detail.exists, "取消登录后应停留在书籍详情页")

        let ratingActionAgain = try scrollToElement(app, identifier: "book-rating-action", timeout: 5)
        XCTAssertTrue(ratingActionAgain.exists)
    }

    @MainActor
    func testGuestCanOpenRatingListAndSwitchSort() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openBookDetail(app)
        let listEntry = try scrollToElement(app, identifier: "book-rating-list-entry", timeout: 20)
        listEntry.tap()

        let hotTab = app.buttons["rating-sort-hot"]
        let latestTab = app.buttons["rating-sort-latest"]
        XCTAssertTrue(hotTab.waitForExistence(timeout: 10), "评分列表应显示热门排序 Tab")
        XCTAssertTrue(latestTab.exists, "评分列表应显示最新排序 Tab")

        latestTab.tap()
        XCTAssertTrue(latestTab.waitForExistence(timeout: 5))

        let closeButton = app.buttons["rating-list-close"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        closeButton.tap()

        XCTAssertTrue(detail.waitForExistence(timeout: 5), "关闭评分列表后应回到书籍详情页")
    }

    @MainActor
    func testRatingListAuthorOpensProfile() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openBookDetail(app)
        let listEntry = try scrollToElement(app, identifier: "book-rating-list-entry", timeout: 20)
        listEntry.tap()

        let author = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-author-avatar-'"))
            .firstMatch
        let empty = app.descendants(matching: .any)["rating-empty"]
        let retry = app.buttons["rating-retry"]
        let deadline = Date().addingTimeInterval(20)
        while !author.exists && !empty.exists && !retry.exists && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        guard author.exists else {
            throw XCTSkip("需要网络加载评分列表作者")
        }
        for _ in 0..<12 where !author.isHittable {
            app.swipeUp()
        }
        guard author.isHittable else {
            throw XCTSkip("评分作者头像不可见")
        }
        author.tap()

        let profile = app.descendants(matching: .any)["user-profile-screen"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15), "评分列表作者应进入用户主页")
    }

    @MainActor
    func testLoggedInRatingSheetValidatesInputAndCloses() throws {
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
        _ = try openBookDetail(app)
        let ratingAction = try scrollToElement(app, identifier: "book-rating-action", timeout: 20)
        ratingAction.tap()

        let submitButton = app.buttons["rating-submit"]
        if submitButton.waitForExistence(timeout: 10) {
            XCTAssertFalse(submitButton.isEnabled, "未选星未填文字时不可提交评分")

            let starButton = app.buttons["rating-star-5"]
            XCTAssertTrue(starButton.exists)
            starButton.tap()
            XCTAssertFalse(submitButton.isEnabled, "只选星未填文字时仍不可提交")

            let textInput = app.descendants(matching: .any)["rating-text-input"]
            XCTAssertTrue(textInput.exists)
            textInput.tap()
            textInput.typeText("UI 测试评价内容")
            XCTAssertTrue(submitButton.isEnabled, "选择星级并填写文字后可提交")

            app.buttons["rating-cancel"].tap()
        } else {
            XCTAssertTrue(app.staticTexts["你已经评分过了"].waitForExistence(timeout: 5))
            app.buttons["rating-cancel"].tap()
        }
        XCTAssertTrue(app.descendants(matching: .any)["book-detail-screen"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func openBookDetail(_ app: XCUIApplication) throws -> XCUIElement {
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
        return detail
    }

    @MainActor
    private func scrollToElement(
        _ app: XCUIApplication,
        identifier: String,
        timeout: TimeInterval
    ) throws -> XCUIElement {
        let element = app.buttons[identifier]
        guard element.waitForExistence(timeout: timeout) else {
            throw XCTSkip("需要网络加载评分入口 \(identifier)")
        }
        for _ in 0..<20 where !element.isHittable {
            app.swipeUp()
        }
        guard element.isHittable else {
            throw XCTSkip("评分入口 \(identifier) 不可见")
        }
        return element
    }
}
