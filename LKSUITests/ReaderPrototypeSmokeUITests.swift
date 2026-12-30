import XCTest

final class ReaderPrototypeSmokeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testRecommendedPrototypeKeepsAllReaderEntries() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-reader-prototype",
            "-prototype-tap", "25",
            "-prototype-chrome", "compactTopBottom",
            "-prototype-jump", "slider",
            "-prototype-chapter", "bottomPanel",
            "-prototype-settings", "bottomPanel",
            "-prototype-mode", "paged"
        ]
        app.launch()

        let contents = app.buttons["prototype-contents"]
        XCTAssertTrue(contents.waitForExistence(timeout: 8))
        let pageLabel = app.staticTexts["prototype-page-label"]
        XCTAssertTrue(pageLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(pageLabel.value as? String, "第 1 / 12 页")
        let slider = app.sliders["prototype-jump-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44, "跳页滑杆触控高度应 ≥44pt")

        let coreButtons = [
            "prototype-back",
            "prototype-bookmark",
            "prototype-contents",
            "prototype-settings",
            "prototype-read-aloud",
            "prototype-search",
            "prototype-volume-comments",
            "prototype-annotations",
            "prototype-mode-toggle",
            "prototype-prev-chapter",
            "prototype-next-chapter"
        ]
        for identifier in coreButtons {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.exists, "缺少控件 \(identifier)")
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, "\(identifier) 宽度不足 44pt")
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, "\(identifier) 高度不足 44pt")
            XCTAssertFalse(button.label.isEmpty, "\(identifier) 缺少无障碍标签")
        }

        // 翻页与中心区开关控制栏
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { (pageLabel.value as? String) == "第 2 / 12 页" })
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { !contents.exists })
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { contents.exists })

        // 底栏滑杆直接拖拽到第 9 页
        slider.adjust(toNormalizedSliderPosition: 8.0 / 11.0)
        XCTAssertTrue(waitUntil { (pageLabel.value as? String) == "第 9 / 12 页" })
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44, "拖动后滑杆触控高度仍应 ≥44pt")

        // 切章、书签、目录、设置、听书、搜索、本卷评论、笔记
        let title = app.staticTexts["prototype-chapter-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 3))
        let beforeTitle = title.label
        app.buttons["prototype-next-chapter"].tap()
        XCTAssertTrue(waitUntil { title.label != beforeTitle })
        XCTAssertTrue(waitUntil { (pageLabel.value as? String) == "第 1 / 12 页" })

        let bookmark = app.buttons["prototype-bookmark"]
        let beforeBookmark = bookmark.label
        bookmark.tap()
        XCTAssertTrue(waitUntil { bookmark.label != beforeBookmark })

        let sheetButtons: [(button: String, sheet: String)] = [
            ("prototype-contents", "prototype-sheet-contents"),
            ("prototype-settings", "prototype-sheet-settings"),
            ("prototype-read-aloud", "prototype-sheet-readAloud"),
            ("prototype-search", "prototype-sheet-search"),
            ("prototype-volume-comments", "prototype-sheet-volumeComments"),
            ("prototype-annotations", "prototype-sheet-annotations")
        ]
        for item in sheetButtons {
            app.buttons[item.button].tap()
            let sheet = app.descendants(matching: .any)[item.sheet]
            XCTAssertTrue(sheet.waitForExistence(timeout: 3), "\(item.button) 未打开 \(item.sheet)")
            app.buttons["prototype-sheet-done"].tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 3))
        }

        // 划词菜单与段评入口
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { !contents.exists })
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 1.0)
        let selectionMenu = app.staticTexts["prototype-selection-menu"]
        XCTAssertTrue(selectionMenu.waitForExistence(timeout: 3))
        let paragraphComment = app.buttons["prototype-selection-paragraph-comment"]
        XCTAssertTrue(paragraphComment.exists)
        XCTAssertGreaterThanOrEqual(paragraphComment.frame.height, 44)
        paragraphComment.tap()
        let paragraphSheet = app.descendants(matching: .any)["prototype-sheet-paragraphComments"]
        XCTAssertTrue(paragraphSheet.waitForExistence(timeout: 3))
        app.buttons["prototype-sheet-done"].tap()
        XCTAssertTrue(paragraphSheet.waitForNonExistence(timeout: 3))

        // 滚动模式保留中心点按开关控制栏与滚动浏览
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { contents.exists })
        app.buttons["prototype-mode-toggle"].tap()
        let scrollView = app.scrollViews["prototype-scroll-view"]
        XCTAssertTrue(scrollView.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["prototype-contents"].exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { !contents.exists })
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { contents.exists })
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
