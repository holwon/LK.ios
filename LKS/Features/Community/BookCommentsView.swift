import SwiftUI

struct BookCommentsView: View {
    let viewModel: BookCommentsViewModel
    let isGuest: Bool
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var onAuthorTap: ((CommentAuthor) -> Void)?

    @Environment(SessionManager.self) private var sessionManager

    var body: some View {
        let _ = viewModel.sheetRoute
        let _ = viewModel.deleteRequest
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            sortTabs
            composerEntry
            content
        }
        .sheet(item: sheetRouteBinding) { route in
            switch route {
            case .login:
                LoginView()
            case .composer:
                CommentComposerView(
                    viewModel: viewModel,
                    api: api,
                    cache: cache,
                    author: commentAuthor,
                    imageCache: imageCache,
                    onUnauthorized: { await sessionManager.handleSessionExpired() }
                )
            case .report(let target):
                ReportSheet(
                    target: target,
                    api: api,
                    initialSnapshot: viewModel.reportDraftSnapshot,
                    onSubmitted: { message in
                        viewModel.showFeedback(message)
                    },
                    onDraftSnapshot: { snapshot in
                        viewModel.updateReportDraftSnapshot(snapshot)
                    },
                    onUnauthorized: {
                        viewModel.handleReportUnauthorized(target: target)
                        await sessionManager.handleSessionExpired()
                    }
                )
            }
        }
        .confirmationDialog(
            "删除评论",
            isPresented: Binding(
                get: { viewModel.deleteRequest != nil },
                set: { if !$0 { viewModel.dismissDeleteRequest() } }
            ),
            presenting: viewModel.deleteRequest
        ) { request in
            Button("删除", role: .destructive) {
                Task {
                    await viewModel.delete(
                        request,
                        api: api,
                        cache: cache,
                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: { request in
            Text(request.rootCommentID > 0 ? "删除后该回复将无法恢复。" : "删除后该评论及回复将无法恢复。")
        }
        .onChange(of: sessionManager.state) { _, state in
            guard case .authenticated = state, viewModel.hasPendingAction else {
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else {
                    return
                }
                await viewModel.resumePendingAction(
                    api: api,
                    cache: cache,
                    author: commentAuthor,
                    onUnauthorized: { await sessionManager.handleSessionExpired() }
                )
            }
        }
    }

    private var sheetRouteBinding: Binding<BookCommentsViewModel.SheetRoute?> {
        Binding(
            get: { viewModel.sheetRoute },
            set: { viewModel.setSheetRoute($0, isAuthenticated: sessionManager.isAuthenticated) }
        )
    }

    private var commentAuthor: CommentAuthor {
        let profile = sessionManager.session?.profile
        return CommentAuthor(
            uid: profile?.uid ?? 0,
            nickname: profile?.nickname ?? "",
            avatarURL: profile?.avatarURL,
            levelName: nil,
            level: nil,
            medals: [],
            followed: false,
            canDM: false,
            dmDisabledReason: nil
        )
    }

    private var sortTabs: some View {
        HStack(spacing: LKSSpacing.xl) {
            UnderlineTab(
                title: CommentSort.hot.displayName,
                isSelected: viewModel.sort == .hot,
                accessibilityIdentifier: "comments-sort-hot"
            ) {
                Task {
                    await viewModel.selectSort(.hot, api: api, cache: cache)
                }
            }
            UnderlineTab(
                title: CommentSort.latest.displayName,
                isSelected: viewModel.sort == .latest,
                accessibilityIdentifier: "comments-sort-latest"
            ) {
                Task {
                    await viewModel.selectSort(.latest, api: api, cache: cache)
                }
            }
        }
    }

    @ViewBuilder
    private var composerEntry: some View {
        if isGuest {
            Button {
                viewModel.openComposer(isGuest: true)
            } label: {
                composerEntryLabel(systemImage: "person.crop.circle", text: "登录 / 注册 后参与评论")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("comments-guest-login-prompt")
        } else {
            Button {
                viewModel.openComposer(isGuest: false)
            } label: {
                composerEntryLabel(systemImage: "square.and.pencil", text: "写下你的评论…")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("comments-compose-entry")
        }
    }

    private func composerEntryLabel(systemImage: String, text: String) -> some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: systemImage)
                .foregroundStyle(LKSColor.primary)
            Text(text)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LKSSpacing.md)
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            if viewModel.items.isEmpty {
                VStack(spacing: LKSSpacing.md) {
                    ProgressView()
                    Text("正在加载评论…")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.xl)
                .accessibilityIdentifier("comments-loading")
            } else {
                list
            }
        case .failed(let message):
            VStack(spacing: LKSSpacing.md) {
                Text(message)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                Button("重试") {
                    Task {
                        await viewModel.retry(api: api, cache: cache)
                    }
                }
                .buttonStyle(LKSSecondaryButtonStyle())
                .fixedSize()
                .accessibilityIdentifier("comments-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.lg)
        case .loaded:
            if viewModel.isEmpty {
                emptyState
            } else {
                list
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let refreshError = viewModel.refreshErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(refreshError)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.refresh(api: api, cache: cache)
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("comments-refresh-retry")
                }
                .padding(.vertical, LKSSpacing.xs)
            }

            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, comment in
                    CommentRowView(
                        comment: comment,
                        viewModel: viewModel,
                        api: api,
                        cache: cache,
                        imageCache: imageCache,
                        isGuest: isGuest,
                        onReport: { targetComment, rootCommentID in
                            viewModel.openReport(
                                comment: targetComment,
                                rootCommentID: rootCommentID,
                                isGuest: isGuest
                            )
                        },
                        onAuthorTap: onAuthorTap,
                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                    )
                    .onAppear {
                        guard index == viewModel.items.count - 1 else {
                            return
                        }
                        Task {
                            await viewModel.loadMore(api: api, cache: cache)
                        }
                    }
                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                }
            }

            footer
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
            .accessibilityIdentifier("comments-loading-more")
        } else if let error = viewModel.loadMoreErrorMessage {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await viewModel.retryLoadMore(api: api, cache: cache)
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("comments-load-more-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.sm)
        } else if viewModel.hasMore {
            Button("加载更多评论") {
                Task {
                    await viewModel.loadMore(api: api, cache: cache)
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("comments-load-more")
        }
    }

    private var emptyState: some View {
        VStack(spacing: LKSSpacing.sm) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text("还没有评论")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("成为第一个分享阅读感受的人")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LKSSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("comments-empty")
    }
}
