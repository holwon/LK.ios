import SwiftUI

struct ReaderContentsSheet: View {
    let viewModel: ReaderViewModel
    let onSelect: (Bookmark) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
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
                                    onSelect(bookmark)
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
                                            await viewModel.deleteBookmark(id: bookmark.id)
                                        }
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                                .contextMenu {
                                    Button(role: .destructive) {
                                        Task {
                                            await viewModel.deleteBookmark(id: bookmark.id)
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
    }

    private func bookmarkAccessibilityLabel(_ bookmark: Bookmark) -> String {
        var parts = [bookmark.chapterTitle]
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
                .foregroundStyle(FuyueColor.primary)
                .padding(.top, 3)

            VStack(alignment: .leading, spacing: 4) {
                Text(bookmark.chapterTitle)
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
