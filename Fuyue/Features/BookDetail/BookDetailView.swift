import SwiftUI

struct BookDetailView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel: BookDetailViewModel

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
                        await viewModel.retry(api: environment.api, libraryStore: environment.libraryStore)
                    }
                }
            case .loaded:
                content
            }
        }
        .background(FuyueColor.background)
        .navigationTitle("书籍详情")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(api: environment.api, libraryStore: environment.libraryStore)
        }
        .fullScreenCover(item: $viewModel.readerTarget, onDismiss: { viewModel.clearReaderTarget() }) { target in
            ReaderView(target: target)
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
            VStack(alignment: .leading, spacing: 24) {
                header
                actionButtons
                summarySection
                alternateVersionsSection
                catalogSection
            }
            .padding(16)
        }
        .accessibilityIdentifier("book-detail-screen")
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            BookCoverView(url: viewModel.book?.coverURL)
                .frame(width: 112)

            VStack(alignment: .leading, spacing: 6) {
                Text(displayTitle)
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)

                Text(displayAuthor)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let illustrator = viewModel.book?.illustratorName, !illustrator.isEmpty {
                    Text("插画：\(illustrator)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let rating = viewModel.book?.ratingScore {
                    Label(String(format: "%.1f", rating), systemImage: "star.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }

                Text(statsLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if viewModel.book?.isCompleted == true {
                    Text("已完结")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                tagsView
            }
        }
    }

    @ViewBuilder
    private var tagsView: some View {
        let tags = viewModel.book?.tags ?? []
        if !tags.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FuyueColor.groupedBackground, in: Capsule())
                }
            }
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button {
                Task {
                    await viewModel.startReading(api: environment.api)
                }
            } label: {
                Group {
                    if viewModel.isPreparingReader {
                        ProgressView()
                    } else {
                        Text(viewModel.primaryActionTitle)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(FuyueColor.accent)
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
                Label(viewModel.inShelf ? "已在书架" : "加入书架", systemImage: viewModel.inShelf ? "checkmark" : "plus")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isUpdatingShelf)
            .accessibilityIdentifier("book-detail-shelf")
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        if let summary = viewModel.book?.summary, !summary.isEmpty {
            section(title: "简介") {
                Text(summary)
                    .font(.body)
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
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(versions) { version in
                            NavigationLink(value: BookRoute(bookID: version.id)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    BookCoverView(url: version.coverURL)
                                        .frame(width: 88)
                                    Text(version.title.isEmpty ? "未命名版本" : version.title)
                                        .font(.footnote)
                                        .lineLimit(2)
                                        .frame(width: 88, alignment: .leading)
                                    Text(version.authorName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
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
                VStack(spacing: 10) {
                    Text(catalogErrorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        Task {
                            await viewModel.retryCatalog(api: environment.api)
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else if viewModel.sections.isEmpty {
                Text("暂无目录")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.sections.enumerated()), id: \.element.id) { index, section in
                        volumeRow(section: section, index: index)
                        if viewModel.isExpanded(section.volumeID) {
                            chapterList(section: section, volumeIndex: index)
                        }
                        Divider()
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
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(section.title.isEmpty ? "第 \(index + 1) 卷" : section.title)
                        .font(.headline)
                    Text("\(section.chapterCount) 章")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if section.isLoadingChapters {
                    ProgressView()
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(viewModel.isExpanded(section.volumeID) ? 90 : 0))
            }
            .padding(.vertical, 12)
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
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(chapter.title.isEmpty ? "第 \(chapter.chapterNo) 章" : chapter.title)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: 8) {
                                Text("\(chapter.wordCount) 字")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let lockLabel = chapter.access.lockLabel {
                                    Text(lockLabel)
                                        .font(.caption2)
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                        Spacer()
                        if !chapter.access.isReadable {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(.leading, 12)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chapter-row-\(volumeIndex)-\(chapterIndex)")
            }

            if section.isLoadingChapters {
                ProgressView()
                    .padding(.vertical, 12)
            }

            if let errorMessage = section.errorMessage {
                HStack(spacing: 8) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        Task {
                            await viewModel.retryChapters(volumeID: section.volumeID, api: environment.api)
                        }
                    }
                    .font(.caption)
                }
                .padding(.vertical, 8)
            }

            if section.nextChapterPage != nil {
                Button("加载更多章节") {
                    Task {
                        await viewModel.loadMoreChapters(volumeID: section.volumeID, api: environment.api)
                    }
                }
                .font(.footnote)
                .padding(.vertical, 10)
            }
        }
        .padding(.leading, 4)
        .background(FuyueColor.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(FuyueFont.sectionTitle)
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

    private var statsLine: String {
        let book = viewModel.book
        let words = book?.wordCount ?? 0
        let formattedWords: String
        if words >= 10000 {
            formattedWords = String(format: "%.1f 万字", Double(words) / 10000)
        } else {
            formattedWords = "\(words) 字"
        }
        return "\(formattedWords) · \(book?.volumeCount ?? 0) 卷 · \(book?.chapterCount ?? 0) 章"
    }
}
