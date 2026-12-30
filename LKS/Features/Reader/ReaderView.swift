import SwiftUI

enum ReaderDisplayMode: String, CaseIterable, Sendable {
    case paged
    case scroll
}

struct ReaderView: View {
    let target: ReaderTarget
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ScaledMetric(relativeTo: .body) private var controlSize: CGFloat = 32
    @State private var viewModel: ReaderViewModel
    @State private var pagination = ReaderPaginationViewModel()
    @State private var displayMode: ReaderDisplayMode = .paged
    @State private var isChromeVisible = true
    @State private var isSettingsPresented = false
    @State private var pageSize: CGSize = .zero
    @State private var layoutAnchorOffset: Int?
    @State private var pendingEntry: ReaderChapterEntry = .start
    @State private var scrollPosition: Int?
    @State private var visibleAnchorOffset: Int?
    @State private var isContentsPresented = false
    @State private var isBookSearchPresented = false
    @State private var hitFlash: ReaderHitFlash?
    @State private var readAloud = ReadAloudController()
    @State private var isReadAloudPresented = false
    @State private var readAloudSentence: ReadAloudSentence?
    @State private var annotations: [Annotation] = []
    @State private var annotationSelection: AnnotationSelection?
    @State private var annotationEditor: Annotation?
    @State private var isAnnotationsPresented = false
    @State private var annotationFlash: UUID?
    @State private var shareCardContent: ShareCardContent?
    @State private var isVolumeCommentsPresented = false
    @State private var volumeComments: VolumeCommentsCoordinator
    @State private var toastMessage: String?
    @State private var isPageZoomed = false
    @State private var paragraphCommentTarget: ParagraphCommentTarget?
    @State private var deepLinkState: ReaderDeepLinkState
    @State private var timeTracker = ReadingTimeTracker()
    @State private var completionCandidateChapterID: Int?

    init(
        target: ReaderTarget,
        initialVolumeCommentsVolumeID: Int? = nil,
        initialParagraphNo: Int? = nil
    ) {
        self.target = target
        _viewModel = State(initialValue: ReaderViewModel(target: target))
        _volumeComments = State(initialValue: VolumeCommentsCoordinator(bookID: target.bookID))
        _deepLinkState = State(
            initialValue: ReaderDeepLinkState(
                volumeCommentsVolumeID: initialVolumeCommentsVolumeID,
                paragraphNo: initialParagraphNo
            )
        )
    }

