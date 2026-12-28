import SwiftUI

struct DiscoverView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel = DiscoverViewModel()

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(minimum: AdaptiveLayoutMetrics.minimumCoverWidth), spacing: LKSSpacing.gridColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 3
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            channelBar
            content
        }
        .background(LKSColor.surface)
        .navigationTitle("发现")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: AppRoute.dynamicFeed) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bubble.left.and.bubble.right")
                        if environment.dynamicUnreadStore.hasUnread {
                            Circle()
                                .fill(LKSColor.error)
                                .frame(width: 8, height: 8)
                                .offset(x: 5, y: -5)
                        }
                    }
                }
                .accessibilityLabel(environment.dynamicUnreadStore.hasUnread ? "动态，有未读" : "动态")
                .accessibilityIdentifier("discover-dynamic-entry")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: AppRoute.rankList) {
                    Image(systemName: "trophy")
                }
                .accessibilityLabel("排行榜")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: AppRoute.search) {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("搜索")
            }
        }
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
        .onAppear {
            refreshDynamicUnread()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                refreshDynamicUnread()
            }
        }
        .onChange(of: sessionManager.state) { _, _ in
            refreshDynamicUnread()
        }
    }

    private func refreshDynamicUnread() {
        Task {
            await environment.dynamicUnreadStore.refresh(
                api: environment.api,
                isLoggedIn: sessionManager.isAuthenticated
            )
        }
    }

    private var channelBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LKSSpacing.xl) {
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
            .padding(.horizontal, LKSSpacing.screenMargin)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var content: some View {
        contentFor(viewModel.state)
    }

    @ViewBuilder
    private func contentFor(_ state: BookListState) -> some View {
        if state.books.isEmpty {
            switch state.phase {
            case .idle, .loading:
                ScrollView {
                    SkeletonGrid(columns: columns.count)
                        .padding(LKSSpacing.screenMargin)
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
                LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.gridRow) {
                    ForEach(state.books) { book in
                        NavigationLink(value: AppRoute.bookDetail(bookID: book.id)) {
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
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.top, LKSSpacing.lg)
                .padding(.bottom, 96)

                if let message = state.errorMessage {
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
                } else if state.hasNext {
                    ProgressView()
                        .padding(.vertical, LKSSpacing.xl)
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
