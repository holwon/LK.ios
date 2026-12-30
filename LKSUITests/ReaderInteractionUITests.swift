import XCTest

final class ReaderInteractionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPagedLayoutTapZonesAndSlider() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let pager = try openReader(app)
        let pageLabel = app.staticTexts["reader-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 10))
        let slider = app.sliders["reader-progress-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44, "底栏滑杆命中高度应 ≥44pt")

        let controls = [
            "reader-close-button",
            "reader-bookmark-button",
            "reader-contents-button",
            "reader-settings-button",
            "reader-read-aloud-button",
            "reader-search-book-button",
            "reader-volume-comments-button",
            "reader-annotations-button",
            "reader-mode-toggle",
            "reader-prev-button",
            "reader-next-button"
        ]
        for identifier in controls {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "缺少控件 \(identifier)")
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, "\(identifier) 宽度不足 44pt")
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, "\(identifier) 高度不足 44pt")
            XCTAssertFalse(button.label.isEmpty, "\(identifier) 缺少无障碍标签")
        }

        let total = pageTotal(from: pageValue(pageLabel))
        guard total > 1 else {
            throw XCTSkip("当前章节只有一页")
        }

        let modeToggle = app.buttons["reader-mode-toggle"]
        let textView = app.textViews.firstMatch
        let visibleTextFrame = textView.exists ? textView.frame : .zero
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForNonExistence(timeout: 3))
        if visibleTextFrame.height > 0 {
            XCTAssertEqual(
                textView.frame.height,
                visibleTextFrame.height,
                accuracy: 1,
                "切换控制栏不应改变正文排版高度"
            )
            XCTAssertEqual(
                textView.frame.minY,
                visibleTextFrame.minY,
                accuracy: 1,
                "切换控制栏不应移动正文"
            )
        }
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.27, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 3), "0.27 应落在中心区并显示控制栏")
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.73, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForNonExistence(timeout: 3), "0.73 应落在中心区并隐藏控制栏")
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.5)).tap()
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 3))
        XCTAssertTrue(waitUntil { pageValue(pageLabel) == "第 2 / \(total) 页" }, "0.77 应翻到下一页")
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForNonExistence(timeout: 3))
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.5)).tap()
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 3))
        XCTAssertTrue(waitUntil { pageValue(pageLabel) == "第 1 / \(total) 页" }, "0.23 应翻回上一页")

        let beforeSlider = pageValue(pageLabel)
        slider.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertTrue(
            waitUntil { pageValue(pageLabel) != beforeSlider },
            "拖动滑杆应更新页码，实际：\(pageValue(pageLabel))"
        )
        slider.adjust(toNormalizedSliderPosition: 1.0)
        XCTAssertTrue(
            waitUntil { pageValue(pageLabel) == "第 \(total) / \(total) 页" },
            "滑杆拖到最右应到末页，实际：\(pageValue(pageLabel))"
        )
        slider.adjust(toNormalizedSliderPosition: 0.0)
        XCTAssertTrue(
            waitUntil { pageValue(pageLabel) == "第 1 / \(total) 页" },
            "滑杆拖到最左应回到首页，实际：\(pageValue(pageLabel))"
        )
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44, "拖动后滑杆命中高度仍应 ≥44pt")

        app.buttons["reader-settings-button"].tap()
        let settings = app.descendants(matching: .any)["reader-settings-panel"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        app.buttons["reader-settings-done"].tap()
        XCTAssertTrue(settings.waitForNonExistence(timeout: 5))

        app.buttons["reader-annotations-button"].tap()
        let annotations = app.descendants(matching: .any)["annotations-screen"]
        XCTAssertTrue(annotations.waitForExistence(timeout: 5))
        app.buttons["关闭"].tap()
        XCTAssertTrue(annotations.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSelectionMenuShowsPrimaryActions() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openReader(app)
        let textView = app.textViews.firstMatch
        guard textView.waitForExistence(timeout: 10) else {
            throw XCTSkip("首屏不是纯文本分页")
        }
        textView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).press(forDuration: 1.5)
        sleep(1)
        guard app.menuItems["写笔记"].waitForExistence(timeout: 3) else {
            throw XCTSkip("长按未命中文字")
        }
        XCTAssertFalse(app.menuItems["高亮"].exists, "高亮入口应已移除")
        XCTAssertTrue(app.menuItems["发表段评"].exists)
        XCTAssertTrue(app.menuItems["更多"].exists)

        app.menuItems["更多"].tap()
        XCTAssertTrue(app.buttons["查词典"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["分享摘录"].exists)
        XCTAssertTrue(app.buttons["拷贝"].exists)
    }

    @MainActor
    func testSelectionMenuOpensNoteEditor() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        _ = try openReader(app)
        let textView = app.textViews.firstMatch
        guard textView.waitForExistence(timeout: 10) else {
            throw XCTSkip("首屏不是纯文本分页")
        }
        textView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).press(forDuration: 1.5)
        guard app.menuItems["写笔记"].waitForExistence(timeout: 3) else {
            throw XCTSkip("长按未命中文字")
        }
        app.menuItems["写笔记"].tap()
        let editor = app.descendants(matching: .any)["annotation-editor-sheet"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.buttons["取消"].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testScrollModeChromeToggleAndProgress() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let pager = try openReader(app)
        let pageLabel = app.staticTexts["reader-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 10))
        let modeToggle = app.buttons["reader-mode-toggle"]
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 10))
        pager.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        sleep(1)
        let pageBeforeModeSwitch = pageValue(pageLabel)
        modeToggle.tap()

        let scrollView = app.scrollViews["reader-scroll-view"]
        XCTAssertTrue(scrollView.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["reader-scroll-progress-label"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.sliders["reader-progress-slider"].exists, "滚动模式不应显示页码滑杆")
        XCTAssertTrue(modeToggle.exists)

        let visibleScrollFrame = scrollView.frame
        scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForNonExistence(timeout: 3), "滚动模式中心点按应隐藏控制栏")
        XCTAssertEqual(
            scrollView.frame.height,
            visibleScrollFrame.height,
            accuracy: 1,
            "滚动模式切换控制栏不应改变视口高度"
        )
        XCTAssertEqual(
            scrollView.frame.minY,
            visibleScrollFrame.minY,
            accuracy: 1,
            "滚动模式切换控制栏不应移动正文"
        )
        scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertFalse(modeToggle.exists, "滚动模式左右点按不应切换控制栏")
        scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 3), "滚动模式中心点按应显示控制栏")
        scrollView.swipeUp()
        sleep(1)
        scrollView.swipeUp()
        sleep(1)

        modeToggle.tap()
        XCTAssertTrue(pager.waitForExistence(timeout: 10))
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 5))
        let pageAfterScroll = pageNumber(from: pageValue(pageLabel))
        XCTAssertGreaterThan(
            pageAfterScroll,
            pageNumber(from: pageBeforeModeSwitch),
            "滚动后切回分页应定位到更后的页码，实际：\(pageValue(pageLabel))"
        )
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

    private func pageValue(_ label: XCUIElement) -> String {
        (label.value as? String) ?? label.label
    }

    private func pageTotal(from text: String) -> Int {
        let digits = text.split(separator: "/").last?
            .filter(\.isNumber) ?? ""
        return Int(digits) ?? 0
    }

    private func pageNumber(from text: String) -> Int {
        let digits = text.split(separator: "/").first?
            .filter(\.isNumber) ?? ""
        return Int(digits) ?? 0
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(4)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return condition()
    }
}
