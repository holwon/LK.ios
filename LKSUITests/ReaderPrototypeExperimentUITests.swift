import XCTest

final class ReaderPrototypeExperimentUITests: XCTestCase {
    private let outputDirectory = "/tmp/lks-reader-lab"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )
    }

    @MainActor
    func testRunPrototypeExperiments() throws {
        let configs = Self.experimentConfigs
        var results: [[String: Any]] = []
        for item in configs {
            let result = runExperiment(name: item.name, config: item.config)
            results.append(result)
            writeJSON(result, name: item.name)
            print("PROTOTYPE_RESULT \(item.name) \(result["misTaps"] ?? "?")")
        }
        writeJSON(results, name: "experiments")
        let errors = results.compactMap { $0["error"] as? String }
        XCTAssertTrue(errors.isEmpty, "实验运行错误：\(errors.joined(separator: "; "))")
    }

    private static let experimentConfigs: [(name: String, config: ExperimentConfig)] = [
        ("tap-30", ExperimentConfig(tap: "30")),
        ("tap-25", ExperimentConfig(tap: "25")),
        ("tap-20", ExperimentConfig(tap: "20")),
        ("chrome-two-row", ExperimentConfig(chrome: "twoRowTopBottom")),
        (
            "chrome-compact",
            ExperimentConfig(
                chrome: "compactTopBottom",
                chapterEntry: "bottomPanel",
                settingsEntry: "bottomPanel"
            )
        ),
        (
            "chrome-single",
            ExperimentConfig(
                chrome: "singleBottomPanel",
                chapterEntry: "bottomPanel",
                settingsEntry: "bottomPanel"
            )
        ),
        ("jump-slider", ExperimentConfig(jump: "slider")),
        ("jump-grid", ExperimentConfig(jump: "grid")),
        ("jump-input", ExperimentConfig(jump: "input")),
        ("chapter-top", ExperimentConfig(chapterEntry: "topBar")),
        ("chapter-bottom", ExperimentConfig(chapterEntry: "bottomPanel")),
        ("chapter-boundary", ExperimentConfig(chapterEntry: "boundaryOnly")),
        ("settings-top", ExperimentConfig(settingsEntry: "topBar")),
        ("settings-bottom", ExperimentConfig(settingsEntry: "bottomPanel")),
        ("mode-paged", ExperimentConfig(mode: "paged")),
        ("mode-scroll", ExperimentConfig(mode: "scroll"))
    ]

    @MainActor
    private func runExperiment(name: String, config: ExperimentConfig) -> [String: Any] {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reader-prototype"] + config.launchArguments
        app.launch()

        guard app.buttons["prototype-contents"].waitForExistence(timeout: 10) else {
            return ["name": name, "config": config.summary, "error": "原型界面未出现控制栏"]
        }
        waitUntil(2) { self.pageNumber(app, config) != nil }
        let screen = app.windows.firstMatch.frame
        let zones = zoneFrames(app, config: config, screen: screen)
        let frames = controlFrames(app, config: config, screen: screen)
        let targets = touchTargets(app, config: config)

        var tasks: [String: Any] = [:]
        var misTaps = 0

        let initialPage = pageNumber(app, config) ?? 0
        if config.mode == "paged" {
            let start = Date()
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
            let ok = waitUntil(3) { self.pageNumber(app, config) == initialPage + 1 }
            let seconds = Date().timeIntervalSince(start)
            tasks["turnOrScroll"] = task(
                actions: 1,
                seconds: seconds,
                ok: ok,
                expected: "paged next page",
                observed: "page \(pageNumber(app, config) ?? -1)"
            )
            misTaps += ok ? 0 : 1
        } else {
            let start = Date()
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28))
            from.press(forDuration: 0.05, thenDragTo: to)
            let ok = waitUntil(3) { self.pageNumber(app, config) != initialPage }
            let seconds = Date().timeIntervalSince(start)
            tasks["turnOrScroll"] = task(
                actions: 1,
                seconds: seconds,
                ok: ok,
                expected: "scroll next screen",
                observed: "page \(pageNumber(app, config) ?? -1)"
            )
            misTaps += ok ? 0 : 1
        }

        if config.mode == "paged" {
            let ratio = tapRatio(config.tap)
            let leftBoundary = screen.width * ratio
            let rightBoundary = screen.width * (1 - ratio)
            let pageBeforeProbe = pageNumber(app, config) ?? initialPage + 1
            var mismatches = 0
            let probeStart = Date()

            tapNormalized(app, x: leftBoundary - 3, width: screen.width)
            if !waitUntil(2, { self.pageNumber(app, config) == pageBeforeProbe - 1 }) {
                mismatches += 1
            }

            tapNormalized(app, x: leftBoundary + 3, width: screen.width)
            if !waitUntil(2, { !app.buttons["prototype-contents"].exists }) {
                mismatches += 1
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }

            tapNormalized(app, x: rightBoundary - 3, width: screen.width)
            if !waitUntil(2, { !app.buttons["prototype-contents"].exists }) {
                mismatches += 1
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }

            tapNormalized(app, x: rightBoundary + 3, width: screen.width)
            if !waitUntil(2, { self.pageNumber(app, config) == pageBeforeProbe }) {
                mismatches += 1
            }

            tasks["tapZoneBoundary"] = [
                "actions": 4,
                "seconds": Date().timeIntervalSince(probeStart),
                "misTaps": mismatches,
                "expected": "left / center / center / right at ±3pt around boundaries",
                "observed": "mismatches=\(mismatches)"
            ]
            misTaps += mismatches
        }

        if !app.buttons["prototype-contents"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }
        }

        let toggleStart = Date()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let hidden = waitUntil(3) { !app.buttons["prototype-contents"].exists }
        let toggleSeconds = Date().timeIntervalSince(toggleStart)
        tasks["toggleChrome"] = task(
            actions: 1,
            seconds: toggleSeconds,
            ok: hidden,
            expected: "chrome hidden",
            observed: hidden ? "hidden" : "visible"
        )
        misTaps += hidden ? 0 : 1
        if !hidden {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }
        }

        let beforeChapter = chapterTitle(app)
        if config.chapterEntry == "boundaryOnly" {
            let start = Date()
            var actions = 0
            while actions < 16, chapterTitle(app) == beforeChapter {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
                actions += 1
                _ = waitUntil(0.4) { self.chapterTitle(app) != beforeChapter }
            }
            let seconds = Date().timeIntervalSince(start)
            let ok = chapterTitle(app) != beforeChapter
            tasks["nextChapter"] = task(
                actions: actions,
                seconds: seconds,
                ok: ok,
                expected: "next chapter via chapter boundary",
                observed: chapterTitle(app)
            )
            misTaps += ok ? 0 : 1
        } else {
            let next = app.buttons["prototype-next-chapter"]
            let start = Date()
            let exists = next.waitForExistence(timeout: 2)
            if exists {
                next.tap()
            }
            let ok = waitUntil(3) { self.chapterTitle(app) != beforeChapter }
            let seconds = Date().timeIntervalSince(start)
            tasks["nextChapter"] = task(
                actions: exists ? 1 : 0,
                seconds: seconds,
                ok: ok && exists,
                expected: "next chapter via button",
                observed: chapterTitle(app)
            )
            misTaps += (ok && exists) ? 0 : 1
        }
        _ = waitUntil(2) { self.pageNumber(app, config) == 1 }

        let jumpStart = Date()
        var jumpActions = 0
        var extraTargets: [String: Any] = [:]
        var jumpOK = false
        var jumpObserved = ""
        switch config.jump {
        case "slider":
            let slider = app.sliders["prototype-jump-slider"]
            if slider.waitForExistence(timeout: 2) {
                extraTargets["slider"] = frameDict(slider.frame, screen: screen)
                jumpActions = 1
                slider.adjust(toNormalizedSliderPosition: 8.0 / 11.0)
                jumpOK = waitUntil(3) { self.pageNumber(app, config) == 9 }
            }
            jumpObserved = "page \(pageNumber(app, config) ?? -1)"
        case "grid":
            let open = app.buttons["prototype-jump-control"]
            if open.waitForExistence(timeout: 2) {
                jumpActions += 1
                open.tap()
                let page9 = app.buttons["prototype-page-grid-9"]
                if page9.waitForExistence(timeout: 3) {
                    extraTargets["gridPage9"] = frameDict(page9.frame, screen: screen)
                    jumpActions += 1
                    page9.tap()
                    jumpOK = waitUntil(3) { self.pageNumber(app, config) == 9 }
                }
            }
            jumpObserved = "page \(pageNumber(app, config) ?? -1)"
        case "input":
            let open = app.buttons["prototype-jump-control"]
            if open.waitForExistence(timeout: 2) {
                jumpActions += 1
                open.tap()
                let field = app.textFields["prototype-page-input"]
                if field.waitForExistence(timeout: 3) {
                    extraTargets["pageInputField"] = frameDict(field.frame, screen: screen)
                    jumpActions += 1
                    field.tap()
                    field.typeText("9")
                    jumpActions += 1
                    let confirm = app.buttons["prototype-page-input-confirm"]
                    if confirm.exists {
                        extraTargets["pageInputConfirm"] = frameDict(confirm.frame, screen: screen)
                    }
                    confirm.tap()
                    jumpOK = waitUntil(3) { self.pageNumber(app, config) == 9 }
                }
            }
            jumpObserved = "page \(pageNumber(app, config) ?? -1)"
        default:
            break
        }
        let jumpSeconds = Date().timeIntervalSince(jumpStart)
        tasks["jumpToPage9"] = task(
            actions: jumpActions,
            seconds: jumpSeconds,
            ok: jumpOK,
            expected: "page 9",
            observed: jumpObserved
        )
        misTaps += jumpOK ? 0 : 1
        if app.buttons["prototype-sheet-done"].exists {
            app.buttons["prototype-sheet-done"].tap()
        }

        let settingsStart = Date()
        let settingsButton = app.buttons["prototype-settings"]
        if settingsButton.exists {
            settingsButton.tap()
        }
        let settingsSheet = app.descendants(matching: .any)["prototype-sheet-settings"]
        let settingsOK = settingsSheet.waitForExistence(timeout: 3)
        let settingsSeconds = Date().timeIntervalSince(settingsStart)
        tasks["openSettings"] = task(
            actions: settingsButton.exists ? 1 : 0,
            seconds: settingsSeconds,
            ok: settingsOK,
            expected: "settings sheet",
            observed: settingsOK ? "settings sheet" : "missing"
        )
        misTaps += settingsOK ? 0 : 1
        if app.buttons["prototype-sheet-done"].exists {
            app.buttons["prototype-sheet-done"].tap()
            _ = settingsSheet.waitForNonExistence(timeout: 2)
        }

        let bookmark = app.buttons["prototype-bookmark"]
        let bookmarkBefore = bookmark.exists ? bookmark.label : ""
        let bookmarkStart = Date()
        if bookmark.exists {
            bookmark.tap()
        }
        let bookmarkOK = waitUntil(3) { bookmark.exists && bookmark.label != bookmarkBefore }
        let bookmarkSeconds = Date().timeIntervalSince(bookmarkStart)
        tasks["toggleBookmark"] = task(
            actions: bookmark.exists ? 1 : 0,
            seconds: bookmarkSeconds,
            ok: bookmarkOK,
            expected: "bookmark label changes",
            observed: bookmark.exists ? bookmark.label : "missing"
        )
        misTaps += bookmarkOK ? 0 : 1

        let contentsStart = Date()
        let contentsButton = app.buttons["prototype-contents"]
        if contentsButton.exists {
            contentsButton.tap()
        }
        let contentsSheet = app.descendants(matching: .any)["prototype-sheet-contents"]
        let contentsOK = contentsSheet.waitForExistence(timeout: 3)
        let contentsSeconds = Date().timeIntervalSince(contentsStart)
        tasks["openContents"] = task(
            actions: contentsButton.exists ? 1 : 0,
            seconds: contentsSeconds,
            ok: contentsOK,
            expected: "contents sheet",
            observed: contentsOK ? "contents sheet" : "missing"
        )
        misTaps += contentsOK ? 0 : 1
        if app.buttons["prototype-sheet-done"].exists {
            app.buttons["prototype-sheet-done"].tap()
            _ = contentsSheet.waitForNonExistence(timeout: 2)
        }

        let pageBeforeSelection = pageNumber(app, config) ?? -1
        if app.buttons["prototype-contents"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { !app.buttons["prototype-contents"].exists }
        }
        let selectionStart = Date()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 1.0)
        let selectionMenu = app.staticTexts["prototype-selection-menu"]
        let selectionOK = selectionMenu.waitForExistence(timeout: 3)
        let selectionSeconds = Date().timeIntervalSince(selectionStart)
        var selectionPageUnchanged = true
        if selectionOK {
            let highlight = app.buttons["prototype-selection-highlight"]
            if highlight.exists {
                highlight.tap()
            }
        }
        if !app.buttons["prototype-contents"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = waitUntil(2) { app.buttons["prototype-contents"].exists }
        }
        if pageBeforeSelection >= 0 {
            selectionPageUnchanged = pageNumber(app, config) == pageBeforeSelection
        }
        tasks["selectionMenu"] = task(
            actions: 1,
            seconds: selectionSeconds,
            ok: selectionOK && selectionPageUnchanged,
            expected: "selection menu, page unchanged",
            observed: selectionOK
                ? (selectionPageUnchanged ? "menu shown" : "menu shown but page changed")
                : "menu missing"
        )
        misTaps += (selectionOK && selectionPageUnchanged) ? 0 : 1

        return [
            "name": name,
            "config": config.summary,
            "configDetail": [
                "tap": config.tap,
                "chrome": config.chrome,
                "jump": config.jump,
                "chapterEntry": config.chapterEntry,
                "settingsEntry": config.settingsEntry,
                "mode": config.mode
            ],
            "screen": ["width": screen.width, "height": screen.height],
            "zones": zones,
            "frames": frames,
            "touchTargets": targets,
            "extraTargets": extraTargets,
            "tasks": tasks,
            "misTaps": misTaps
        ]
    }

    private func tapRatio(_ raw: String) -> CGFloat {
        switch raw {
        case "25": 0.25
        case "20": 0.20
        default: 0.30
        }
    }

    private func tapNormalized(_ app: XCUIApplication, x: CGFloat, width: CGFloat) {
        let dx = min(max(x / width, 0.01), 0.99)
        app.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
    }

    @MainActor
    private func pageNumber(_ app: XCUIApplication, _ config: ExperimentConfig) -> Int? {
        let text: String?
        if config.jump == "slider" {
            let label = app.staticTexts["prototype-page-label"]
            text = label.exists ? (label.value as? String) : nil
        } else {
            let control = app.buttons["prototype-jump-control"]
            text = control.exists ? (control.value as? String) : nil
        }
        guard let text else { return nil }
        let digits = text.split(separator: "/").first?.filter(\.isNumber) ?? ""
        return Int(digits)
    }

    @MainActor
    private func chapterTitle(_ app: XCUIApplication) -> String {
        let title = app.staticTexts["prototype-chapter-title"]
        guard title.exists else { return "" }
        return (title.value as? String) ?? title.label
    }

    @MainActor
    private func zoneFrames(
        _ app: XCUIApplication,
        config: ExperimentConfig,
        screen: CGRect
    ) -> [String: Any] {
        guard config.mode == "paged" else {
            return ["mode": "scroll", "note": "滚动模式不启用左右翻页分区"]
        }
        var result: [String: Any] = [:]
        for id in ["prototype-zone-left", "prototype-zone-center", "prototype-zone-right"] {
            let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
            if element.exists {
                result[id] = frameDict(element.frame, screen: screen)
            }
        }
        return result
    }

    @MainActor
    private func controlFrames(
        _ app: XCUIApplication,
        config: ExperimentConfig,
        screen: CGRect
    ) -> [String: Any] {
        let identifiers = [
            "prototype-bookmark",
            "prototype-contents",
            "prototype-settings",
            "prototype-next-chapter",
            "prototype-mode-toggle",
            "prototype-jump-control",
            "prototype-jump-slider"
        ]
        var result: [String: Any] = [:]
        for id in identifiers {
            let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
            if element.exists {
                result[id] = frameDict(element.frame, screen: screen)
            }
        }
        return result
    }

    @MainActor
    private func touchTargets(_ app: XCUIApplication, config: ExperimentConfig) -> [String: Any] {
        var entries: [String: Any] = [:]
        var minimum: CGFloat = .greatestFiniteMagnitude
        var under44: [String] = []
        let identifiers = [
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
            "prototype-next-chapter",
            "prototype-jump-control",
            "prototype-jump-slider"
        ]
        for id in identifiers {
            let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
            guard element.exists else { continue }
            let frame = element.frame
            let minSide = min(frame.width, frame.height)
            entries[id] = ["width": frame.width, "height": frame.height]
            minimum = min(minimum, minSide)
            if minSide < 44 {
                under44.append(id)
            }
        }
        return [
            "entries": entries,
            "minimumSide": minimum == .greatestFiniteMagnitude ? 0 : minimum,
            "under44": under44
        ]
    }

    private func frameDict(_ frame: CGRect, screen: CGRect) -> [String: Any] {
        [
            "x": frame.minX,
            "y": frame.minY,
            "width": frame.width,
            "height": frame.height,
            "distanceFromBottom": screen.maxY - frame.maxY
        ]
    }

    private func task(
        actions: Int,
        seconds: TimeInterval,
        ok: Bool,
        expected: String,
        observed: String
    ) -> [String: Any] {
        [
            "actions": actions,
            "seconds": seconds,
            "misTaps": ok ? 0 : 1,
            "expected": expected,
            "observed": observed
        ]
    }

    @MainActor
    private func waitUntil(_ timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return condition()
    }

    private func writeJSON(_ object: Any, name: String) {
        guard let data = try? JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted, .sortedKeys]
        ) else {
            return
        }
        try? data.write(to: URL(fileURLWithPath: "\(outputDirectory)/\(name).json"))
    }
}


private struct ExperimentConfig {
    var tap: String = "30"
    var chrome: String = "twoRowTopBottom"
    var jump: String = "slider"
    var chapterEntry: String = "topBar"
    var settingsEntry: String = "topBar"
    var mode: String = "paged"

    var summary: String {
        "tap=\(tap);chrome=\(chrome);jump=\(jump);chapter=\(chapterEntry);settings=\(settingsEntry);mode=\(mode)"
    }

    var launchArguments: [String] {
        [
            "-prototype-tap", tap,
            "-prototype-chrome", chrome,
            "-prototype-jump", jump,
            "-prototype-chapter", chapterEntry,
            "-prototype-settings", settingsEntry,
            "-prototype-mode", mode
        ]
    }
}
