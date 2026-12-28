import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel: SearchViewModel
    @FocusState private var isSearchFocused: Bool

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(minimum: AdaptiveLayoutMetrics.minimumCoverWidth), spacing: LKSSpacing.gridColumn),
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
        .background(LKSColor.surface)
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadHistory()
            await viewModel.loadTaxonomy(api: environment.api)
            await viewModel.loadHotSearchIfNeeded(api: environment.api)
        }
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.query },
            set: { viewModel.query = $0 }
        )
    }

    private var searchField: some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)

            TextField("搜索书名、作者或标签", text: queryBinding)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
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
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除")
            }
        }
        .padding(.horizontal, LKSSpacing.lg)
        .frame(minHeight: LKSSize.searchHeight)
        .background(LKSColor.surfaceContainer, in: Capsule())
        .overlay {
            if contrast == .increased {
                Capsule().stroke(LKSColor.onSurfaceVariant, lineWidth: 1)
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.sm)
        .onChange(of: viewModel.query) { _, _ in
            viewModel.queryChanged(api: environment.api)
        }
    }

    private func filterBar(_ taxonomy: SearchTaxonomy) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            if !taxonomy.channels.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: LKSSpacing.sm) {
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
                    .padding(.horizontal, LKSSpacing.screenMargin)
                }
            }

            if !taxonomy.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: LKSSpacing.sm) {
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
                    .padding(.horizontal, LKSSpacing.screenMargin)
                }
            }
        }
        .padding(.vertical, LKSSpacing.md)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isSearching && viewModel.books.isEmpty {
            ScrollView {
                SkeletonGrid(columns: columns.count)
                    .padding(LKSSpacing.screenMargin)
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
            idleContent
        }
    }

    private var resultGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.gridRow) {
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
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.bottom, 96)

            if let message = viewModel.errorMessage {
                VStack(spacing: LKSSpacing.sm) {
                    Text(message)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.retry(api: environment.api)
                        }
                    }
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.primary)
                }
                .padding(.vertical, LKSSpacing.lg)
            } else if viewModel.hasNext {
                ProgressView()
                    .padding(.vertical, LKSSpacing.xl)
                    .onAppear {
                        Task {
                            await viewModel.loadNextPage(api: environment.api)
                        }
                    }
            }
        }
    }

    private var noResultsView: some View {
        VStack(spacing: LKSSpacing.md) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text("没有找到")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("换个关键词，或清除筛选条件后重试")
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            if viewModel.hasActiveFilters {
                Button("清除筛选") {
                    Task {
                        await viewModel.clearFilters(api: environment.api)
                    }
                }
                .buttonStyle(LKSSecondaryButtonStyle())
                .fixedSize()
            } else {
                Button("清空搜索") {
                    viewModel.query = ""
                }
                .buttonStyle(LKSSecondaryButtonStyle())
                .fixedSize()
            }
            Spacer()
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var idleContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if viewModel.hasHotSearches {
                    hotSearchSection
                }
                historySection
            }
        }
        .refreshable {
            await viewModel.refreshHotSearch(api: environment.api)
        }
    }

    private var hotSearchSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("热搜榜")
                    .font(LKSFont.headline)
                    .foregroundStyle(LKSColor.onSurface)
                Spacer()
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, LKSSpacing.md)
            .padding(.bottom, LKSSpacing.sm)

            ForEach(Array(viewModel.hotSearches.enumerated()), id: \.offset) { index, item in
                Button {
                    Task {
                        await viewModel.selectHistory(item.title, api: environment.api)
                    }
                } label: {
                    HStack(spacing: LKSSpacing.md) {
                        Text("\(index + 1)")
                            .font(LKSFont.captionMedium)
                            .monospacedDigit()
                            .foregroundStyle(index < 3 ? LKSColor.error : LKSColor.onSurfaceVariant)
                            .frame(width: 20, alignment: .leading)
                        Text(item.title)
                            .font(LKSFont.body)
                            .foregroundStyle(LKSColor.onSurface)
                            .lineLimit(1)
                        if let badge = item.badge, !badge.isEmpty {
                            Text(badge)
                                .font(LKSFont.badge)
                                .foregroundStyle(LKSColor.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(LKSColor.primaryContainer, in: Capsule())
                        }
                        Spacer()
                        Image(systemName: "arrow.up.left")
                            .font(.system(size: 13))
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    .padding(.leading, LKSSpacing.screenMargin)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("热搜 \(item.title)")
                .accessibilityHint("用该关键词搜索")
                .accessibilityIdentifier("hot-search-\(index)")

                Rectangle()
                    .fill(LKSColor.outlineVariant)
                    .frame(height: 0.5)
                    .padding(.leading, LKSSpacing.screenMargin)
            }
            .padding(.bottom, LKSSpacing.md)
        }
    }

    @ViewBuilder
    private var historySection: some View {
        if viewModel.history.isEmpty {
            if !viewModel.hasHotSearches {
                EmptyStateView(
                    title: "搜索",
                    message: "输入书名、作者或标签开始搜索",
                    systemImage: "magnifyingglass"
                )
                .frame(minHeight: 360)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("搜索历史")
                        .font(LKSFont.headline)
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    Button("清空") {
                        Task {
                            await viewModel.clearHistory()
                        }
                    }
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.primary)
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.md)

                ForEach(viewModel.history, id: \.self) { term in
                    HStack(spacing: LKSSpacing.md) {
                        Button {
                            Task {
                                await viewModel.selectHistory(term, api: environment.api)
                            }
                        } label: {
                            HStack(spacing: LKSSpacing.md) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 16))
                                    .foregroundStyle(LKSColor.onSurfaceVariant)
                                Text(term)
                                    .font(LKSFont.body)
                                    .foregroundStyle(LKSColor.onSurface)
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
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                                .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删除 \(term)")
                    }
                    .padding(.leading, LKSSpacing.screenMargin)
                    .frame(minHeight: 48)

                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                        .padding(.leading, LKSSpacing.screenMargin)
                }
            }
        }
    }
}
