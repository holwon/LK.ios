import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel: SearchViewModel
    @FocusState private var isSearchFocused: Bool

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: FuyueSpacing.gridColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 3
        )
    }

    init(historyStore: SearchHistoryStore) {
        _viewModel = State(initialValue: SearchViewModel(historyStore: historyStore))
    }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            if let taxonomy = viewModel.taxonomy {
                filterBar(taxonomy)
            }
            content
        }
        .background(FuyueColor.surface)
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
        HStack(spacing: FuyueSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(FuyueColor.onSurfaceVariant)

            TextField("搜索书名、作者或标签", text: queryBinding)
                .font(FuyueFont.body)
                .foregroundStyle(FuyueColor.onSurface)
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
                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除")
            }
        }
        .padding(.horizontal, FuyueSpacing.lg)
        .frame(minHeight: FuyueSize.searchHeight)
        .background(FuyueColor.surfaceContainer, in: Capsule())
        .overlay {
            if contrast == .increased {
                Capsule().stroke(FuyueColor.onSurfaceVariant, lineWidth: 1)
            }
        }
        .padding(.horizontal, FuyueSpacing.screenMargin)
        .padding(.top, FuyueSpacing.sm)
        .onChange(of: viewModel.query) { _, _ in
            viewModel.queryChanged(api: environment.api)
        }
    }

    private func filterBar(_ taxonomy: SearchTaxonomy) -> some View {
        VStack(alignment: .leading, spacing: FuyueSpacing.sm) {
            if !taxonomy.channels.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: FuyueSpacing.sm) {
                        FilterChip(
                            title: "全部频道",
                            isSelected: viewModel.selectedChannel == nil,
                            accessibilityLabel: "全部频道筛选",
                            accessibilityIdentifier: "filter-channel-all"
                        ) {
                            Task {
                                await viewModel.selectChannel(nil, api: environment.api)
                            }
                        }
                        ForEach(taxonomy.channels) { item in
                            FilterChip(
                                title: item.name,
                                isSelected: viewModel.selectedChannel?.id == item.id,
                                accessibilityLabel: "\(item.name)筛选",
                                accessibilityIdentifier: "filter-channel-\(item.id)"
                            ) {
                                Task {
                                    await viewModel.selectChannel(item, api: environment.api)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, FuyueSpacing.screenMargin)
                }
            }

            if !taxonomy.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: FuyueSpacing.sm) {
                        FilterChip(
                            title: "全部标签",
                            isSelected: viewModel.selectedTag == nil,
                            accessibilityLabel: "全部标签筛选",
                            accessibilityIdentifier: "filter-tag-all"
                        ) {
                            Task {
                                await viewModel.selectTag(nil, api: environment.api)
                            }
                        }
                        ForEach(taxonomy.tags) { item in
                            FilterChip(
                                title: item.name,
                                isSelected: viewModel.selectedTag?.id == item.id,
                                accessibilityLabel: "\(item.name)筛选",
                                accessibilityIdentifier: "filter-tag-\(item.id)"
                            ) {
                                Task {
                                    await viewModel.selectTag(item, api: environment.api)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, FuyueSpacing.screenMargin)
                }
            }
        }
        .padding(.vertical, FuyueSpacing.md)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isSearching && viewModel.books.isEmpty {
            ScrollView {
                SkeletonGrid(columns: columns.count)
                    .padding(FuyueSpacing.screenMargin)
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
            LazyVGrid(columns: columns, alignment: .leading, spacing: FuyueSpacing.gridRow) {
                ForEach(viewModel.books) { book in
                    NavigationLink(value: AppRoute.bookDetail(bookID: book.id)) {
                        BookCardView(book: book)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("search-book-\(book.id)")
                    .onAppear {
                        if book.id == viewModel.books.last?.id {
                            Task {
                                await viewModel.loadNextPage(api: environment.api)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, FuyueSpacing.screenMargin)
            .padding(.bottom, 96)

            if let message = viewModel.errorMessage {
                VStack(spacing: FuyueSpacing.sm) {
                    Text(message)
                        .font(FuyueFont.caption)
                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retry(api: environment.api)
                        }
                    }
                    .font(FuyueFont.bodyMedium)
                    .foregroundStyle(FuyueColor.primary)
                }
                .padding(.vertical, FuyueSpacing.lg)
            } else if viewModel.hasNext {
                ProgressView()
                    .padding(.vertical, FuyueSpacing.xl)
                    .onAppear {
                        Task {
                            await viewModel.loadNextPage(api: environment.api)
                        }
                    }
            }
        }
    }

    private var noResultsView: some View {
        VStack(spacing: FuyueSpacing.md) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(FuyueColor.onSurfaceVariant)
            Text("没有找到")
                .font(FuyueFont.headline)
                .foregroundStyle(FuyueColor.onSurface)
            Text("换个关键词，或清除筛选条件后重试")
                .font(FuyueFont.body)
                .foregroundStyle(FuyueColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            if viewModel.hasActiveFilters {
                Button("清除筛选") {
                    Task {
                        await viewModel.clearFilters(api: environment.api)
                    }
                }
                .buttonStyle(FuyueSecondaryButtonStyle())
                .fixedSize()
            } else {
                Button("清空搜索") {
                    viewModel.query = ""
                }
                .buttonStyle(FuyueSecondaryButtonStyle())
                .fixedSize()
            }
            Spacer()
        }
        .padding(FuyueSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var historyView: some View {
        ScrollView {
            if viewModel.history.isEmpty {
                EmptyStateView(
                    title: "搜索",
                    message: "输入书名、作者或标签开始搜索",
                    systemImage: "magnifyingglass"
                )
                .frame(minHeight: 360)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("搜索历史")
                            .font(FuyueFont.headline)
                            .foregroundStyle(FuyueColor.onSurface)
                        Spacer()
                        Button("清空") {
                            Task {
                                await viewModel.clearHistory()
                            }
                        }
                        .font(FuyueFont.bodyMedium)
                        .foregroundStyle(FuyueColor.primary)
                    }
                    .padding(.horizontal, FuyueSpacing.screenMargin)
                    .padding(.vertical, FuyueSpacing.md)

                    ForEach(viewModel.history, id: \.self) { term in
                        HStack(spacing: FuyueSpacing.md) {
                            Button {
                                Task {
                                    await viewModel.selectHistory(term, api: environment.api)
                                }
                            } label: {
                                HStack(spacing: FuyueSpacing.md) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.system(size: 16))
                                        .foregroundStyle(FuyueColor.onSurfaceVariant)
                                    Text(term)
                                        .font(FuyueFont.body)
                                        .foregroundStyle(FuyueColor.onSurface)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("搜索 \(term)")
                            .accessibilityHint("重新搜索该关键词")

                            Button {
                                Task {
                                    await viewModel.deleteHistory(term)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(FuyueColor.onSurfaceVariant)
                                    .frame(width: FuyueSize.touchTarget, height: FuyueSize.touchTarget)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("删除 \(term)")
                        }
                        .padding(.leading, FuyueSpacing.screenMargin)
                        .frame(minHeight: 48)

                        Rectangle()
                            .fill(FuyueColor.outlineVariant)
                            .frame(height: 0.5)
                            .padding(.leading, FuyueSpacing.screenMargin)
                    }
                }
            }
        }
    }
}
