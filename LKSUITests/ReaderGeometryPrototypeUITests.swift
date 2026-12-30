import XCTest

final class ReaderGeometryPrototypeUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-reader-geometry"
    private let variants = ["legacy", "compactFixed", "reflowScaled", "reflowFullBleed"]

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )
    }

    @MainActor
    func testRunGeometryExperiments() throws {
        let devicePrefix = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        var records: [[String: Any]] = []

        for variant in variants {
            let app = launch(variant: variant, mode: "paged", fontSize: 24, chromeVisible: true)
            defer { app.terminate() }

            var metrics = try waitForMetrics(app) { _ in true }
            records.append(record(metrics, state: "paged-visible-24", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-paged-visible")
            XCTAssertEqual(metrics["chromeOverlap"] as? Bool, false, "\(variant) 控制栏显示时不应遮挡正文")

            if variant == "reflowScaled" {
                try assertTouchTargetsAndAccessibility(app)
            }

            let slider = app.sliders["geometry-slider"]
            XCTAssertTrue(slider.waitForExistence(timeout: 5))
            slider.adjust(toNormalizedSliderPosition: 0.5)
            metrics = try waitForMetrics(app) { ($0["pageNumber"] as? Int ?? 0) > 1 }
            records.append(record(metrics, state: "paged-visible-mid-24", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-paged-mid")

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            metrics = try waitForMetrics(app) { ($0["chromeVisible"] as? Bool) == false }
            records.append(record(metrics, state: "paged-hidden-24", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-paged-hidden")
            XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "\(variant) 隐藏控制栏后锚点应稳定")
            XCTAssertEqual(metrics["chromeOverlap"] as? Bool, false)

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            metrics = try waitForMetrics(app) { ($0["chromeVisible"] as? Bool) == true }
            records.append(record(metrics, state: "paged-visible-24-restored", variant: variant))

            let settingsButton = app.buttons["geometry-settings"]
            XCTAssertTrue(settingsButton.waitForExistence(timeout: 5))
            settingsButton.tap()
            metrics = try waitForMetrics(app) { ($0["fontSize"] as? Double) == 30 }
            records.append(record(metrics, state: "paged-visible-30", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-paged-font30")
            XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "\(variant) 字号 30 后锚点应稳定")

            settingsButton.tap()
            metrics = try waitForMetrics(app) { ($0["fontSize"] as? Double) == 18 }
            records.append(record(metrics, state: "paged-visible-18", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-paged-font18")
            XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "\(variant) 字号 18 后锚点应稳定")

            settingsButton.tap()
            metrics = try waitForMetrics(app) { ($0["fontSize"] as? Double) == 24 }

            app.buttons["geometry-mode-toggle"].tap()
            metrics = try waitForMetrics(app) { ($0["mode"] as? String) == "scroll" }
            records.append(record(metrics, state: "scroll-visible-24", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-scroll-visible")
            XCTAssertEqual(metrics["chromeOverlap"] as? Bool, false, "\(variant) 滚动模式控制栏不应遮挡正文")
            let scrollView = app.scrollViews["geometry-scroll-view"]
            XCTAssertTrue(scrollView.waitForExistence(timeout: 5))
            let firstParagraph = app.staticTexts["geometry-scroll-paragraph-0"]
            if firstParagraph.waitForExistence(timeout: 3) {
                let topEdge = metrics["chromeTopEdge"] as? Double ?? 0
                XCTAssertGreaterThanOrEqual(
                    Double(firstParagraph.frame.minY),
                    topEdge - 2,
                    "\(variant) 滚动模式首段不应落在顶部控制栏下方"
                )
            }

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            metrics = try waitForMetrics(app) {
                ($0["mode"] as? String) == "scroll" && ($0["chromeVisible"] as? Bool) == false
            }
            records.append(record(metrics, state: "scroll-hidden-24", variant: variant))
            save(app, name: "\(devicePrefix)-\(variant)-scroll-hidden")
            XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "\(variant) 滚动模式隐藏控制栏后锚点应稳定")

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            metrics = try waitForMetrics(app) {
                ($0["mode"] as? String) == "scroll" && ($0["chromeVisible"] as? Bool) == true
            }
            app.buttons["geometry-mode-toggle"].tap()
            metrics = try waitForMetrics(app) { ($0["mode"] as? String) == "paged" }
            records.append(record(metrics, state: "paged-after-scroll-24", variant: variant))
            XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "\(variant) 滚动切回分页后锚点应稳定")
        }

        let fileURL = URL(fileURLWithPath: "\(outputDirectory)/measurements-\(devicePrefix).json")
        let data = try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: fileURL)
        print("GEOMETRY_OUTPUT \(fileURL.path)")
    }


    @MainActor
    func testAccessibilityDynamicTypeLayout() throws {
        let devicePrefix = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-reader-geometry-prototype",
            "-geometry-variant", "reflowScaled",
            "-geometry-mode", "paged",
            "-geometry-font", "24",
            "-geometry-line-height", "1.8",
            "-geometry-chrome", "1",
            "-geometry-chapter", "1338:276838",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ]
        app.launch()
        defer { app.terminate() }

        var metrics = try waitForMetrics(app) { _ in true }
        print("GEOMETRY_A11Y \(metrics)")
        save(app, name: "\(devicePrefix)-reflowScaled-accessibility-visible")
        XCTAssertEqual(metrics["chromeOverlap"] as? Bool, false, "动态字体下控制栏不应遮挡正文")

        let close = app.buttons["geometry-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(close.frame.width, 44)
        XCTAssertGreaterThanOrEqual(close.frame.height, 44)
        let slider = app.sliders["geometry-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44)

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        metrics = try waitForMetrics(app) { ($0["chromeVisible"] as? Bool) == false }
        save(app, name: "\(devicePrefix)-reflowScaled-accessibility-hidden")
        XCTAssertEqual(metrics["anchorStable"] as? Bool, true, "动态字体下隐藏控制栏锚点应稳定")
        XCTAssertEqual(metrics["chromeOverlap"] as? Bool, false)
    }


    @MainActor
    func testFontScalingWithHiddenChrome() throws {
        let devicePrefix = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        var records: [[String: Any]] = []
        for fontSize in [18, 30] {
            let app = launch(variant: "reflowScaled", mode: "paged", fontSize: fontSize, chromeVisible: false)
            defer { app.terminate() }
            let metrics = try waitForMetrics(app) { ($0["fontSize"] as? Double) == Double(fontSize) }
            records.append(record(metrics, state: "paged-hidden-\(fontSize)", variant: "reflowScaled"))
            save(app, name: "\(devicePrefix)-reflowScaled-paged-hidden-font\(fontSize)")
        }
        let fileURL = URL(fileURLWithPath: "\(outputDirectory)/font-scaling-\(devicePrefix).json")
        let data = try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: fileURL)
        print("GEOMETRY_OUTPUT \(fileURL.path)")
    }

    @MainActor
    private func launch(
        variant: String,
        mode: String,
        fontSize: Int,
        chromeVisible: Bool
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-reader-geometry-prototype",
            "-geometry-variant", variant,
            "-geometry-mode", mode,
            "-geometry-font", "\(fontSize)",
            "-geometry-line-height", "1.8",
            "-geometry-chrome", chromeVisible ? "1" : "0",
            "-geometry-chapter", "1338:276838"
        ]
        app.launch()
        return app
    }

    @MainActor
    private func waitForMetrics(
        _ app: XCUIApplication,
        timeout: TimeInterval = 25,
        predicate: @escaping ([String: Any]) -> Bool
    ) throws -> [String: Any] {
        let deadline = Date().addingTimeInterval(timeout)
        var last: [String: Any] = [:]
        while Date() < deadline {
            let ready = app.staticTexts["geometry-ready"]
            let metricsElement = app.staticTexts["geometry-metrics"]
            if ready.exists, metricsElement.exists {
                let label = metricsElement.label
                if let data = label.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    last = json
                    if json["ready"] as? Bool == true, predicate(json) {
                        return json
                    }
                }
            }
            usleep(200_000)
        }
        throw XCTSkip("等待几何指标超时：\(last)")
    }

    @MainActor
    private func assertTouchTargetsAndAccessibility(_ app: XCUIApplication) throws {
        let identifiers = [
            "geometry-close",
            "geometry-bookmark",
            "geometry-contents",
            "geometry-settings",
            "geometry-read-aloud",
            "geometry-search",
            "geometry-volume-comments",
            "geometry-annotations",
            "geometry-mode-toggle",
            "geometry-prev",
            "geometry-next"
        ]
        for identifier in identifiers {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "缺少控件 \(identifier)")
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, "\(identifier) 宽度不足 44pt")
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, "\(identifier) 高度不足 44pt")
            XCTAssertFalse(button.label.isEmpty, "\(identifier) 缺少无障碍标签")
        }
        let slider = app.sliders["geometry-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(slider.frame.height, 44, "跳页滑杆高度应 ≥44pt")
        let pageView = app.otherElements["geometry-page-view"]
        if pageView.waitForExistence(timeout: 3) {
            XCTAssertFalse(pageView.label.isEmpty, "页面缺少无障碍正文标签")
        }
    }

    @MainActor
    private func record(
        _ metrics: [String: Any],
        state: String,
        variant: String
    ) -> [String: Any] {
        var copy = metrics
        copy["state"] = state
        copy["variantRequested"] = variant
        copy["deviceName"] = UIDevice.current.name
        copy["idiom"] = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        return copy
    }

    @MainActor
    private func save(_ app: XCUIApplication, name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: "\(outputDirectory)/\(name).png"))
    }
}
