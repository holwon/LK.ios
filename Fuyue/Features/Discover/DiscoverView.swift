import SwiftUI

struct DiscoverView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = DiscoverViewModel()

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: FuyueSpacing.gridColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 3
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            channelBar
            content
        }
        .background(FuyueColor.surface)
        .navigationTitle("发现")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    RankView()
                } label: {
                    Image(systemName: "trophy")
                }
                .accessibilityLabel("排行榜")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SearchView(historyStore: environment.searchHistoryStore)
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("搜索")
            }
        }
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
    }

    private var channelBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: FuyueSpacing.xl) {
                ForEach(HomeChannel.allCases, id: \.self) { channel in
                    UnderlineTab(
                        title: channel.displayName,
                        isSelected: viewModel.selectedChannel == channel,
                        accessibilityLabel: "\(channel.displayName)频道",
                        accessibilityIdentifier: "channel-\(channel.rawValue)"
                    ) {
                        Task {
                            await viewModel.select(channel, api: environment.api)
                        }
                    }
                }
            }
            .padding(.horizontal, FuyueSpacing.screenMargin)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(FuyueColor.outlineVariant)
                .frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var content: some View {
        let state = viewModel.state
        if state.books.isEmpty {
            switch state.phase {
            case .idle, .loading:
                ScrollView {
                    SkeletonGrid(columns: columns.count)
                        .padding(FuyueSpacing.screenMargin)
                }
                .refreshable {
                    await viewModel.refresh(api: environment.api)
                }
            case .failed(let message):
                ErrorStateView(message: message) {
                    Task {
                        await viewModel.retry(api: environment.api)
                    }
                }
            case .loaded:
                ScrollView {
                    EmptyStateView(
                        title: "暂无内容",
                        message: "\(viewModel.selectedChannel.displayName)频道暂时没有书籍"
                    )
                    .frame(minHeight: 420)
                }
                .refreshable {
                    await viewModel.refresh(api: environment.api)
                }
            }
        } else {
            ScrollView {
                LazyVGrid(columns: columns, alignment: .leading, spacing: FuyueSpacing.gridRow) {
                    ForEach(state.books) { book in
                        NavigationLink(value: BookRoute(bookID: book.id)) {
                            BookCardView(book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("discover-book-\(book.id)")
                        .onAppear {
                            if book.id == state.books.last?.id {
                                Task {
                                    await viewModel.loadNextPage(api: environment.api)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, FuyueSpacing.screenMargin)
                .padding(.top, FuyueSpacing.lg)
                .padding(.bottom, 96)

                if let message = state.errorMessage {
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
                } else if state.hasNext {
                    ProgressView()
                        .padding(.vertical, FuyueSpacing.xl)
                        .onAppear {
                            Task {
                                await viewModel.loadNextPage(api: environment.api)
                            }
                        }
                }
            }
            .refreshable {
                await viewModel.refresh(api: environment.api)
            }
        }
    }
}
