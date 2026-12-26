import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var viewModel: SearchViewModel
    @FocusState private var isSearchFocused: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    init(historyStore: SearchHistoryStore) {
        _viewModel = State(initialValue: SearchViewModel(historyStore: historyStore))
    }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            if let taxonomy = viewModel.taxonomy {
                filterBar(taxonomy)
            }
            Divider()
            content
        }
        .background(FuyueColor.background)
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadHistory()
            await viewModel.loadTaxonomy(api: environment.api)
        }
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.query },
            set: { viewModel.query = $0 }
        )
    }

    private var searchField: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.medium))
                    .foregroundStyle(FuyueColor.secondaryInk)

                TextField("搜索书名、作者或标签", text: queryBinding)
                    .font(.body)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($isSearchFocused)
                    .onSubmit {
                        Task {
                            await viewModel.submit(api: environment.api)
                        }
                    }
                    .accessibilityIdentifier("search-field")

                if !viewModel.query.isEmpty {
                    Button {
                        viewModel.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(FuyueColor.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除")
                }
            }
            .padding(.vertical, 12)

            Rectangle()
                .fill(isSearchFocused || contrast == .increased ? FuyueColor.ink : FuyueColor.hairline)
                .frame(height: isSearchFocused || contrast == .increased ? 2 : 1)
        }
        .padding(.horizontal, 20)
        .onChange(of: viewModel.query) { _, _ in
            viewModel.queryChanged(api: environment.api)
        }
    }

    private func filterBar(_ taxonomy: SearchTaxonomy) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !taxonomy.channels.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(
                            title: "全部频道",
                            selected: viewModel.selectedChannel == nil,
                            identifier: "filter-channel-all"
                        ) {
                            Task {
                                await viewModel.selectChannel(nil, api: environment.api)
                            }
                        }
                        ForEach(taxonomy.channels) { item in
                            filterChip(
                                title: item.name,
                                selected: viewModel.selectedChannel?.id == item.id,
                                identifier: "filter-channel-\(item.id)"
                            ) {
                                Task {
                                    await viewModel.selectChannel(item, api: environment.api)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            if !taxonomy.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(
                            title: "全部标签",
                            selected: viewModel.selectedTag == nil,
                            identifier: "filter-tag-all"
                        ) {
                            Task {
                                await viewModel.selectTag(nil, api: environment.api)
                            }
                        }
                        ForEach(taxonomy.tags) { item in
                            filterChip(
                                title: item.name,
                                selected: viewModel.selectedTag?.id == item.id,
                                identifier: "filter-tag-\(item.id)"
                            ) {
                                Task {
                                    await viewModel.selectTag(item, api: environment.api)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func filterChip(
        title: String,
        selected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        FilterChip(
            title: title,
            isSelected: selected,
            accessibilityLabel: "\(title)筛选",
            accessibilityIdentifier: identifier,
            action: action
        )
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isSearching && viewModel.books.isEmpty {
            ScrollView {
                SkeletonGrid()
                    .padding(16)
            }
        } else if let message = viewModel.errorMessage, viewModel.books.isEmpty {
            ErrorStateView(message: message) {
                Task {
                    await viewModel.retry(api: environment.api)
                }
            }
        } else if viewModel.isShowingNoResults {
            noResultsView
        } else if !viewModel.books.isEmpty {
            resultGrid
        } else {
            historyView
        }
    }

    private var resultGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                ForEach(viewModel.books) { book in
                    NavigationLink(value: BookRoute(bookID: book.id)) {
                        BookCardView(book: book)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        if book.id == viewModel.books.last?.id {
                            Task {
                                await viewModel.loadNextPage(api: environment.api)
                            }
                        }
                    }
                }
            }
            .padding(16)

            if let message = viewModel.errorMessage {
                VStack(spacing: 8) {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        Task {
                            await viewModel.retry(api: environment.api)
                        }
                    }
                }
                .padding(.vertical, 16)
            } else if viewModel.hasNext {
                ProgressView()
                    .padding(.vertical, 20)
                    .onAppear {
                        Task {
                            await viewModel.loadNextPage(api: environment.api)
                        }
                    }
            }
        }
    }

    private var noResultsView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("没有找到")
                .font(.headline)
            Text("换个关键词，或清除筛选条件后重试")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if viewModel.hasActiveFilters {
                Button("清除筛选") {
                    Task {
                        await viewModel.clearFilters(api: environment.api)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(FuyueColor.accent)
            } else {
                Button("清空搜索") {
                    viewModel.query = ""
                }
                .buttonStyle(.bordered)
                .tint(FuyueColor.accent)
            }
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var historyView: some View {
        ScrollView {
            if viewModel.history.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("搜索")
                        .font(.headline)
                    Text("输入书名、作者或标签开始搜索")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("搜索历史")
                            .font(.headline)
                        Spacer()
                        Button("清空") {
                            Task {
                                await viewModel.clearHistory()
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(FuyueColor.accent)
                    }
                    .padding(.bottom, 8)

                    ForEach(viewModel.history, id: \.self) { term in
                        HStack(spacing: 12) {
                            Button {
                                Task {
                                    await viewModel.selectHistory(term, api: environment.api)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundStyle(.secondary)
                                    Text(term)
                                        .foregroundStyle(.primary)
                                }
                                .font(.body)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("搜索 \(term)")
                            .accessibilityHint("重新搜索该关键词")

                            Spacer()

                            Button {
                                Task {
                                    await viewModel.deleteHistory(term)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(6)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("删除 \(term)")
                        }
                        .padding(.vertical, 8)

                        Divider()
                    }
                }
                .padding(16)
            }
        }
    }
}
