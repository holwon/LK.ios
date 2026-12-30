import CoreText
import SwiftUI
import UIKit

struct ReaderGeometryPrototypeRootView: View {
    let config: ReaderGeometryPrototypeConfig

    init() {
        config = ReaderGeometryPrototypeConfig.from(arguments: ProcessInfo.processInfo.arguments)
    }

    var body: some View {
        ReaderGeometryPrototypeView(config: config)
    }
}

struct ReaderGeometryAnchorRecord: Equatable, Sendable {
    let before: Int
    let after: Int
    let stable: Bool
    let reflowMs: Double
}

struct ReaderGeometryLayoutSnapshot: Sendable {
    let screenSize: CGSize
    let safeArea: UIEdgeInsets
    let spread: Bool
    let horizontalInset: CGFloat
    let pageContainerWidth: CGFloat
    let contentRect: CGRect
    let firstTextRect: CGRect
    let secondTextRect: CGRect
    let topBarRect: CGRect
    let bottomPanelRect: CGRect
    let topInset: CGFloat
    let bottomInset: CGFloat
    let chromeOverlap: Bool

    init(
        screenSize: CGSize,
        safeArea: UIEdgeInsets,
        spread: Bool,
        variant: ReaderGeometryVariant,
        chromeVisible: Bool,
        fontSize: CGFloat,
        contentWidth: ReaderWidth,
        topChromeExtent: CGFloat,
        bottomChromeExtent: CGFloat
    ) {
        self.screenSize = screenSize
        self.safeArea = safeArea
        self.spread = spread

        let availableWidth = max(0, screenSize.width - safeArea.left - safeArea.right)
        let availableHeight = max(0, screenSize.height - safeArea.top - safeArea.bottom)
        let gutter = AdaptiveLayoutMetrics.spreadGutter
        let pageWidth = spread ? max(1, (availableWidth - gutter) / 2) : availableWidth
        let horizontal = ReaderLayoutMetrics.horizontalInset(for: contentWidth)
        self.horizontalInset = horizontal
        self.pageContainerWidth = pageWidth

        let topInset: CGFloat
        let bottomInset: CGFloat
        switch variant {
        case .legacy:
            topInset = 86
            bottomInset = 136
        case .compactFixed:
            let gap = max(4, fontSize * 0.2)
            topInset = topChromeExtent + gap
            bottomInset = bottomChromeExtent + gap
        case .reflowScaled:
            if chromeVisible {
                let gap = max(4, fontSize * 0.2)
                topInset = topChromeExtent + gap
                bottomInset = bottomChromeExtent + gap
            } else {
                let padding = max(8, fontSize * 0.5)
                topInset = padding
                bottomInset = padding
            }
        case .reflowFullBleed:
            if chromeVisible {
                let gap = max(4, fontSize * 0.2)
                topInset = topChromeExtent + gap
                bottomInset = bottomChromeExtent + gap
            } else {
                topInset = 0
                bottomInset = 0
            }
        }
        self.topInset = topInset
        self.bottomInset = bottomInset

        let contentTop = safeArea.top + topInset
        let contentBottom = screenSize.height - safeArea.bottom - bottomInset
        let contentHeight = max(0, contentBottom - contentTop)
        contentRect = CGRect(
            x: safeArea.left,
            y: contentTop,
            width: availableWidth,
            height: contentHeight
        )

        let textWidth = max(0, pageWidth - horizontal * 2)
        let firstOriginX = safeArea.left
        let secondOriginX = safeArea.left + pageWidth + gutter
        firstTextRect = CGRect(
            x: firstOriginX + horizontal,
            y: contentTop,
            width: textWidth,
            height: contentHeight
        )
        secondTextRect = CGRect(
            x: secondOriginX + horizontal,
            y: contentTop,
            width: textWidth,
            height: contentHeight
        )

        let topBarHeight = max(0, topChromeExtent - 6)
        let bottomPanelHeight = max(0, bottomChromeExtent - 8)
        topBarRect = CGRect(
            x: 8,
            y: safeArea.top + 6,
            width: max(0, screenSize.width - 16),
            height: topBarHeight
        )
        bottomPanelRect = CGRect(
            x: 8,
            y: screenSize.height - safeArea.bottom - bottomChromeExtent,
            width: max(0, screenSize.width - 16),
            height: bottomPanelHeight
        )

        var overlap = false
        if chromeVisible {
            overlap = firstTextRect.intersects(topBarRect)
                || firstTextRect.intersects(bottomPanelRect)
                || (spread && (secondTextRect.intersects(topBarRect) || secondTextRect.intersects(bottomPanelRect)))
        }
        chromeOverlap = overlap
    }
}

