import XCTest

final class ScreenshotTourUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-shots"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(atPath: outputDirectory, withIntermediateDirectories: true)
    }

    @MainActor
    private func save(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let url = URL(fileURLWithPath: "\(outputDirectory)/\(name).png")
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? shot.pngRepresentation.write(to: url)
    }

    @MainActor
    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    private func firstMatch(_ app: XCUIApplication, prefix: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .firstMatch
    }

    @MainActor
    private func tapBack(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 5) {
            back.tap()
            pause(0.6)
        }
    }

    @MainActor
    private func scrollToHittable(
        _ element: XCUIElement,
        in app: XCUIApplication,
        maxSwipes: Int = 12
    ) -> Bool {
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable {
                return true
            }
            app.swipeUp()
        }
        return element.exists && element.isHittable
    }

    @MainActor
    func testLightTour() throws {
        let app = XCUIApplication()
        app.launch()

        let firstCard = firstMatch(app, prefix: "discover-book-")
        guard firstCard.waitForExistence(timeout: 25) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        pause(2.5)
        save("light/01-discover")

        // 排行榜
        let rankButton = app.buttons["排行榜"]
        if rankButton.waitForExistence(timeout: 5) {
            rankButton.tap()
            _ = app.buttons["周榜"].waitForExistence(timeout: 5)
            if firstMatch(app, prefix: "rank-book-").waitForExistence(timeout: 20) {
                pause(2.5)
                save("light/02-rank")
            }
            tapBack(app)
        }

        // 搜索
        let searchButton = app.buttons["搜索"]
        if searchButton.waitForExistence(timeout: 5) {
            searchButton.tap()
            let field = app.textFields["search-field"]
            if field.waitForExistence(timeout: 5) {
                pause(1.5)
                save("light/03-search")
                field.tap()
                field.typeText("86\n")
                if firstMatch(app, prefix: "search-book-").waitForExistence(timeout: 20) {
                    pause(2)
                    save("light/04-search-results")
                }
            }
            tapBack(app)
        }

        // 书籍详情
        if firstCard.waitForExistence(timeout: 5) {
            firstCard.tap()
            let detail = app.descendants(matching: .any)["book-detail-screen"]
            if detail.waitForExistence(timeout: 20) {
                _ = app.buttons["book-detail-start-reading"].waitForExistence(timeout: 10)
                pause(2.5)
                save("light/05-book-detail")

                // 分享卡片
                let share = app.buttons["book-detail-share"]
                if share.waitForExistence(timeout: 5) {
                    share.tap()
                    if app.descendants(matching: .any)["share-card-preview"].waitForExistence(timeout: 5) {
                        pause(2)
                        save("light/06-share-card")
                        app.buttons["share-card-done"].tap()
                        pause(0.5)
                    }
                }

                // 阅读器
                let start = app.buttons["book-detail-start-reading"]
                if start.waitForExistence(timeout: 10) {
                    start.tap()
                    if app.descendants(matching: .any)["reader-pager"].waitForExistence(timeout: 25) {
                        pause(1)

                        // 阅读主题切到白色（当前模拟器里是深色）
                        let settings = app.buttons["reader-settings-button"]
                        if settings.waitForExistence(timeout: 5) {
                            settings.tap()
                            if app.descendants(matching: .any)["reader-settings-panel"].waitForExistence(timeout: 5) {
                                pause(0.8)
                                let picker = app.segmentedControls["reader-theme-picker"]
                                if picker.exists {
                                    picker.buttons["白色"].tap()
                                } else {
                                    app.buttons["白色"].firstMatch.tap()
                                }
                                pause(0.5)
                                save("light/09-reader-settings")
                                app.buttons["reader-settings-done"].tap()
                                pause(0.8)
                            }
                        }

                        save("light/07-reader")

                        // 目录
                        let contents = app.buttons["reader-contents-button"]
                        if contents.waitForExistence(timeout: 5) {
                            contents.tap()
                            if app.descendants(matching: .any)["reader-contents-sheet"].waitForExistence(timeout: 5) {
                                _ = app.descendants(matching: .any)["reader-toc-progress"].waitForExistence(timeout: 30)
                                pause(1)
                                save("light/08-reader-contents")
                                app.buttons["reader-contents-done"].tap()
                                pause(0.5)
                            }
                        }

                        // 听书
                        let readAloud = app.buttons["reader-read-aloud-button"]
                        if readAloud.waitForExistence(timeout: 5) {
                            readAloud.tap()
                            if app.descendants(matching: .any)["read-aloud-sheet"].waitForExistence(timeout: 5) {
                                pause(1)
                                save("light/10-read-aloud")
                                app.buttons["read-aloud-done"].tap()
                                pause(0.5)
                            }
                        }

                        let close = app.buttons["reader-close-button"]
                        if close.waitForExistence(timeout: 5) {
                            close.tap()
                            pause(0.8)
                        }
                    }
                }
            }
            tapBack(app)
        }

        // 书架
        app.tabBars.buttons["书架"].tap()
        pause(2.5)
        save("light/11-library")

        // 我的
        app.tabBars.buttons["我的"].tap()
        pause(2)
        save("light/12-account")

        // 消息中心
        let messages = app.descendants(matching: .any)["account.messages"]
        if scrollToHittable(messages, in: app) {
            messages.tap()
            if app.navigationBars["消息中心"].waitForExistence(timeout: 10) {
                _ = app.buttons["message-tab-dm"].waitForExistence(timeout: 10)
                pause(1.5)
                save("light/13-messages")
                tapBack(app)
            }
        }

        // 签到福利
        let signIn = app.descendants(matching: .any)["account.signIn"]
        if scrollToHittable(signIn, in: app) {
            signIn.tap()
            if app.navigationBars["签到福利"].waitForExistence(timeout: 5) {
                _ = app.staticTexts["sign-in.status"].waitForExistence(timeout: 15)
                pause(1.5)
                save("light/14-sign-in-welfare")
                tapBack(app)
            }
        }

        // 我的主页
        let myProfile = app.descendants(matching: .any)["account.myProfile"]
        if scrollToHittable(myProfile, in: app) {
            myProfile.tap()
            if app.navigationBars["用户主页"].waitForExistence(timeout: 5) {
                _ = app.staticTexts["profile-nickname"].waitForExistence(timeout: 15)
                pause(2)
                save("light/15-user-profile")
                tapBack(app)
            }
        }

        // 勋章中心
        let medal = app.descendants(matching: .any)["account.medalCenter"]
        if scrollToHittable(medal, in: app) {
            medal.tap()
            if app.navigationBars["勋章中心"].waitForExistence(timeout: 5) {
                _ = app.descendants(matching: .any)["medal-center-screen"].waitForExistence(timeout: 10)
                pause(2)
                save("light/16-medal-center")
                tapBack(app)
            }
        }

        // 阅读统计
        let stats = app.descendants(matching: .any)["account.readingStats"]
        if scrollToHittable(stats, in: app) {
            stats.tap()
            if app.navigationBars["阅读统计"].waitForExistence(timeout: 5) {
                pause(1.5)
                save("light/17-reading-stats")
                tapBack(app)
            }
        }

        // 笔记与书摘
        let annotations = app.descendants(matching: .any)["account.annotations"]
        if scrollToHittable(annotations, in: app) {
            annotations.tap()
            if app.navigationBars["全部笔记与书摘"].waitForExistence(timeout: 5) {
                pause(1)
                save("light/18-annotations")
                tapBack(app)
            }
        }

        // 动态
        app.tabBars.buttons["发现"].tap()
        let entry = app.buttons["discover-dynamic-entry"]
        if entry.waitForExistence(timeout: 5) {
            entry.tap()
            _ = app.buttons["dynamic-tab-mixed"].waitForExistence(timeout: 5)
            let card = firstMatch(app, prefix: "dynamic-card-")
            if card.waitForExistence(timeout: 25) {
                pause(1.5)
                save("light/19-dynamic-feed")
                card.tap()
                if app.descendants(matching: .any)["dynamic-detail-screen"].waitForExistence(timeout: 10) {
                    _ = app.descendants(matching: .any)["dynamic-detail-body"].waitForExistence(timeout: 20)
                    pause(1)
                    save("light/20-dynamic-detail")
                    tapBack(app)
                }
            }
            tapBack(app)
        }
    }

    @MainActor
    func testDarkTour() throws {
        let app = XCUIApplication()
        app.launch()

        let firstCard = firstMatch(app, prefix: "discover-book-")
        guard firstCard.waitForExistence(timeout: 25) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        pause(2.5)
        save("dark/01-discover")

        firstCard.tap()
        let detail = app.descendants(matching: .any)["book-detail-screen"]
        if detail.waitForExistence(timeout: 20) {
            _ = app.buttons["book-detail-start-reading"].waitForExistence(timeout: 10)
            pause(2.5)
            save("dark/02-book-detail")

            let start = app.buttons["book-detail-start-reading"]
            if start.waitForExistence(timeout: 10) {
                start.tap()
                if app.descendants(matching: .any)["reader-pager"].waitForExistence(timeout: 40) {
                    pause(1)

                    // 阅读主题切到深色
                    let settings = app.buttons["reader-settings-button"]
                    if settings.waitForExistence(timeout: 5) {
                        settings.tap()
                        if app.descendants(matching: .any)["reader-settings-panel"].waitForExistence(timeout: 5) {
                            pause(0.8)
                            let picker = app.segmentedControls["reader-theme-picker"]
                            if picker.exists {
                                picker.buttons["深色"].tap()
                            } else {
                                app.buttons["深色"].firstMatch.tap()
                            }
                            pause(0.5)
                            app.buttons["reader-settings-done"].tap()
                            pause(0.8)
                        }
                    }

                    save("dark/03-reader")

                    let contents = app.buttons["reader-contents-button"]
                    if contents.waitForExistence(timeout: 5) {
                        contents.tap()
                        if app.descendants(matching: .any)["reader-contents-sheet"].waitForExistence(timeout: 5) {
                            _ = app.descendants(matching: .any)["reader-toc-progress"].waitForExistence(timeout: 30)
                            pause(1)
                            save("dark/04-reader-contents")
                            app.buttons["reader-contents-done"].tap()
                            pause(0.5)
                        }
                    }

                    let close = app.buttons["reader-close-button"]
                    if close.waitForExistence(timeout: 5) {
                        close.tap()
                        pause(0.8)
                    }
                }
            }
        }
        tapBack(app)

        app.tabBars.buttons["我的"].tap()
        pause(2)
        save("dark/05-account")

        let entry = app.buttons["discover-dynamic-entry"]
        app.tabBars.buttons["发现"].tap()
        if entry.waitForExistence(timeout: 5) {
            entry.tap()
            if firstMatch(app, prefix: "dynamic-card-").waitForExistence(timeout: 25) {
                pause(1.5)
                save("dark/06-dynamic-feed")
                tapBack(app)
            }
        }
    }
}
