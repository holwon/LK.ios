import SwiftUI
import UIKit

struct ReaderPrototypeRootView: View {
    let config: ReaderPrototypeConfig

    init() {
        config = ReaderPrototypeConfig.from(arguments: ProcessInfo.processInfo.arguments)
    }

    var body: some View {
        ReaderPrototypeView(config: config)
    }
}

struct ReaderPrototypeView: View {
    let config: ReaderPrototypeConfig
    @State private var state: ReaderPrototypeState
    @State private var scrollPosition: Int? = 0
    @State private var pageDirection: PageDirection = .forward
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(config: ReaderPrototypeConfig) {
        self.config = config
        _state = State(initialValue: ReaderPrototypeState(config: config))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                pageBackground.ignoresSafeArea()

                if state.mode == .paged {
                    pagedContent(size: proxy.size)
                } else {
                    scrollContent(size: proxy.size)
                }

                if state.isChromeVisible {
                    chromeOverlay(size: proxy.size)
                }

                if state.selectionMenuVisible {
                    selectionMenuOverlay
                }

                toastOverlay
            }
        }
        .background(pageBackground.ignoresSafeArea())
        .environment(\.colorScheme, .light)
        .sheet(item: $state.activeSheet) { sheet in
            sheetView(sheet)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: state.isChromeVisible)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: state.selectionMenuVisible)
    }

    private var pageBackground: Color {
        Color(red: 0.96, green: 0.93, blue: 0.86)
    }

    private var ink: Color {
        Color(red: 0.20, green: 0.16, blue: 0.10)
    }

    private var secondaryInk: Color {
        ink.opacity(0.62)
    }

    private func pagedContent(size: CGSize) -> some View {
        ZStack {
            pageContent
                .id(state.pageIndex)
                .transition(pageTransition)
                .clipped()

            HStack(spacing: 0) {
                tapZone(.left, width: size.width * config.tap.leftRatio, totalWidth: size.width)
                tapZone(.center, width: size.width * config.tap.centerRatio, totalWidth: size.width)
                tapZone(.right, width: size.width * config.tap.rightRatio, totalWidth: size.width)
            }
            .frame(width: size.width, height: size.height)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: state.pageIndex)
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: pageDirection == .forward ? .trailing : .leading),
            removal: .move(edge: pageDirection == .forward ? .leading : .trailing)
        )
    }

    private var pageContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(state.chapter.title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(secondaryInk)
                .padding(.top, 8)

            ForEach(Array(state.chapter.pages[state.pageIndex].enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .font(.system(size: 19))
                    .lineSpacing(10)
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 86)
        .padding(.bottom, 136)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("prototype-page-content")
    }

    private func scrollContent(size: CGSize) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                ForEach(Array(state.chapter.pages.enumerated()), id: \.offset) { index, paragraphs in
                    VStack(alignment: .leading, spacing: 16) {
                        if index == 0 {
                            Text(state.chapter.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(secondaryInk)
                        }
                        ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph)
                                .font(.system(size: 19))
                                .lineSpacing(10)
                                .foregroundStyle(ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .id(index)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 24)
            .padding(.top, 86)
            .padding(.bottom, 136)
        }
        .scrollPosition(id: $scrollPosition, anchor: .top)
        .accessibilityIdentifier("prototype-scroll-view")
        .simultaneousGesture(
            SpatialTapGesture()
                .onEnded { value in
                    _ = state.tap(x: value.location.x, width: size.width)
                }
        )
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.55)
                .onEnded { _ in
                    state.showSelectionMenu()
                }
        )
        .onChange(of: scrollPosition) { _, newValue in
            guard let newValue, state.mode == .scroll else { return }
            state.pageIndex = min(max(0, newValue), state.pageCount - 1)
        }
        .onChange(of: state.pageIndex) { _, newValue in
            guard state.mode == .scroll, scrollPosition != newValue else { return }
            scrollPosition = newValue
        }
    }

    private enum TapZone {
        case left
        case center
        case right

        var identifier: String {
            switch self {
            case .left: "prototype-zone-left"
            case .center: "prototype-zone-center"
            case .right: "prototype-zone-right"
            }
        }

        var label: String {
            switch self {
            case .left: "上一页区域"
            case .center: "显示或隐藏控制栏区域"
            case .right: "下一页区域"
            }
        }
    }

    private func tapZone(_ zone: TapZone, width: CGFloat, totalWidth: CGFloat) -> some View {
        Color.clear
            .frame(width: width)
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityIdentifier(zone.identifier)
            .accessibilityLabel(zone.label)
            .gesture(
                LongPressGesture(minimumDuration: 0.55)
                    .exclusively(before: TapGesture())
                    .onEnded { value in
                        switch value {
                        case .first(true):
                            state.showSelectionMenu()
                        case .second:
                            handleZoneTap(zone, totalWidth: totalWidth)
                        default:
                            break
                        }
                    }
            )
    }

    private func handleZoneTap(_ zone: TapZone, totalWidth: CGFloat) {
        switch zone {
        case .left:
            pageDirection = .backward
            _ = state.previousPage()
        case .center:
            state.toggleChrome()
        case .right:
            pageDirection = .forward
            _ = state.nextPage()
        }
    }

    @ViewBuilder
    private func chromeOverlay(size: CGSize) -> some View {
        ZStack {
            if config.chrome != .singleBottomPanel {
                topChrome
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
            }
            bottomChrome
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private var topChrome: some View {
        switch config.chrome {
        case .twoRowTopBottom:
            GlassEffectContainer(spacing: 12) {
                AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: pageBackground) {
                    VStack(spacing: 0) {
                        HStack(spacing: 4) {
                            backButton
                            titleBlock
                            Spacer(minLength: 4)
                            bookmarkButton
                            contentsButton
                        }
                        HStack(spacing: 8) {
                            if config.settingsEntry == .topBar {
                                settingsButton
                            }
                            readAloudButton
                            searchButton
                            volumeCommentsButton
                            Spacer(minLength: 4)
                            modeToggleButton
                            if config.chapterEntry == .topBar {
                                previousChapterButton
                                nextChapterButton
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                }
            }
        case .compactTopBottom:
            GlassEffectContainer(spacing: 12) {
                AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: pageBackground) {
                    HStack(spacing: 4) {
                        backButton
                        titleBlock
                        Spacer(minLength: 4)
                        if config.settingsEntry == .topBar {
                            settingsButton
                        }
                        bookmarkButton
                        contentsButton
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                }
            }
        case .singleBottomPanel:
            EmptyView()
        }
    }

    @ViewBuilder
    private var bottomChrome: some View {
        switch config.chrome {
        case .twoRowTopBottom:
            GlassEffectContainer(spacing: 12) {
                AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: pageBackground) {
                    VStack(spacing: 8) {
                        jumpControl
                        if config.chapterEntry == .bottomPanel || config.settingsEntry == .bottomPanel {
                            HStack(spacing: 8) {
                                if config.chapterEntry == .bottomPanel {
                                    previousChapterButton
                                    nextChapterButton
                                }
                                Spacer(minLength: 4)
                                if config.settingsEntry == .bottomPanel {
                                    settingsButton
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        case .compactTopBottom:
            GlassEffectContainer(spacing: 12) {
                AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: pageBackground) {
                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            if config.chapterEntry != .boundaryOnly {
                                previousChapterButton
                            }
                            jumpControl
                            if config.chapterEntry != .boundaryOnly {
                                nextChapterButton
                            }
                        }
                        HStack(spacing: 4) {
                            if config.settingsEntry == .bottomPanel {
                                settingsButton
                            }
                            readAloudButton
                            searchButton
                            volumeCommentsButton
                            annotationsButton
                            Spacer(minLength: 2)
                            modeToggleButton
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }
        case .singleBottomPanel:
            GlassEffectContainer(spacing: 12) {
                AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: pageBackground) {
                    VStack(spacing: 6) {
                        HStack(spacing: 4) {
                            backButton
                            titleBlock
                            Spacer(minLength: 4)
                            bookmarkButton
                            contentsButton
                        }
                        HStack(spacing: 8) {
                            if config.chapterEntry != .boundaryOnly {
                                previousChapterButton
                            }
                            jumpControl
                            if config.chapterEntry != .boundaryOnly {
                                nextChapterButton
                            }
                        }
                        HStack(spacing: 4) {
                            settingsButton
                            readAloudButton
                            searchButton
                            volumeCommentsButton
                            annotationsButton
                            Spacer(minLength: 2)
                            modeToggleButton
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.book.title)
                .font(.caption)
                .foregroundStyle(secondaryInk)
                .lineLimit(1)
            Text(state.chapter.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("prototype-chapter-title")
                .accessibilityValue(state.chapter.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var backButton: some View {
        iconButton(
            identifier: "prototype-back",
            systemName: "chevron.left",
            label: "返回"
        ) {
            showToast("返回（原型）")
        }
    }

    private var bookmarkButton: some View {
        iconButton(
            identifier: "prototype-bookmark",
            systemName: state.isBookmarked ? "bookmark.fill" : "bookmark",
            label: state.isBookmarked ? "取消书签" : "添加书签"
        ) {
            state.toggleBookmark()
        }
    }

    private var contentsButton: some View {
        iconButton(
            identifier: "prototype-contents",
            systemName: "list.bullet",
            label: "目录"
        ) {
            state.open(.contents)
        }
    }

    private var settingsButton: some View {
        Button {
            state.open(.settings)
        } label: {
            Text("Aa")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(LKSColor.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("阅读设置")
        .accessibilityIdentifier("prototype-settings")
    }

    private var readAloudButton: some View {
        iconButton(
            identifier: "prototype-read-aloud",
            systemName: "headphones",
            label: "听书"
        ) {
            state.open(.readAloud)
        }
    }

    private var searchButton: some View {
        iconButton(
            identifier: "prototype-search",
            systemName: "magnifyingglass",
            label: "搜索本书"
        ) {
            state.open(.search)
        }
    }

    private var volumeCommentsButton: some View {
        iconButton(
            identifier: "prototype-volume-comments",
            systemName: "bubble.left.and.bubble.right",
            label: "本卷评论"
        ) {
            state.open(.volumeComments)
        }
    }

    private var annotationsButton: some View {
        iconButton(
            identifier: "prototype-annotations",
            systemName: "highlighter",
            label: "笔记与书摘"
        ) {
            state.open(.annotations)
        }
    }

    private var modeToggleButton: some View {
        Button {
            state.switchMode()
        } label: {
            Text(state.mode == .paged ? "滚动" : "分页")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.mode == .paged ? "切换到滚动模式" : "切换到分页模式")
        .accessibilityIdentifier("prototype-mode-toggle")
    }

    private var previousChapterButton: some View {
        iconButton(
            identifier: "prototype-prev-chapter",
            systemName: "chevron.up",
            label: "上一章",
            disabled: !state.canGoPreviousChapter
        ) {
            state.previousChapter()
        }
    }

    private var nextChapterButton: some View {
        iconButton(
            identifier: "prototype-next-chapter",
            systemName: "chevron.down",
            label: "下一章",
            disabled: !state.canGoNextChapter
        ) {
            state.nextChapter()
        }
    }

    private func iconButton(
        identifier: String,
        systemName: String,
        label: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(disabled ? secondaryInk.opacity(0.5) : LKSColor.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var jumpControl: some View {
        switch config.jump {
        case .slider:
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(state.pageNumberText)
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(ink)
                        .accessibilityLabel("页码")
                        .accessibilityValue(state.pageNumberText)
                        .accessibilityIdentifier("prototype-page-label")
                    Spacer(minLength: 4)
                    Text("\(Int((state.chapterProgress * 100).rounded()))%")
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(secondaryInk)
                }
                Slider(
                    value: Binding(
                        get: { Double(state.pageIndex) },
                        set: { state.goToPage(Int($0.rounded())) }
                    ),
                    in: 0...Double(max(state.pageCount - 1, 1)),
                    step: 1
                )
                .tint(LKSColor.primary)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
                .accessibilityLabel("章内页码")
                .accessibilityValue(state.pageNumberText)
                .accessibilityIdentifier("prototype-jump-slider")
            }
        case .grid, .input:
            Button {
                state.open(config.jump == .grid ? .pageGrid : .pageInput)
            } label: {
                HStack(spacing: 8) {
                    Text(state.pageNumberText)
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(ink)
                    Spacer(minLength: 4)
                    Text("跳页")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LKSColor.primary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(LKSColor.primary)
                }
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("跳页")
            .accessibilityValue(state.pageNumberText)
            .accessibilityIdentifier("prototype-jump-control")
        }
    }

    private var selectionMenuOverlay: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                Text("划词菜单")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(secondaryInk)
                    .accessibilityIdentifier("prototype-selection-menu")
                Text("“清晨的光从窗沿慢慢移进来，落在书页边缘。”")
                    .font(.system(size: 14))
                    .foregroundStyle(ink)
                    .lineLimit(2)
                HStack(spacing: 4) {
                    selectionAction("高亮", icon: "highlighter", identifier: "prototype-selection-highlight") {
                        state.dismissSelectionMenu()
                        showToast("已高亮")
                    }
                    selectionAction("写笔记", icon: "square.and.pencil", identifier: "prototype-selection-note") {
                        state.dismissSelectionMenu()
                        state.open(.annotations)
                    }
                    selectionAction("查词典", icon: "book", identifier: "prototype-selection-dictionary") {
                        state.dismissSelectionMenu()
                        showToast("系统词典")
                    }
                    selectionAction("分享", icon: "square.and.arrow.up", identifier: "prototype-selection-share") {
                        state.dismissSelectionMenu()
                        showToast("分享摘录")
                    }
                    selectionAction("段评", icon: "text.bubble", identifier: "prototype-selection-paragraph-comment") {
                        state.dismissSelectionMenu()
                        state.open(.paragraphComments)
                    }
                }
            }
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(ink.opacity(0.12), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 92)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            state.dismissSelectionMenu()
        }
        .transition(.opacity)
    }

    private func selectionAction(
        _ title: String,
        icon: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var toastOverlay: some View {
        if let toast = state.toastMessage {
            Text(toast)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.78), in: Capsule())
                .accessibilityIdentifier("prototype-toast")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 116)
                .task(id: toast) {
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled, state.toastMessage == toast else { return }
                    state.toastMessage = nil
                }
        }
    }

    private func showToast(_ message: String) {
        state.toastMessage = message
    }

    @ViewBuilder
    private func sheetView(_ sheet: PrototypeSheet) -> some View {
        switch sheet {
        case .pageGrid:
            pageGridSheet
        case .pageInput:
            pageInputSheet
        default:
            mockSheet(sheet)
        }
    }

    private var pageGridSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("当前章节共 \(state.pageCount) 页")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4),
                    spacing: 12
                ) {
                    ForEach(0..<state.pageCount, id: \.self) { index in
                        Button {
                            pageDirection = index >= state.pageIndex ? .forward : .backward
                            state.goToPage(index)
                            state.closeSheet()
                        } label: {
                            Text("\(index + 1)")
                                .font(.system(size: 17, weight: index == state.pageIndex ? .bold : .regular))
                                .foregroundStyle(index == state.pageIndex ? Color.white : ink)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(
                                    index == state.pageIndex ? LKSColor.primary : Color.white.opacity(0.72),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("第 \(index + 1) 页")
                        .accessibilityIdentifier("prototype-page-grid-\(index + 1)")
                    }
                }
                .padding(.horizontal, 20)
                Button {
                    state.activeSheet = .pageInput
                } label: {
                    Text("输入页码")
                        .font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .tint(LKSColor.primary)
                .padding(.horizontal, 20)
                .accessibilityIdentifier("prototype-page-grid-input-fallback")
                Spacer(minLength: 0)
            }
            .padding(.top, 12)
            .navigationTitle("跳到本章页码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { state.closeSheet() }
                        .accessibilityIdentifier("prototype-sheet-done")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("prototype-page-grid-sheet")
    }

    private var pageInputSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("输入 1 到 \(state.pageCount) 之间的页码")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                PrototypeNumberField(
                    text: $state.pageInput,
                    identifier: "prototype-page-input"
                )
                .frame(height: 48)
                Text("确认后跳转到该页，关闭面板后继续阅读。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(20)
            .safeAreaInset(edge: .bottom) {
                Button {
                    if state.setPageFromInput() {
                        state.closeSheet()
                    }
                } label: {
                    Text("跳转")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .tint(LKSColor.primary)
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
                .accessibilityIdentifier("prototype-page-input-confirm")
            }
            .navigationTitle("输入页码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { state.closeSheet() }
                        .accessibilityIdentifier("prototype-sheet-cancel")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("prototype-page-input-sheet")
    }

    private func mockSheet(_ sheet: PrototypeSheet) -> some View {
        NavigationStack {
            Group {
                switch sheet {
                case .contents:
                    contentsSheet
                case .settings:
                    settingsSheet
                case .readAloud:
                    readAloudSheet
                case .search:
                    searchSheet
                case .volumeComments:
                    commentsSheet(title: "本卷评论", sample: "这一卷的节奏很稳，期待下一章。")
                case .paragraphComments:
                    commentsSheet(title: "段评", sample: "这一段的光线描写很有画面感。")
                case .annotations:
                    annotationsSheet
                case .pageGrid, .pageInput:
                    EmptyView()
                }
            }
            .navigationTitle(sheetTitle(sheet))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { state.closeSheet() }
                        .accessibilityIdentifier("prototype-sheet-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("prototype-sheet-\(sheet.rawValue)")
    }

    private func sheetTitle(_ sheet: PrototypeSheet) -> String {
        switch sheet {
        case .contents: "目录与书签"
        case .settings: "阅读设置"
        case .readAloud: "听书"
        case .search: "搜索本书"
        case .volumeComments: "本卷评论"
        case .paragraphComments: "段评"
        case .annotations: "笔记与书摘"
        case .pageGrid: "跳到本章页码"
        case .pageInput: "输入页码"
        }
    }

    private var contentsSheet: some View {
        List {
            Section("目录") {
                ForEach(Array(state.book.chapters.enumerated()), id: \.element.id) { index, chapter in
                    Button {
                        state.chapterIndex = index
                        state.pageIndex = 0
                        state.closeSheet()
                    } label: {
                        HStack {
                            Text(chapter.title)
                            Spacer()
                            if index == state.chapterIndex {
                                Text("在读")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(LKSColor.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("prototype-toc-chapter-\(chapter.id)")
                }
            }
            Section("书签") {
                if state.isBookmarked {
                    Button("\(state.chapter.title) · \(state.pageNumberText)") {
                        state.closeSheet()
                    }
                    .accessibilityIdentifier("prototype-toc-bookmark")
                } else {
                    Text("暂无书签")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var settingsSheet: some View {
        Form {
            Section("字体") {
                HStack {
                    Text("字号")
                    Slider(value: .constant(18), in: 14...24, step: 1)
                    Text("18")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Section("行距") {
                HStack {
                    Text("行高")
                    Slider(value: .constant(2.0), in: 1.2...2.2, step: 0.1)
                    Text("2.0")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Section("主题") {
                Picker("主题", selection: .constant(0)) {
                    Text("白色").tag(0)
                    Text("纸张").tag(1)
                    Text("灰色").tag(2)
                    Text("深色").tag(3)
                }
                .pickerStyle(.segmented)
            }
            Section("内容宽度") {
                Picker("内容宽度", selection: .constant(1)) {
                    Text("窄").tag(0)
                    Text("标准").tag(1)
                    Text("宽").tag(2)
                }
                .pickerStyle(.segmented)
            }
            Section {
                Toggle("繁体中文", isOn: .constant(false))
            } footer: {
                Text("仅影响显示，不修改缓存原文。")
            }
        }
    }

    private var readAloudSheet: some View {
        VStack(spacing: 20) {
            Text("当前章节")
                .font(.headline)
            HStack(spacing: 24) {
                Image(systemName: "backward.end.fill")
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(LKSColor.primary)
                    .accessibilityIdentifier("prototype-read-aloud-play")
                Image(systemName: "stop.circle")
            }
            HStack {
                Text("语速")
                Slider(value: .constant(0.48), in: 0.3...2.0)
                Text("0.48×")
                    .monospacedDigit()
            }
            Spacer()
        }
        .padding(24)
    }

    private var searchSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("搜索本书", text: .constant(""))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("prototype-search-field")
            Text("结果：第一章 · 第 1 页")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(20)
    }

    private func commentsSheet(title: String, sample: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            Text("读者A：\(sample)")
                .font(.subheadline)
            Text("读者B：同感，这一段很适合慢慢读。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var annotationsSheet: some View {
        List {
            Section("笔记与书摘") {
                Text("清晨的光从窗沿慢慢移进来，落在书页边缘。")
                Text("第一章 · 第 1 页")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
    }
}

private enum PageDirection {
    case forward
    case backward
}


private struct PrototypeNumberField: UIViewRepresentable {
    @Binding var text: String
    let identifier: String

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.borderStyle = .roundedRect
        field.keyboardType = .numberPad
        field.font = .preferredFont(forTextStyle: .body)
        field.contentVerticalAlignment = .center
        field.accessibilityIdentifier = identifier
        field.accessibilityLabel = "页码"
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if uiView.text != text {
            uiView.text = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject {
        var parent: PrototypeNumberField

        init(_ parent: PrototypeNumberField) {
            self.parent = parent
        }

        @objc func changed(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }
    }
}