    var body: some View {
        Group {
            switch displayMode {
            case .paged:
                pagedReader
            case .scroll:
                scrollReader
            }
        }
        .background(theme.backgroundColor.ignoresSafeArea())
        .environment(\.colorScheme, theme == .dark ? .dark : .light)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .background(ReaderNavigationPopGestureEnabler(isZoomed: isPageZoomed))
        .task {
            await viewModel.prepare(
                api: environment.api,
                settingsStore: environment.settingsStore,
                progressStore: environment.progressStore,
                bookmarkStore: environment.bookmarkStore,
                chapterCache: environment.chapterCache,
                libraryStore: environment.libraryStore,
                isLoggedIn: environment.session != nil
            )
            applyDeepLinkIfNeeded()
            startReadingTimeIfNeeded()
            Task {
                await reloadAnnotations()
            }
        }
        .onChange(of: viewModel.document) { _, newDocument in
            commitPendingChapterCompletion(excluding: newDocument?.id)
            scrollPosition = nil
            visibleAnchorOffset = nil
            layoutAnchorOffset = nil
            rebuildPagination()
            applyDeepLinkIfNeeded()
            startReadingTimeIfNeeded()
            if let newDocument {
                timeTracker.markChapterVisited(newDocument.id)
            }
            Task {
                await reloadAnnotations()
            }
        }
        .onChange(of: viewModel.previousChapterID) { _, _ in
            syncChapterNavigation()
        }
        .onChange(of: viewModel.nextChapterID) { _, _ in
            syncChapterNavigation()
        }
        .onChange(of: displayMode) { oldMode, newMode in
            isPageZoomed = false
            pauseReadAloudForManualInteraction()
            syncAnchorAcrossModeChange(from: oldMode, to: newMode)
        }
        .onChange(of: viewModel.settings) { _, _ in
            pauseReadAloudForManualInteraction()
            rebuildPagination()
            preserveScrollPositionAfterSettingsChange()
            timeTracker.registerInteraction()
        }
        .onChange(of: isChromeVisible) { _, visible in
            if !visible {
                isSettingsPresented = false
            }
        }
        .onChange(of: pagination.currentPageIndex) { _, _ in
            if readAloud.snapshot.state == .playing,
               let sentence = readAloud.snapshot.currentSentence,
               pagination.currentPage?.anchorRange.contains(sentence.anchorRange.lowerBound) != true {
                pauseReadAloudForManualInteraction()
            }
            scheduleProgressSave()
            timeTracker.registerInteraction()
        }
        .onChange(of: pagination.layoutVersion) { _, _ in
            scheduleProgressSave()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .background:
                timeTracker.pauseTracking()
                Task {
                    await timeTracker.settle()
                    await environment.progressStore.flush()
                    await environment.readingActivityStore.flush()
                }
            case .active:
                startReadingTimeIfNeeded()
            case .inactive:
                break
            @unknown default:
                break
            }
        }
        .onAppear {
            ReadAloudRemoteControlInstaller.install { [weak readAloud] in readAloud }
            timeTracker.configure(
                bookID: viewModel.bookID,
                bookTitle: viewModel.bookTitle,
                coverURL: target.coverURL
            )
            timeTracker.attach(store: environment.readingActivityStore)
            startReadingTimeIfNeeded()
        }
        .onDisappear {
            recordChapterCompletionOnLeave()
            readAloud.stop()
            timeTracker.stop()
            Task {
                await timeTracker.settle()
                await environment.progressStore.flush()
                await environment.readingActivityStore.flush()
            }
        }
        .sheet(isPresented: $isContentsPresented) {
            ReaderContentsSheet(
                viewModel: viewModel,
                onSelectBookmark: { bookmark in
                    isContentsPresented = false
                    jump(to: bookmark)
                },
                onSelectChapter: { chapter in
                    isContentsPresented = false
                    jump(to: chapter)
                }
            )
            .preferredColorScheme(theme == .dark ? .dark : .light)
        }
        .sheet(item: $shareCardContent) { content in
            ShareCardPreviewView(content: content, imageCache: environment.imageCache)
        }
        .sheet(item: $annotationEditor) { annotation in
            AnnotationEditorSheet(
                annotation: annotation,
                onSave: { note, color in
                    Task {
                        await saveAnnotation(annotation.withNote(note, color: color))
                    }
                },
                onDelete: {
                    Task {
                        await deleteAnnotation(id: annotation.id)
                    }
                },
                onShare: {
                    shareAnnotations([annotation])
                }
            )
        }
        .sheet(isPresented: $isAnnotationsPresented) {
            NavigationStack {
                AnnotationsView(bookID: viewModel.bookID, bookTitle: viewModel.bookTitle) { annotation in
                    isAnnotationsPresented = false
                    jump(to: annotation)
                }
            }
        }
        .sheet(isPresented: $isReadAloudPresented) {
            ReadAloudSheet(controller: readAloud) {
                readAloud.stop()
                readAloudSentence = nil
            }
        }
        .sheet(isPresented: $isBookSearchPresented) {
            BookSearchView(
                bookID: viewModel.bookID,
                api: environment.api,
                chapterCache: environment.chapterCache,
                currentChapterID: viewModel.currentChapterID,
                currentChapterTitle: viewModel.chapterTitle,
                currentDocument: viewModel.document,
                catalogProvider: {
                    async let chapterIDs = viewModel.catalogChapterIDs(api: environment.api)
                    async let titles = viewModel.chapterTitlesByID(api: environment.api)
                    return await (chapterIDs, titles)
                },
                onSelect: { hit in
                    jump(to: hit)
                }
            )
        }
        .sheet(item: $paragraphCommentTarget) { target in
            ParagraphCommentsSheet(
                target: target,
                api: environment.api,
                cache: environment.communityCache,
                imageCache: environment.imageCache,
                onCountChanged: { count in
                    viewModel.setParagraphCommentCount(count, for: target.locator.paragraphNo)
                },
                onLocatorUpdated: { locator in
                    viewModel.updateParagraphCommentLocator(locator)
                }
            )
        }
        .sheet(isPresented: $isVolumeCommentsPresented) {
            VolumeCommentsSheet(
                coordinator: volumeComments,
                api: environment.api,
                cache: environment.communityCache,
                imageCache: environment.imageCache
            )
        }
        .overlay(alignment: .bottom) {
            if let toastMessage {
                LKSToast(message: toastMessage, bottomPadding: 96)
                    .accessibilityIdentifier("reader-bookmark-toast")
                    .task(id: toastMessage) {
                        try? await Task.sleep(for: .seconds(1.6))
                        guard !Task.isCancelled else {
                            return
                        }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            self.toastMessage = nil
                        }
                    }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: toastMessage)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader-screen")
    }

    private var theme: ReaderTheme {
        viewModel.settings.theme
    }

    private var barControlSize: CGFloat {
        max(LKSSize.touchTarget, min(controlSize, 56))
    }

    private var usesCompactReaderControls: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var pageMetrics: ReaderPageMetrics {
        let padding = max(8, CGFloat(viewModel.settings.fontSize) * 0.5)
        return ReaderPageMetrics(top: padding, bottom: padding)
    }

    private func scrollViewport(in size: CGSize) -> CGRect {
        let width = min(size.width, AdaptiveLayoutMetrics.scrollReaderMaxWidth)
        let height = max(0, size.height - pageMetrics.top - pageMetrics.bottom)
        return CGRect(
            x: (size.width - width) / 2,
            y: pageMetrics.top,
            width: width,
            height: height
        )
    }

    private var pagedReader: some View {
        pagedContent
            .overlay(alignment: .top) { topChromeOverlay }
            .overlay(alignment: .bottom) { bottomChromeOverlay(isScrollMode: false) }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isChromeVisible)
    }

    private var scrollReader: some View {
        GeometryReader { proxy in
            let viewport = scrollViewport(in: proxy.size)
            ZStack(alignment: .topLeading) {
                if viewModel.phase == .loaded {
                    documentView
                        .frame(width: viewport.width, height: viewport.height)
                        .offset(x: viewport.minX, y: viewport.minY)
                        .onTapGesture(coordinateSpace: .local) { location in
                            handleScrollTap(
                                x: location.x + viewport.minX,
                                width: proxy.size.width
                            )
                        }
                } else {
                    content
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
                topChromeOverlay
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                bottomChromeOverlay(isScrollMode: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isChromeVisible)
    }

    @ViewBuilder
    private var topChromeOverlay: some View {
        if isChromeVisible || viewModel.isOfflineContent {
            VStack(spacing: 0) {
                if isChromeVisible {
                    topBar
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                }
                if viewModel.isOfflineContent {
                    offlineBanner
                }
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private func bottomChromeOverlay(isScrollMode: Bool) -> some View {
        VStack(spacing: 0) {
            if isChromeVisible, viewModel.phase == .loaded,
               isScrollMode || pagination.pageCount > 0 {
                if isSettingsPresented {
                    ReaderSettingsPanel(
                        settings: viewModel.settings,
                        theme: theme,
                        onChange: { newSettings in
                            viewModel.updateSettings(
                                newSettings,
                                store: environment.settingsStore,
                                api: environment.api,
                                isLoggedIn: environment.session != nil
                            )
                        },
                        onClose: {
                            isSettingsPresented = false
                        }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    bottomPanel(isScrollMode: isScrollMode)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            if readAloud.snapshot.isMiniBarVisible {
                readAloudMiniBar
            }
        }
    }

    private var readAloudMiniBar: some View {
        ReadAloudMiniBar(
            snapshot: readAloud.snapshot,
            onPlayPause: {
                if readAloud.snapshot.state == .playing {
                    readAloud.pause()
                } else {
                    readAloud.play()
                }
            },
            onStop: {
                readAloud.stop()
                readAloudSentence = nil
            },
            onExpand: {
                isReadAloudPresented = true
            }
        )
    }

    private var pagedContent: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Group {
                switch viewModel.phase {
                case .loaded:
                    if pagination.pageCount > 0 {
                        ReaderPagerView(
                            chapterID: pagination.chapterID ?? viewModel.currentChapterID ?? 0,
                            layoutVersion: pagination.layoutVersion,
                            pages: pagination.pages,
                            currentPageIndex: pagination.currentPageIndex,
                            settings: viewModel.settings,
                            theme: theme,
                            pageMetrics: pageMetrics,
                            canGoPreviousChapter: pagination.canGoPreviousChapter,
                            canGoNextChapter: pagination.canGoNextChapter,
                            imageCache: environment.imageCache,
                            paragraphs: viewModel.paragraphDescriptors,
                            hitFlash: hitFlash,
                            speechHighlight: readAloud.snapshot.currentSentence,
                            annotationHighlights: annotationHighlightsForCurrentPage,
                            isSpread: isSpreadLayout,
                            onParagraphComment: { paragraphNo in
                                openParagraphComments(paragraphNo: paragraphNo)
                            },
                            onAnnotationSelection: { range in
                                resolveAnnotationSelection(range: range)
                            },
                            onAnnotationAction: { selection, action in
                                handleAnnotationAction(selection, action)
                            },
                            onAnnotationTap: { id in
                                openAnnotation(id: id)
                            },
                            isZoomed: $isPageZoomed,
                            onPageChanged: { index in
                                layoutAnchorOffset = nil
                                pagination.goToPage(index)
                            },
                            onBoundary: handleBoundary,
                            onToggleChrome: toggleChrome
                        )
                    } else {
                        ProgressView("正在排版…")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                default:
                    content
                }
            }
            .onAppear {
                updatePageSize(size)
            }
            .onChange(of: size) { _, newValue in
                updatePageSize(newValue)
            }
            .onChange(of: horizontalSizeClass) { _, _ in
                preserveAnchorAcrossSizeChange()
            }
        }
    }

    private var topBar: some View {
        let bar: AnyView = {
            if usesCompactReaderControls {
                return AnyView(
                    HStack(spacing: 4) {
                        closeButton
                        chapterTitles
                        Spacer(minLength: 4)
                        bookmarkButton
                        contentsButton
                        settingsButton
                        compactMoreMenu
                    }
                )
            }
            return AnyView(
                HStack(spacing: 4) {
                    closeButton
                    chapterTitles
                    Spacer(minLength: 4)
                    bookmarkButton
                    contentsButton
                }
            )
        }()
        let paddedBar = bar
            .padding(.horizontal, 8)
            .padding(.vertical, 8)

        return GlassEffectContainer(spacing: 12) {
            AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: theme.backgroundColor) {
                paddedBar
            }
        }
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .accessibilityLabel("返回")
        .accessibilityIdentifier("reader-close-button")
    }

    private var chapterTitles: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(viewModel.bookTitle.isEmpty ? "阅读" : viewModel.bookTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(viewModel.chapterTitle.isEmpty ? "加载中…" : viewModel.chapterTitle)
                .font(LKSFont.chapterTitle)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("reader-chapter-title")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bookmarkButton: some View {
        Button {
            toggleBookmark()
        } label: {
            Image(systemName: isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .disabled(viewModel.phase != .loaded)
        .accessibilityLabel(isCurrentPageBookmarked ? "取消书签" : "添加书签")
        .accessibilityIdentifier("reader-bookmark-button")
    }

    private var contentsButton: some View {
        Button {
            isContentsPresented = true
        } label: {
            Image(systemName: "list.bullet")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .accessibilityLabel("目录")
        .accessibilityHint("查看目录与书签")
        .accessibilityIdentifier("reader-contents-button")
    }

    private var settingsButton: some View {
        Button {
            isSettingsPresented = true
        } label: {
            Text("Aa")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("阅读设置")
        .accessibilityIdentifier("reader-settings-button")
    }

    private var modeToggleButton: some View {
        Button {
            displayMode = displayMode == .paged ? .scroll : .paged
            isChromeVisible = true
        } label: {
            Text(displayMode == .paged ? "滚动" : "分页")
                .font(.footnote.weight(.medium))
                .frame(width: barControlSize, height: barControlSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(displayMode == .paged ? "切换到滚动模式" : "切换到分页模式")
        .accessibilityIdentifier("reader-mode-toggle")
    }

    private var previousChapterButton: some View {
        Button {
            pendingEntry = .start
            Task {
                await viewModel.goToPrevious(api: environment.api)
            }
        } label: {
            Image(systemName: "chevron.up")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .disabled(!viewModel.canGoPrevious)
        .accessibilityLabel("上一章")
        .accessibilityIdentifier("reader-prev-button")
    }

    private var nextChapterButton: some View {
        Button {
            pendingEntry = .start
            Task {
                await viewModel.goToNext(api: environment.api)
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .disabled(!viewModel.canGoNext)
        .accessibilityLabel("下一章")
        .accessibilityIdentifier("reader-next-button")
    }

    private var compactMoreMenu: some View {
        Menu {
            Button {
                isReadAloudPresented = true
            } label: {
                Label("听书", systemImage: "headphones")
            }
            .accessibilityIdentifier("reader-read-aloud-menu-item")

            Button {
                isAnnotationsPresented = true
            } label: {
                Label("笔记与书摘", systemImage: "highlighter")
            }
            .accessibilityIdentifier("reader-annotations-menu-item")

            Button {
                isBookSearchPresented = true
            } label: {
                Label("搜索", systemImage: "magnifyingglass")
            }
            .accessibilityIdentifier("reader-search-book-menu-item")

            Button {
                openVolumeComments()
            } label: {
                Label("本卷评论", systemImage: "bubble.left.and.bubble.right")
            }
            .disabled(viewModel.currentVolumeID == nil)
            .accessibilityIdentifier("reader-volume-comments-menu-item")

            Button {
                pendingEntry = .start
                Task {
                    await viewModel.goToPrevious(api: environment.api)
                }
            } label: {
                Label("上一章", systemImage: "chevron.up")
            }
            .disabled(!viewModel.canGoPrevious)

            Button {
                pendingEntry = .start
                Task {
                    await viewModel.goToNext(api: environment.api)
                }
            } label: {
                Label("下一章", systemImage: "chevron.down")
            }
            .disabled(!viewModel.canGoNext)

            Button {
                displayMode = displayMode == .paged ? .scroll : .paged
                isChromeVisible = true
            } label: {
                Label(
                    displayMode == .paged ? "切换到滚动模式" : "切换到分页模式",
                    systemImage: displayMode == .paged ? "text.justify" : "book.pages"
                )
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.body.weight(.semibold))
                .frame(width: barControlSize, height: barControlSize)
        }
        .accessibilityLabel("更多阅读操作")
        .accessibilityIdentifier("reader-more-menu")
    }

    private var readAloudButton: some View {
        Button {
            isReadAloudPresented = true
        } label: {
            Image(systemName: "headphones")
                .font(.body.weight(.semibold))
                .frame(
                    width: max(barControlSize, LKSSize.touchTarget),
                    height: max(barControlSize, LKSSize.touchTarget)
                )
        }
        .accessibilityLabel("听书")
        .accessibilityIdentifier("reader-read-aloud-button")
    }

    private var searchBookButton: some View {
        Button {
            isBookSearchPresented = true
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.semibold))
                .frame(
                    width: max(barControlSize, LKSSize.touchTarget),
                    height: max(barControlSize, LKSSize.touchTarget)
                )
        }
        .accessibilityLabel("搜索")
        .accessibilityIdentifier("reader-search-book-button")
    }

    private var volumeCommentsButton: some View {
        Button {
            openVolumeComments()
        } label: {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.body.weight(.semibold))
                .frame(
                    width: max(barControlSize, LKSSize.touchTarget),
                    height: max(barControlSize, LKSSize.touchTarget)
                )
        }
        .disabled(viewModel.currentVolumeID == nil)
        .accessibilityLabel("本卷评论")
        .accessibilityHint("查看当前分卷的评论")
        .accessibilityIdentifier("reader-volume-comments-button")
    }

    private var annotationsButton: some View {
        Button {
            isAnnotationsPresented = true
        } label: {
            Image(systemName: "highlighter")
                .font(.body.weight(.semibold))
                .frame(
                    width: max(barControlSize, LKSSize.touchTarget),
                    height: max(barControlSize, LKSSize.touchTarget)
                )
        }
        .accessibilityLabel("笔记与书摘")
        .accessibilityIdentifier("reader-annotations-button")
    }

    private func openVolumeComments() {
        guard let volumeID = viewModel.currentVolumeID else {
            return
        }
        volumeComments.selectVolume(volumeID)
        isVolumeCommentsPresented = true
    }

    private func bottomPanel(isScrollMode: Bool) -> some View {
        GlassEffectContainer(spacing: 12) {
            AdaptiveGlassPanel(cornerRadius: 22, fallbackColor: theme.backgroundColor) {
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        previousChapterButton
                        if isScrollMode {
                            scrollProgressLabel
                        } else {
                            pageJumpControl
                        }
                        nextChapterButton
                    }
                    if !usesCompactReaderControls {
                        HStack(spacing: 4) {
                            settingsButton
                            readAloudButton
                            searchBookButton
                            volumeCommentsButton
                            annotationsButton
                            Spacer(minLength: 2)
                            modeToggleButton
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }

    private var pageJumpControl: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(pagination.pageNumberText)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(theme.textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("页码")
                    .accessibilityValue(pagination.pageNumberText)
                    .accessibilityIdentifier("reader-page-label")
                Spacer(minLength: 4)
                Text("\(Int((pagination.progress * 100).rounded()))%")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("阅读进度")
                    .accessibilityValue("\(Int((pagination.progress * 100).rounded()))%")
            }
            Slider(
                value: Binding(
                    get: { pagination.sliderValue },
                    set: { value in
                        layoutAnchorOffset = nil
                        pagination.goToPage(Int(value.rounded()))
                    }
                ),
                in: pagination.sliderRange,
                step: 1
            )
            .tint(LKSColor.primary)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .disabled(pagination.pageCount <= 1)
            .accessibilityLabel("章内页码")
            .accessibilityValue(pagination.pageNumberText)
            .accessibilityIdentifier("reader-progress-slider")
        }
        .frame(maxWidth: .infinity)
    }

    private var scrollProgressLabel: some View {
        let percent = Int((scrollProgress * 100).rounded())
        return Text("本章进度 \(percent)%")
            .font(.footnote.monospacedDigit())
            .foregroundStyle(theme.textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("本章进度")
            .accessibilityValue("\(percent)%")
            .accessibilityIdentifier("reader-scroll-progress-label")
    }

    private var scrollProgress: Double {
        guard let document = viewModel.document else {
            return 0
        }
        if let anchor = document.anchor, anchor.charCount > 0,
           let offset = visibleAnchorOffset
            ?? scrollPosition.flatMap({ viewModel.anchorOffset(forBlockIndex: $0) }) {
            return Double(min(max(offset, 0), anchor.charCount)) / Double(anchor.charCount)
        }
        let count = document.blocks.count
        guard count > 1 else {
            return 0
        }
        let index = min(max(scrollPosition ?? 0, 0), count - 1)
        return Double(index) / Double(count - 1)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            ProgressView("正在加载…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ErrorStateView(message: message) {
                Task {
                    await viewModel.retry(api: environment.api)
                }
            }
        case .locked:
            lockedView
        case .loaded:
            documentView
        }
    }

    private var documentView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array((viewModel.document?.blocks ?? []).enumerated()), id: \.offset) { index, block in
                    blockView(block)
                        .id(index)
                }
                footer
            }
            .scrollTargetLayout()
            .padding(.horizontal, ReaderLayoutMetrics.horizontalInset(for: viewModel.settings.contentWidth))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .scrollPosition(id: $scrollPosition, anchor: .top)
        .accessibilityIdentifier("reader-scroll-view")
        .id(viewModel.currentChapterID)
        .onChange(of: scrollPosition) { _, newValue in
            guard let newValue else {
                return
            }
            visibleAnchorOffset = viewModel.anchorOffset(forBlockIndex: newValue)
            scheduleProgressSave()
            timeTracker.registerInteraction()
        }
        .task(id: viewModel.document?.id) {
            restoreScrollPositionIfNeeded()
        }
    }

    @ViewBuilder
    private func blockView(_ block: ReaderBlock) -> some View {
        switch block {
        case .paragraph(let paragraph):
            if !paragraph.text.isEmpty {
                ReaderScrollParagraphView(
                    paragraph: paragraph,
                    settings: viewModel.settings,
                    theme: theme,
                    commentCount: viewModel.paragraphCommentCount(for: paragraph.number),
                    highlightRanges: readAloudHighlightRanges(for: paragraph),
                    annotationHighlights: annotationHighlights(for: paragraph)
                ) {
                    openParagraphComments(paragraphNo: paragraph.number)
                }
            }
        case .image(let image):
            ReaderImageView(image: image, imageCache: environment.imageCache)
                .padding(.vertical, 8)
        }
    }


    private var footer: some View {
        VStack(spacing: 12) {
            Divider()
                .padding(.top, 24)
            if viewModel.canGoNext {
                Button {
                    pendingEntry = .start
                    markCurrentChapterAsFinished()
                    Task {
                        await viewModel.goToNext(api: environment.api)
                    }
                } label: {
                    Text("下一章")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(LKSColor.primary)
                .accessibilityIdentifier("reader-bottom-next")
            } else {
                Text("已是最后一章")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 16)
    }

    private var lockedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text(viewModel.chapterTitle.isEmpty ? "本章暂不可阅读" : viewModel.chapterTitle)
                .font(LKSFont.sectionTitle)
                .multilineTextAlignment(.center)

            if let lockLabel = viewModel.access.lockLabel {
                Text(lockLabel)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(LKSColor.star.opacity(0.15), in: Capsule())
                    .foregroundStyle(LKSColor.star)
            }

            Text(lockMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("去网页解锁") {
                openBookPage()
            }
            .buttonStyle(.borderedProminent)
            .tint(LKSColor.primary)
            .accessibilityIdentifier("reader-unlock-button")
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var lockMessage: String {
        switch viewModel.access {
        case .coin(let price, _):
            "本章需要 \(price) 轻币解锁。请前往网页版解锁后回到 App 阅读。"
        case .braveRequired:
            "本章需要完成勇者题后解锁。请前往网页版完成挑战后回到 App 阅读。"
        case .unknown:
            "本章暂不可阅读，请前往网页版查看。"
        case .publicAccess:
            "本章暂不可阅读。"
        }
    }

    private func openBookPage() {
        let bookID = viewModel.detail?.bookID ?? viewModel.bookID
        guard let url = URL(string: "https://www.lightnovel.fun/book/\(bookID)") else {
            return
        }
        openURL(url)
    }

    private var isSpreadLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var effectivePageSize: CGSize {
        guard pageSize.width > 1 else {
            return .zero
        }
        let width = isSpreadLayout
            ? AdaptiveLayoutMetrics.spreadPageWidth(for: pageSize.width)
            : pageSize.width
        return pageMetrics.layoutSize(for: CGSize(width: width, height: pageSize.height))
    }

    private func updatePageSize(_ size: CGSize) {
        guard size != pageSize else {
            return
        }
        pageSize = size
        rebuildPagination()
    }

    private func preserveAnchorAcrossSizeChange() {
        guard let anchor = pagination.currentPage?.anchorRange.lowerBound else {
            return
        }
        pendingEntry = .restore(anchorOffset: anchor, progressPercent: 0)
        rebuildPagination()
    }

    private func syncAnchorAcrossModeChange(from oldMode: ReaderDisplayMode, to newMode: ReaderDisplayMode) {
        switch (oldMode, newMode) {
        case (.paged, .scroll):
            guard let anchor = pagination.currentPage?.anchorRange.lowerBound else {
                return
            }
            visibleAnchorOffset = anchor
            if let index = viewModel.anchorMap?.blockIndex(forAnchorOffset: anchor) {
                scrollPosition = index
            }
        case (.scroll, .paged):
            if let offset = visibleAnchorOffset
                ?? scrollPosition.flatMap({ viewModel.anchorOffset(forBlockIndex: $0) }) {
                layoutAnchorOffset = offset
                pagination.goToAnchor(offset)
            }
        default:
            break
        }
    }

    private func rebuildPagination() {
        guard let document = viewModel.document,
              pageSize.width > 1,
              pageSize.height > 1 else {
            return
        }
        let pages = CoreTextPaginator(justifiesLines: true).paginate(
            document: document,
            settings: viewModel.settings,
            size: effectivePageSize
        )
        let entry: ReaderChapterEntry
        var anchorToKeep: Int?
        if pagination.chapterID == document.id {
            if let anchor = layoutAnchorOffset ?? pagination.currentPage?.anchorRange.lowerBound {
                entry = .restore(anchorOffset: anchor, progressPercent: 0)
                anchorToKeep = anchor
            } else {
                entry = .preserve
            }
        } else if let restore = viewModel.restoreEntry, restore.chapterID == document.id {
            entry = .restore(
                anchorOffset: restore.anchorOffset,
                progressPercent: restore.progressPercent
            )
            anchorToKeep = restore.anchorOffset
        } else {
            entry = pendingEntry
            if case .restore(let offset, _) = pendingEntry {
                anchorToKeep = offset
            }
        }
        pagination.configure(
            pages: pages,
            chapterID: document.id,
            canGoPreviousChapter: viewModel.canGoPrevious,
            canGoNextChapter: viewModel.canGoNext,
            entry: entry
        )
        layoutAnchorOffset = anchorToKeep
        pendingEntry = .start
    }

    private func syncChapterNavigation() {
        pagination.updateChapterNavigation(
            canGoPreviousChapter: viewModel.canGoPrevious,
            canGoNextChapter: viewModel.canGoNext
        )
    }

    private func handleBoundary(_ direction: ReaderChapterDirection) {
        pendingEntry = direction == .next ? .start : .end
        if direction == .next,
           pagination.pageCount > 0,
           pagination.currentPageIndex >= pagination.pageCount - 1 {
            markCurrentChapterAsFinished()
        }
        Task {
            switch direction {
            case .next:
                await viewModel.goToNext(api: environment.api)
            case .previous:
                await viewModel.goToPrevious(api: environment.api)
            }
        }
    }

    private func applyDeepLinkIfNeeded() {
        if let volumeID = deepLinkState.consumeVolumeComments() {
            volumeComments.selectVolume(volumeID)
            isVolumeCommentsPresented = true
        }
        guard viewModel.document != nil,
              let paragraphNo = deepLinkState.consumeParagraphNo()
        else {
            return
        }
        if let target = viewModel.paragraphCommentTarget(for: paragraphNo) {
            paragraphCommentTarget = target
        }
    }

    private func openParagraphComments(paragraphNo: Int) {
        guard let target = viewModel.paragraphCommentTarget(for: paragraphNo) else {
            return
        }
        paragraphCommentTarget = target
    }

    private func toggleChrome() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            isChromeVisible.toggle()
        }
        timeTracker.registerInteraction()
    }

    private func handleScrollTap(x: CGFloat, width: CGFloat) {
        guard viewModel.phase == .loaded,
              ReaderTapZone.zone(forX: x, width: width) == .toggleChrome else {
            return
        }
        toggleChrome()
    }

    private func startReadingTimeIfNeeded() {
        guard viewModel.phase == .loaded, scenePhase == .active else {
            return
        }
        timeTracker.configure(
            bookID: viewModel.bookID,
            bookTitle: viewModel.bookTitle,
            coverURL: target.coverURL
        )
        if timeTracker.isTracking {
            return
        }
        if timeTracker.state == .paused {
            timeTracker.resumeTracking()
        } else {
            timeTracker.startTracking()
        }
    }

    private func recordChapterCompletionOnLeave() {
        guard let chapterID = viewModel.currentChapterID else {
            return
        }
        switch displayMode {
        case .paged:
            guard pagination.pageCount > 0, pagination.currentPageIndex >= pagination.pageCount - 1 else {
                return
            }
        case .scroll:
            guard let count = viewModel.document?.blocks.count, count > 0 else {
                return
            }
            guard (scrollPosition ?? 0) >= count - 2 else {
                return
            }
        }
        timeTracker.markChapterCompleted(chapterID)
    }

    private func commitPendingChapterCompletion(excluding newChapterID: Int?) {
        guard let candidate = completionCandidateChapterID, candidate != newChapterID else {
            return
        }
        completionCandidateChapterID = nil
        timeTracker.markChapterCompleted(candidate)
    }

    private func markCurrentChapterAsFinished() {
        completionCandidateChapterID = viewModel.currentChapterID
    }

    private var currentLocation: ReaderLocation? {
        guard let document = viewModel.document else {
            return nil
        }
        switch displayMode {
        case .paged:
            guard let page = pagination.currentPage else {
                return nil
            }
            let percent = textPercent(offset: page.anchorRange.lowerBound, document: document)
                ?? pagination.progress * 100
            return ReaderLocation(
                anchorOffset: page.anchorRange.lowerBound,
                progressPercent: percent,
                anchorRange: page.anchorRange
            )
        case .scroll:
            let index = scrollPosition ?? 0
            guard let block = viewModel.anchorMap?.block(at: index) else {
                return nil
            }
            let percent = textPercent(offset: block.anchorRange.lowerBound, document: document) ?? 0
            return ReaderLocation(
                anchorOffset: block.anchorRange.lowerBound,
                progressPercent: percent,
                anchorRange: block.anchorRange
            )
        }
    }

    private var isCurrentPageBookmarked: Bool {
        guard let range = currentLocation?.anchorRange else {
            return false
        }
        return viewModel.bookmark(in: range) != nil
    }

    private func textPercent(offset: Int, document: ChapterDocument) -> Double? {
        guard let anchor = document.anchor, anchor.charCount > 0 else {
            return nil
        }
        let clamped = min(max(offset, 0), anchor.charCount)
        return Double(clamped) / Double(anchor.charCount) * 100
    }

    private func toggleBookmark() {
        guard let location = currentLocation else {
            return
        }
        if let existing = viewModel.bookmark(in: location.anchorRange) {
            Task {
                let removed = await viewModel.deleteBookmark(id: existing.id, api: environment.api)
                if removed {
                    showToast("已取消书签")
                } else if let error = viewModel.bookmarkSyncError {
                    showToast(error)
                }
            }
            return
        }
        Task {
            let added = await viewModel.addBookmark(
                anchorOffset: location.anchorOffset,
                progressPercent: location.progressPercent,
                api: environment.api,
                isLoggedIn: environment.session != nil
            )
            showToast(added ? "已添加书签" : "书签保存失败")
        }
    }

    private func showToast(_ message: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            toastMessage = message
        }
    }

    private func jump(to hit: BookSearchHit) {
        let keywordLength = max(0, hit.matchRange.upperBound - hit.matchRange.lowerBound)
        let flash = ReaderHitFlash(
            chapterID: hit.chapterID,
            anchorRange: hit.anchorOffset..<(hit.anchorOffset + keywordLength)
        )
        isChromeVisible = true
        showHitFlash(flash)
        navigateToAnchor(hit.anchorOffset, chapterID: hit.chapterID)
    }

    private func configureReadAloudForCurrentChapter() {
        guard let document = viewModel.document else {
            return
        }
        let sentences = ReadAloudSentenceParser.sentences(
            in: document,
            anchorMap: viewModel.anchorMap
        )
        readAloud.configure(
            bookTitle: viewModel.bookTitle,
            chapterTitle: document.title,
            sentences: sentences,
            startAt: currentLocation?.anchorOffset,
            onChapterFinished: { [weak readAloud] in
                Task { @MainActor in
                    guard let readAloud else { return }
                    if readAloud.settings.sleepTimer == .endOfChapter {
                        readAloud.handleEndOfChapterLimit()
                        return
                    }
                    await self.advanceReadAloudChapter()
                }
            },
            onSentenceChanged: { [weak readAloud] sentence in
                Task { @MainActor in
                    guard readAloud?.snapshot.state == .playing else { return }
                    self.followReadAloudSentence(sentence)
                }
            }
        )
        readAloudSentence = nil
    }

    private func advanceReadAloudChapter() async {
        guard viewModel.canGoNext else {
            readAloud.updateNotice("已是最后一章")
            return
        }
        guard let nextChapterID = viewModel.nextChapterID else {
            return
        }
        pendingEntry = .start
        await viewModel.loadChapter(chapterID: nextChapterID, api: environment.api)
        if viewModel.phase == .locked {
            readAloud.updateNotice("下一章暂不可读，请前往网页处理")
        }
    }

    private func followReadAloudSentence(_ sentence: ReadAloudSentence) {
        readAloudSentence = sentence
        switch displayMode {
        case .paged:
            layoutAnchorOffset = sentence.anchorRange.lowerBound
            pagination.goToAnchor(sentence.anchorRange.lowerBound)
        case .scroll:
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                scrollPosition = sentence.blockIndex
            }
            visibleAnchorOffset = sentence.anchorRange.lowerBound
        }
    }

    private func readAloudHighlightRanges(for paragraph: ParagraphBlock) -> [NSRange] {
        guard let sentence = readAloudSentence,
              sentence.paragraphNumber == paragraph.number,
              paragraph.anchorRange?.contains(sentence.anchorRange.lowerBound) == true
        else {
            return []
        }
        let base = paragraph.anchorRange!.lowerBound
        let localStart = max(0, sentence.anchorRange.lowerBound - base)
        let localEnd = min(paragraph.text.unicodeScalars.count, sentence.anchorRange.upperBound - base)
        guard localStart < localEnd,
              let startUTF16 = paragraph.text.utf16Offset(fromCodePoint: localStart),
              let endUTF16 = paragraph.text.utf16Offset(fromCodePoint: localEnd)
        else {
            return []
        }
        let display = ReaderDisplayText(
            source: paragraph.text,
            indentEm: paragraph.indentEm,
            traditionalChinese: viewModel.settings.traditionalChinese
        )
        let leading = display.indentScalarCount * 2
        return [NSRange(location: leading + startUTF16, length: endUTF16 - startUTF16)]
    }

    private func pauseReadAloudForManualInteraction() {
        guard readAloud.snapshot.state == .playing else {
            return
        }
        readAloud.pause()
    }

    private func reloadAnnotations() async {
        guard let records = try? await environment.annotationStore.annotations(bookID: viewModel.bookID) else {
            return
        }
        guard let document = viewModel.document else {
            annotations = records
            return
        }
        var resolved: [Annotation] = []
        for annotation in records where annotation.chapterID == document.id {
            let result = AnnotationAnchorResolver.resolve(annotation, in: document)
            let updated = annotation.orphaned == result.orphaned
                ? annotation
                : Annotation(
                    id: annotation.id,
                    bookID: annotation.bookID,
                    chapterID: annotation.chapterID,
                    volumeID: annotation.volumeID,
                    chapterTitle: annotation.chapterTitle,
                    bodyVersion: annotation.bodyVersion,
                    paragraphNo: annotation.paragraphNo,
                    paragraphHash: annotation.paragraphHash,
                    anchorCoordinate: annotation.anchorCoordinate,
                    anchorStart: annotation.anchorStart,
                    anchorEnd: annotation.anchorEnd,
                    paragraphStartUTF16: annotation.paragraphStartUTF16,
                    paragraphEndUTF16: annotation.paragraphEndUTF16,
                    quote: annotation.quote,
                    note: annotation.note,
                    color: annotation.color,
                    createdAt: annotation.createdAt,
                    updatedAt: annotation.updatedAt,
                    orphaned: result.orphaned
                )
            if updated.orphaned != annotation.orphaned {
                try? await environment.annotationStore.save(updated)
            }
            if !result.orphaned {
                resolved.append(updated)
            }
        }
        annotations = resolved + records.filter { $0.chapterID != document.id }
    }

    private var annotationHighlightsForCurrentPage: [AnnotationHighlight] {
        guard let document = viewModel.document, let page = pagination.currentPage else {
            return []
        }
        return annotations.compactMap { annotation in
            guard annotation.chapterID == document.id, !annotation.orphaned else {
                return nil
            }
            let result = AnnotationAnchorResolver.resolve(annotation, in: document)
            guard !result.orphaned else { return nil }
            guard page.anchorRange.overlaps(result.start..<result.end),
                  let range = annotationUTF16Range(
                      for: result.start..<result.end,
                      in: page,
                      settings: viewModel.settings
                  ) else {
                return nil
            }
            return AnnotationHighlight(id: annotation.id, range: range, color: annotation.color.uiBackground)
        }
    }

    private func annotationHighlights(for paragraph: ParagraphBlock) -> [(range: NSRange, color: UIColor)] {
        guard let document = viewModel.document, let base = paragraph.anchorRange?.lowerBound else {
            return []
        }
        return annotations.compactMap { annotation in
            guard annotation.chapterID == document.id, !annotation.orphaned else {
                return nil
            }
            let result = AnnotationAnchorResolver.resolve(annotation, in: document)
            guard result.start >= base, result.end <= (paragraph.anchorRange?.upperBound ?? base),
                  let start = paragraph.text.utf16Offset(fromCodePoint: result.start - base),
                  let end = paragraph.text.utf16Offset(fromCodePoint: result.end - base) else {
                return nil
            }
            let indent = ReaderDisplayText(
                source: paragraph.text,
                indentEm: paragraph.indentEm,
                traditionalChinese: viewModel.settings.traditionalChinese
            ).indentScalarCount * 2
            return (NSRange(location: indent + start, length: end - start), annotation.color.uiBackground)
        }
    }

    private func annotationUTF16Range(
        for anchorRange: Range<Int>,
        in page: ReaderPage,
        settings: ReaderSettings
    ) -> NSRange? {
        let lineRanges = ReaderTextPageView.lineUTF16Ranges(for: page)
        var start: Int?
        var end: Int?
        for (index, lineRange) in lineRanges.enumerated() {
            let line = page.lines[index]
            let lower = max(line.anchorRange.lowerBound, anchorRange.lowerBound)
            let upper = min(line.anchorRange.upperBound, anchorRange.upperBound)
            guard lower < upper else { continue }
            let localStart = min(max(lower - line.anchorRange.lowerBound, 0), line.text.unicodeScalars.count)
            let localEnd = min(max(upper - line.anchorRange.lowerBound, 0), line.text.unicodeScalars.count)
            guard let utf16Start = line.text.utf16Offset(fromCodePoint: localStart),
                  let utf16End = line.text.utf16Offset(fromCodePoint: localEnd) else { continue }
            let absoluteStart = lineRange.location + utf16Start
            let absoluteEnd = lineRange.location + utf16End
            if start == nil { start = absoluteStart }
            end = absoluteEnd
        }
        guard let start, let end, start < end else { return nil }
        return NSRange(location: start, length: end - start)
    }

    private func resolveAnnotationSelection(range: NSRange) -> AnnotationSelection? {
        guard let page = pagination.currentPage, let document = viewModel.document else {
            return nil
        }
        let controller = ReaderTextPageView(frame: .zero)
        controller.configure(
            page: page,
            settings: viewModel.settings,
            theme: theme,
            paragraphs: viewModel.paragraphDescriptors,
            pageMetrics: pageMetrics
        )
        return AnnotationSelectionResolver.resolve(
            range: range,
            in: controller.textView,
            page: page,
            paragraphs: viewModel.paragraphDescriptors,
            document: document,
            settings: viewModel.settings
        )
    }

    private func handleAnnotationAction(_ selection: AnnotationSelection, _ action: ReaderAnnotationAction) {
        guard let document = viewModel.document else {
            return
        }
        switch action {
        case .note:
            annotationEditor = Annotation(
                bookID: viewModel.bookID,
                chapterID: document.id,
                volumeID: document.volumeID,
                chapterTitle: document.title,
                bodyVersion: document.bodyVersion,
                paragraphNo: selection.paragraphNo,
                paragraphHash: selection.paragraphHash,
                anchorCoordinate: "reading-text-v1",
                anchorStart: selection.anchorStart,
                anchorEnd: selection.anchorEnd,
                paragraphStartUTF16: selection.paragraphStartUTF16,
                paragraphEndUTF16: selection.paragraphEndUTF16,
                quote: selection.quote,
                note: "",
                color: .yellow,
                createdAt: .now
            )
        case .dictionary:
            guard UIReferenceLibraryViewController.dictionaryHasDefinition(forTerm: selection.quote) else {
                showToast("系统词典暂无释义")
                return
            }
            let controller = UIReferenceLibraryViewController(term: selection.quote)
            presentDictionary(controller)
        case .shareExcerpt:
            let content = ShareCardContentBuilder.excerptCard(
                bookID: viewModel.bookID,
                bookTitle: viewModel.bookTitle,
                author: viewModel.authorName,
                excerpt: selection.quote,
                chapterTitle: document.title
            )
            shareCardContent = content
        }
    }

    private func presentDictionary(_ controller: UIReferenceLibraryViewController) {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }),
              let root = window.rootViewController else {
            return
        }
        root.present(controller, animated: true)
    }

    private func saveAnnotation(_ annotation: Annotation) async {
        do {
            try await environment.annotationStore.save(annotation)
            await reloadAnnotations()
            showToast("已保存笔记")
        } catch {
            showToast("保存失败")
        }
    }

    private func deleteAnnotation(id: UUID) async {
        do {
            try await environment.annotationStore.remove(id: id)
            await reloadAnnotations()
            showToast("已删除笔记")
        } catch {
            showToast("删除失败")
        }
    }

    private func openAnnotation(id: UUID) {
        guard let annotation = annotations.first(where: { $0.id == id }) else {
            return
        }
        annotationEditor = annotation
    }

    private func jump(to annotation: Annotation) {
        let flash = ReaderHitFlash(
            chapterID: annotation.chapterID,
            anchorRange: annotation.anchorStart..<annotation.anchorEnd
        )
        annotationFlash = annotation.id
        pauseReadAloudForManualInteraction()
        showHitFlash(flash)
        navigateToAnchor(annotation.anchorStart, chapterID: annotation.chapterID)
    }

    private func shareAnnotations(_ items: [Annotation]) {
        guard let first = items.first else { return }
        shareCardContent = ShareCardContentBuilder.excerptCard(
            bookID: first.bookID,
            bookTitle: viewModel.bookTitle,
            author: viewModel.authorName,
            excerpt: first.quote,
            chapterTitle: first.chapterTitle.isEmpty ? nil : first.chapterTitle
        )
    }

    private func showHitFlash(_ flash: ReaderHitFlash) {
        hitFlash = nil
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
            hitFlash = flash
        }
        Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, hitFlash == flash else {
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                hitFlash = nil
            }
        }
    }

    private func navigateToAnchor(_ anchorOffset: Int, chapterID: Int) {
        if viewModel.currentChapterID == chapterID, viewModel.document != nil {
            switch displayMode {
            case .paged:
                layoutAnchorOffset = anchorOffset
                pagination.goToAnchor(anchorOffset)
            case .scroll:
                if let index = viewModel.anchorMap?.blockIndex(forAnchorOffset: anchorOffset) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        scrollPosition = index
                    }
                    visibleAnchorOffset = anchorOffset
                }
            }
            return
        }
        let restore = ReaderRestoreEntry(
            chapterID: chapterID,
            anchorOffset: anchorOffset,
            progressPercent: 0
        )
        pendingEntry = .restore(anchorOffset: anchorOffset, progressPercent: 0)
        Task {
            await viewModel.loadChapter(
                chapterID: chapterID,
                api: environment.api,
                restore: restore
            )
        }
    }

    private func jump(to chapter: ChapterSummary) {
        if chapter.id == viewModel.currentChapterID, viewModel.document != nil {
            return
        }
        pauseReadAloudForManualInteraction()
        pendingEntry = .start
        Task {
            await viewModel.loadChapter(chapterID: chapter.id, api: environment.api)
        }
    }

    private func jump(to bookmark: Bookmark) {
        let restore = ReaderRestoreEntry(
            chapterID: bookmark.chapterID,
            anchorOffset: bookmark.absoluteTextOffset,
            progressPercent: bookmark.progressPercent
        )
        if viewModel.currentChapterID == bookmark.chapterID, viewModel.document != nil {
            switch displayMode {
            case .paged:
                layoutAnchorOffset = bookmark.absoluteTextOffset
                pagination.goToAnchor(bookmark.absoluteTextOffset)
            case .scroll:
                if let index = viewModel.anchorMap?.blockIndex(forAnchorOffset: bookmark.absoluteTextOffset) {
                    scrollPosition = index
                    visibleAnchorOffset = bookmark.absoluteTextOffset
                }
            }
            return
        }
        pendingEntry = .restore(
            anchorOffset: bookmark.absoluteTextOffset,
            progressPercent: bookmark.progressPercent
        )
        Task {
            await viewModel.loadChapter(
                chapterID: bookmark.chapterID,
                api: environment.api,
                restore: restore
            )
        }
    }

    private var offlineBanner: some View {
        HStack(spacing: 6) {
            Image(systemName: "wifi.slash")
            Text("离线内容")
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(theme.backgroundColor)
        .accessibilityIdentifier("reader-offline-banner")
    }

    private func scheduleProgressSave() {
        guard let document = viewModel.document else {
            return
        }
        let anchorOffset: Int?
        let percent: Double
        switch displayMode {
        case .paged:
            guard let page = pagination.currentPage else {
                return
            }
            anchorOffset = page.anchorRange.lowerBound
            percent = pagination.progress * 100
        case .scroll:
            let index = scrollPosition ?? 0
            anchorOffset = viewModel.anchorOffset(forBlockIndex: index)
            if let anchor = document.anchor, anchor.charCount > 0, let anchorOffset {
                percent = Double(anchorOffset) / Double(anchor.charCount) * 100
            } else {
                let count = max(document.blocks.count - 1, 1)
                percent = Double(index) / Double(count) * 100
            }
        }
        Task {
            await viewModel.saveProgress(
                anchorOffset: anchorOffset,
                progressPercent: percent,
                store: environment.progressStore,
                api: environment.api,
                isLoggedIn: environment.session != nil
            )
        }
    }

    private func restoreScrollPositionIfNeeded() {
        guard displayMode == .scroll, let document = viewModel.document else {
            return
        }
        let target: Int
        if let anchor = visibleAnchorOffset,
           let map = viewModel.anchorMap,
           let index = map.blockIndex(forAnchorOffset: anchor) {
            target = index
        } else if let restore = viewModel.restoreEntry, restore.chapterID == document.id {
            if let offset = restore.anchorOffset,
               let map = viewModel.anchorMap,
               let index = map.blockIndex(forAnchorOffset: offset) {
                target = index
            } else {
                target = blockIndex(forPercent: restore.progressPercent, count: document.blocks.count)
            }
        } else {
            return
        }
        Task { @MainActor in
            await Task.yield()
            scrollPosition = target
        }
    }

    private func preserveScrollPositionAfterSettingsChange() {
        guard displayMode == .scroll else {
            return
        }
        let anchor = visibleAnchorOffset
            ?? scrollPosition.flatMap { viewModel.anchorOffset(forBlockIndex: $0) }
        guard let anchor, let map = viewModel.anchorMap else {
            return
        }
        Task { @MainActor in
            await Task.yield()
            if let index = map.blockIndex(forAnchorOffset: anchor) {
                scrollPosition = index
            }
        }
    }

    private func blockIndex(forPercent percent: Double, count: Int) -> Int {
        guard count > 1 else {
            return 0
        }
        let clamped = percent.isFinite ? min(max(percent, 0), 100) : 0
        return min(Int((clamped / 100 * Double(count - 1)).rounded()), count - 1)
    }
}

private struct ReaderNavigationPopGestureEnabler: UIViewControllerRepresentable {
    let isZoomed: Bool

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.isZoomed = isZoomed
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isZoomed = isZoomed
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var isZoomed = false
        private weak var popGesture: UIGestureRecognizer?
        private weak var originalDelegate: UIGestureRecognizerDelegate?

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            configure()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            configure()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let popGesture, popGesture.delegate === self {
                popGesture.delegate = originalDelegate
            }
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            if let popGesture, popGesture.delegate !== self {
                configure()
            }
        }

        private func configure() {
            guard let navigationController,
                  let gesture = navigationController.interactivePopGestureRecognizer else {
                return
            }
            if popGesture !== gesture {
                popGesture = gesture
                originalDelegate = gesture.delegate
            }
            gesture.delegate = self
            gesture.isEnabled = true
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let navigationController, !isZoomed else {
                return false
            }
            return navigationController.viewControllers.count > 1
        }
    }
}

private struct ReaderLocation {
    let anchorOffset: Int
    let progressPercent: Double
    let anchorRange: Range<Int>
}

private struct ReaderImageView: View {
    let image: ImageBlock
    let imageCache: ImageCache?

    var body: some View {
        ZStack {
            placeholder
            CachedAsyncImage(url: imageURL, cache: imageCache)
        }
        .aspectRatio(aspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityLabel("插图，可双指缩放查看细节")
        .accessibilityHint("使用双指缩放或打开全屏查看细节")
        .onTapGesture(count: 2) {
            isFullScreenPresented = true
        }
        .contextMenu {
            Button("全屏查看") {
                isFullScreenPresented = true
            }
        }
        .fullScreenCover(isPresented: $isFullScreenPresented) {
            FullScreenImageView(url: imageURL)
        }
    }

    @State private var isFullScreenPresented = false

    private struct FullScreenImageView: View {
        let url: URL?
        @Environment(\.dismiss) private var dismiss
        @State private var scale: CGFloat = 1
        @GestureState private var gestureScale: CGFloat = 1
        @State private var offset: CGSize = .zero
        @GestureState private var gestureOffset: CGSize = .zero

        var body: some View {
            ZStack {
                Color.black.ignoresSafeArea()
                CachedAsyncImage(url: url, cache: nil, contentMode: .fit)
                    .scaleEffect(scale * gestureScale)
                    .offset(
                        x: offset.width + gestureOffset.width,
                        y: offset.height + gestureOffset.height
                    )
                    .gesture(
                        SimultaneousGesture(
                            MagnificationGesture()
                                .updating($gestureScale) { value, state, _ in
                                    state = value
                                }
                                .onEnded { value in
                                    scale = min(max(scale * value, 1), 6)
                                    if scale <= 1 { offset = .zero }
                                },
                            DragGesture()
                                .updating($gestureOffset) { value, state, _ in
                                    state = value.translation
                                }
                                .onEnded { value in
                                    offset = CGSize(
                                        width: offset.width + value.translation.width,
                                        height: offset.height + value.translation.height
                                    )
                                }
                        )
                    )
                    .onTapGesture(count: 2) {
                        scale = scale > 1 ? 1 : 2.5
                        if scale == 1 { offset = .zero }
                    }
            }
            .overlay(alignment: .topLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                }
                .padding(16)
                .accessibilityLabel("关闭全屏图片")
            }
        }
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(uiColor: .secondarySystemFill))
            Image(systemName: "photo")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
    }

    private var aspectRatio: CGFloat {
        let value = image.aspectRatio
        guard value.isFinite, value > 0.1 else {
            return 2.0 / 3.0
        }
        return CGFloat(value)
    }

    private var imageURL: URL? {
        let string = image.sourceURL.absoluteString.replacingOccurrences(of: "&amp;", with: "&")
        return URL(string: string)
    }
}

private extension ReaderTheme {
    var uiSpeechHighlightColor: UIColor {
        switch self {
        case .dark:
            return UIColor(red: 0.16, green: 0.27, blue: 0.46, alpha: 1)
        default:
            return UIColor(red: 0.91, green: 0.94, blue: 0.99, alpha: 1)
        }
    }
}

struct ReaderScrollParagraphView: View {
    let paragraph: ParagraphBlock
    let settings: ReaderSettings
    let theme: ReaderTheme
    let commentCount: Int
    var highlightRanges: [NSRange] = []
    var annotationHighlights: [(range: NSRange, color: UIColor)] = []
    let onBadgeTap: () -> Void

    var body: some View {
        Text(paragraph.attributedDisplayText(
            settings: settings,
            highlightUTF16Ranges: highlightRanges,
            highlightColor: theme.uiSpeechHighlightColor,
            annotationHighlights: annotationHighlights
        ))
            .font(.system(size: settings.fontSize))
            .lineSpacing(max(0, (settings.lineHeight - 1) * settings.fontSize))
            .foregroundStyle(theme.textColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottomTrailing) {
                if commentCount > 0 {
                    ParagraphBadgeButton(count: commentCount, paragraphNo: paragraph.number) {
                        onBadgeTap()
                    }
                    .alignmentGuide(.bottom) { $0[.top] + 10 }
                }
            }
            .padding(.top, paragraph.spacingBefore)
            .padding(.bottom, paragraph.spacingAfter)
            .textSelection(.enabled)
    }
}

private extension ReaderTheme {
    var backgroundColor: Color {
        switch self {
        case .white:
            .white
        case .paper:
            Color(red: 0.96, green: 0.93, blue: 0.86)
        case .gray:
            Color(red: 0.95, green: 0.95, blue: 0.96)
        case .dark:
            Color(red: 0.09, green: 0.09, blue: 0.10)
        }
    }

    var textColor: Color {
        switch self {
        case .white, .gray:
            Color(red: 0.12, green: 0.12, blue: 0.13)
        case .paper:
            Color(red: 0.20, green: 0.16, blue: 0.10)
        case .dark:
            Color(white: 0.90)
        }
    }
}

