import SwiftUI

struct BookCommentsView: View {
    let viewModel: BookCommentsViewModel
    let isGuest: Bool
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            sortTabs
            if isGuest {
                guestPrompt
            }
            content
        }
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

    private var guestPrompt: some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: "person.crop.circle")
                .foregroundStyle(LKSColor.primary)
            Text("登录 / 注册 后参与评论")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LKSSpacing.md)
        .frame(minHeight: LKSSize.touchTarget)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("comments-guest-login-prompt")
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
                    .frame(minHeight: LKSSize.touchTarget)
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
                        imageCache: imageCache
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
                .frame(minHeight: LKSSize.touchTarget)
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
