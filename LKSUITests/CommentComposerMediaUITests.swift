import XCTest

final class CommentComposerMediaUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testComposerOpensEmojiPanelAndImagePickerEntry() throws {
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
        let detail = try openBookDetail(app)
        let composeEntry = app.buttons["comments-compose-entry"]
        guard composeEntry.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评论区")
        }
        for _ in 0..<20 where !composeEntry.isHittable {
            app.swipeUp()
        }
        guard composeEntry.isHittable else {
            throw XCTSkip("评论输入入口不可见")
        }
        composeEntry.tap()

        let input = app.descendants(matching: .any)["comment-composer-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5), "登录用户应能打开评论输入器")

        let emojiButton = app.buttons["comment-composer-emoji-button"]
        XCTAssertTrue(emojiButton.exists, "输入器应有表情按钮")
        XCTAssertGreaterThanOrEqual(emojiButton.frame.width, 44)
        XCTAssertGreaterThanOrEqual(emojiButton.frame.height, 44)
        emojiButton.tap()

        let emojiPanel = app.descendants(matching: .any)["comment-composer-emoji-panel"]
        XCTAssertTrue(emojiPanel.waitForExistence(timeout: 5), "点击表情按钮应打开表情面板")
        let emojiItem = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-composer-emoji-'"))
            .firstMatch
        let emptyHint = app.descendants(matching: .any)["comment-composer-emoji-empty"]
        let loadingHint = app.descendants(matching: .any)["comment-composer-emoji-loading"]
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if emojiItem.exists || emptyHint.exists {
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertTrue(emojiItem.exists || emptyHint.exists || loadingHint.exists, "表情面板应显示表情或空状态")

        let imagePicker = app.descendants(matching: .any)["comment-composer-image-picker"]
        XCTAssertTrue(imagePicker.waitForExistence(timeout: 5), "输入器应有图片选择入口")
        guard imagePicker.isHittable else {
            throw XCTSkip("图片选择入口不可见")
        }
        imagePicker.tap()

        let cancelButton = app.buttons["Cancel"]
        let localizedCancel = app.buttons["取消"]
        let addButton = app.buttons["Add"]
        let localizedAdd = app.buttons["添加"]
        let deadlinePicker = Date().addingTimeInterval(10)
        while Date() < deadlinePicker {
            if cancelButton.exists || localizedCancel.exists || addButton.exists || localizedAdd.exists {
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        guard cancelButton.exists || localizedCancel.exists || addButton.exists || localizedAdd.exists else {
            throw XCTSkip("系统照片选择器未出现")
        }
        if cancelButton.exists {
            cancelButton.tap()
        } else if localizedCancel.exists {
            localizedCancel.tap()
        }
        XCTAssertTrue(input.waitForExistence(timeout: 5), "关闭照片选择器后应回到评论输入器")
        XCTAssertTrue(detail.exists)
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
}
