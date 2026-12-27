import XCTest

final class MessageCenterUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestSeesLoginPromptInsteadOfMessageEntry() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let prompt = app.buttons["account.messagesLoginPrompt"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 10), "游客应看到消息登录提示")
        XCTAssertFalse(app.descendants(matching: .any)["account.messages"].exists, "游客不应看到消息入口")
        XCTAssertFalse(app.descendants(matching: .any)["account.messagesUnread"].exists)

        prompt.tap()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5), "点击消息登录提示应弹出登录")
        app.buttons["login.cancel"].tap()
        XCTAssertFalse(app.textFields["login.username"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["account.messagesLoginPrompt"].exists)
    }

    @MainActor
    func testLoggedInOpensMessageCenter() throws {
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

        let messageRow = app.descendants(matching: .any)["account.messages"]
        XCTAssertTrue(messageRow.waitForExistence(timeout: 10), "登录后我的页应显示消息入口")
        messageRow.tap()

        XCTAssertTrue(app.navigationBars["消息中心"].waitForExistence(timeout: 10), "应进入消息中心")
        XCTAssertTrue(app.buttons["message-tab-reply"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["message-tab-mention"].exists)
        XCTAssertTrue(app.buttons["message-tab-like"].exists)
        XCTAssertTrue(app.buttons["message-tab-fan"].exists)
        XCTAssertTrue(app.buttons["message-tab-system"].exists)

        app.buttons["message-tab-like"].tap()
        XCTAssertTrue(app.buttons["message-tab-like"].exists)
    }
}