@MainActor
@Observable
final class ReaderGeometryPrototypeModel {
    let config: ReaderGeometryPrototypeConfig
    var settings: ReaderSettings
    var mode: ReaderDisplayMode
    var isChromeVisible: Bool
    var document: ChapterDocument?
    var anchorMap: ReadingAnchorMap?
    var pages: [ReaderPage] = []
    var currentPageIndex = 0
    var scrollPosition: Int? = 0
    var screenSize: CGSize = .zero
    var safeArea: UIEdgeInsets = .zero
    var topChromeExtent: CGFloat = 66
    var bottomChromeExtent: CGFloat = 135
    var isSpread = false
    var lastReflowMs: Double = 0
    var lastActionReflowMs: Double = 0
    var anchorRecord: ReaderGeometryAnchorRecord?
    var loadError: String?
    var isLoading = false
    var isReady = false
    var fixtureUsed = false

    init(config: ReaderGeometryPrototypeConfig) {
        self.config = config
        settings = ReaderSettings(
            fontSize: config.fontSize,
            lineHeight: config.lineHeight,
            theme: .white,
            contentWidth: .standard,
            traditionalChinese: false
        )
        mode = config.mode
        isChromeVisible = config.chromeVisible
    }

    var layout: ReaderGeometryLayoutSnapshot {
        ReaderGeometryLayoutSnapshot(
            screenSize: screenSize,
            safeArea: safeArea,
            spread: isSpread,
            variant: config.variant,
            chromeVisible: isChromeVisible,
            fontSize: CGFloat(settings.fontSize),
            contentWidth: settings.contentWidth,
            topChromeExtent: topChromeExtent,
            bottomChromeExtent: bottomChromeExtent
        )
    }

    var scrollFrame: CGRect {
        let content = layout.contentRect
        let width = min(content.width, AdaptiveLayoutMetrics.scrollReaderMaxWidth)
        return CGRect(
            x: content.midX - width / 2,
            y: content.minY,
            width: width,
            height: content.height
        )
    }

    var displayedPageIndices: [Int] {
        guard !pages.isEmpty else {
            return []
        }
        if isSpread {
            let second = currentPageIndex + 1
            return pages.indices.contains(second) ? [currentPageIndex, second] : [currentPageIndex]
        }
        return [currentPageIndex]
    }

    var currentPageAnchor: Int {
        guard pages.indices.contains(currentPageIndex) else {
            return 0
        }
        return pages[currentPageIndex].anchorRange.lowerBound
    }

    var currentScrollBlock: Int {
        scrollPosition ?? 0
    }

    func updateEnvironment(
        screenSize: CGSize,
        safeArea: UIEdgeInsets,
        topChromeExtent: CGFloat,
        bottomChromeExtent: CGFloat,
        isSpread: Bool
    ) {
        let changed = self.screenSize != screenSize
            || self.safeArea != safeArea
            || self.topChromeExtent != topChromeExtent
            || self.bottomChromeExtent != bottomChromeExtent
            || self.isSpread != isSpread
        guard changed else {
            return
        }
        self.screenSize = screenSize
        self.safeArea = safeArea
        self.topChromeExtent = topChromeExtent
        self.bottomChromeExtent = bottomChromeExtent
        self.isSpread = isSpread
        if isReady {
            repaginate(preserveAnchor: currentPageAnchor, recordAction: false)
        }
    }

    func load() async {
        guard !isLoading, !isReady else {
            return
        }
        isLoading = true
        let loaded: ChapterDocument?
        if config.usesFixture {
            loaded = Self.fixtureDocument()
        } else {
            do {
                loaded = try await BFFAPIClient().chapterParagraphs(
                    bookID: config.bookID,
                    chapterID: config.chapterID
                )
            } catch {
                loadError = error.localizedDescription
                fixtureUsed = true
                loaded = Self.fixtureDocument()
            }
        }
        guard let loaded else {
            isLoading = false
            return
        }
        document = loaded
        anchorMap = ReadingAnchorMap(document: loaded)
        isLoading = false
        isReady = true
        repaginate(preserveAnchor: nil, recordAction: false)
    }

