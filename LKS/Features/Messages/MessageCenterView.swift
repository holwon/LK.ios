import SwiftUI

struct MessageCenterView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.openURL) private var openURL
    @State private var viewModel = MessageCenterViewModel()
    @State private var showsLogin = false
    @State private var detailItem: MessageItem?

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            content
        }
        .background(LKSColor.surface)
        .navigationTitle("消息中心")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            toolbarContent
        }
        .task {
            await loadInitial()
        }
        .onChange(of: sessionManager.state) { _, state in
            Task {
                await handleSessionChange(state)
            }
        }
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .sheet(item: replySheetBinding) { item in
            MessageReplySheet(
                item: item,
                viewModel: viewModel,
                onSend: {
                    Task {
                        await viewModel.sendReply(
                            api: environment.api,
                            cache: environment.messageStore.cache,
                            isLoggedIn: sessionManager.isAuthenticated,
                            onUnauthorized: { await sessionManager.handleSessionExpired() }
                        )
                    }
                },
                onCancel: {
                    viewModel.cancelReply()
                }
            )
        }
        .sheet(item: $detailItem) { item in
            MessageDetailSheet(item: item)
        }
        .overlay(alignment: .bottom) {
            feedbackToast
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            if sessionManager.isAuthenticated, environment.messageStore.totalUnread > 0 {
                Button("全部已读") {
                    Task {
                        await viewModel.markAllRead(
                            api: environment.api,
                            store: environment.messageStore,
                            isLoggedIn: sessionManager.isAuthenticated
                        )
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minHeight: LKSSize.touchTarget)
                .disabled(viewModel.isMarkingAllRead)
                .accessibilityIdentifier("message-mark-all-read")
            }
        }
    }

    private var replySheetBinding: Binding<MessageItem?> {
        Binding(
            get: { viewModel.replyItem },
            set: { item in
                if item == nil {
                    viewModel.cancelReply()
                }
            }
        )
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LKSSpacing.xl) {
                ForEach(viewModel.tabs) { category in
                    UnderlineTab(
                        title: category.displayName,
                        isSelected: viewModel.selectedCategory == category,
                        accessibilityIdentifier: "message-tab-\(category.rawValue)",
                        badgeCount: environment.messageStore.unreadCount(for: category)
                    ) {
                        Task {
                            await viewModel.open(
                                category: category,
                                api: environment.api,
                                cache: environment.messageStore.cache,
                                store: environment.messageStore,
                                isLoggedIn: sessionManager.isAuthenticated
                            )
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
        if !sessionManager.isAuthenticated {
            guestContent
        } else if viewModel.selectedCategory == .dm {
            DMConversationsView()
        } else {
            switch viewModel.phase {
            case .idle, .loading:
                if viewModel.items.isEmpty {
                    loadingState
                } else {
                    list
                }
            case .failed(let message):
                ErrorStateView(message: message) {
                    Task {
                        await viewModel.retry(
                            api: environment.api,
                            cache: environment.messageStore.cache
                        )
                    }
                }
            case .loaded:
                if viewModel.isEmpty {
                    EmptyStateView(
                        title: "暂无消息",
                        message: "新的回复和通知会出现在这里",
                        systemImage: "bell"
                    )
                    .accessibilityIdentifier("message-empty")
                } else {
                    list
                }
            }
        }
    }

    private var guestContent: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "bell.badge")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text("登录后查看消息")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("回复、@、点赞、粉丝与系统通知会集中显示在这里。")
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("登录") {
                showsLogin = true
            }
            .buttonStyle(LKSPrimaryButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("message-guest-login")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("message-guest-prompt")
    }

    private var loadingState: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { _ in
                    MessageSkeletonRow()
                    Divider()
                        .overlay(LKSColor.outlineVariant)
                }
            }
        }
        .accessibilityIdentifier("message-loading")
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if let refreshError = viewModel.refreshErrorMessage {
                    HStack(spacing: LKSSpacing.sm) {
                        Text(refreshError)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Button("重试") {
                            Task {
                                await viewModel.refresh(
                                    api: environment.api,
                                    cache: environment.messageStore.cache,
                                    isLoggedIn: sessionManager.isAuthenticated
                                )
                            }
                        }
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("message-refresh-retry")
                    }
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .padding(.vertical, LKSSpacing.xs)
                }

                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                    MessageRowView(
                        item: item,
                        isLiked: viewModel.isLiked(item),
                        isLiking: viewModel.inFlightLikeIDs.contains(item.id),
                        destination: MessageRouteResolver.route(for: item),
                        imageCache: environment.imageCache,
                        onUntargeted: {
                            handleUntargeted(item)
                        },
                        onReply: {
                            if sessionManager.isAuthenticated {
                                viewModel.beginReply(to: item)
                            } else {
                                showsLogin = true
                            }
                        },
                        onLike: {
                            if sessionManager.isAuthenticated {
                                Task {
                                    await viewModel.toggleLike(
                                        for: item,
                                        api: environment.api,
                                        cache: environment.messageStore.cache,
                                        isLoggedIn: true,
                                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                                    )
                                }
                            } else {
                                showsLogin = true
                            }
                        }
                    )
                    .onAppear {
                        guard index == viewModel.items.count - 1 else {
                            return
                        }
                        Task {
                            await viewModel.loadMore(
                                api: environment.api,
                                cache: environment.messageStore.cache,
                                isLoggedIn: sessionManager.isAuthenticated
                            )
                        }
                    }
                    Divider()
                        .overlay(LKSColor.outlineVariant)
                }

                footer
            }
        }
        .refreshable {
            await viewModel.refresh(
                api: environment.api,
                cache: environment.messageStore.cache,
                isLoggedIn: sessionManager.isAuthenticated
            )
        }
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingMore {
            HStack(spacing: LKSSpacing.sm) {
                ProgressView()
                Text("正在加载更多…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.md)
            .accessibilityIdentifier("message-loading-more")
        } else if let error = viewModel.loadMoreErrorMessage {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await viewModel.retryLoadMore(
                            api: environment.api,
                            cache: environment.messageStore.cache,
                            isLoggedIn: sessionManager.isAuthenticated
                        )
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("message-load-more-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.sm)
        } else if viewModel.hasMore {
            Button("加载更多消息") {
                Task {
                    await viewModel.loadMore(
                        api: environment.api,
                        cache: environment.messageStore.cache,
                        isLoggedIn: sessionManager.isAuthenticated
                    )
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("message-load-more")
        }
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let message = viewModel.feedbackMessage {
            Text(message)
                .font(LKSFont.captionMedium)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.78), in: Capsule())
                .padding(.bottom, LKSSpacing.lg)
                .accessibilityIdentifier("message-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else {
                        return
                    }
                    viewModel.clearFeedback()
                }
        }
    }

    private func loadInitial() async {
        guard sessionManager.isAuthenticated else {
            return
        }
        await environment.messageStore.refresh(api: environment.api, isLoggedIn: true)
        await viewModel.open(
            category: viewModel.selectedCategory,
            api: environment.api,
            cache: environment.messageStore.cache,
            store: environment.messageStore,
            isLoggedIn: true
        )
    }

    private func handleSessionChange(_ state: SessionManager.State) async {
        switch state {
        case .authenticated:
            await environment.messageStore.refresh(api: environment.api, isLoggedIn: true)
            await viewModel.open(
                category: viewModel.selectedCategory,
                api: environment.api,
                cache: environment.messageStore.cache,
                store: environment.messageStore,
                isLoggedIn: true
            )
        case .guest:
            await environment.messageStore.signOut()
            viewModel.reset()
        case .restoring:
            break
        }
    }

    private func handleUntargeted(_ item: MessageItem) {
        if MessageRouteResolver.opensExternalURL(item), let url = item.primaryWebURL {
            openURL(url)
        } else {
            detailItem = item
        }
    }
}

private struct MessageSkeletonRow: View {
    var body: some View {
        HStack(alignment: .top, spacing: LKSSpacing.md) {
            Circle()
                .fill(LKSColor.skeleton)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .fill(LKSColor.skeleton)
                    .frame(width: 120, height: 12)
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .fill(LKSColor.skeleton)
                    .frame(maxWidth: .infinity)
                    .frame(height: 14)
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .fill(LKSColor.skeleton)
                    .frame(width: 200, height: 12)
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
    }
}
