import SwiftUI
import UIKit

struct BookDetailView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewModel: BookDetailViewModel
    @State private var commentsViewModel: BookCommentsViewModel
    @State private var ratingViewModel: RatingViewModel
    @State private var coverImage: UIImage?
    @State private var shareCardContent: ShareCardContent?
    @State private var didAutoOpenRatingList = false
    @Namespace private var coverNamespace
    private let ratingFocusCommentID: Int?

    init(bookID: Int, focusCommentID: Int? = nil, ratingFocusCommentID: Int? = nil) {
        self.ratingFocusCommentID = ratingFocusCommentID
        _viewModel = State(initialValue: BookDetailViewModel(bookID: bookID))
        _commentsViewModel = State(initialValue: BookCommentsViewModel(
            bookID: bookID,
            focusCommentID: ratingFocusCommentID == nil ? focusCommentID : nil
        ))
        _ratingViewModel = State(initialValue: RatingViewModel(
            bookID: bookID,
            focusCommentID: ratingFocusCommentID
        ))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        Group {
            switch viewModel.phase {
            case .idle, .loading:
                ProgressView("正在加载…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let message):
                ErrorStateView(message: message) {
                    Task {
                        await viewModel.retry(
                            api: environment.api,
                            libraryStore: environment.libraryStore,
                            progressStore: environment.progressStore,
                            isGuest: environment.isGuest
                        )
                    }
                }
            case .loaded:
                content
            }
        }
        .background(LKSColor.surface)
        .accessibilityIdentifier("book-detail-screen")
        .navigationTitle("书籍详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if let book = viewModel.book {
                        shareCardContent = ShareCardContentBuilder.bookCard(for: book)
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(viewModel.book == nil)
                .accessibilityLabel("分享")
                .accessibilityIdentifier("book-detail-share")
            }
        }
        .sheet(item: $shareCardContent) { content in
            ShareCardPreviewView(
                content: content,
                coverURL: viewModel.book?.coverURL,
                imageCache: environment.imageCache
            )
        }
        .task {
            await viewModel.loadIfNeeded(
                api: environment.api,
                libraryStore: environment.libraryStore,
                progressStore: environment.progressStore,
                isGuest: environment.isGuest
            )
        }
        .task {
            await commentsViewModel.loadIfNeeded(
                api: environment.api,
                cache: environment.communityCache
            )
        }
        .onChange(of: viewModel.readerTarget) { _, target in
            guard let target else {
                return
            }
            viewModel.readerTarget = nil
            router.push(.reader(target: target, volumeCommentsVolumeID: nil, paragraphNo: nil))
        }
        .alert("提示", isPresented: Binding(
            get: { viewModel.actionErrorMessage != nil },
            set: { if !$0 { viewModel.actionErrorMessage = nil } }
        )) {
            Button("好", role: .cancel) {
                viewModel.actionErrorMessage = nil
            }
        } message: {
            Text(viewModel.actionErrorMessage ?? "")
        }
    }

    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.xl) {
                    header
                    actionButtons
                    summarySection
                    alternateVersionsSection
                    catalogSection
                    ratingSection
                    commentsSection
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.top, LKSSpacing.lg)
                .padding(.bottom, 96)
            }
            .refreshable {
                await commentsViewModel.refresh(
                    api: environment.api,
                    cache: environment.communityCache
                )
                await ratingViewModel.refresh(
                    api: environment.api,
                    cache: environment.communityCache
                )
            }
            .onChange(of: commentsViewModel.scrollTargetCommentID) { _, commentID in
                scrollToComment(commentID, proxy: proxy)
            }
            .overlay(alignment: .bottom) {
                feedbackToast
            }
        }
    }

    private func scrollToComment(_ commentID: Int?, proxy: ScrollViewProxy) {
        guard let commentID else {
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else {
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                proxy.scrollTo("comment-\(commentID)", anchor: .top)
            }
        }
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let message = commentsViewModel.feedbackMessage ?? ratingViewModel.feedbackMessage {
            LKSToast(message: message)
                .accessibilityIdentifier("comments-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else {
                        return
                    }
                    commentsViewModel.clearFeedback()
                    ratingViewModel.clearFeedback()
                }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            HStack(alignment: .top, spacing: LKSSpacing.lg) {
                Button {
                    router.coverTransitionNamespace = coverNamespace
                    router.coverInitialImage = coverImage
                    router.push(.coverViewer(
                        url: viewModel.book?.coverURL,
                        title: displayTitle,
                        transitionID: "book-cover"
                    ))
                } label: {
                    BookCoverView(
                        url: viewModel.book?.coverURL,
                        onImageLoaded: { coverImage = $0 }
                    )
                    .frame(width: LKSSize.detailCoverWidth)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                    .matchedTransitionSource(id: "book-cover", in: coverNamespace)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.book?.coverURL == nil)
                .accessibilityLabel("书籍封面")
                .accessibilityHint("轻点查看封面大图")
                .accessibilityIdentifier("book-detail-cover")

                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                    Text(displayTitle)
                        .font(LKSFont.sectionTitle)
                        .foregroundStyle(LKSColor.onSurface)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(displayAuthor)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.primary)

                    if let illustrator = viewModel.book?.illustratorName, !illustrator.isEmpty {
                        Text("插画：\(illustrator)")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }

                    Text(metaLine)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)

                    RatingSummaryView(
                        summary: ratingViewModel.summary ?? viewModel.book?.ratingSummary,
                        compact: true,
                        accessibilityIdentifier: "book-detail-rating"
                    )
                }
            }

            tagsView
        }
    }

    @ViewBuilder
    private var tagsView: some View {
        let tags = viewModel.book?.tags ?? []
        if !tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LKSSpacing.sm) {
                    if viewModel.book?.isCompleted == true {
                        tagLabel("已完结")
                    }
                    ForEach(tags, id: \.self) { tag in
                        tagLabel(tag)
                    }
                }
            }
        }
    }

    private func tagLabel(_ text: String) -> some View {
        Text(text)
            .font(LKSFont.caption)
            .foregroundStyle(LKSColor.onSurface)
            .padding(.horizontal, LKSSpacing.md)
            .frame(minHeight: 28)
            .background(LKSColor.surfaceContainer, in: Capsule())
    }

    private var actionButtons: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: LKSSpacing.md))
            : AnyLayout(HStackLayout(spacing: LKSSpacing.md))
        return layout {
            Button {
                Task {
                    await viewModel.startReading(
                        api: environment.api,
                        progressStore: environment.progressStore,
                        isGuest: environment.isGuest
                    )
                }
            } label: {
                Group {
                    if viewModel.isPreparingReader {
                        ProgressView()
                            .tint(LKSColor.onPrimary)
                    } else {
                        Text(viewModel.primaryActionTitle)
                    }
                }
            }
            .buttonStyle(LKSPrimaryButtonStyle())
            .disabled(viewModel.isPreparingReader)
            .accessibilityIdentifier("book-detail-start-reading")

            Button {
                Task {
                    await viewModel.toggleShelf(
                        api: environment.api,
                        libraryStore: environment.libraryStore,
                        isGuest: environment.isGuest
                    )
                }
            } label: {
                Text(viewModel.inShelf ? "移出书架" : "加入书架")
            }
            .buttonStyle(LKSOutlineButtonStyle())
            .disabled(viewModel.isUpdatingShelf)
            .accessibilityIdentifier("book-detail-shelf")
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        if let summary = viewModel.book?.summary, !summary.isEmpty {
            section(title: "简介") {
                Text(summary)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var alternateVersionsSection: some View {
        let versions = viewModel.book?.alternateVersions ?? []
        if !versions.isEmpty {
            section(title: "其他版本") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: LKSSpacing.md) {
                        ForEach(versions) { version in
                            NavigationLink(value: AppRoute.bookDetail(bookID: version.id)) {
                                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                                    BookCoverView(url: version.coverURL)
                                        .frame(width: 88)
                                    Text(version.title.isEmpty ? "未命名版本" : version.title)
                                        .font(LKSFont.caption)
                                        .foregroundStyle(LKSColor.onSurface)
                                        .lineLimit(2)
                                        .frame(width: 88, alignment: .leading)
                                    Text(version.authorName)
                                        .font(LKSFont.badge)
                                        .foregroundStyle(LKSColor.onSurfaceVariant)
                                        .lineLimit(1)
                                        .frame(width: 88, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("alternate-version-\(version.id)")
                        }
                    }
                }
            }
        }
    }

    private var catalogSection: some View {
        section(title: "目录") {
            if let catalogErrorMessage = viewModel.catalogErrorMessage {
                VStack(spacing: LKSSpacing.md) {
                    Text(catalogErrorMessage)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retryCatalog(api: environment.api)
                        }
                    }
                    .buttonStyle(LKSSecondaryButtonStyle())
                    .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.md)
            } else if viewModel.sections.isEmpty {
                Text("暂无目录")
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .padding(.vertical, LKSSpacing.md)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.sections.enumerated()), id: \.element.id) { index, section in
                        volumeRow(section: section, index: index)
                        if viewModel.isExpanded(section.volumeID) {
                            chapterList(section: section, volumeIndex: index)
                        }
                        Rectangle()
                            .fill(LKSColor.outlineVariant)
                            .frame(height: 0.5)
                    }
                }
            }
        }
    }

    private func volumeRow(section: BookDetailViewModel.VolumeSection, index: Int) -> some View {
        Button {
            Task {
                await viewModel.toggleVolume(section.volumeID, api: environment.api)
            }
        } label: {
            HStack(spacing: LKSSpacing.md) {
                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                    Text(section.title.isEmpty ? "第 \(index + 1) 卷" : section.title)
                        .font(LKSFont.headline)
                        .foregroundStyle(LKSColor.onSurface)
                        .multilineTextAlignment(.leading)
                    Text("\(section.chapterCount) 章")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                Spacer()
                if section.isLoadingChapters {
                    ProgressView()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .rotationEffect(.degrees(viewModel.isExpanded(section.volumeID) ? 90 : 0))
            }
            .padding(.vertical, LKSSpacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("volume-row-\(index)")
    }

    private func chapterList(section: BookDetailViewModel.VolumeSection, volumeIndex: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(section.chapters.enumerated()), id: \.element.id) { chapterIndex, chapter in
                Button {
                    viewModel.openChapter(chapter)
                } label: {
                    HStack(alignment: .center, spacing: LKSSpacing.sm) {
                        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                            Text(chapter.title.isEmpty ? "第 \(chapter.chapterNo) 章" : chapter.title)
                                .font(LKSFont.body)
                                .foregroundStyle(LKSColor.onSurface)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: LKSSpacing.sm) {
                                Text("\(chapter.wordCount) 字")
                                    .font(LKSFont.badge)
                                    .foregroundStyle(LKSColor.onSurfaceVariant)
                                if let lockLabel = chapter.access.lockLabel {
                                    Text(lockLabel)
                                        .font(LKSFont.badge)
                                        .foregroundStyle(LKSColor.onSurfaceVariant)
                                }
                            }
                        }
                        Spacer()
                        if !chapter.access.isReadable {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                        }
                    }
                    .padding(.leading, LKSSpacing.md)
                    .padding(.vertical, LKSSpacing.md)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chapter-row-\(volumeIndex)-\(chapterIndex)")
            }

            if section.isLoadingChapters {
                ProgressView()
                    .padding(.vertical, LKSSpacing.md)
            }

            if let errorMessage = section.errorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(errorMessage)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retryChapters(volumeID: section.volumeID, api: environment.api)
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                }
                .padding(.vertical, LKSSpacing.sm)
            }

            if section.nextChapterPage != nil {
                Button("加载更多章节") {
                    Task {
                        await viewModel.loadMoreChapters(volumeID: section.volumeID, api: environment.api)
                    }
                }
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.primary)
                .padding(.vertical, LKSSpacing.md)
            }
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(width: 1)
                .padding(.vertical, LKSSpacing.sm)
        }
    }

    private var ratingSection: some View {
        section(title: "评分", accessibilityIdentifier: "book-rating-section") {
            RatingSectionView(
                viewModel: ratingViewModel,
                initialSummary: viewModel.book?.ratingSummary,
                isGuest: environment.isGuest,
                api: environment.api,
                cache: environment.communityCache,
                imageCache: environment.imageCache,
                bookTitle: viewModel.book?.title
            )
            .onAppear {
                guard ratingFocusCommentID != nil,
                      !didAutoOpenRatingList,
                      ratingViewModel.sheetRoute == nil
                else {
                    return
                }
                didAutoOpenRatingList = true
                ratingViewModel.openRatingList()
            }
        }
    }

    private var commentsSection: some View {
        section(title: "作品评论", accessibilityIdentifier: "book-comments-section") {
            BookCommentsView(
                viewModel: commentsViewModel,
                isGuest: environment.isGuest,
                api: environment.api,
                cache: environment.communityCache,
                imageCache: environment.imageCache
            )
        }
    }

    private func section<Content: View>(
        title: String,
        accessibilityIdentifier: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
            Text(title)
                .font(LKSFont.sectionTitle)
                .foregroundStyle(LKSColor.onSurface)
                .accessibilityIdentifier(accessibilityIdentifier ?? title)
            content()
        }
    }

    private var displayTitle: String {
        let title = viewModel.book?.title ?? ""
        return title.isEmpty ? "未命名书籍" : title
    }

    private var displayAuthor: String {
        let author = viewModel.book?.authorName ?? ""
        return author.isEmpty ? "未知作者" : author
    }

    private var metaLine: String {
        let book = viewModel.book
        let words = book?.wordCount ?? 0
        let wordText = words >= 10000
            ? String(format: "%.1f 万字", Double(words) / 10000)
            : "\(words) 字"
        return "\(wordText) · \(book?.volumeCount ?? 0) 卷 · \(book?.chapterCount ?? 0) 章"
    }
}