    func repaginate(preserveAnchor: Int?, recordAction: Bool = true) {
        guard let document, screenSize.width > 1 else {
            return
        }
        let snapshot = layout
        let size = CGSize(
            width: snapshot.pageContainerWidth,
            height: snapshot.contentRect.height
        )
        guard size.width > 1, size.height > 1 else {
            return
        }
        let start = ContinuousClock.now
        let newPages = CoreTextPaginator(justifiesLines: true).paginate(
            document: document,
            settings: settings,
            size: size
        )
        let elapsed = start.duration(to: .now)
        let ms = Self.milliseconds(elapsed)
        pages = newPages
        lastReflowMs = ms
        if recordAction {
            lastActionReflowMs = ms
        }
        guard !newPages.isEmpty else {
            currentPageIndex = 0
            return
        }
        let target: Int
        if let preserveAnchor {
            target = pageIndex(containing: preserveAnchor, in: newPages)
        } else {
            target = min(currentPageIndex, newPages.count - 1)
        }
        currentPageIndex = alignedSpreadIndex(target)
    }

    func toggleChrome() {
        if mode == .paged {
            let before = currentPageAnchor
            isChromeVisible.toggle()
            if config.variant.reflowsOnChromeToggle {
                repaginate(preserveAnchor: before)
            }
            let stable = pageContains(anchor: before)
            anchorRecord = ReaderGeometryAnchorRecord(
                before: before,
                after: currentPageAnchor,
                stable: stable,
                reflowMs: lastActionReflowMs
            )
        } else {
            let beforeBlock = currentScrollBlock
            isChromeVisible.toggle()
            restoreScrollBlock(beforeBlock)
            anchorRecord = ReaderGeometryAnchorRecord(
                before: beforeBlock,
                after: currentScrollBlock,
                stable: currentScrollBlock == beforeBlock,
                reflowMs: 0
            )
        }
    }

    func cycleFontSize() {
        let sizes: [Double] = [18, 24, 30]
        let currentIndex = sizes.firstIndex(of: settings.fontSize) ?? 1
        let next = sizes[(currentIndex + 1) % sizes.count]
        if mode == .paged {
            let before = currentPageAnchor
            settings.fontSize = next
            repaginate(preserveAnchor: before)
            anchorRecord = ReaderGeometryAnchorRecord(
                before: before,
                after: currentPageAnchor,
                stable: pageContains(anchor: before),
                reflowMs: lastActionReflowMs
            )
        } else {
            let beforeBlock = currentScrollBlock
            settings.fontSize = next
            restoreScrollBlock(beforeBlock)
            anchorRecord = ReaderGeometryAnchorRecord(
                before: beforeBlock,
                after: currentScrollBlock,
                stable: currentScrollBlock == beforeBlock,
                reflowMs: 0
            )
        }
    }

    func toggleMode() {
        let beforeAnchor = currentAnchorOffset
        if mode == .paged {
            let before = currentPageAnchor
            let block = blockIndex(forAnchorOffset: before)
            scrollPosition = block
            mode = .scroll
            anchorRecord = ReaderGeometryAnchorRecord(
                before: beforeAnchor,
                after: currentAnchorOffset,
                stable: blockContains(block: block, anchor: before),
                reflowMs: 0
            )
        } else {
            let block = currentScrollBlock
            let before = anchorOffset(forBlockIndex: block)
            mode = .paged
            repaginate(preserveAnchor: before)
            anchorRecord = ReaderGeometryAnchorRecord(
                before: beforeAnchor,
                after: currentAnchorOffset,
                stable: pageContains(anchor: before),
                reflowMs: lastActionReflowMs
            )
        }
    }

    func goPreviousPage() {
        switch mode {
        case .paged:
            let step = isSpread ? 2 : 1
            currentPageIndex = max(0, currentPageIndex - step)
        case .scroll:
            scrollPosition = max(0, currentScrollBlock - 1)
        }
    }

    func goNextPage() {
        switch mode {
        case .paged:
            let step = isSpread ? 2 : 1
            let next = currentPageIndex + step
            if next < pages.count {
                currentPageIndex = alignedSpreadIndex(next)
            }
        case .scroll:
            let count = document?.blocks.count ?? 1
            scrollPosition = min(max(0, count - 1), currentScrollBlock + 1)
        }
    }

    func goToPage(_ index: Int) {
        guard !pages.isEmpty else {
            return
        }
        currentPageIndex = alignedSpreadIndex(min(max(index, 0), pages.count - 1))
    }

    func noteScrollPositionChanged() {
        // Observability hook for UI measurements; metrics read scrollPosition directly.
    }

    var currentAnchorOffset: Int {
        switch mode {
        case .paged:
            currentPageAnchor
        case .scroll:
            anchorOffset(forBlockIndex: currentScrollBlock)
        }
    }

