import XCTest

final class AccountAuthenticatedUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAuthenticatedAccountShowsProfileBalanceAndSignInStatus() throws {
        let app = try launchLoggedInApp()
        app.tabBars.buttons["我的"].tap()

        XCTAssertTrue(app.staticTexts["ccvon"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["UID 1426391"].exists)
        let nextHint = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH '距' AND label ENDSWITH '积分'")
        ).firstMatch
        XCTAssertTrue(nextHint.waitForExistence(timeout: 10))
        XCTAssertNotNil(Int(app.staticTexts["account.exp"].label))
        let coinLabel = app.staticTexts["account.coinBalance"].label
        XCTAssertNotEqual(coinLabel, "—")
        XCTAssertNotNil(Int(coinLabel))

        let signIn = app.descendants(matching: .any)["account.signIn"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 10))
        XCTAssertEqual(signIn.value as? String, "今日已签到")
    }

    @MainActor
    func testAuthenticatedSignInWelfareShowsClaimedState() throws {
        let app = try launchLoggedInApp()
        app.tabBars.buttons["我的"].tap()

        let signIn = app.descendants(matching: .any)["account.signIn"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 10))
        signIn.tap()

        XCTAssertTrue(app.navigationBars["签到福利"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["7日签到"].waitForExistence(timeout: 15))
        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "今日已签到")
        let progress = app.staticTexts["sign-in.progress"].label
        XCTAssertTrue(progress.hasSuffix(" / 7"))

        let balance = app.staticTexts["sign-in.balance"]
        XCTAssertTrue(balance.exists)
        XCTAssertTrue(balance.label.hasPrefix("轻币余额"))

        let day1 = app.descendants(matching: .any)["sign-in.day.1"]
        let day7 = app.descendants(matching: .any)["sign-in.day.7"]
        XCTAssertTrue(day1.exists)
        XCTAssertTrue(day7.exists)
        XCTAssertTrue(day1.label.hasPrefix("第 1 天"))
        XCTAssertTrue(day7.label.hasPrefix("第 7 天"))
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(day7.frame.minX, window.minX - 1)
        XCTAssertLessThanOrEqual(day7.frame.maxX, window.maxX + 1)
        XCTAssertGreaterThanOrEqual(day7.frame.width, 60)

        let submit = app.buttons["sign-in.submit"]
        XCTAssertTrue(submit.exists)
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        XCTAssertTrue(submit.isHittable)
        XCTAssertGreaterThanOrEqual(submit.frame.height, 44)
        let tabBar = app.tabBars.firstMatch
        if tabBar.exists, tabBar.frame.height > 0 {
            XCTAssertLessThanOrEqual(submit.frame.maxY, tabBar.frame.minY + 1)
        }
        attachScreenshotIfNeeded(name: "sign-in-welfare-authenticated")

        let rulesToggle = app.buttons["sign-in.rules-toggle"]
        XCTAssertTrue(rulesToggle.exists)
        XCTAssertGreaterThanOrEqual(rulesToggle.frame.height, 44)
        rulesToggle.tap()
        XCTAssertTrue(app.staticTexts["每日可签到 1 次，领取当日轻币奖励。"].waitForExistence(timeout: 5))
        attachScreenshotIfNeeded(name: "sign-in-welfare-authenticated-rules")
    }

    @MainActor
    private func attachScreenshotIfNeeded(name: String) {
        guard ProcessInfo.processInfo.environment["LKS_UI_TEST_ATTACH_SCREENSHOT"] == "1" else {
            return
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testAuthenticatedMyProfileShowsLevelAndSignature() throws {
        let app = try launchLoggedInApp()
        app.tabBars.buttons["我的"].tap()

        let myProfile = app.buttons["account.myProfile"]
        XCTAssertTrue(myProfile.waitForExistence(timeout: 10))
        myProfile.tap()

        XCTAssertTrue(app.navigationBars["用户主页"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ccvon"].waitForExistence(timeout: 15))
        let level = app.staticTexts["profile-level"]
        XCTAssertTrue(level.waitForExistence(timeout: 10))
        XCTAssertTrue(level.label.hasPrefix("等级 "))
        XCTAssertTrue(app.staticTexts["profile-signature"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testAuthenticatedProfileEditPrefillsSignature() throws {
        let app = try launchLoggedInApp()
        app.tabBars.buttons["我的"].tap()

        let edit = app.buttons["account.profileEdit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        edit.tap()

        XCTAssertTrue(app.navigationBars["编辑资料"].waitForExistence(timeout: 5))
        let nickname = app.textFields["profile-edit-nickname"]
        XCTAssertTrue(nickname.waitForExistence(timeout: 5))
        XCTAssertEqual(nickname.value as? String, "ccvon")
        let signature = app.textFields["profile-edit-signature"]
        XCTAssertTrue(signature.exists)
        let signatureValue = signature.value as? String
        XCTAssertNotNil(signatureValue)
        XCTAssertFalse(signatureValue?.isEmpty ?? true)
    }

    @MainActor
    func testAuthenticatedMedalCenterLoadsRealCatalogAndPages() throws {
        let app = try launchLoggedInApp()
        app.tabBars.buttons["我的"].tap()

        let entry = app.buttons["account.medalCenter"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        XCTAssertTrue(app.navigationBars["勋章中心"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["发帖量"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["见习法师"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["发帖量 >= 20"].exists)

        let next = app.buttons["medal-shop-next"]
        for _ in 0..<12 where !next.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(next.isHittable)
        next.tap()
        let secondPage = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH '第 2 / '")
        ).firstMatch
        XCTAssertTrue(secondPage.waitForExistence(timeout: 15))
    }

    @MainActor
    private func launchLoggedInApp() throws -> XCUIApplication {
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
        let deadline = Date().addingTimeInterval(25)
        let systemButton = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            .buttons
            .matching(NSPredicate(format: "label IN %@", ["以后", "Not Now"]))
            .firstMatch
        let appButton = app.buttons
            .matching(NSPredicate(format: "label IN %@", ["以后", "Not Now"]))
            .firstMatch
        while Date() < deadline {
            if systemButton.exists {
                systemButton.tap()
            } else if appButton.exists {
                appButton.tap()
            }
            if app.buttons["account.myProfile"].exists {
                let promptDeadline = Date().addingTimeInterval(4)
                while Date() < promptDeadline {
                    if systemButton.exists {
                        systemButton.tap()
                        break
                    }
                    if appButton.exists {
                        appButton.tap()
                        break
                    }
                    RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                }
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                return app
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        throw XCTSkip("测试账号登录失败")
    }
}
