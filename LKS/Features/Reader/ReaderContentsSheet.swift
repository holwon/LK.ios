import SwiftUI

struct ReaderContentsSheet: View {
    let viewModel: ReaderViewModel
    let onSelectBookmark: (Bookmark) -> Void
    let onSelectChapter: (ChapterSummary) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppEnvironment.self) private var environment

    @State private var tab: Tab = .catalog

    enum Tab: Hashable {
        case catalog
        case bookmarks
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    Text("目录").tag(Tab.catalog)
                    Text("书签").tag(Tab.bookmarks)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .accessibilityIdentifier("reader-contents-picker")

                Group {
                    switch tab {
                    case .catalog:
                        catalogContent
                    case .bookmarks:
                        bookmarkContent
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("目录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .accessibilityIdentifier("reader-contents-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("reader-contents-sheet")
        .task {
            await viewModel.loadCatalog(api: environment.api)
        }
    }

    @ViewBuilder
    private var catalogContent: some View {
        switch viewModel.catalogState {
        case .idle, .loading:
            ProgressView("正在加载目录…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            ContentUnavailableView {
                Label("目录加载失败", systemImage: "exclamationmark.triangle")
            } description: {
                Text("请检查网络后重试")
            } actions: {
                Button("重试") {
                    Task {
                        await viewModel.retryCatalog(api: environment.api)
                    }
                }
                .accessibilityIdentifier("reader-catalog-retry")
            }
        case .loaded(let volumes):
            if volumes.allSatisfy({ $0.chapters.isEmpty }) {
                ContentUnavailableView("暂无目录", systemImage: "list.bullet")
            } else {
                catalogList(volumes)
            }
        }
    }

    private func catalogList(_ volumes: [Volume]) -> some View {
        ScrollViewReader { proxy in
            List {
                ForEach(volumes) { volume in
                    if !volume.chapters.isEmpty {
                        Section {
                            ForEach(volume.chapters) { chapter in
                                chapterRow(chapter)
                            }
                        } header: {
                            if !volume.title.isEmpty {
                                Text(volume.title)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .onAppear {
                if let currentChapterID = viewModel.currentChapterID {
                    proxy.scrollTo(currentChapterID, anchor: .center)
                }
            }
        }
    }

    private func chapterRow(_ chapter: ChapterSummary) -> some View {
        let isCurrent = chapter.id == viewModel.currentChapterID
        let title = chapterTitle(chapter)
        return Button {
            dismiss()
            onSelectChapter(chapter)
        } label: {
            HStack(spacing: 10) {
                Text(title)
                    .font(.body)
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .foregroundStyle(isCurrent ? LKSColor.primary : Color.primary)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(LKSColor.primary)
                } else if !chapter.access.isReadable {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("reader-toc-row-\(chapter.id)")
        .id(chapter.id)
    }

    private func chapterTitle(_ chapter: ChapterSummary) -> String {
        let trimmed = chapter.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "第 \(chapter.chapterNo) 章" : chapter.title
    }

    @ViewBuilder
    private var bookmarkContent: some View {
        if viewModel.bookmarks.isEmpty {
            ContentUnavailableView(
                "暂无书签",
                systemImage: "bookmark",
                description: Text("在阅读器中点击书签按钮添加")
            )
        } else {
            List {
                Section("书签") {
                    ForEach(viewModel.bookmarks) { bookmark in
                        Button {
                            dismiss()
                            onSelectBookmark(bookmark)
                        } label: {
                            row(bookmark)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(bookmarkAccessibilityLabel(bookmark))
                        .accessibilityHint("跳转到书签位置")
                        .accessibilityIdentifier("reader-bookmark-row-\(bookmark.id.uuidString)")
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                Task {
                                    await viewModel.deleteBookmark(
                                        id: bookmark.id,
                                        api: environment.api
                                    )
                                }
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                Task {
                                    await viewModel.deleteBookmark(
                                        id: bookmark.id,
                                        api: environment.api
                                    )
                                }
                            } label: {
                                Label("删除书签", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    private func bookmarkAccessibilityLabel(_ bookmark: Bookmark) -> String {
        var parts = [bookmark.displayTitle]
        if !bookmark.volumeTitle.isEmpty {
            parts.append(bookmark.volumeTitle)
        }
        parts.append("已读 \(Int(bookmark.progressPercent.rounded()))%")
        return parts.joined(separator: "，")
    }

    private func row(_ bookmark: Bookmark) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "bookmark.fill")
                .font(.footnote)
                .foregroundStyle(LKSColor.primary)
                .padding(.top, 3)

            VStack(alignment: .leading, spacing: 4) {
                Text(bookmark.displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if !bookmark.volumeTitle.isEmpty {
                        Text(bookmark.volumeTitle)
                        Text("·")
                    }
                    Text("\(Int(bookmark.progressPercent.rounded()))%")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

                Text(bookmark.createdAt, format: .dateTime.month().day().hour().minute())
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}