    private func restoreScrollBlock(_ block: Int) {
        let count = document?.blocks.count ?? 0
        guard count > 0 else {
            return
        }
        scrollPosition = min(max(block, 0), count - 1)
    }

    private func alignedSpreadIndex(_ index: Int) -> Int {
        guard isSpread else {
            return index
        }
        return index % 2 == 0 ? index : max(0, index - 1)
    }

    private func pageIndex(containing anchor: Int, in pages: [ReaderPage]) -> Int {
        if let index = pages.firstIndex(where: { $0.anchorRange.contains(anchor) }) {
            return index
        }
        if let index = pages.lastIndex(where: { $0.anchorRange.lowerBound <= anchor }) {
            return index
        }
        return 0
    }

    private func pageContains(anchor: Int) -> Bool {
        guard !pages.isEmpty else {
            return false
        }
        let index = pageIndex(containing: anchor, in: pages)
        if isSpread {
            return alignedSpreadIndex(index) == currentPageIndex
        }
        return index == currentPageIndex
    }

    private func blockIndex(forAnchorOffset offset: Int) -> Int {
        if let anchorMap, let index = anchorMap.blockIndex(forAnchorOffset: offset) {
            return index
        }
        guard let document else {
            return 0
        }
        for (index, block) in document.blocks.enumerated() {
            guard case .paragraph(let paragraph) = block,
                  let range = paragraph.anchorRange else {
                continue
            }
            if range.contains(offset) {
                return index
            }
        }
        return 0
    }

    private func anchorOffset(forBlockIndex index: Int) -> Int {
        if let anchorMap, let block = anchorMap.block(at: index) {
            return block.anchorRange.lowerBound
        }
        guard let document, document.blocks.indices.contains(index) else {
            return 0
        }
        switch document.blocks[index] {
        case .paragraph(let paragraph):
            return paragraph.anchorRange?.lowerBound ?? 0
        case .image(let image):
            return image.anchorOffset ?? 0
        }
    }

