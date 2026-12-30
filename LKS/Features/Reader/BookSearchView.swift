import SwiftUI

struct BookSearchView: View {
    let bookID: Int
    let api: any APIClient
    let chapterCache: ChapterCache?
    let currentChapterID: Int?
    let currentChapterTitle: String
    let currentDocument: ChapterDocument?
    let catalogProvider: () async -> (chapterIDs: [Int], titles: [Int: String])
    let onSelect: (BookSearchHit) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var model: BookSearchViewModel?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                scopePicker
                statusArea
                results
            }
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        model?.cancel()
                        dismiss()
                    }
                    .accessibilityIdentifier("book-search-cancel")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            guard model == nil else {
                return
            }
            let searchModel = BookSearchViewModel(
                bookID: bookID,
                chapterCache: chapterCache,
                currentChapterID: currentChapterID,
                currentChapterTitle: currentChapterTitle,
                currentDocument: currentDocument
            )
            searchModel.attach(api: api, catalogProvider: catalogProvider)
            model = searchModel
        }
    }

    private var searchBar: some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(LKSColor.onSurfaceVariant)
            TextField("输入关键词", text: Binding(
                get: { model?.keyword ?? "" },
                set: { model?.updateKeyword($0) }
            ))

            .onSubmit {
                model?.submitSearch()
            }
            .focused($isFieldFocused)
            .submitLabel(.search)
            .accessibilityIdentifier("book-search-field")
            if let model, !model.keyword.isEmpty {
                Button {
                    model.updateKeyword("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .accessibilityLabel("清空关键词")
                .accessibilityIdentifier("book-search-clear")
            }
        }
        .padding(.horizontal, LKSSpacing.md)
        .frame(height: LKSSize.searchHeight)
        .background(LKSColor.surfaceContainer, in: Capsule())
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.md)
    }

    private var scopePicker: some View {
        Picker(
            "搜索范围",
            selection: Binding(
                get: { model?.scope ?? .currentChapter },
                set: { model?.setScope($0) }
            )
        ) {
            Text("本章").tag(BookSearchScope.currentChapter)
            Text("全书").tag(BookSearchScope.wholeBook)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.sm)
        .accessibilityLabel("搜索范围")
        .accessibilityIdentifier("book-search-scope")
    }

    @ViewBuilder
    private var statusArea: some View {
        if let model {
            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                if !model.statusText.isEmpty {
                    Text(model.statusText)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LKSSpacing.screenMargin)
                }
                if let warning = model.warningText {
                    HStack {
                        Text(warning)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.star)
                        Spacer()
                        if model.result.failedCount > 0 {
                            Button("重试") {
                                model.retryFailed()
                            }
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.primary)
                            .accessibilityIdentifier("book-search-retry")
                        }
                    }
                    .padding(.horizontal, LKSSpacing.screenMargin)
                }
                if model.isSearching {
                    ProgressView()
                        .padding(.horizontal, LKSSpacing.screenMargin)
                }
            }
            .padding(.top, LKSSpacing.sm)
        }
    }

    @ViewBuilder
    private var results: some View {
        if let model {
            if model.hasResults {
                List {
                    ForEach(model.result.hitsByChapter) { group in
                        Section {
                            ForEach(group.hits, id:\.anchorOffset) { hit in
                                resultRow(hit)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        model.cancel()
                                        dismiss()
                                        onSelect(hit)
                                    }
                            }
                        } header: {
                            HStack {
                                Text(group.chapterTitle)
                                    .font(LKSFont.bodyMedium)
                                Spacer()
                                Text("\(group.hits.count) 处")
                                    .font(LKSFont.badge)
                                    .foregroundStyle(LKSColor.onSurfaceVariant)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            } else {
                ScrollView {
                    VStack {
                        EmptyStateView(
                            title: emptyTitle(model),
                            message: emptyMessage(model),
                            systemImage: "magnifyingglass"
                        )
                        .frame(minHeight: 320)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        isFieldFocused = false
                        model.submitSearch()
                    }
                    .accessibilityIdentifier("book-search-empty")
                }
            }
        } else {
            ProgressView("正在准备…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func emptyTitle(_ model: BookSearchViewModel) -> String {
        if model.trimmedKeyword.isEmpty {
            return model.scope == .currentChapter ? "搜索本章" : "搜索本书"
        }
        if model.isSearching {
            return "正在搜索"
        }
        if model.result.searchedCount == 0, model.result.failedCount > 0 {
            return "搜索失败"
        }
        return "没有结果"
    }

    private func emptyMessage(_ model: BookSearchViewModel) -> String {
        if model.trimmedKeyword.isEmpty {
            return model.scope == .currentChapter ? "输入关键词开始搜索本章" : "输入关键词开始搜索本书全文"
        }
        if model.isSearching {
            return model.scope == .currentChapter ? "正在检索本章，请稍候" : "正在跨章节检索，请稍候"
        }
        if model.result.searchedCount == 0, model.result.failedCount > 0 {
            return "章节加载失败，可点击重试"
        }
        if model.scope == .currentChapter {
            return "本章没有找到「\(model.trimmedKeyword)」，可切换到全书搜索"
        }
        return "没有找到「\(model.trimmedKeyword)」，换个关键词试试"
    }

    private func resultRow(_ hit: BookSearchHit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(highlightedSnippet(hit))
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(3)
            Text("第 \(hit.paragraphNo) 段")
                .font(LKSFont.badge)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(hit.chapterTitle)：\(hit.snippet)")
        .accessibilityHint("跳转到该位置")
        .accessibilityIdentifier("book-search-result-\(hit.chapterID)-\(hit.anchorOffset)")
    }

    private func highlightedSnippet(_ hit: BookSearchHit) -> AttributedString {
        let text = hit.snippet
        let chars = Array(text)
        let lower = min(max(hit.matchRange.lowerBound, 0), chars.count)
        let upper = min(max(hit.matchRange.upperBound, lower), chars.count)
        var result = AttributedString()
        if lower > 0 {
            result += AttributedString(String(chars[0..<lower]))
        }
        if upper > lower {
            var matched = AttributedString(String(chars[lower..<upper]))
            matched.backgroundColor = LKSColor.primaryContainer
            matched.foregroundColor = LKSColor.primary
            result += matched
        }
        if upper < chars.count {
            result += AttributedString(String(chars[upper...]))
        }
        return result
    }
}
