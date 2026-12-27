import SwiftUI
import UIKit

struct BookDetailView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel: BookDetailViewModel
    @State private var isCoverViewerPresented = false
    @State private var coverImage: UIImage?
    @Namespace private var coverNamespace

    init(bookID: Int) {
        _viewModel = State(initialValue: BookDetailViewModel(bookID: bookID))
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
        .background(FuyueColor.surface)
        .accessibilityIdentifier("book-detail-screen")
        .navigationTitle("书籍详情")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(
                api: environment.api,
                libraryStore: environment.libraryStore,
                progressStore: environment.progressStore,
                isGuest: environment.isGuest
            )
        }
        .navigationDestination(item: $viewModel.readerTarget) { target in
            ReaderView(target: target)
                .environment(environment)
        }
        .navigationDestination(isPresented: $isCoverViewerPresented) {
            CoverViewerView(
                url: viewModel.book?.coverURL,
                title: displayTitle,
                initialImage: coverImage,
                transitionID: "book-cover",
                transitionNamespace: coverNamespace
            )
            .environment(environment)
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
        ScrollView {
            VStack(alignment: .leading, spacing: FuyueSpacing.xl) {
                header
                actionButtons
                summarySection
                alternateVersionsSection
                catalogSection
            }
            .padding(.horizontal, FuyueSpacing.screenMargin)
            .padding(.top, FuyueSpacing.lg)
            .padding(.bottom, 96)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: FuyueSpacing.md) {
            HStack(alignment: .top, spacing: FuyueSpacing.lg) {
                Button {
                    isCoverViewerPresented = true
                } label: {
                    BookCoverView(
                        url: viewModel.book?.coverURL,
                        onImageLoaded: { coverImage = $0 }
                    )
                    .frame(width: FuyueSize.detailCoverWidth)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                    .matchedTransitionSource(id: "book-cover", in: coverNamespace)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.book?.coverURL == nil)
                .accessibilityLabel("书籍封面")
                .accessibilityHint("轻点查看封面大图")
                .accessibilityIdentifier("book-detail-cover")

                VStack(alignment: .leading, spacing: FuyueSpacing.xs) {
                    Text(displayTitle)
                        .font(FuyueFont.sectionTitle)
                        .foregroundStyle(FuyueColor.onSurface)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(displayAuthor)
                        .font(FuyueFont.body)
                        .foregroundStyle(FuyueColor.primary)

                    if let illustrator = viewModel.book?.illustratorName, !illustrator.isEmpty {
                        Text("插画：\(illustrator)")
                            .font(FuyueFont.caption)
                            .foregroundStyle(FuyueColor.onSurfaceVariant)
                    }

                    Text(metaLine)
                        .font(FuyueFont.caption)
                        .foregroundStyle(FuyueColor.onSurfaceVariant)

                    if let rating = viewModel.book?.ratingScore {
                        HStack(spacing: FuyueSpacing.xs) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(FuyueColor.star)
                            Text(String(format: "%.1f", rating))
                                .font(FuyueFont.captionMedium)
                                .foregroundStyle(FuyueColor.onSurface)
                                .monospacedDigit()
                        }
                    }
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
                HStack(spacing: FuyueSpacing.sm) {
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
            .font(FuyueFont.caption)
            .foregroundStyle(FuyueColor.onSurface)
            .padding(.horizontal, FuyueSpacing.md)
            .frame(minHeight: 28)
            .background(FuyueColor.surfaceContainer, in: Capsule())
    }

    private var actionButtons: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: FuyueSpacing.md))
            : AnyLayout(HStackLayout(spacing: FuyueSpacing.md))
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
                            .tint(FuyueColor.onPrimary)
                    } else {
                        Text(viewModel.primaryActionTitle)
                    }
                }
            }
            .buttonStyle(FuyuePrimaryButtonStyle())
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
            .buttonStyle(FuyueOutlineButtonStyle())
            .disabled(viewModel.isUpdatingShelf)
            .accessibilityIdentifier("book-detail-shelf")
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        if let summary = viewModel.book?.summary, !summary.isEmpty {
            section(title: "简介") {
                Text(summary)
                    .font(FuyueFont.body)
                    .foregroundStyle(FuyueColor.onSurface)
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
                    HStack(alignment: .top, spacing: FuyueSpacing.md) {
                        ForEach(versions) { version in
                            NavigationLink(value: AppRoute.bookDetail(bookID: version.id)) {
                                VStack(alignment: .leading, spacing: FuyueSpacing.xs) {
                                    BookCoverView(url: version.coverURL)
                                        .frame(width: 88)
                                    Text(version.title.isEmpty ? "未命名版本" : version.title)
                                        .font(FuyueFont.caption)
                                        .foregroundStyle(FuyueColor.onSurface)
                                        .lineLimit(2)
                                        .frame(width: 88, alignment: .leading)
                                    Text(version.authorName)
                                        .font(FuyueFont.badge)
                                        .foregroundStyle(FuyueColor.onSurfaceVariant)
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
                VStack(spacing: FuyueSpacing.md) {
                    Text(catalogErrorMessage)
                        .font(FuyueFont.body)
                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retryCatalog(api: environment.api)
                        }
                    }
                    .buttonStyle(FuyueSecondaryButtonStyle())
                    .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, FuyueSpacing.md)
            } else if viewModel.sections.isEmpty {
                Text("暂无目录")
                    .font(FuyueFont.body)
                    .foregroundStyle(FuyueColor.onSurfaceVariant)
                    .padding(.vertical, FuyueSpacing.md)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.sections.enumerated()), id: \.element.id) { index, section in
                        volumeRow(section: section, index: index)
                        if viewModel.isExpanded(section.volumeID) {
                            chapterList(section: section, volumeIndex: index)
                        }
                        Rectangle()
                            .fill(FuyueColor.outlineVariant)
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
            HStack(spacing: FuyueSpacing.md) {
                VStack(alignment: .leading, spacing: FuyueSpacing.xs) {
                    Text(section.title.isEmpty ? "第 \(index + 1) 卷" : section.title)
                        .font(FuyueFont.headline)
                        .foregroundStyle(FuyueColor.onSurface)
                        .multilineTextAlignment(.leading)
                    Text("\(section.chapterCount) 章")
                        .font(FuyueFont.caption)
                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                }
                Spacer()
                if section.isLoadingChapters {
                    ProgressView()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FuyueColor.onSurfaceVariant)
                    .rotationEffect(.degrees(viewModel.isExpanded(section.volumeID) ? 90 : 0))
            }
            .padding(.vertical, FuyueSpacing.md)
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
                    HStack(alignment: .center, spacing: FuyueSpacing.sm) {
                        VStack(alignment: .leading, spacing: FuyueSpacing.xs) {
                            Text(chapter.title.isEmpty ? "第 \(chapter.chapterNo) 章" : chapter.title)
                                .font(FuyueFont.body)
                                .foregroundStyle(FuyueColor.onSurface)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: FuyueSpacing.sm) {
                                Text("\(chapter.wordCount) 字")
                                    .font(FuyueFont.badge)
                                    .foregroundStyle(FuyueColor.onSurfaceVariant)
                                if let lockLabel = chapter.access.lockLabel {
                                    Text(lockLabel)
                                        .font(FuyueFont.badge)
                                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                                }
                            }
                        }
                        Spacer()
                        if !chapter.access.isReadable {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(FuyueColor.onSurfaceVariant)
                        }
                    }
                    .padding(.leading, FuyueSpacing.md)
                    .padding(.vertical, FuyueSpacing.md)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chapter-row-\(volumeIndex)-\(chapterIndex)")
            }

            if section.isLoadingChapters {
                ProgressView()
                    .padding(.vertical, FuyueSpacing.md)
            }

            if let errorMessage = section.errorMessage {
                HStack(spacing: FuyueSpacing.sm) {
                    Text(errorMessage)
                        .font(FuyueFont.caption)
                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retryChapters(volumeID: section.volumeID, api: environment.api)
                        }
                    }
                    .font(FuyueFont.captionMedium)
                    .foregroundStyle(FuyueColor.primary)
                }
                .padding(.vertical, FuyueSpacing.sm)
            }

            if section.nextChapterPage != nil {
                Button("加载更多章节") {
                    Task {
                        await viewModel.loadMoreChapters(volumeID: section.volumeID, api: environment.api)
                    }
                }
                .font(FuyueFont.bodyMedium)
                .foregroundStyle(FuyueColor.primary)
                .padding(.vertical, FuyueSpacing.md)
            }
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(FuyueColor.outlineVariant)
                .frame(width: 1)
                .padding(.vertical, FuyueSpacing.sm)
        }
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: FuyueSpacing.md) {
            Rectangle()
                .fill(FuyueColor.outlineVariant)
                .frame(height: 0.5)
            Text(title)
                .font(FuyueFont.sectionTitle)
                .foregroundStyle(FuyueColor.onSurface)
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
