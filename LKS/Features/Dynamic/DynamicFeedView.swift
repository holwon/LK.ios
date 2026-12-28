import SwiftUI

struct DynamicFeedView: View {
    private enum ActiveSheet: Identifiable, Equatable {
        case login
        case publish

        var id: String {
            switch self {
            case .login: "login"
            case .publish: "publish"
            }
        }
    }

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var viewModel = DynamicFeedViewModel()
    @State private var showsLoginSheet = false
    @State private var showsPublishSheet = false
    @State private var pendingPublishAfterLogin = false
    @State private var hasAppeared = false
    @State private var activePoll: (item: DynamicItem, poll: DynamicPoll)?
    @State private var repostTarget: DynamicItem?

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            content
        }
        .background(LKSColor.surface)
        .navigationTitle("动态")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    if sessionManager.isAuthenticated {
                        showsPublishSheet = true
                    } else {
                        pendingPublishAfterLogin = true
                        showsLoginSheet = true
                    }
                } label: {
                    Text("发布")
                        .font(LKSFont.bodyMedium)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                }
                .accessibilityLabel("发布动态")
                .accessibilityIdentifier("dynamic-feed-publish")
            }
        }
        .overlay(alignment: .bottom) {
            feedFeedbackToast
        }
        .onAppear {
            if hasAppeared {
                Task {
                    await viewModel.refreshIfCacheInvalidated(
                        api: environment.api,
                        cache: environment.communityCache
                    )
                }
            } else {
                hasAppeared = true
            }
        }
        .task {
            await viewModel.loadIfNeeded(
                api: environment.api,
                cache: environment.communityCache,
                unreadStore: environment.dynamicUnreadStore,
                isLoggedIn: sessionManager.isAuthenticated
            )
        }
        .onChange(of: sessionManager.state) { _, newState in
            switch newState {
            case .authenticated:
                Task {
                    await viewModel.resumePendingInteraction(
                        isGuest: false,
                        api: environment.api,
                        cache: environment.communityCache
                    )
                    await viewModel.refresh(api: environment.api, cache: environment.communityCache)
                    await environment.dynamicUnreadStore.markOpened(
                        api: environment.api,
                        isLoggedIn: true,
                        tab: .mixed,
                        firstItem: viewModel.mixedFirstItem
                    )
                    if pendingPublishAfterLogin {
                        pendingPublishAfterLogin = false
                        try? await Task.sleep(for: .milliseconds(350))
                        guard !Task.isCancelled else { return }
                        showsPublishSheet = true
                    }
                }
            case .guest:
                viewModel.resetForSignOut()
            case .restoring:
                break
            }
        }
        .sheet(item: Binding(
            get: { activePoll.map(PollSheetRoute.init(pair:)) },
            set: { if $0 == nil { activePoll = nil } }
        )) { route in
            DynamicPollSheet(
                poll: route.pair.poll,
                authorName: route.pair.item.author.displayName,
                isGuest: !sessionManager.isAuthenticated
            ) { selection in
                await submitPoll(
                    dynamicID: route.pair.item.id,
                    selection: selection,
                    fallback: route.pair.poll
                )
            }
        }
        .sheet(item: $repostTarget) { item in
            DynamicRepostSheet(
                item: item,
                api: environment.api,
                onSubmitted: { result in
                    await viewModel.applyRepostResult(result, cache: environment.communityCache)
                },
                onRequiresLogin: {
                    showsLoginSheet = true
                }
            )
        }
        .sheet(item: activeSheetBinding) { sheet in
            switch sheet {
            case .login:
                LoginView()
            case .publish:
                PublishDynamicSheet(
                    api: environment.api,
                    cache: environment.communityCache,
                    imageCache: environment.imageCache,
                    onPublished: { published in
                        Task {
                            await viewModel.refreshAfterPublish(
                                api: environment.api,
                                cache: environment.communityCache,
                                published: published
                            )
                        }
                    }
                )
            }
        }
        .confirmationDialog(
            "删除动态",
            isPresented: Binding(
                get: { viewModel.deleteRequest != nil },
                set: { if !$0 { viewModel.dismissDeleteRequest() } }
            ),
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                Task {
                    await viewModel.confirmDelete(
                        api: environment.api,
                        cache: environment.communityCache
                    )
                }
            }
            .accessibilityIdentifier("dynamic-delete-confirm")
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后该动态无法恢复。")
        }
    }

    private struct PollSheetRoute: Identifiable {
        let pair: (item: DynamicItem, poll: DynamicPoll)
        var id: Int { pair.item.id }
    }

    private func submitPoll(
        dynamicID: Int,
        selection: Set<String>,
        fallback: DynamicPoll
    ) async -> Result<DynamicPoll, Error> {
        if !sessionManager.isAuthenticated {
            showsLoginSheet = true
            return .failure(APIError.unauthorized)
        }
        let requestID = "poll-vote-\(dynamicID)-\(Int(Date().timeIntervalSince1970 * 1000))"
        do {
            let response = try await environment.api.submitPollVote(
                dynamicID: dynamicID,
                optionIDs: selection.sorted(),
                requestID: requestID
            )
            let updated = response.poll ?? fallback.applyingSubmittedSelection(selection)
            viewModel.applyPoll(updated, for: dynamicID, cache: environment.communityCache)
            return .success(updated)
        } catch {
            return .failure(error)
        }
    }

    private var activeSheet: ActiveSheet? {
        if showsPublishSheet {
            return .publish
        }
        if showsLoginSheet || viewModel.interactions.showsLoginSheet {
            return .login
        }
        return nil
    }

    private var activeSheetBinding: Binding<ActiveSheet?> {
        Binding(
            get: { activeSheet },
            set: { newValue in
                guard newValue == nil else {
                    return
                }
                showsPublishSheet = false
                showsLoginSheet = false
                if !sessionManager.isAuthenticated {
                    pendingPublishAfterLogin = false
                }
                viewModel.interactions.dismissLogin(isAuthenticated: sessionManager.isAuthenticated)
            }
        )
    }

    @ViewBuilder
    private var feedFeedbackToast: some View {
        if let message = viewModel.interactions.feedbackMessage {
            LKSToast(message: message)
                .accessibilityIdentifier("dynamic-feed-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else {
                        return
                    }
                    viewModel.interactions.clearFeedback()
                }
        }
    }

    private var isGuestFollow: Bool {
        viewModel.selectedTab == .follow && !sessionManager.isAuthenticated
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LKSSpacing.xl) {
                ForEach(DynamicFeedTab.allCases, id: \.self) { tab in
                    UnderlineTab(
                        title: tab.title,
                        isSelected: viewModel.selectedTab == tab,
                        accessibilityLabel: tab.title,
                        accessibilityIdentifier: "dynamic-tab-\(tab.rawValue)"
                    ) {
                        if tab == .follow, !sessionManager.isAuthenticated {
                            viewModel.showGuestFollowGate()
                        } else {
                            Task {
                                await viewModel.select(
                                    tab,
                                    api: environment.api,
                                    cache: environment.communityCache
                                )
                            }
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
        if viewModel.items.isEmpty {
            switch viewModel.phase {
            case .idle, .loading:
                loadingView
            case .failed(let message):
                if isGuestFollow {
                    followLoginPrompt
                } else {
                    ErrorStateView(message: message) {
                        Task {
                            await viewModel.retry(api: environment.api, cache: environment.communityCache)
                        }
                    }
                    .accessibilityIdentifier("dynamic-feed-error")
                }
            case .loaded:
                if isGuestFollow {
                    followLoginPrompt
                } else {
                    emptyView
                }
            }
        } else {
            feedList
        }
    }

    private var loadingView: some View {
        VStack(spacing: LKSSpacing.md) {
            ProgressView()
            Text("正在加载动态…")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("dynamic-feed-loading")
    }

    private var followLoginPrompt: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "person.2")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text("登录后查看关注动态")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
                .accessibilityIdentifier("dynamic-feed-follow-login")
            Text("关注的人发布的新动态会显示在这里")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("登录") {
                showsLoginSheet = true
            }
            .buttonStyle(LKSPrimaryButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("dynamic-feed-login")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
        ScrollView {
            EmptyStateView(
                title: "暂无动态",
                message: viewModel.selectedTab == .follow ? "关注的人还没有发布动态" : "还没有人发布动态",
                systemImage: "bubble.left.and.bubble.right"
            )
            .frame(minHeight: 420)
        }
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
        .accessibilityIdentifier("dynamic-feed-empty")
    }

    private var feedList: some View {
        ScrollView {
            LazyVStack(spacing: LKSSpacing.md) {
                if let refreshError = viewModel.refreshError {
                    HStack(spacing: LKSSpacing.sm) {
                        Text("刷新失败：\(refreshError)")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Spacer(minLength: 0)
                        Button("重试") {
                            Task {
                                await viewModel.refresh(
                                    api: environment.api,
                                    cache: environment.communityCache
                                )
                            }
                        }
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .accessibilityIdentifier("dynamic-feed-refresh-retry")
                    }
                    .accessibilityIdentifier("dynamic-feed-refresh-error")
                }
                ForEach(viewModel.items) { item in
                    DynamicCardView(
                        item: item,
                        emojiCatalog: viewModel.emojiCatalog,
                        onLike: {
                            Task {
                                await viewModel.toggleLike(
                                    dynamicID: item.id,
                                    isGuest: !sessionManager.isAuthenticated,
                                    api: environment.api,
                                    cache: environment.communityCache
                                )
                            }
                        },
                        onFavorite: {
                            Task {
                                await viewModel.toggleFavorite(
                                    dynamicID: item.id,
                                    isGuest: !sessionManager.isAuthenticated,
                                    api: environment.api,
                                    cache: environment.communityCache
                                )
                            }
                        },
                        onDelete: item.isOwned(by: sessionManager.session?.uid)
                            ? {
                                viewModel.requestDelete(
                                    dynamicID: item.id,
                                    viewerUID: sessionManager.session?.uid
                                )
                            }
                            : nil
                    )
                    .onAppear {
                        if item.id == viewModel.items.last?.id {
                            Task {
                                await viewModel.loadNextPage(
                                    api: environment.api,
                                    cache: environment.communityCache
                                )
                            }
                        }
                    }
                }
                footer
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, LKSSpacing.md)
            .padding(.bottom, 96)
        }
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.lg)
                .accessibilityIdentifier("dynamic-feed-loading-more")
        } else if let error = viewModel.loadMoreError {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await viewModel.retryLoadMore(
                            api: environment.api,
                            cache: environment.communityCache
                        )
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .accessibilityIdentifier("dynamic-feed-load-more-retry")
            }
            .padding(.vertical, LKSSpacing.md)
        } else if viewModel.hasMore {
            Button("加载更多") {
                Task {
                    await viewModel.loadNextPage(
                        api: environment.api,
                        cache: environment.communityCache
                    )
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("dynamic-feed-load-more")
        }
    }
}
