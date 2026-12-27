import SwiftUI

struct DMConversationsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var viewModel = DMConversationsViewModel()

    var body: some View {
        Group {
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
                        await retry()
                    }
                }
                .accessibilityIdentifier("dm-conversations-error")
            case .loaded:
                if viewModel.isEmpty {
                    EmptyStateView(
                        title: "暂无私信",
                        message: "在用户主页点击「私信」开始对话",
                        systemImage: "bubble.left.and.bubble.right"
                    )
                    .accessibilityIdentifier("dm-conversations-empty")
                } else {
                    list
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LKSColor.surface)
        .accessibilityIdentifier("dm-conversations-screen")
        .task(id: sessionManager.session?.uid) {
            await loadInitial()
        }
        .onChange(of: environment.messageStore.unreadCount(for: .dm)) { _, count in
            if count == 0 {
                viewModel.markAllRead()
            }
        }
    }

    private var loadingState: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { _ in
                    DMConversationSkeletonRow()
                    Divider()
                        .overlay(LKSColor.outlineVariant)
                }
            }
        }
        .accessibilityIdentifier("dm-conversations-loading")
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
                                await refresh()
                            }
                        }
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("dm-conversations-refresh-retry")
                    }
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .padding(.vertical, LKSSpacing.xs)
                }

                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, conversation in
                    NavigationLink(
                        value: AppRoute.dmConversation(
                            peerUID: conversation.peerUID,
                            peerName: conversation.displayName
                        )
                    ) {
                        DMConversationRowView(
                            conversation: conversation,
                            imageCache: environment.imageCache
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dm-conversation-row-\(conversation.peerUID)")
                    .onAppear {
                        guard index == viewModel.items.count - 1 else {
                            return
                        }
                        Task {
                            await loadMore()
                        }
                    }
                    Divider()
                        .overlay(LKSColor.outlineVariant)
                }
                footer
            }
        }
        .refreshable {
            await refresh()
        }
        .accessibilityIdentifier("dm-conversations-list")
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
            .accessibilityIdentifier("dm-conversations-loading-more")
        } else if let error = viewModel.loadMoreErrorMessage {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await retryLoadMore()
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("dm-conversations-load-more-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.sm)
        } else if viewModel.hasMore {
            Button("加载更多会话") {
                Task {
                    await loadMore()
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("dm-conversations-load-more")
        }
    }

    private func loadInitial() async {
        guard let uid = sessionManager.session?.uid else {
            viewModel.reset()
            return
        }
        await viewModel.loadIfNeeded(
            accountUID: uid,
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func retry() async {
        guard let uid = sessionManager.session?.uid else {
            return
        }
        await viewModel.retry(
            accountUID: uid,
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func refresh() async {
        guard let uid = sessionManager.session?.uid else {
            return
        }
        await viewModel.refresh(
            accountUID: uid,
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func loadMore() async {
        guard let uid = sessionManager.session?.uid else {
            return
        }
        await viewModel.loadMore(
            accountUID: uid,
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func retryLoadMore() async {
        guard let uid = sessionManager.session?.uid else {
            return
        }
        await viewModel.retryLoadMore(
            accountUID: uid,
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }
}

private struct DMConversationRowView: View {
    let conversation: DMConversation
    var imageCache: ImageCache?

    var body: some View {
        HStack(alignment: .top, spacing: LKSSpacing.md) {
            avatar
            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                    Text(conversation.displayName)
                        .font(LKSFont.bodyMedium)
                        .foregroundStyle(LKSColor.onSurface)
                        .lineLimit(1)
                    Spacer(minLength: LKSSpacing.sm)
                    if let time = CommentTimeFormatter.string(from: conversation.time) {
                        Text(time)
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                HStack(alignment: .top, spacing: LKSSpacing.sm) {
                    Text(conversation.lastMessage.isEmpty ? "暂无消息" : conversation.lastMessage)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: LKSSpacing.sm)
                    if conversation.unreadCount > 0 {
                        Text(conversation.unreadCount > 99 ? "99+" : "\(conversation.unreadCount)")
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.surface)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(LKSColor.error, in: Capsule())
                            .accessibilityLabel("\(conversation.unreadCount) 条未读")
                            .accessibilityIdentifier("dm-conversation-unread-\(conversation.peerUID)")
                    }
                }
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
        .contentShape(Rectangle())
        .accessibilityLabel(
            conversation.unreadCount > 0
                ? "\(conversation.displayName)，\(conversation.unreadCount) 条未读"
                : conversation.displayName
        )
        .accessibilityHint("进入私信会话")
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            if conversation.avatarURL != nil {
                CachedAsyncImage(url: conversation.avatarURL, cache: imageCache, contentMode: .fill)
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }
}

private struct DMConversationSkeletonRow: View {
    var body: some View {
        HStack(alignment: .top, spacing: LKSSpacing.md) {
            Circle()
                .fill(LKSColor.skeleton)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .fill(LKSColor.skeleton)
                    .frame(width: 120, height: 12)
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .fill(LKSColor.skeleton)
                    .frame(maxWidth: .infinity)
                    .frame(height: 14)
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
    }
}
