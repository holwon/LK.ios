import SwiftUI

struct ReaderContentsSheet: View {
    let viewModel: ReaderViewModel
    let onSelectBookmark: (Bookmark) -> Void
    let onSelectChapter: (ChapterSummary) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppEnvironment.self) private var environment

    @State private var tab: Tab = .catalog
    @State private var completedKeys: [String] = []
    @State private var visitedKeys: [String] = []
    @State private var expandedVolumeIDs: Set<Int> = []
    @State private var didInitializeExpansion = false
    @State private var didRequestInitialScroll = false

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
            let snapshot = await environment.readingActivityStore.snapshot()
            completedKeys = snapshot.completedChapters
            visitedKeys = snapshot.visitedChapters ?? []
            await viewModel.loadCatalog(api: environment.api)
            initializeExpansionIfNeeded()
            await backfillInferredReadChapters()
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
                        initializeExpansionIfNeeded()
                        await backfillInferredReadChapters()
                    }
                }
                .accessibilityIdentifier("reader-catalog-retry")
            }
        case .loaded(let volumes):
            if volumes.allSatisfy({ $0.chapters.isEmpty }) {
                ContentUnavailableView("暂无目录", systemImage: "list.bullet")
            } else {
                VStack(spacing: 0) {
                    progressHeader
                    Divider()
                    catalogList(volumes)
                }
            }
        }
    }

    private var progress: ReaderCatalogProgress {
        ReaderCatalogProgress(
            bookID: viewModel.bookID,
            currentChapterID: viewModel.currentChapterID,
            completedKeys: completedKeys,
            volumes: loadedVolumes,
            visitedKeys: visitedKeys
        )
    }

    private var loadedVolumes: [Volume] {
        if case .loaded(let volumes) = viewModel.catalogState {
            return volumes
        }
        return []
    }

    private func backfillInferredReadChapters() async {
        let inferred = progress.inferredReadChapterIDs
        guard !inferred.isEmpty else {
            return
        }
        await environment.readingActivityStore.markChaptersVisited(
            bookID: viewModel.bookID,
            chapterIDs: inferred
        )
        let snapshot = await environment.readingActivityStore.snapshot()
        visitedKeys = snapshot.visitedChapters ?? []
    }

    private var progressHeader: some View {
        let progress = progress
        return VStack(alignment: .leading, spacing: 8) {
            if let current = progress.currentChapter {
                Button {
                    dismiss()
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("继续阅读")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(chapterTitle(current))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LKSColor.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("继续阅读，\(chapterTitle(current))")
                .accessibilityIdentifier("reader-toc-continue")
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text("已读 \(progress.readChapterCount) / \(progress.totalChapterCount) 章")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    if let volumeTitle = progress.currentVolumeTitle, !volumeTitle.isEmpty {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text(volumeTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("\(progress.progressPercent)%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: progress.progressFraction)
                    .tint(LKSColor.primary)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("已读 \(progress.readChapterCount) / \(progress.totalChapterCount) 章")
            .accessibilityIdentifier("reader-toc-progress")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func catalogList(_ volumes: [Volume]) -> some View {
        ScrollViewReader { proxy in
            List {
                ForEach(volumes) { volume in
                    if !volume.chapters.isEmpty {
                        let summary = progress.summary(for: volume)
                        let isExpanded = isVolumeExpanded(volume)
                        Section {
                            if isExpanded {
                                ForEach(volume.chapters) { chapter in
                                    chapterRow(chapter)
                                }
                            }
                        } header: {
                            volumeHeader(volume, summary: summary, isExpanded: isExpanded)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .onChange(of: viewModel.catalogState, initial: true) { _, state in
                guard case .loaded = state else {
                    return
                }
                initializeExpansionIfNeeded()
                scrollToCurrentIfNeeded(proxy)
            }
            .onChange(of: expandedVolumeIDs) { _, _ in
                scrollToCurrentIfNeeded(proxy)
            }
        }
    }

    private func isVolumeExpanded(_ volume: Volume) -> Bool {
        expandedVolumeIDs.contains(volume.id)
    }

    private func initializeExpansionIfNeeded() {
        guard !didInitializeExpansion else {
            return
        }
        let volumes = loadedVolumes
        guard !volumes.isEmpty else {
            return
        }
        didInitializeExpansion = true
        let currentVolumeID = volumes.first { volume in
            volume.chapters.contains { $0.id == viewModel.currentChapterID }
        }?.id
        if let currentVolumeID {
            expandedVolumeIDs = [currentVolumeID]
        } else {
            expandedVolumeIDs = Set(volumes.map(\.id))
        }
    }

    private func toggleVolume(_ volumeID: Int) {
        if expandedVolumeIDs.contains(volumeID) {
            expandedVolumeIDs.remove(volumeID)
        } else {
            expandedVolumeIDs.insert(volumeID)
        }
    }

    private func scrollToCurrentIfNeeded(_ proxy: ScrollViewProxy) {
        guard !didRequestInitialScroll,
              let currentChapterID = viewModel.currentChapterID
        else {
            return
        }
        let volumes = loadedVolumes
        guard let currentVolume = volumes.first(where: { volume in
            volume.chapters.contains { $0.id == currentChapterID }
        }) else {
            return
        }
        guard expandedVolumeIDs.contains(currentVolume.id) else {
            return
        }
        didRequestInitialScroll = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(nil) {
                proxy.scrollTo(currentChapterID, anchor: .center)
            }
        }
    }

    private func volumeHeader(
        _ volume: Volume,
        summary: ReaderCatalogProgress.VolumeSummary,
        isExpanded: Bool
    ) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                toggleVolume(volume.id)
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 12)
                Text(volume.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .textCase(nil)
                Spacer(minLength: 0)
                if summary.readCount > 0 || summary.containsCurrentChapter {
                    Text("已读 \(summary.readCount)/\(summary.totalCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(volume.title)
        .accessibilityValue(
            "已读 \(summary.readCount)/\(summary.totalCount) 章，\(isExpanded ? "已展开" : "已折叠")"
        )
        .accessibilityIdentifier("reader-toc-volume-\(volume.id)")
    }

    private func chapterRow(_ chapter: ChapterSummary) -> some View {
        let state = progress.state(for: chapter)
        let title = chapterTitle(chapter)
        return Button {
            dismiss()
            onSelectChapter(chapter)
        } label: {
            HStack(spacing: 10) {
                Text(title)
                    .font(.body)
                    .fontWeight(state == .current ? .semibold : .regular)
                    .foregroundStyle(titleColor(for: state))
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                trailingMarker(for: state)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(accessibilityValue(for: state))
        .accessibilityIdentifier("reader-toc-row-\(chapter.id)")
        .id(chapter.id)
    }

    private func titleColor(for state: ReaderCatalogProgress.ChapterState) -> Color {
        switch state {
        case .current:
            return LKSColor.primary
        case .unread:
            return .primary
        case .read, .locked:
            return .secondary
        }
    }

    @ViewBuilder
    private func trailingMarker(for state: ReaderCatalogProgress.ChapterState) -> some View {
        switch state {
        case .current:
            Text("在读")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(LKSColor.primary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(LKSColor.primary.opacity(0.12), in: Capsule())
        case .read:
            Image(systemName: "checkmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        case .locked(let access):
            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let label = access.lockLabel {
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        case .unread:
            EmptyView()
        }
    }

    private func accessibilityValue(for state: ReaderCatalogProgress.ChapterState) -> String {
        switch state {
        case .current:
            return "在读"
        case .read:
            return "已读"
        case .locked(let access):
            if let label = access.lockLabel {
                return "已锁定，\(label)"
            }
            return "已锁定"
        case .unread:
            return "未读"
        }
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