    private func blockContains(block: Int, anchor: Int) -> Bool {
        guard let document, document.blocks.indices.contains(block) else {
            return false
        }
        let lower = anchorOffset(forBlockIndex: block)
        let upper: Int
        if let anchorMap, let mapped = anchorMap.block(at: block) {
            upper = mapped.anchorRange.upperBound
        } else if case .paragraph(let paragraph) = document.blocks[block],
                  let range = paragraph.anchorRange {
            upper = range.upperBound
        } else {
            upper = lower + 1
        }
        return anchor >= lower && anchor < max(lower + 1, upper)
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) * 1000
            + Double(components.attoseconds) / 1_000_000_000_000_000
    }

    var metricsDictionary: [String: Any] {
        let snapshot = layout
        let textPages = pages.filter { !$0.lines.isEmpty }
        let page = pages.first(where: { !$0.lines.isEmpty && $0.images.isEmpty })
            ?? textPages.first
            ?? pages.first
        let currentPage = pages.indices.contains(currentPageIndex) ? pages[currentPageIndex] : nil
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let lineHeights = page?.lines.map { $0.lineHeight ?? baseLineHeight } ?? []
        let inkHeight = lineHeights.reduce(0, +)
        let inkTop = snapshot.firstTextRect.minY
        let inkBottom = inkTop + inkHeight
        let topBlank = inkTop
        let bottomBlank = max(0, screenSize.height - inkBottom)
        let blankRatio = screenSize.height > 0
            ? (topBlank + bottomBlank) / screenSize.height
            : 0
        let boxBottomBlank = max(0, snapshot.firstTextRect.maxY - inkBottom)
        let chars = page?.lines.reduce(0) { $0 + $1.text.count } ?? 0
        let avgLines = textPages.isEmpty
            ? 0
            : Double(textPages.reduce(0) { $0 + $1.lines.count }) / Double(textPages.count)
        let avgChars = textPages.isEmpty
            ? 0
            : Double(textPages.reduce(0) { $0 + $1.lines.reduce(0) { $0 + $1.text.count } }) / Double(textPages.count)
        let currentScrollFrame = scrollFrame
        let scrollTop = currentScrollFrame.minY
        let scrollBottom = max(0, screenSize.height - currentScrollFrame.maxY)
        let scrollBlankRatio = screenSize.height > 0
            ? (scrollTop + scrollBottom) / screenSize.height
            : 0
        let record = anchorRecord

        var metrics: [String: Any] = [
            "ready": isReady,
            "fixtureUsed": fixtureUsed,
            "variant": config.variant.rawValue,
            "mode": mode.rawValue,
            "chromeVisible": isChromeVisible,
            "fontSize": settings.fontSize,
            "lineHeight": settings.lineHeight,
            "spread": isSpread,
            "screenW": screenSize.width,
            "screenH": screenSize.height,
            "safeTop": safeArea.top,
            "safeBottom": safeArea.bottom,
            "topChromeExtent": topChromeExtent,
            "bottomChromeExtent": bottomChromeExtent,
            "topInset": snapshot.topInset,
            "bottomInset": snapshot.bottomInset,
            "contentTop": snapshot.contentRect.minY,
            "contentBottom": snapshot.contentRect.maxY,
            "contentHeight": snapshot.contentRect.height,
            "textWidth": snapshot.firstTextRect.width,
            "pageWidth": snapshot.pageContainerWidth,
            "horizontalInset": snapshot.horizontalInset,
            "topBlank": topBlank,
            "bottomBlank": bottomBlank,
            "blankRatio": blankRatio,
            "boxBottomBlank": boxBottomBlank,
            "linesOnPage": page?.lines.count ?? 0,
            "charsOnPage": chars,
            "avgLinesOnPage": avgLines,
            "avgCharsOnPage": avgChars,
            "textPageCount": textPages.count,
            "imagePageCount": pages.filter { !$0.images.isEmpty }.count,
            "currentPageLines": currentPage?.lines.count ?? 0,
            "currentPageImageCount": currentPage?.images.count ?? 0,
            "pageCount": pages.count,
            "pageNumber": pages.isEmpty ? 0 : currentPageIndex + 1,
            "chromeOverlap": snapshot.chromeOverlap,
            "chromeTopEdge": snapshot.topBarRect.maxY,
            "chromeBottomEdge": snapshot.bottomPanelRect.minY,
            "reflowMs": lastReflowMs,
            "actionReflowMs": lastActionReflowMs,
            "scrollTop": scrollTop,
            "scrollBottom": scrollBottom,
            "scrollHeight": currentScrollFrame.height,
            "scrollBlankRatio": scrollBlankRatio,
            "scrollAnchorBlock": currentScrollBlock
        ]
        if let record {
            metrics["anchorBefore"] = record.before
            metrics["anchorAfter"] = record.after
            metrics["anchorStable"] = record.stable
            metrics["anchorReflowMs"] = record.reflowMs
        }
        if let loadError {
            metrics["loadError"] = loadError
        }
        return metrics
    }

    var metricsJSON: String {
        guard let data = try? JSONSerialization.data(
            withJSONObject: metricsDictionary,
            options: [.sortedKeys]
        ),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }

    static func fixtureDocument() -> ChapterDocument {
        let sample = PrototypeBook.sample
        let paragraphs = sample.chapters.flatMap { chapter in
            chapter.pages.flatMap { $0 }
        }
        var blocks: [ReaderBlock] = []
        var cursor = 0
        var number = 1
        for _ in 0..<18 {
            for text in paragraphs {
                let length = text.unicodeScalars.count
                blocks.append(
                    .paragraph(
                        ParagraphBlock(
                            number: number,
                            text: text,
                            indentEm: 2,
                            spacingBefore: 0,
                            spacingAfter: 12,
                            anchorRange: cursor..<(cursor + length)
                        )
                    )
                )
                cursor += length
                number += 1
            }
        }
        return ChapterDocument(
            id: 276838,
            bookID: 1338,
            volumeID: 1,
            title: "几何实验章节",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
    }
}

struct ReaderGeometryPrototypeView: View {
    let config: ReaderGeometryPrototypeConfig
    @State private var model: ReaderGeometryPrototypeModel
    @State private var measuredTopBarHeight: CGFloat = 60
    @State private var measuredBottomPanelHeight: CGFloat = 127
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ScaledMetric(relativeTo: .body) private var controlSize: CGFloat = 32

