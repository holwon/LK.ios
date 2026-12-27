import SwiftUI

struct DynamicCommentsSectionView: View {
    let viewModel: DynamicCommentsViewModel
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    let isGuest: Bool
    var onAuthorTap: ((CommentAuthor) -> Void)?

    @Environment(SessionManager.self) private var sessionManager

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            header
            composerEntry
            content
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                Text("评论")
                    .font(LKSFont.sectionTitle)
                    .foregroundStyle(LKSColor.onSurface)
                if let count = viewModel.commentCount {
                    Text("\(count)")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(headerLabel)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("dynamic-comments-header")

            HStack(spacing: LKSSpacing.xl) {
                ForEach(CommentSort.allCases, id: \.self) { sort in
                    UnderlineTab(
                        title: sort.displayName,
                        isSelected: viewModel.sort == sort,
                        accessibilityLabel: sort.displayName,
                        accessibilityIdentifier: "dynamic-comments-sort-\(sort.rawValue)"
                    ) {
                        Task {
                            await viewModel.selectSort(sort, api: api, cache: cache)
                        }
                    }
                }
            }
        }
    }

    private var headerLabel: String {
        if let count = viewModel.commentCount {
            return "评论 \(count)"
        }
        return "评论"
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
            .accessibilityIdentifier("dynamic-comments-guest-login")
        } else {
            Button {
                viewModel.openComposer(isGuest: false)
            } label: {
                composerEntryLabel(systemImage: "square.and.pencil", text: "写下你的评论…")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dynamic-comments-compose-entry")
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
                loadingState
            } else {
                list
            }
        case .failed(let message):
            if viewModel.items.isEmpty {
                errorState(message)
            } else {
                list
            }
        case .loaded:
            if viewModel.isEmpty {
                emptyState
            } else {
                list
            }
        }
    }

    private var loadingState: some View {
        VStack(spacing: LKSSpacing.md) {
            ProgressView()
            Text("正在加载评论…")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LKSSpacing.xl)
        .accessibilityIdentifier("dynamic-comments-loading")
    }

    private func errorState(_ message: String) -> some View {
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
            .accessibilityIdentifier("dynamic-comments-retry")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LKSSpacing.lg)
        .accessibilityIdentifier("dynamic-comments-error")
    }

    private var emptyState: some View {
        VStack(spacing: LKSSpacing.sm) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("还没有评论")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("来发表第一条评论吧")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LKSSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dynamic-comments-empty")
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
                    .accessibilityIdentifier("dynamic-comments-refresh-retry")
                }
                .padding(.vertical, LKSSpacing.xs)
                .accessibilityIdentifier("dynamic-comments-refresh-error")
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
                        showsWebActions: false,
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
                    .id("dynamic-comment-\(comment.id)")
                    .background(
                        viewModel.highlightedCommentID == comment.id
                            ? LKSColor.primaryContainer.opacity(0.5)
                            : Color.clear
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
            .accessibilityIdentifier("dynamic-comments-loading-more")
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
                .accessibilityIdentifier("dynamic-comments-load-more-retry")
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
            .accessibilityIdentifier("dynamic-comments-load-more")
        }
    }
}