    init(config: ReaderGeometryPrototypeConfig) {
        self.config = config
        _model = State(initialValue: ReaderGeometryPrototypeModel(config: config))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Color(uiColor: ReaderTheme.white.uiBackgroundColor)
                    .ignoresSafeArea()

                if model.isReady {
                    if model.mode == .paged {
                        pagedContent
                        pagedTapZones(size: proxy.size)
                    } else {
                        scrollContent
                    }
                } else {
                    ProgressView("加载章节…")
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }

                if model.isChromeVisible {
                    chromeOverlay
                }

                metricsProbe
            }
            .onAppear {
                updateEnvironment()
                DispatchQueue.main.async {
                    updateEnvironment()
                }
                Task {
                    await model.load()
                }
            }
            .onChange(of: proxy.size) { _, _ in
                updateEnvironment()
            }
            .onChange(of: dynamicTypeSize) { _, _ in
                measuredTopBarHeight = estimatedTopBarHeight
                measuredBottomPanelHeight = estimatedBottomPanelHeight
                updateEnvironment()
            }
            .onChange(of: horizontalSizeClass) { _, _ in
                updateEnvironment()
            }
            .onChange(of: controlSize) { _, _ in
                updateEnvironment()
            }
            .onPreferenceChange(GeometryChromeHeightPreferenceKey.self) { heights in
                if let top = heights["top"], top > 1 {
                    measuredTopBarHeight = top
                }
                if let bottom = heights["bottom"], bottom > 1 {
                    measuredBottomPanelHeight = bottom
                }
                updateEnvironment()
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .light)
    }

    private var theme: ReaderTheme {
        model.settings.theme
    }

    private var barControlSize: CGFloat {
        max(44, min(controlSize, 56))
    }

    private var usesCompactControls: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var estimatedTopBarHeight: CGFloat {
        barControlSize + 16
    }

    private var estimatedBottomPanelHeight: CGFloat {
        let jumpHeight: CGFloat = 16 + 45
        if usesCompactControls {
            return jumpHeight + 16
        }
        return jumpHeight + 6 + barControlSize + 16
    }

    private func updateEnvironment() {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        let screenSize = window?.bounds.size ?? CGSize(width: 402, height: 874)
        let insets = window?.safeAreaInsets ?? .zero
        model.updateEnvironment(
            screenSize: screenSize,
            safeArea: UIEdgeInsets(
                top: insets.top,
                left: insets.left,
                bottom: insets.bottom,
                right: insets.right
            ),
            topChromeExtent: 6 + measuredTopBarHeight,
            bottomChromeExtent: 8 + measuredBottomPanelHeight,
            isSpread: horizontalSizeClass == .regular
        )
    }

    private var pagedContent: some View {
        let snapshot = model.layout
        return ZStack(alignment: .topLeading) {
            ForEach(Array(model.displayedPageIndices.enumerated()), id: \.offset) { slot, index in
                if model.pages.indices.contains(index) {
                    let rect = slot == 0 ? snapshot.firstTextRect : snapshot.secondTextRect
                    GeometryPageRepresentable(
                        page: model.pages[index],
                        settings: model.settings,
                        theme: theme,
                        accessibilityIdentifier: slot == 0
                            ? "geometry-page-view"
                            : "geometry-page-view-right"
                    )
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
                }
            }
        }
    }

    private func pagedTapZones(size: CGSize) -> some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: size.width * 0.25)
                .contentShape(Rectangle())
                .onTapGesture { model.goPreviousPage() }
            Color.clear
                .frame(width: size.width * 0.50)
                .contentShape(Rectangle())
                .onTapGesture { model.toggleChrome() }
            Color.clear
                .frame(width: size.width * 0.25)
                .contentShape(Rectangle())
                .onTapGesture { model.goNextPage() }
        }
        .frame(width: size.width, height: size.height)
    }

    private var scrollContent: some View {
        let frame = model.scrollFrame
        let snapshot = model.layout
        let scrollBinding = Binding<Int?>(
            get: { model.scrollPosition },
            set: { model.scrollPosition = $0 }
        )
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array((model.document?.blocks ?? []).enumerated()), id: \.offset) { index, block in
                    switch block {
                    case .paragraph(let paragraph):
                        if !paragraph.text.isEmpty {
                            Text(paragraph.attributedDisplayText(
                                settings: model.settings,
                                highlightUTF16Ranges: [],
                                highlightColor: nil,
                                annotationHighlights: []
                            ))
                            .font(.system(size: CGFloat(model.settings.fontSize)))
                            .lineSpacing(max(0, (model.settings.lineHeight - 1) * model.settings.fontSize))
                            .foregroundStyle(Color(uiColor: theme.uiTextColor))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, paragraph.spacingBefore)
                            .padding(.bottom, paragraph.spacingAfter)
                            .accessibilityIdentifier("geometry-scroll-paragraph-\(index)")
                        }
                    case .image:
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondary.opacity(0.15))
                            .frame(height: 160)
                            .padding(.vertical, 8)
                    }
                }
                Text("本章完")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .accessibilityIdentifier("geometry-scroll-footer")
            }
            .scrollTargetLayout()
            .padding(.horizontal, snapshot.horizontalInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollPosition(id: scrollBinding, anchor: .top)
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
        .accessibilityIdentifier("geometry-scroll-view")
        .simultaneousGesture(
            SpatialTapGesture()
                .onEnded { value in
                    let globalX = frame.minX + value.location.x
                    if ReaderTapZone.zone(forX: globalX, width: model.screenSize.width) == .toggleChrome {
                        model.toggleChrome()
                    }
                }
        )
    }

    private var chromeOverlay: some View {
        VStack(spacing: 0) {
            topChrome
                .padding(.horizontal, 8)
                .padding(.top, model.safeArea.top + 6)
            Spacer(minLength: 0)
            bottomChrome
                .padding(.horizontal, 8)
                .padding(.bottom, model.safeArea.bottom + 8)
        }
        .frame(width: model.screenSize.width, height: model.screenSize.height, alignment: .top)
    }

    private var topChrome: some View {
        GlassEffectContainer(spacing: 12) {
            AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: Color(uiColor: theme.uiBackgroundColor)) {
                HStack(spacing: 4) {
                    chromeIconButton("chevron.left", label: "返回", identifier: "geometry-close") {}
                    VStack(alignment: .leading, spacing: 2) {
                        Text("几何实验")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(model.document?.title ?? "章节")
                            .font(LKSFont.chapterTitle)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityIdentifier("geometry-chapter-title")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    chromeIconButton("bookmark", label: "添加书签", identifier: "geometry-bookmark") {}
                    chromeIconButton("list.bullet", label: "目录", identifier: "geometry-contents") {}
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: GeometryChromeHeightPreferenceKey.self,
                            value: ["top": proxy.size.height]
                        )
                    }
                )
            }
        }
    }

    private var bottomChrome: some View {
        GlassEffectContainer(spacing: 12) {
            AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: Color(uiColor: theme.uiBackgroundColor)) {
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        chromeIconButton("chevron.up", label: "上一章", identifier: "geometry-prev") {
                            model.goPreviousPage()
                        }
                        pageJumpControl
                        chromeIconButton("chevron.down", label: "下一章", identifier: "geometry-next") {
                            model.goNextPage()
                        }
                    }
                    if !usesCompactControls {
                        HStack(spacing: 4) {
                            settingsButton
                            chromeIconButton("headphones", label: "听书", identifier: "geometry-read-aloud") {}
                            chromeIconButton("magnifyingglass", label: "搜索本书", identifier: "geometry-search") {}
                            chromeIconButton(
                                "bubble.left.and.bubble.right",
                                label: "本卷评论",
                                identifier: "geometry-volume-comments"
                            ) {}
                            chromeIconButton("highlighter", label: "笔记与书摘", identifier: "geometry-annotations") {}
                            Spacer(minLength: 2)
                            modeToggleButton
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: GeometryChromeHeightPreferenceKey.self,
                            value: ["bottom": proxy.size.height]
                        )
                    }
                )
            }
        }
    }

    private var pageJumpControl: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(pageLabelText)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color(uiColor: theme.uiTextColor))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("页码")
                    .accessibilityValue(pageLabelText)
                    .accessibilityIdentifier("geometry-page-label")
                Spacer(minLength: 4)
                Text(progressText)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Slider(
                value: Binding(
                    get: { Double(model.currentPageIndex) },
                    set: { model.goToPage(Int($0.rounded())) }
                ),
                in: 0...Double(max(model.pages.count - 1, 1)),
                step: 1
            )
            .tint(LKSColor.primary)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .disabled(model.pages.count <= 1)
            .accessibilityLabel("章内页码")
            .accessibilityValue(pageLabelText)
            .accessibilityIdentifier("geometry-slider")
        }
        .frame(maxWidth: .infinity)
    }

    private var pageLabelText: String {
        if model.mode == .scroll {
            let blockCount = max(model.document?.blocks.count ?? 1, 1)
            let ratio = Double(model.currentScrollBlock) / Double(max(blockCount - 1, 1))
            let percent = Int((ratio * 100).rounded())
            return "本章进度 \(percent)%"
        }
        let current = min(model.currentPageIndex + 1, max(model.pages.count, 1))
        let total = max(model.pages.count, 1)
        return "第 \(current) / \(total) 页"
    }

    private var progressText: String {
        if model.mode == .scroll {
            return "\(model.currentScrollBlock + 1)"
        }
        let count = max(model.pages.count - 1, 1)
        let ratio = Double(model.currentPageIndex) / Double(count)
        let percent = Int((ratio * 100).rounded())
        return "\(percent)%"
    }

    private var settingsButton: some View {
        Button {
            model.cycleFontSize()
        } label: {
            Text("Aa")
                .font(.body.weight(.semibold))
                .foregroundStyle(LKSColor.primary)
                .frame(width: barControlSize, height: barControlSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("阅读设置")
        .accessibilityValue("字号 \(Int(model.settings.fontSize))")
        .accessibilityIdentifier("geometry-settings")
    }

    private var modeToggleButton: some View {
        Button {
            model.toggleMode()
        } label: {
            Text(model.mode == .paged ? "滚动" : "分页")
                .font(.footnote.weight(.medium))
                .foregroundStyle(LKSColor.primary)
                .frame(width: barControlSize, height: barControlSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.mode == .paged ? "切换到滚动模式" : "切换到分页模式")
        .accessibilityIdentifier("geometry-mode-toggle")
    }

    private func chromeIconButton(
        _ systemName: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(LKSColor.primary)
                .frame(width: barControlSize, height: barControlSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private var metricsProbe: some View {
        VStack(spacing: 0) {
            Text(model.metricsJSON)
                .font(.system(size: 1))
                .foregroundStyle(.clear)
                .frame(width: 1, height: 1)
                .accessibilityLabel(model.metricsJSON)
                .accessibilityIdentifier("geometry-metrics")
            if model.isReady {
                Text("ready")
                    .font(.system(size: 1))
                    .foregroundStyle(.clear)
                    .frame(width: 1, height: 1)
                    .accessibilityIdentifier("geometry-ready")
            }
        }
        .frame(width: 1, height: 1, alignment: .topLeading)
    }
}

private struct GeometryChromeHeightPreferenceKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]

    static func reduce(
        value: inout [String: CGFloat],
        nextValue: () -> [String: CGFloat]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct GeometryPageRepresentable: UIViewRepresentable {
    let page: ReaderPage
    let settings: ReaderSettings
    let theme: ReaderTheme
    let accessibilityIdentifier: String

    func makeUIView(context: Context) -> GeometryPageDrawView {
        let view = GeometryPageDrawView()
        view.configure(
            page: page,
            settings: settings,
            theme: theme,
            accessibilityIdentifier: accessibilityIdentifier
        )
        return view
    }

    func updateUIView(_ view: GeometryPageDrawView, context: Context) {
        view.configure(
            page: page,
            settings: settings,
            theme: theme,
            accessibilityIdentifier: accessibilityIdentifier
        )
    }
}

final class GeometryPageDrawView: UIView {
    private var page: ReaderPage?
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        isAccessibilityElement = true
        accessibilityTraits = .staticText
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        accessibilityIdentifier: String
    ) {
        let needsReload = self.page != page || self.settings != settings || self.theme != theme
        self.page = page
        self.settings = settings
        self.theme = theme
        backgroundColor = theme.uiBackgroundColor
        self.accessibilityIdentifier = accessibilityIdentifier
        accessibilityLabel = page.text
        accessibilityValue = "第 \(page.index + 1) 页"
        if needsReload {
            setNeedsDisplay()
        }
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), let page else {
            return
        }
        theme.uiBackgroundColor.setFill()
        context.fill(bounds)

        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        var y: CGFloat = 0
        for line in page.lines {
            let attributed = NSMutableAttributedString(
                attributedString: ReaderTypography.attributedString(
                    line.text,
                    font: font,
                    emphasisRanges: line.emphasisRanges
                )
            )
            attributed.addAttribute(
                NSAttributedString.Key(kCTForegroundColorAttributeName as String),
                value: theme.uiTextColor.cgColor,
                range: NSRange(location: 0, length: attributed.length)
            )
            var ctLine = CTLineCreateWithAttributedString(attributed)
            if line.isJustified,
               let justified = CTLineCreateJustifiedLine(ctLine, 1, Double(bounds.width)) {
                ctLine = justified
            }
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            var leading: CGFloat = 0
            _ = CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading)
            let lineHeight = line.lineHeight ?? max(baseLineHeight, ascent + descent + leading)
            context.saveGState()
            context.textMatrix = .identity
            context.translateBy(x: 0, y: y + ascent)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = .zero
            CTLineDraw(ctLine, context)
            context.restoreGState()
            y += lineHeight
        }
    }
}
